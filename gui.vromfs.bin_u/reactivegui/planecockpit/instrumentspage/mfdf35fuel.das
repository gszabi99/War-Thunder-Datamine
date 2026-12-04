require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath
require FlightModelWrap
require GamePhys
require HeroManager
require Plane
require math
require strings
require %rGui.utils.avionics_common

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let cyan = E3DCOLOR(0xFF00C8FF)
let tankFill = E3DCOLOR(0xFF7A0AE2)
let bgColor = E3DCOLOR(0xFF000000)

let KG_TO_GAL = 0.3245
let AXIS_X = 0.507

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

def draw_text_at(var ctx : GuiContext&; px : float; py : float; col : E3DCOLOR; text : string)
  ctx |> set_color(col)
  ctx |> goto_xy(px, py)
  ctx |> draw_str_scaled(1.0, text, text |> length())

def draw_text_centered(var ctx : GuiContext&; center_x : float; center_y : float; col : E3DCOLOR; text : string; font_ctx : StdGuiFontContext&)
  let bbox = get_str_bbox(text, text |> length(), font_ctx)
  ctx |> set_color(col)
  ctx |> goto_xy(center_x - bbox.width.x * 0.5, center_y + bbox.width.y * 0.5)
  ctx |> draw_str_scaled(1.0, text, text |> length())

def kg_to_gal(kg_val : float) : int
  return roundi(kg_val * KG_TO_GAL)

def get_tank_fuel(fmw : FlightModelWrap?; idx : int) : float
  return getFuelTankState(fmw.fm.M.state, idx).currentFuel

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

def draw_block(var ctx : GuiContext&; x1 : float; y1 : float; x2 : float; y2 : float; line_w : float)
  ctx |> set_color(tankFill)
  ctx |> render_box(x1, y1, x2, y2)
  ctx |> set_color(white)
  ctx |> render_frame(x1, y1, x2, y2, line_w)

def draw_wing_poly(var ctx : GuiContext&; verts : array<float2>; line_w : float)
  ctx |> render_poly(verts, tankFill)
  ctx |> render_line_aa(verts, true, line_w, float2(0., 0.), white)

def draw_tank_norm(var ctx : GuiContext&; ox : float; oy : float; sx : float; sy : float;
                   center_x, center_y, width, height : float; line_w : float;
                   title : string; value : string; font_ctx : StdGuiFontContext&; compact : bool = false)
  let x1 = ox + (center_x - width * 0.5) * sx
  let y1 = oy + (center_y - height * 0.5) * sy
  let x2 = ox + (center_x + width * 0.5) * sx
  let y2 = oy + (center_y + height * 0.5) * sy
  draw_block(ctx, x1, y1, x2, y2, line_w)
  if compact
    draw_text_centered(ctx, (x1 + x2) * 0.5, (y1 + y2) * 0.5, white, value, font_ctx)
  else
    draw_text_at(ctx, x1 + line_w * 2.0, y1 + float(18) * 0.9, white, title)
    draw_text_centered(ctx, (x1 + x2) * 0.5, (y1 + y2) * 0.5 + float(18) * 0.2, white, value, font_ctx)

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let hero = get_watched_not_delayed_hero()
  if hero == null
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return

  let pos = rdata.pos
  let size = rdata.size
  let lw = data.lineWidth
  let isCompact = size.y < 350.0

  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  draw_dashed_border(ctx, pos, size, lw)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)

  if !isCompact
    let fuelState = get_fuel_state(fmw.fm.M) <| $(_idx : int; _cur, _mx : float)
      pass
    draw_header_labels(ctx, pos, size, data, fuelState.hasAvailableExternals,
                       fuelState.current, fuelState.currentInternal, fuelState.currentExternal)

  draw_fuel_schema(ctx, pos, size, data, fmw, lw, isCompact)

  if !isCompact
    draw_side_labels(ctx, pos, size, data)


def draw_header_labels(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&;
                       has_ext : bool; total_kg, int_kg, ext_kg : float)
  let lineH = float(data.fontSize) * 1.2
  let leftX = pos.x + size.x * 0.02
  let topY = pos.y + lineH

  ctx |> set_font_ht(data.fontSize)
  draw_text_at(ctx, leftX, topY, green, "FUEL")
  draw_text_at(ctx, leftX, topY + lineH, cyan, "POP-UP")

  let rightX = pos.x + size.x * 0.62
  let infoY = topY
  ctx |> set_font_ht(data.fontSize - 2)

  let frameX = rightX - size.x * 0.02
  let frameW = size.x * 0.38
  let numRows = has_ext ? 3 : 2
  let frameH = lineH * float(numRows) + lineH * 0.3
  ctx |> set_color(white)
  ctx |> render_frame(frameX, infoY - lineH * 0.8, frameX + frameW, infoY - lineH * 0.8 + frameH, data.lineWidth)

  draw_text_at(ctx, rightX, infoY, white, "TOT: {kg_to_gal(total_kg)}")
  draw_text_at(ctx, rightX, infoY + lineH, green, "INT: {kg_to_gal(int_kg)}")
  if has_ext
    draw_text_at(ctx, rightX, infoY + lineH * 2.0, green, "EXT: {kg_to_gal(ext_kg)}")
  ctx |> set_font_ht(data.fontSize)


def draw_side_labels(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.2
  let rightX = pos.x + size.x * 0.88

  ctx |> set_font_ht(data.fontSize - 2)
  draw_text_at(ctx, rightX, pos.y + size.y * 0.30, cyan, "JOKER")
  draw_text_at(ctx, rightX, pos.y + size.y * 0.30 + lineH, white, "A-5")
  draw_text_at(ctx, rightX, pos.y + size.y * 0.48, cyan, "BINGO")
  draw_text_at(ctx, rightX, pos.y + size.y * 0.48 + lineH, white, "3 0")
  draw_text_at(ctx, rightX, pos.y + size.y * 0.66, cyan, "FUEL")
  draw_text_at(ctx, rightX, pos.y + size.y * 0.66 + lineH, white, "P4")
  ctx |> set_font_ht(data.fontSize)


def draw_fuel_schema(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&;
                     fmw : FlightModelWrap?; lw : float; is_compact : bool)
  let ox = pos.x
  let oy = pos.y
  let sx = size.x
  let sy = size.y
  let lineH = float(data.fontSize) * 1.2
  let blkH = 0.100
  let bigH = 0.110
  let dy = 0.10

  let smallFs = is_compact ? data.fontSize - 6 : data.fontSize - 2
  ctx |> set_font_ht(smallFs)
  var fc : StdGuiFontContext
  get_font_context(fc, data.fontId, 0, 0, smallFs)

  // 1. I (tank7, idx=6)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.508, 0.143 + dy, 0.273, blkH, lw,
                 "I", "{kg_to_gal(get_tank_fuel(fmw, 6))}", fc, is_compact)

  // 2. 72A (tank3 half, idx=2)
  let tank3fuel = get_tank_fuel(fmw, 2)
  let tank3half = kg_to_gal(tank3fuel * 0.5)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.434, 0.272 + dy, 0.128, blkH, lw,
                 "72A", "{tank3half}", fc, is_compact)

  // 3. 72B (tank3 half)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.580, 0.272 + dy, 0.130, blkH, lw,
                 "72B", "{tank3half}", fc, is_compact)

  // FEED
  if !is_compact
    let feedCy = oy + sy * (0.345 + dy)
    draw_text_centered(ctx, ox + sx * 0.434, feedCy, cyan, "FEED", fc)
    draw_text_centered(ctx, ox + sx * 0.580, feedCy, cyan, "FEED", fc)

  // 4. 71 (tank4, idx=3)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.418, 0.431 + dy, bigH, bigH, lw,
                 "71", "{kg_to_gal(get_tank_fuel(fmw, 3))}", fc, is_compact)

  // 5. 73 (tank5, idx=4)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.595, 0.431 + dy, bigH, bigH, lw,
                 "73", "{kg_to_gal(get_tank_fuel(fmw, 4))}", fc, is_compact)

  // 6. Wing left (decorative, not mapped to FM tank)
  var wingL : array<float2>
  wingL |> push(float2(ox + 0.345 * sx, oy + (0.400 + dy) * sy))
  wingL |> push(float2(ox + 0.225 * sx, oy + (0.459 + dy) * sy))
  wingL |> push(float2(ox + 0.225 * sx, oy + (0.604 + dy) * sy))
  wingL |> push(float2(ox + 0.345 * sx, oy + (0.679 + dy) * sy))
  draw_wing_poly(ctx, wingL, lw)
  let wingLcx = ox + 0.285 * sx
  let wingLcy = oy + (0.539 + dy) * sy
  draw_text_centered(ctx, wingLcx, wingLcy, white, "300", fc)
  if !is_compact
    draw_text_centered(ctx, wingLcx, wingLcy + lineH * 0.6, white, "L", fc)

  // 7. Wing right (mirrored, decorative)
  var wingR : array<float2>
  wingR |> push(float2(ox + (2.0 * AXIS_X - 0.345) * sx, oy + (0.400 + dy) * sy))
  wingR |> push(float2(ox + (2.0 * AXIS_X - 0.225) * sx, oy + (0.459 + dy) * sy))
  wingR |> push(float2(ox + (2.0 * AXIS_X - 0.225) * sx, oy + (0.604 + dy) * sy))
  wingR |> push(float2(ox + (2.0 * AXIS_X - 0.345) * sx, oy + (0.679 + dy) * sy))
  draw_wing_poly(ctx, wingR, lw)
  let wingRcx = ox + (2.0 * AXIS_X - 0.285) * sx
  draw_text_centered(ctx, wingRcx, wingLcy, white, "300", fc)
  if !is_compact
    draw_text_centered(ctx, wingRcx, wingLcy + lineH * 0.6, white, "R", fc)

  // 8. LA (tank1, idx=0)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.419, 0.577 + dy, bigH, bigH, lw,
                 "LA", "{kg_to_gal(get_tank_fuel(fmw, 0))}", fc, is_compact)

  // 9. RA (tank2, idx=1)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.594, 0.577 + dy, bigH, bigH, lw,
                 "RA", "{kg_to_gal(get_tank_fuel(fmw, 1))}", fc, is_compact)

  // 10. FS (tank6 half, idx=5)
  let tank6fuel = get_tank_fuel(fmw, 5)
  let tank6half = kg_to_gal(tank6fuel * 0.5)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.418, 0.709 + dy, 0.096, 0.130, lw,
                 "FS", "{tank6half}", fc, is_compact)

  // 11. FSB (tank6 half)
  draw_tank_norm(ctx, ox, oy, sx, sy, 0.595, 0.709 + dy, 0.094, 0.130, lw,
                 "FSB", "{tank6half}", fc, is_compact)

  // GN / INLET / FEED
  if !is_compact
    let gnX = pos.x + size.x * 0.02
    let gnY = pos.y + size.y * (0.14 + dy)
    draw_text_at(ctx, gnX, gnY, green, "GN: {fmt(":.1f", float(kg_to_gal(get_tank_fuel(fmw, 6))) * 0.1)}")
    draw_text_at(ctx, gnX, gnY + lineH, green, "INLET: {kg_to_gal(get_tank_fuel(fmw, 3))}")
    draw_text_at(ctx, gnX, gnY + lineH * 2.0, green, "FEED: {kg_to_gal(get_tank_fuel(fmw, 2))}")

  // DUMP CO
  if !is_compact
    let dumpCoY = pos.y + size.y * 0.88
    draw_text_at(ctx, pos.x + size.x * 0.02, dumpCoY, cyan, "DUMP CO")
    draw_text_at(ctx, pos.x + size.x * 0.02, dumpCoY + lineH, white, "7 0")

  ctx |> set_font_ht(data.fontSize)
