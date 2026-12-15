module mfdF35Input_common
require darg
require DagorMath
require DagorStdGuiRender
require DagorDataBlock
require FlightModelWrap
require HeroManager
require Unit
require strings
require math
require %rGui.utils.constants_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Display_common public
require %rGui.planeCockpit.instrumentsPage.mfdF35Menu_common
require %rGui.planeCockpit.instrumentsPage.mfdJ35Menu_common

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

struct F35ControlsParams
  fontId : int = -1
  menuEnabled : bool = false
  useJ35Menu : bool = false
  metricUnits : bool = false

[export]
def setup_f35_controls(props : Properties&; var storage : F35ControlsParams&)
  storage.fontId = props |> getFontId()
  storage.menuEnabled = props |> getBool("menuEnabled", false)
  storage.useJ35Menu = props |> getBool("useJ35Menu", false)
  storage.metricUnits = props |> getBool("metricUnits", false)

def f35_nav_rect(page_width : float; nav_x : float = 0.02) : float4
  return float4(page_width * nav_x, 0.0, page_width * min(0.2, 1.0 - nav_x), float(pageHeaderFontSize) * 2.7)

def f35_popup_close_rect(page_width : float) : float4
  let lineH = float(pageHeaderFontSize) * 1.2
  return float4(page_width * 0.02, lineH, page_width * 0.22, lineH * 2.0)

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

def get_f35_menu_rect(cockpit : FlightModelCockpit&; group : int) : float4
  let firstRect = cockpit |> getMfdDisplayRect(get_f35_display_index(cockpit, "aux_{group * 2 + 1}"))
  let secondRect = cockpit |> getMfdDisplayRect(get_f35_display_index(cockpit, "aux_{group * 2 + 2}"))
  let barRect = cockpit |> getMfdDisplayRect(get_f35_display_index(cockpit, "top_bar"))
  let y = barRect.y + barRect.w
  return float4(firstRect.x, y, secondRect.x + secondRect.z - firstRect.x, firstRect.y + firstRect.w - y)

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

def set_f35_menu_open(var cockpit : FlightModelCockpit&; group : int; opened : bool)
  for offset in range(2)
    cockpit |> setMfdDisplayHidden(get_f35_display_index(cockpit, "aux_{group * 2 + offset + 1}"), opened)
  update_f35_menu_visibility(cockpit)

[export]
def get_f35_menu_bound(group, component : int) : float
  let cockpit = get_f35_cockpit()
  if cockpit == null || !is_f35_menu_open(*cockpit, group)
    return -1.0
  return get_f35_menu_rect(*cockpit, group)[component]

[export]
def get_f35_menu_display_index(group : int) : int
  let cockpit = get_f35_cockpit()
  return cockpit == null ? -1 : get_f35_display_index(*cockpit, "big_{group + 1}")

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

def resize_f35_page(var cockpit : FlightModelCockpit&; group, region_count : int)
  using() <| $(var layout : DataBlock)
    layout |> datablock_add_new_block("resize") <| $(entry)
      for half in range(region_count == 2 || region_count == 6 ? 2 : 1)
        let currentGroup = half == 0 ? group : group ^ 1
        entry |> add("region", "big_{currentGroup + 1}")
        if region_count >= 3
          entry |> add("region", "aux_{currentGroup * 2 + 1}")
          entry |> add("region", "aux_{currentGroup * 2 + 2}")
    cockpit |> updateMfdLayout(layout)
  update_f35_menu_visibility(cockpit)

def add_layout_placement(var layout : DataBlock; region, page : string; extra_region : string = "")
  layout |> datablock_add_new_block("placement") <| $(entry)
    entry |> add("region", region)
    if length(extra_region) > 0
      entry |> add("region", extra_region)
    entry |> add("page", page)

def handle_f35_page_click_at(click_x, click_y, page_width, page_height : float; display_index : int; menu_enabled : bool; nav_x : float)
  if !is_page_hit(click_x, click_y, page_width, page_height)
    return

  var cockpit = get_f35_cockpit()
  if cockpit == null || (*cockpit |> isMfdDisplayHidden(display_index))
    return

  let displayName = *cockpit |> getMfdDisplayName(display_index)
  let navRect = f35_nav_rect(page_width, nav_x)
  let navGroup = get_f35_big_index(displayName)
  if (menu_enabled && navGroup >= 0 && (*cockpit |> getMfdPageName(displayName)) != "menu" &&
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
def handle_f35_page_click(click_x, click_y, page_width, page_height : float; display_index : int; menu_enabled : bool = false)
  handle_f35_page_click_at(click_x, click_y, page_width, page_height, display_index, menu_enabled, 0.02)

def f35_map_zoom_rect(page_width : float; button_index : int) : float4
  let centerY = 140.0
  return float4(f35_nav_rect(page_width).x, centerY + (button_index == 0 ? -54.0 : 22.0), 36.0, 32.0)

def f35_map_input_zoom_rect(cockpit : FlightModelCockpit&; display_index : int; page_width, page_height : float; button_index : int) : float4
  for index in range(display_index)
    if (cockpit |> getMfdMapExtent(index)) <= 0.0
      continue
    let source = cockpit |> getMfdDisplayRect(index)
    if source.z > 0.0 && source.w > 0.0
      let scale = float2(page_width / source.z, page_height / source.w)
      return f35_map_zoom_rect(source.z, button_index) * float4(scale.x, scale.y, scale.x, scale.y)
  return f35_map_zoom_rect(page_width, button_index)

[export]
def handle_f35_map_click(click_x, click_y, page_width, page_height : float; display_index : int; menu_enabled : bool = false)
  if !is_page_hit(click_x, click_y, page_width, page_height)
    return
  var cockpit = get_f35_cockpit()
  if cockpit == null || (*cockpit |> isMfdDisplayHidden(display_index))
    return
  if (*cockpit |> getMfdMapExtent(display_index)) > 0.0
    for buttonIndex in range(2)
      let rect = f35_map_input_zoom_rect(*cockpit, display_index, page_width, page_height, buttonIndex)
      if is_page_hit(click_x - rect.x, click_y - rect.y, rect.z, rect.w)
        *cockpit |> changeMfdMapZoom(display_index, buttonIndex == 1)
        return
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index, menu_enabled)

[export]
def handle_j35_compass_click(click_x, click_y, page_width, page_height : float; display_index : int; menu_enabled : bool = false)
  handle_f35_page_click_at(click_x, click_y, page_width, page_height, display_index, menu_enabled, 0.88)

[export, unused_argument(font_size)]
def get_f35_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  let cockpit = get_f35_cockpit()
  if cockpit == null
    return -1.0
  let name = *cockpit |> getMfdDisplayName(display_index)
  return get_f35_aux_index(name) < 0 ? -1.0 : (vertical ? page_height : page_width) * 0.5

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

[export]
def get_f35_map_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  if button_index < 4
    return get_f35_page_button_bound(page_width, page_height, display_index, button_index, component)
  let cockpit = get_f35_cockpit()
  if cockpit == null || button_index > 5 || (*cockpit |> getMfdMapExtent(display_index)) <= 0.0
    return -1.0
  return f35_map_input_zoom_rect(*cockpit, display_index, page_width, page_height, button_index - 4)[component]

[export]
def get_j35_compass_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  return get_f35_page_button_bound_at(page_width, page_height, display_index, button_index, component, 0.88)

[export]
def get_f35_menu_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  if button_index < 0 || button_index > length(f35MenuItems)
    return -1.0
  var rect = f35_menu_item_rect(page_width, page_height, button_index)
  if button_index == length(f35MenuItems)
    let cockpit = get_f35_cockpit()
    if cockpit == null
      return -1.0
    let group = get_f35_big_index(*cockpit |> getMfdDisplayName(display_index))
    if group < 0 || !is_f35_menu_open(*cockpit, group)
      return -1.0
    rect = f35_popup_close_rect(page_width)
  return rect[component]

def select_f35_menu_page(var cockpit : FlightModelCockpit&; group, display_index : int; page : string)
  let neighbour = get_f35_display_index(cockpit, "big_{(group ^ 1) + 1}")
  let neighbourRegions = cockpit |> getMfdDisplayExpandedRegionCount(neighbour)
  let covered = neighbourRegions == 2 || neighbourRegions == 6
  if covered
    resize_f35_page(cockpit, group ^ 1, 1)
  let oldRegions = cockpit |> getMfdDisplayExpandedRegionCount(display_index)
  resize_f35_page(cockpit, group, 1)
  if cockpit |> setMfdPage(display_index, page)
    set_f35_menu_open(cockpit, group, false)
  else
    resize_f35_page(cockpit, group, oldRegions > 0 ? oldRegions : 1)
    if covered
      resize_f35_page(cockpit, group ^ 1, neighbourRegions)

[export]
def handle_f35_menu_click(click_x, click_y, page_width, page_height : float; display_index : int)
  if !is_page_hit(click_x, click_y, page_width, page_height)
    return
  var cockpit = get_f35_cockpit()
  if cockpit == null
    return
  let group = get_f35_big_index(*cockpit |> getMfdDisplayName(display_index))
  let isPopup = group >= 0 && is_f35_menu_open(*cockpit, group)
  let closeRect = f35_popup_close_rect(page_width)
  if isPopup && is_page_hit(click_x - closeRect.x, click_y - closeRect.y, closeRect.z, closeRect.w)
    set_f35_menu_open(*cockpit, group, false)
    return
  for index in range(length(f35MenuItems))
    let rect = f35_menu_item_rect(page_width, page_height, index)
    if !is_page_hit(click_x - rect.x, click_y - rect.y, rect.z, rect.w)
      continue
    if isPopup
      select_f35_menu_page(*cockpit, group, display_index, f35MenuItems[index].page)
    else
      *cockpit |> setMfdPage(display_index, f35MenuItems[index].page)
    return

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

def draw_f35_map_zoom(var ctx : GuiContext&; rect : float4; font_id : int; extent : float; metric_units : bool)
  let top = f35_map_zoom_rect(rect.z, 0)
  let color = E3DCOLOR(0xFF00DDFF)
  for buttonIndex in range(2)
    let button = f35_map_zoom_rect(rect.z, buttonIndex)
    let center = float2(rect.x + button.x + button.z * 0.5, rect.y + button.y + button.w * 0.5)
    let direction = buttonIndex == 0 ? -1.0 : 1.0
    let points <- to_array_move(fixed_array(center + float2(0.0, direction * 12.0),
      center + float2(-12.0, -direction * 12.0), center + float2(12.0, -direction * 12.0)))
    ctx |> render_poly(points, color)
  ctx |> set_font(font_id, 0, 0)
  ctx |> set_font_ht(pageHeaderFontSize)
  ctx |> set_color(color)
  var fctx : StdGuiFontContext
  get_font_context(fctx, font_id, 0, 0, pageHeaderFontSize)
  let extentInUnits = extent * (metric_units ? 0.001 : metrToNavMile)
  let labels = fixed_array(fmt(":.1f", extentInUnits), metric_units ? "KM" : "NM")
  for index in range(2)
    let text = labels[index]
    let box = get_str_bbox(text, length(text), fctx)
    ctx |> goto_xy(rect.x + top.x + (top.z - box.width.x) * 0.5, rect.y + top.y + top.w + 20.0 * float(index + 1))
    ctx |> draw_str_scaled(1.0, text, length(text))

[export, unused_argument(rdata, rstate)]
def draw_f35_resize_arrows(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : F35ControlsParams&)
  let cockpit = get_f35_cockpit()
  if cockpit == null
    return
  let displayCount = *cockpit |> getMfdDisplayCount()
  var bigIndexes <- fixed_array(-1, -1, -1, -1)
  for index in range(displayCount)
    let group = get_f35_big_index(*cockpit |> getMfdDisplayName(index))
    if group >= 0
      bigIndexes[group] = index
  var bigExpandedRegions <- fixed_array(0, 0, 0, 0)
  for group in range(4)
    bigExpandedRegions[group] = *cockpit |> getMfdDisplayExpandedRegionCount(bigIndexes[group])

  for displayIndex in range(displayCount)
    let rect = *cockpit |> getMfdDisplayRect(displayIndex)
    if rect.z <= 0.0 || rect.w <= 0.0
      continue
    let name = *cockpit |> getMfdDisplayName(displayIndex)
    let auxIndex = get_f35_aux_index(name)
    let group = auxIndex >= 0 ? auxIndex / 2 : get_f35_big_index(name)
    if group < 0
      continue
    let page = *cockpit |> getMfdPageName(name)
    if length(page) == 0 || (*cockpit |> isMfdDisplayHidden(displayIndex))
      continue
    if page == "map"
      let extent = *cockpit |> getMfdMapExtent(displayIndex)
      if extent > 0.0
        draw_f35_map_zoom(ctx, rect, data.fontId, extent, data.metricUnits)
    if (data.menuEnabled && auxIndex < 0 && (page == "fuel" || page == "radar" || page == "map" || page == "rwr" ||
        (data.useJ35Menu && (page == "horizont" || page == "mech"))))
      let nav = f35_nav_rect(rect.z)
      let lineH = float(pageHeaderFontSize) * 1.2
      let title = data.useJ35Menu ? get_j35_page_title(page) : get_f35_page_title(page)
      if page == "fuel" || page == "radar" || page == "rwr"
        ctx |> set_color(E3DCOLOR(0xFF000000))
        ctx |> render_box(rect.x + nav.x, rect.y + 1.0, rect.x + nav.x + nav.z, rect.y + nav.w)
      ctx |> set_font(data.fontId, 0, 0)
      ctx |> set_font_ht(pageHeaderFontSize)
      ctx |> set_color(E3DCOLOR(0xFF00DD00))
      ctx |> goto_xy(rect.x + nav.x, rect.y + lineH)
      ctx |> draw_str_scaled(1.0, title, title |> length())
      ctx |> goto_xy(rect.x + nav.x, rect.y + lineH * 2.0)
      let navText = data.useJ35Menu ? "导航" : "NAV"
      ctx |> draw_str_scaled(1.0, navText, navText |> length())
    let resizeGroup = auxIndex >= 0 && bigExpandedRegions[group ^ 1] == 2 ? (group ^ 1) : group
    let expandedRegions = bigExpandedRegions[resizeGroup]
    for buttonIndex in range(3)
      let button = get_resize_button(name, expandedRegions, buttonIndex)
      if button != F35ResizeButton.none
        let buttonRect = resize_button_rect(rect.z, rect.w, buttonIndex)
        let center = float2(rect.x + buttonRect.x + buttonRect.z * 0.5, rect.y + buttonRect.y + buttonRect.w * 0.5)
        draw_resize_button(ctx, center, resizeButtonSize, button)
  if !data.menuEnabled
    return
  for group in range(4)
    if !is_f35_menu_open(*cockpit, group)
      continue
    let rect = get_f35_menu_rect(*cockpit, group)
    var page = *cockpit |> getMfdPageName("big_{group + 1}")
    if length(page) == 0
      page = *cockpit |> getMfdPageName("big_{(group ^ 1) + 1}")
    if data.useJ35Menu
      draw_j35_menu(ctx, float2(rect.x, rect.y), float2(rect.z, rect.w), data.fontId, pageHeaderFontSize, 1.5, page)
    else
      draw_f35_menu(ctx, float2(rect.x, rect.y), float2(rect.z, rect.w), data.fontId, pageHeaderFontSize, 1.5, page)
