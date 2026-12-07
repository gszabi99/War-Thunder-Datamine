require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath

let colCyan = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let bgColor = E3DCOLOR(0xFF000000)

struct CanvasParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def setup(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)
  storage.lineWidth = props |> getFloat("lineWidth", 1.5)

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let pos = rdata.pos
  let size = rdata.size
  let lw = data.lineWidth

  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> set_color(colCyan)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

  ctx |> set_font(data.fontId, 0, 0)

  let lineH = float(data.fontSize) * 1.4
  let startX = pos.x + size.x * 0.03
  let startY = pos.y + size.y * 0.03

  ctx |> set_font_ht(data.fontSize)
  ctx |> set_color(white)
  ctx |> goto_xy(startX, startY + lineH)
  ctx |> draw_str_scaled(1.0, "显示", 6)
  ctx |> goto_xy(startX, startY + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "菜单", 6)

  let gridFs = data.fontSize - 2
  ctx |> set_font_ht(gridFs)
  let gridLineH = size.y * 0.18
  let gridStartY = pos.y + size.y * 0.35
  let gridColW = size.x * 0.25

  draw_menu_item(ctx, startX, gridStartY, gridFs, "罗盘>", green)
  draw_menu_item(ctx, startX + gridColW, gridStartY, gridFs, "燃油>", green)
  draw_menu_item(ctx, startX + gridColW * 2.0, gridStartY, gridFs, "地平>", green)
  draw_menu_item(ctx, startX + gridColW * 3.0, gridStartY, gridFs, "态势>", green)

  draw_menu_item(ctx, startX, gridStartY + gridLineH, gridFs, "机械>", green)
  draw_menu_item(ctx, startX + gridColW, gridStartY + gridLineH, gridFs, "雷达>", green)
  draw_menu_item(ctx, startX + gridColW * 2.0, gridStartY + gridLineH, gridFs, "光电>", green)
  draw_menu_item(ctx, startX + gridColW * 3.0, gridStartY + gridLineH, gridFs, "武器>", green)

  draw_menu_item(ctx, startX, gridStartY + gridLineH * 2.0, gridFs, "告警>", green)
  draw_menu_item(ctx, startX + gridColW, gridStartY + gridLineH * 2.0, gridFs, "地图>", green)
  draw_menu_item(ctx, startX + gridColW * 2.0, gridStartY + gridLineH * 2.0, gridFs, "吊舱>", green)
  draw_menu_item(ctx, startX + gridColW * 3.0, gridStartY + gridLineH * 2.0, gridFs, "红外>", green)

def draw_menu_item(var ctx : GuiContext&; px : float; py : float; font_size : int; text : string; col : E3DCOLOR)
  ctx |> set_font_ht(font_size)
  ctx |> set_color(col)
  ctx |> goto_xy(px, py)
  ctx |> draw_str_scaled(1.0, text, text |> length())
