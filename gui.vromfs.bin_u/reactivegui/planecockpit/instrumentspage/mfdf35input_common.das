module mfdF35Input_common
require darg
require DagorMath
require DagorStdGuiRender
require DagorDataBlock
require FlightModelWrap
require HeroManager
require Unit
require strings

enum F35ResizeButton
  none
  down
  up
  left
  right
  restore

let resizeButtonSize = 40.0
let restoreButtonWidth = resizeButtonSize * 3.0
let resizeButtonMargin = 4.0

def is_page_hit(click_x, click_y, page_width, page_height : float) : bool
  return click_x >= 0.0 && click_y >= 0.0 && click_x < page_width && click_y < page_height

def get_f35_aux_index(name : string) : int
  if length(name) != 5 || find(name, "aux_") != 0
    return -1
  return find("12345678", slice(name, 4, 5))

def get_f35_big_index(name : string) : int
  if length(name) != 5 || find(name, "big_") != 0
    return -1
  return find("1234", slice(name, 4, 5))

def get_f35_resize_display_index(cockpit : FlightModelCockpit&; display_index : int) : int
  let auxIndex = get_f35_aux_index(cockpit |> getMfdDisplayName(display_index))
  if auxIndex < 0
    return display_index

  let group = auxIndex / 2
  var bigDisplayIndex = -1
  for index in range(cockpit |> getMfdDisplayCount())
    let bigGroup = get_f35_big_index(cockpit |> getMfdDisplayName(index))
    if bigGroup < 0 || bigGroup / 2 != group / 2
      continue
    if bigGroup == group
      bigDisplayIndex = index
    if (cockpit |> getMfdDisplayExpandedRegionCount(index)) == 2
      return index
  return bigDisplayIndex

def get_resize_button(name : string; expanded_regions, button_index : int) : F35ResizeButton
  let group = get_f35_big_index(name)
  if button_index == 2
    return group >= 0 && expanded_regions == 6 ? F35ResizeButton.restore : F35ResizeButton.none
  let auxIndex = get_f35_aux_index(name)
  if auxIndex >= 0
    if auxIndex % 2 != button_index
      return F35ResizeButton.none
    if auxIndex % 4 == 1
      return expanded_regions == 2 ? F35ResizeButton.left : F35ResizeButton.right
    if auxIndex % 4 == 2
      return expanded_regions == 2 ? F35ResizeButton.right : F35ResizeButton.left
    return F35ResizeButton.down

  if group < 0
    return F35ResizeButton.none

  let sideCorner = 1 - group % 2
  if expanded_regions == 3
    if button_index != sideCorner
      return F35ResizeButton.up
    return sideCorner == 1 ? F35ResizeButton.right : F35ResizeButton.left
  if expanded_regions == 6 && button_index == sideCorner
    return sideCorner == 1 ? F35ResizeButton.left : F35ResizeButton.right
  return F35ResizeButton.none

def resize_button_rect(width, height : float; button_index : int) : float4
  let buttonWidth = button_index == 2 ? restoreButtonWidth : resizeButtonSize
  let x = button_index == 2 ? (width - buttonWidth) * 0.5 : (button_index == 0 ? resizeButtonMargin : width - buttonWidth - resizeButtonMargin)
  return float4(x, height - resizeButtonSize - resizeButtonMargin, buttonWidth, resizeButtonSize)

def add_f35_group(var entry : DataBlock; group : int)
  entry |> add("region", "big_{group + 1}")
  entry |> add("region", "aux_{group * 2 + 1}")
  entry |> add("region", "aux_{group * 2 + 2}")

def resize_f35_page(var cockpit : FlightModelCockpit&; group, region_count : int)
  using() <| $(var layout : DataBlock)
    layout |> datablock_add_new_block("resize") <| $(entry)
      if region_count == 1 || region_count == 2
        entry |> add("region", "big_{group + 1}")
        if region_count == 2
          let neighbour = group % 2 == 0 ? group + 1 : group - 1
          entry |> add("region", "big_{neighbour + 1}")
      else
        add_f35_group(entry, group)
        if region_count == 6
          add_f35_group(entry, group % 2 == 0 ? group + 1 : group - 1)
    cockpit |> updateMfdLayout(layout)

def add_layout_placement(var layout : DataBlock; region, page : string; extra_region : string = "")
  layout |> datablock_add_new_block("placement") <| $(entry)
    entry |> add("region", region)
    if length(extra_region) > 0
      entry |> add("region", extra_region)
    entry |> add("page", page)

[export]
def handle_f35_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  if !is_page_hit(click_x, click_y, page_width, page_height)
    return

  var fmw = get_controlled_hero() |> as_fmw()
  if fmw == null || fmw.cockpit == null
    return

  let displayName = *fmw.cockpit |> getMfdDisplayName(display_index)
  let auxIndex = get_f35_aux_index(displayName)
  let resizeDisplayIndex = get_f35_resize_display_index(*fmw.cockpit, display_index)
  let group = get_f35_big_index(*fmw.cockpit |> getMfdDisplayName(resizeDisplayIndex))
  let bigName = "big_{group + 1}"
  let bigPage = *fmw.cockpit |> getMfdPageName(bigName)
  if length(bigPage) == 0
    return
  let expandedRegions = *fmw.cockpit |> getMfdDisplayExpandedRegionCount(resizeDisplayIndex)
  for buttonIndex in range(3)
    let button = get_resize_button(displayName, expandedRegions, buttonIndex)
    let rect = resize_button_rect(page_width, page_height, buttonIndex)
    if button != F35ResizeButton.none && is_page_hit(click_x - rect.x, click_y - rect.y, rect.z, rect.w)
      if button == F35ResizeButton.restore
        resize_f35_page(*fmw.cockpit, group, 1)
        resize_f35_page(*fmw.cockpit, group % 2 == 0 ? group + 1 : group - 1, 1)
        return
      var regionCount = button == F35ResizeButton.up ? 1 : (button == F35ResizeButton.down ? 3 : 6)
      if expandedRegions == 2
        regionCount = button == F35ResizeButton.down ? 6 : 1
      elif expandedRegions == 6
        regionCount = 3
      elif auxIndex >= 0 && button != F35ResizeButton.down
        regionCount = 2
      if regionCount == 2
        resize_f35_page(*fmw.cockpit, group % 2 == 0 ? group + 1 : group - 1, 1)
      resize_f35_page(*fmw.cockpit, group, regionCount)
      return

  if auxIndex < 0
    return

  let auxPage = *fmw.cockpit |> getMfdPageName(displayName)
  if length(auxPage) == 0 || auxPage == bigPage
    return

  using() <| $(var layout : DataBlock)
    add_layout_placement(layout, displayName, bigPage)
    let neighbour = group % 2 == 0 ? group + 1 : group - 1
    add_layout_placement(layout, bigName, auxPage, expandedRegions == 2 ? "big_{neighbour + 1}" : "")
    *fmw.cockpit |> updateMfdLayout(layout)

[export, unused_argument(font_size)]
def get_f35_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  let fmw = get_controlled_hero() |> as_fmw()
  if fmw == null || fmw.cockpit == null
    return -1.0
  let name = *fmw.cockpit |> getMfdDisplayName(display_index)
  return get_f35_aux_index(name) < 0 ? -1.0 : (vertical ? page_height : page_width) * 0.5

[export]
def get_f35_resize_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  let fmw = get_controlled_hero() |> as_fmw()
  if fmw == null || fmw.cockpit == null
    return -1.0
  let name = *fmw.cockpit |> getMfdDisplayName(display_index)
  let resizeDisplayIndex = get_f35_resize_display_index(*fmw.cockpit, display_index)
  let expandedRegions = *fmw.cockpit |> getMfdDisplayExpandedRegionCount(resizeDisplayIndex)
  if get_resize_button(name, expandedRegions, button_index) == F35ResizeButton.none
    return -1.0
  let rect = resize_button_rect(page_width, page_height, button_index)
  return component == 0 ? rect.x : (component == 1 ? rect.y : (component == 2 ? rect.z : rect.w))

def draw_resize_button(var ctx : GuiContext&; center : float2; size : float; button : F35ResizeButton)
  let color = E3DCOLOR(0xFF53CDA3)
  if button == F35ResizeButton.restore
    let rectScale = 0.85
    let halfSize = float2(restoreButtonWidth * 0.11, size * 0.32) * rectScale
    let leftCenter = center - float2(restoreButtonWidth * 0.19, 0.)
    let topLeft = leftCenter - halfSize
    let bottomRight = leftCenter + halfSize
    let dividerY = center.y + size * 0.12 * rectScale
    for index in range(2)
      let offset = float2(float(index) * restoreButtonWidth * 0.38, 0.)
      let frame <- to_array_move(fixed_array(topLeft + offset, float2(bottomRight.x, topLeft.y) + offset,
        bottomRight + offset, float2(topLeft.x, bottomRight.y) + offset))
      ctx |> render_line_aa(frame, true, 1.5, float2(0., 0.), color)
    let horizontal <- to_array_move(fixed_array(float2(topLeft.x, dividerY), float2(bottomRight.x, dividerY)))
    let vertical <- to_array_move(fixed_array(float2(leftCenter.x, dividerY), float2(leftCenter.x, bottomRight.y)))
    ctx |> render_line_aa(horizontal, false, 1.5, float2(0., 0.), color)
    ctx |> render_line_aa(vertical, false, 1.5, float2(0., 0.), color)
    return
  let direction = button == F35ResizeButton.down ? float2(0., 1.) : (button == F35ResizeButton.up ? float2(0., -1.) :
    (button == F35ResizeButton.left ? float2(-1., 0.) : float2(1., 0.)))
  let base = center - direction * size * 0.255
  let side = float2(-direction.y, direction.x) * size * 0.42
  let points <- to_array_move(fixed_array(center + direction * size * 0.255, base + side, base - side))
  ctx |> render_line_aa(points, true, 1.5, float2(0., 0.), color)

[export, unused_argument(rdata, rstate)]
def draw_f35_resize_arrows(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const)
  let fmw = get_controlled_hero() |> as_fmw()
  if fmw == null || fmw.cockpit == null
    return
  let displayCount = *fmw.cockpit |> getMfdDisplayCount()
  var bigExpandedRegions = fixed_array<int>(0, 0, 0, 0)
  for displayIndex in range(displayCount)
    let group = get_f35_big_index(*fmw.cockpit |> getMfdDisplayName(displayIndex))
    if group >= 0
      bigExpandedRegions[group] = *fmw.cockpit |> getMfdDisplayExpandedRegionCount(displayIndex)

  for displayIndex in range(displayCount)
    let rect = *fmw.cockpit |> getMfdDisplayRect(displayIndex)
    if rect.z <= 0.0 || rect.w <= 0.0
      continue
    let name = *fmw.cockpit |> getMfdDisplayName(displayIndex)
    let auxIndex = get_f35_aux_index(name)
    let group = auxIndex >= 0 ? auxIndex / 2 : get_f35_big_index(name)
    if group < 0
      continue
    var expandedRegions = bigExpandedRegions[group]
    if auxIndex >= 0
      let neighbour = group % 2 == 0 ? group + 1 : group - 1
      if bigExpandedRegions[neighbour] == 2
        expandedRegions = 2
    for buttonIndex in range(3)
      let button = get_resize_button(name, expandedRegions, buttonIndex)
      if button != F35ResizeButton.none
        let buttonRect = resize_button_rect(rect.z, rect.w, buttonIndex)
        let center = float2(rect.x + buttonRect.x + buttonRect.z * 0.5, rect.y + buttonRect.y + buttonRect.w * 0.5)
        draw_resize_button(ctx, center, resizeButtonSize, button)
