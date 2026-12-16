require darg
require DagorMath
require DagorStdGuiRender
require FlightModelWrap
require strings
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Map_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Menu_common
require %rGui.planeCockpit.instrumentsPage.mfdJ35Menu_common

struct F35ControlsParams
  fontId : int = -1
  useJ35Menu : bool = false
  metricUnits : bool = false

[export]
def setup_f35_controls(props : Properties&; var storage : F35ControlsParams&)
  storage.fontId = props |> getFontId()
  storage.useJ35Menu = props |> getBool("useJ35Menu", false)
  storage.metricUnits = props |> getBool("metricUnits", false)

[export, unused_argument(rdata, rstate)]
def draw_f35_resize_arrows(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : F35ControlsParams&)
  let cockpit = get_f35_cockpit()
  if cockpit == null
    return
  let displayCount = *cockpit |> getMfdDisplayCount()
  var bigExpandedRegions <- fixed_array(0, 0, 0, 0)
  for index in range(displayCount)
    let group = get_f35_big_index(*cockpit |> getMfdDisplayName(index))
    if group >= 0
      bigExpandedRegions[group] = *cockpit |> getMfdDisplayExpandedRegionCount(index)

  var menuOpen : bool[4]
  for displayIndex in range(displayCount)
    let name = *cockpit |> getMfdDisplayName(displayIndex)
    let auxIndex = get_f35_aux_index(name)
    let group = auxIndex >= 0 ? auxIndex / 2 : get_f35_big_index(name)
    if group < 0
      continue
    if *cockpit |> isMfdDisplayHidden(displayIndex)
      if auxIndex == group * 2
        menuOpen[group] = true
      continue
    let page = *cockpit |> getMfdPageName(name)
    if length(page) == 0
      continue
    let rect = *cockpit |> getMfdDisplayRect(displayIndex)
    if rect.z <= 0.0 || rect.w <= 0.0
      continue
    if page == "map"
      let extent = *cockpit |> getMfdMapExtent(displayIndex)
      if extent > 0.0
        draw_f35_map_zoom(ctx, rect, data.fontId, extent, data.metricUnits)
    if (auxIndex < 0 && (page == "fuel" || page == "radar" || page == "map" || page == "rwr" ||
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
  for group in range(4)
    if !menuOpen[group]
      continue
    let rect = get_f35_menu_rect(*cockpit, group)
    var page = *cockpit |> getMfdPageName("big_{group + 1}")
    if length(page) == 0
      page = *cockpit |> getMfdPageName("big_{(group ^ 1) + 1}")
    if data.useJ35Menu
      draw_j35_menu(ctx, float2(rect.x, rect.y), float2(rect.z, rect.w), data.fontId, pageHeaderFontSize, 1.5, page)
    else
      draw_f35_menu(ctx, float2(rect.x, rect.y), float2(rect.z, rect.w), data.fontId, pageHeaderFontSize, 1.5, page)
