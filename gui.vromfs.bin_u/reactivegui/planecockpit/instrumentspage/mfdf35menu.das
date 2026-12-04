require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath

let green = E3DCOLOR(0xFF00DD00)
let cyan = E3DCOLOR(0xFF00C8FF)
let bgColor = E3DCOLOR(0xFF000000)
let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))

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

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let pos = rdata.pos
  let size = rdata.size
  let lw = data.lineWidth

  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  draw_dashed_border(ctx, pos, size, lw)

  ctx |> set_font(data.fontId, 0, 0)

  let lineH = float(data.fontSize) * 1.4
  let startX = pos.x + size.x * 0.03
  let startY = pos.y + size.y * 0.03

  // DSP / MENU / POPUP
  ctx |> set_font_ht(data.fontSize)
  ctx |> set_color(cyan)
  ctx |> goto_xy(startX, startY + lineH)
  ctx |> draw_str_scaled(1.0, "DSP", 3)
  ctx |> goto_xy(startX, startY + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "MENU", 4)

  // Menu grid
  let gridFs = data.fontSize - 2
  ctx |> set_font_ht(gridFs)
  let gridLineH = size.y * 0.18
  let gridStartY = pos.y + size.y * 0.35

  let gridColW = size.x * 0.25

  // Row 1
  // mfdF35Compass.das - compass/navigation page
  draw_menu_item(ctx, startX, gridStartY, gridFs, "COMP>", green)
  // mfdF35Fuel.das - fuel system status page
  draw_menu_item(ctx, startX + gridColW, gridStartY, gridFs, "FUEL>", green)
  // mfdF35Horizont.das - attitude/horizon indicator
  draw_menu_item(ctx, startX + gridColW * 2.0, gridStartY, gridFs, "HOR>", green)
  // mfdF35Hsdi.das - horizontal situation display indicator
  draw_menu_item(ctx, startX + gridColW * 3.0, gridStartY, gridFs, "HSD>", green)

  // Row 2
  // mfdF35Mech.das - mechanical/flight control status
  draw_menu_item(ctx, startX, gridStartY + gridLineH, gridFs, "MECH>", green)
  // mfdF35Radar.das - AN/APG-81 radar page
  draw_menu_item(ctx, startX + gridColW, gridStartY + gridLineH, gridFs, "RDR>", green)
  // mfdF35Targeting.das - EOTS targeting pod page
  draw_menu_item(ctx, startX + gridColW * 2.0, gridStartY + gridLineH, gridFs, "TFLR>", green)
  // mfdF35Wpn.das - weapon stores management page
  draw_menu_item(ctx, startX + gridColW * 3.0, gridStartY + gridLineH, gridFs, "WPN>", green)

  // Row 3
  // rwrF35Mfd.nut - AN/ASQ-239 radar warning receiver
  draw_menu_item(ctx, startX, gridStartY + gridLineH * 2.0, gridFs, "RWR>", green)
  // HSD map page (type:t = "hsd")
  draw_menu_item(ctx, startX + gridColW, gridStartY + gridLineH * 2.0, gridFs, "MAP>", green)
  // target_tracking camera page
  draw_menu_item(ctx, startX + gridColW * 2.0, gridStartY + gridLineH * 2.0, gridFs, "TPOD>", green)
  // thermal camera page
  draw_menu_item(ctx, startX + gridColW * 3.0, gridStartY + gridLineH * 2.0, gridFs, "THRM>", green)


def draw_menu_item(var ctx : GuiContext&; px : float; py : float; font_size : int; text : string; col : E3DCOLOR)
  ctx |> set_font_ht(font_size)
  ctx |> set_color(col)
  ctx |> goto_xy(px, py)
  ctx |> draw_str_scaled(1.0, text, text |> length())
