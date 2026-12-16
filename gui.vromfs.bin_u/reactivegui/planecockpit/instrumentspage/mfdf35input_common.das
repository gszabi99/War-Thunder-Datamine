module mfdF35Input_common
require DagorMath
require DagorStdGuiRender
require DagorDataBlock
require FlightModelWrap
require HeroManager
require Unit
require strings
require math
require %rGui.planeCockpit.instrumentsPage.mfdF35Display_common public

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
let pageHeaderFontSize = 20

def f35_nav_rect(page_width : float; nav_x : float = 0.02) : float4
  return float4(page_width * nav_x, 0.0, min(64.0, page_width * (1.0 - nav_x)), float(pageHeaderFontSize) * 2.7)

def is_page_hit(click_x, click_y, page_width, page_height : float) : bool
  return click_x >= 0.0 && click_y >= 0.0 && click_x < page_width && click_y < page_height

def get_f35_cockpit() : FlightModelCockpit?
  var fmw = get_controlled_hero() |> as_fmw()
  return fmw == null ? null : fmw.cockpit

def get_f35_aux_index(name : string) : int
  if length(name) != 5 || find(name, "aux_") != 0
    return -1
  return find("12345678", slice(name, 4, 5))

def get_f35_big_index(name : string) : int
  if length(name) != 5 || find(name, "big_") != 0
    return -1
  return find("1234", slice(name, 4, 5))

def get_f35_display_index(cockpit : FlightModelCockpit&; name : string) : int
  for index in range(cockpit |> getMfdDisplayCount())
    if (cockpit |> getMfdDisplayName(index)) == name
      return index
  return -1

def is_f35_menu_open(cockpit : FlightModelCockpit&; group : int) : bool
  let first = get_f35_display_index(cockpit, "aux_{group * 2 + 1}")
  return cockpit |> isMfdDisplayHidden(first)

def update_f35_menu_visibility(var cockpit : FlightModelCockpit&)
  for index in range(cockpit |> getMfdDisplayCount())
    let group = get_f35_big_index(cockpit |> getMfdDisplayName(index))
    if group < 0
      continue
    let expandedRegions = cockpit |> getMfdDisplayExpandedRegionCount(index)
    let hidden = (is_f35_menu_open(cockpit, group) ||
      ((expandedRegions == 2 || expandedRegions == 6) && is_f35_menu_open(cockpit, group ^ 1)))
    cockpit |> setMfdDisplayHidden(index, hidden)

def set_f35_aux_hidden(var cockpit : FlightModelCockpit&; group : int; hidden : bool)
  for offset in range(2)
    cockpit |> setMfdDisplayHidden(get_f35_display_index(cockpit, "aux_{group * 2 + offset + 1}"), hidden)

def set_f35_menu_open(var cockpit : FlightModelCockpit&; group : int; opened : bool)
  set_f35_aux_hidden(cockpit, group, opened)
  update_f35_menu_visibility(cockpit)

def get_f35_resize_display_index(cockpit : FlightModelCockpit&; display_index : int) : int
  let auxIndex = get_f35_aux_index(cockpit |> getMfdDisplayName(display_index))
  if auxIndex < 0
    return display_index
  let group = auxIndex / 2
  let neighbour = get_f35_display_index(cockpit, "big_{(group ^ 1) + 1}")
  let neighbourRegions = cockpit |> getMfdDisplayExpandedRegionCount(neighbour)
  return neighbourRegions == 2 ? neighbour : get_f35_display_index(cockpit, "big_{group + 1}")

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

def resize_f35_placement(var cockpit : FlightModelCockpit&; group, region_count : int)
  using() <| $(var layout : DataBlock)
    layout |> datablock_add_new_block("resize") <| $(entry)
      for half in range(region_count == 2 || region_count == 6 ? 2 : 1)
        let currentGroup = half == 0 ? group : group ^ 1
        entry |> add("region", "big_{currentGroup + 1}")
        if region_count >= 3
          entry |> add("region", "aux_{currentGroup * 2 + 1}")
          entry |> add("region", "aux_{currentGroup * 2 + 2}")
    cockpit |> updateMfdLayout(layout)

def resize_f35_page(var cockpit : FlightModelCockpit&; group, region_count : int)
  resize_f35_placement(cockpit, group, region_count)
  update_f35_menu_visibility(cockpit)

def add_layout_placement(var layout : DataBlock; region, page : string; extra_region : string = "")
  layout |> datablock_add_new_block("placement") <| $(entry)
    entry |> add("region", region)
    if length(extra_region) > 0
      entry |> add("region", extra_region)
    if length(page) > 0
      entry |> add("page", page)
    else
      entry |> add("disabled", true)

def handle_f35_page_click_at(click_x, click_y, page_width, page_height : float; display_index : int; nav_x : float)
  if !is_page_hit(click_x, click_y, page_width, page_height)
    return

  var cockpit = get_f35_cockpit()
  if cockpit == null || (*cockpit |> isMfdDisplayHidden(display_index))
    return

  let displayName = *cockpit |> getMfdDisplayName(display_index)
  let navRect = f35_nav_rect(page_width, nav_x)
  let navGroup = get_f35_big_index(displayName)
  if (navGroup >= 0 && (*cockpit |> getMfdPageName(displayName)) != "menu" &&
      is_page_hit(click_x - navRect.x, click_y - navRect.y, navRect.z, navRect.w))
    set_f35_menu_open(*cockpit, navGroup, true)
    return
  let auxIndex = get_f35_aux_index(displayName)
  let resizeDisplayIndex = get_f35_resize_display_index(*cockpit, display_index)
  let group = get_f35_big_index(*cockpit |> getMfdDisplayName(resizeDisplayIndex))
  let bigName = "big_{group + 1}"
  let bigPage = *cockpit |> getMfdPageName(bigName)
  if length(bigPage) == 0
    return
  let expandedRegions = *cockpit |> getMfdDisplayExpandedRegionCount(resizeDisplayIndex)
  for buttonIndex in range(3)
    let button = get_resize_button(displayName, expandedRegions, buttonIndex)
    let rect = resize_button_rect(page_width, page_height, buttonIndex)
    if button != F35ResizeButton.none && is_page_hit(click_x - rect.x, click_y - rect.y, rect.z, rect.w)
      if button == F35ResizeButton.restore
        resize_f35_page(*cockpit, group, 1)
        resize_f35_page(*cockpit, group ^ 1, 1)
        return
      var regionCount = 1
      if button == F35ResizeButton.down
        regionCount = expandedRegions == 2 ? 6 : 3
      elif button == F35ResizeButton.left || button == F35ResizeButton.right
        regionCount = expandedRegions == 6 ? 3 : (expandedRegions == 2 ? 1 : (auxIndex >= 0 ? 2 : 6))
      if regionCount == 2
        resize_f35_page(*cockpit, group ^ 1, 1)
      resize_f35_page(*cockpit, group, regionCount)
      return

  if auxIndex < 0
    return

  let auxPage = *cockpit |> getMfdPageName(displayName)
  if length(auxPage) == 0 || auxPage == bigPage
    return

  using() <| $(var layout : DataBlock)
    add_layout_placement(layout, displayName, bigPage)
    add_layout_placement(layout, bigName, auxPage, expandedRegions == 2 ? "big_{(group ^ 1) + 1}" : "")
    *cockpit |> updateMfdLayout(layout)
  update_f35_menu_visibility(*cockpit)

[export]
def handle_f35_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click_at(click_x, click_y, page_width, page_height, display_index, 0.02)

[export]
def is_f35_page_navigable(display_index : int) : bool
  let cockpit = get_f35_cockpit()
  return cockpit != null && get_f35_aux_index(*cockpit |> getMfdDisplayName(display_index)) >= 0

def get_f35_page_button_bound_at(page_width, page_height : float; display_index, button_index, component : int; nav_x : float) : float
  let cockpit = get_f35_cockpit()
  if cockpit == null || (*cockpit |> isMfdDisplayHidden(display_index))
    return -1.0
  let name = *cockpit |> getMfdDisplayName(display_index)
  if button_index == 3
    if get_f35_big_index(name) < 0 || (*cockpit |> getMfdPageName(name)) == "menu"
      return -1.0
    return f35_nav_rect(page_width, nav_x)[component]
  let resizeDisplayIndex = get_f35_resize_display_index(*cockpit, display_index)
  let expandedRegions = *cockpit |> getMfdDisplayExpandedRegionCount(resizeDisplayIndex)
  if get_resize_button(name, expandedRegions, button_index) == F35ResizeButton.none
    return -1.0
  return resize_button_rect(page_width, page_height, button_index)[component]

[export]
def get_f35_page_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  return get_f35_page_button_bound_at(page_width, page_height, display_index, button_index, component, 0.02)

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
