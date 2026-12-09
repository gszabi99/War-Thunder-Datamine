module mfdF35Menu_common
require darg
require DagorStdGuiRender
require DagorMath
require math
require strings
require %rGui.planeCockpit.instrumentsPage.mfdF35Display_common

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
