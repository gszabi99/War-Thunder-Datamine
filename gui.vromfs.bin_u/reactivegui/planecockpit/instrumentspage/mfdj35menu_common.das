module mfdJ35Menu_common
require darg
require DagorStdGuiRender
require DagorMath
require %rGui.planeCockpit.instrumentsPage.mfdF35Display_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Menu_common

let colCyan = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let bgColor = E3DCOLOR(0xFF000000)

def get_j35_page_title(page : string) : string
  for item in f35MenuItems
    if item.page == page
      return item.j35Title
  return page == "menu" ? "菜单" : page

struct J35MenuParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5

[export]
def setup_j35_menu(props : Properties&; var storage : J35MenuParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)
  storage.lineWidth = props |> getFloat("lineWidth", 1.5)

def draw_j35_menu(var ctx : GuiContext&; pos, size : float2; font_id, font_size : int; line_width : float; page : string = "")
  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> set_color(colCyan)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, line_width)

  ctx |> set_font(font_id, 0, 0)

  let lineH = float(font_size) * 1.2
  let startX = pos.x + size.x * 0.02
  ctx |> set_font_ht(font_size)
  if length(page) > 0
    let title = get_j35_page_title(page)
    ctx |> set_color(green)
    ctx |> goto_xy(startX, pos.y + lineH)
    ctx |> draw_str_scaled(1.0, title, title |> length())
    ctx |> set_color(E3DCOLOR(0xFFC080FF))
    ctx |> goto_xy(startX, pos.y + lineH * 2.0)
    ctx |> draw_str_scaled(1.0, "菜单", 6)
    ctx |> goto_xy(startX, pos.y + lineH * 3.0)
    ctx |> draw_str_scaled(1.0, "弹出", 6)
  else
    ctx |> set_color(white)
    ctx |> goto_xy(startX, pos.y + lineH)
    ctx |> draw_str_scaled(1.0, "显示", 6)
    ctx |> goto_xy(startX, pos.y + lineH * 2.0)
    ctx |> draw_str_scaled(1.0, "菜单", 6)

  draw_f35_menu_items(ctx, pos, size, font_id, font_size, true)

[export, unused_argument(rstate)]
def render_j35_menu(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : J35MenuParams&)
  if is_f35_page_hidden(rdata)
    return
  draw_j35_menu(ctx, rdata.pos, rdata.size, data.fontId, data.fontSize, data.lineWidth)
