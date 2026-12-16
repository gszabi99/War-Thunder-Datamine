module mfdF35Map_common
require DagorMath
require DagorStdGuiRender
require FlightModelWrap
require strings
require %rGui.utils.constants_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common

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
def handle_f35_map_click(click_x, click_y, page_width, page_height : float; display_index : int)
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
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

[export]
def get_f35_map_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  let cockpit = get_f35_cockpit()
  if cockpit == null || button_index < 0 || button_index > 1 || (*cockpit |> getMfdMapExtent(display_index)) <= 0.0
    return -1.0
  return f35_map_input_zoom_rect(*cockpit, display_index, page_width, page_height, button_index)[component]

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
