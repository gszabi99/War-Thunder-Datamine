module mfdF35Menu_common
require darg
require DagorStdGuiRender
require DagorMath
require math
require strings
require FlightModelWrap
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common

let f35MenuItems = fixed_array<tuple<text : string; page : string; title : string; j35Title : string>>(
  (text = "COMP>", page = "compass", title = "NAV 1", j35Title = "罗盘"),
  (text = "FUEL>", page = "fuel", title = "FUEL", j35Title = "燃油"),
  (text = "HOR>", page = "horizont", title = "EFI", j35Title = "地平"),
  (text = "HSD>", page = "hsd", title = "TSD1", j35Title = "态势"),
  (text = "MECH>", page = "mech", title = "FCS", j35Title = "机械"),
  (text = "RDR>", page = "radar", title = "RDR", j35Title = "雷达"),
  (text = "TFLR>", page = "target_pod", title = "TFLIR", j35Title = "光电"),
  (text = "WPN>", page = "weapon", title = "SMS", j35Title = "武器"),
  (text = "RWR>", page = "rwr", title = "ASR", j35Title = "告警"),
  (text = "MAP>", page = "map", title = "TSD", j35Title = "地图"),
  (text = "TPOD>", page = "target_pod", title = "TFLIR", j35Title = "吊舱"),
  (text = "THRM>", page = "thermal_pod", title = "TFLIR", j35Title = "红外")
)

def get_f35_page_title(page : string) : string
  for item in f35MenuItems
    if item.page == page
      return item.title
  return page == "menu" ? "MENU" : page

struct F35MenuParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5

[export]
def setup_f35_menu(props : Properties&; var storage : F35MenuParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)
  storage.lineWidth = props |> getFloat("lineWidth", 1.5)

def f35_menu_item_rect(page_width, page_height : float; index : int) : float4
  return float4(page_width * (0.03 + float(index % 4) * 0.25), page_height * (0.27 + float(index / 4) * 0.18),
    page_width * 0.19, page_height * 0.12)

def get_f35_menu_rect(cockpit : FlightModelCockpit&; group : int) : float4
  let firstRect = cockpit |> getMfdDisplayRect(get_f35_display_index(cockpit, "aux_{group * 2 + 1}"))
  let secondRect = cockpit |> getMfdDisplayRect(get_f35_display_index(cockpit, "aux_{group * 2 + 2}"))
  let barRect = cockpit |> getMfdDisplayRect(get_f35_display_index(cockpit, "top_bar"))
  let y = barRect.y + barRect.w
  return float4(firstRect.x, y, secondRect.x + secondRect.z - firstRect.x, firstRect.y + firstRect.w - y)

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

def f35_popup_close_rect(page_width : float) : float4
  let lineH = float(pageHeaderFontSize) * 1.2
  return float4(page_width * 0.02, lineH, 64.0, lineH * 2.0)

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

def draw_f35_menu_items(var ctx : GuiContext&; pos, size : float2; font_id, font_size : int; use_j35_titles : bool = false)
  ctx |> set_font_ht(font_size - 2)
  var fctx : StdGuiFontContext
  get_font_context(fctx, font_id, 0, 0, font_size - 2)
  ctx |> set_color(E3DCOLOR(0xFF00DD00))
  for index in range(length(f35MenuItems))
    let rect = f35_menu_item_rect(size.x, size.y, index)
    let text = use_j35_titles ? "{f35MenuItems[index].j35Title}>" : f35MenuItems[index].text
    let textBox = get_str_bbox(text, text |> length(), fctx)
    let textScale = min(1.0, rect.z * 0.9 / max(textBox.width.x, 1.0))
    ctx |> goto_xy(pos.x + rect.x + (rect.z - textBox.width.x * textScale) * 0.5,
      pos.y + rect.y + (rect.w + textBox.width.y * textScale) * 0.5)
    ctx |> draw_str_scaled(textScale, text, text |> length())

def draw_f35_menu(var ctx : GuiContext&; pos, size : float2; font_id, font_size : int; line_width : float; page : string = "")
  ctx |> set_color(E3DCOLOR(0xFF000000))
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> set_color(E3DCOLOR(0xFF3366CC))
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, line_width)
  ctx |> set_font(font_id, 0, 0)
  let lineH = float(font_size) * 1.2
  let x = pos.x + size.x * 0.02
  let title = length(page) > 0 ? get_f35_page_title(page) : "MENU"
  let titleFontSize = page == "compass" || page == "horizont" ? font_size - 2 : font_size
  let titleLineH = titleFontSize == font_size ? lineH : float(titleFontSize) * 1.3
  ctx |> set_font_ht(titleFontSize)
  ctx |> set_color(E3DCOLOR(0xFF00DD00))
  ctx |> goto_xy(x, pos.y + titleLineH)
  ctx |> draw_str_scaled(1.0, title, title |> length())
  ctx |> set_font_ht(font_size)
  var fctx : StdGuiFontContext
  get_font_context(fctx, font_id, 0, 0, font_size)
  if length(page) > 0
    ctx |> set_color(E3DCOLOR(0xFFC080FF))
    let headerWidth = get_str_bbox("POPUP", 5, fctx).width.x
    for index in range(2)
      let text = index == 0 ? "MENU" : "POPUP"
      let textWidth = get_str_bbox(text, text |> length(), fctx).width.x
      ctx |> goto_xy(x + (headerWidth - textWidth) * 0.5, pos.y + lineH * float(index + 2))
      ctx |> draw_str_scaled(1.0, text, text |> length())
  draw_f35_menu_items(ctx, pos, size, font_id, font_size)

[export, unused_argument(rstate)]
def render_f35_menu(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : F35MenuParams&)
  if is_f35_page_hidden(rdata)
    return
  draw_f35_menu(ctx, rdata.pos, rdata.size, data.fontId, data.fontSize, data.lineWidth)
