require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath
require FlightModelWrap
require HeroManager
require Unit
require Plane
require math
require strings
require app
require DagorTime

let colCyan = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let colGreen = E3DCOLOR(0xFF00DD00)
let colWhite = E3DCOLOR(0xFFFFFFFF)
let colRed = E3DCOLOR(0xFFFF2020)
let colBgBlack = E3DCOLOR(0xFF000000)

struct CanvasParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5
  planeIcon : Picture?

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
  storage.planeIcon = props |> getPicture("planeIcon")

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

  ctx |> set_color(colBgBlack)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> set_color(colCyan)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)

  let isCompact = size.y < 350.0
  draw_plane_top(ctx, pos, size, data, fmw, isCompact)
  if !isCompact
    draw_header(ctx, pos, size, data)
    draw_labels_left(ctx, pos, size, data)
    draw_labels_right(ctx, pos, size, data)
    draw_stick_indicator(ctx, pos, size, lw, fmw)
    draw_time_and_g(ctx, pos, size, data, fmw)
    draw_cg_temp(ctx, pos, size, data, hero)

// -- Header labels --
def draw_header(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.2
  ctx |> set_font_ht(data.fontSize)
  ctx |> set_color(colGreen)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "系统", 6)
  ctx |> set_color(colWhite)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "正常", 6)
  ctx |> set_color(colWhite)
  ctx |> goto_xy(pos.x + size.x * 0.38, pos.y + size.y * 0.06)
  ctx |> draw_str_scaled(1.0, "机械状态", 12)
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(colWhite)
  ctx |> goto_xy(pos.x + size.x * 0.75, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "维护", 6)
  ctx |> set_font_ht(data.fontSize)

// -- Plane top view --
def draw_plane_top(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fmw : FlightModelWrap?; is_compact : bool)
  let maxIconW = size.x * 0.67
  let iconH = min(size.y * 0.65, maxIconW / 0.95)
  let iconW = iconH * 0.95
  let iconX = pos.x + (size.x - iconW) * 0.5
  let iconY = pos.y + size.y * (is_compact ? 0.10 : 0.14)

  if data.planeIcon != null
    render_picture(ctx, data.planeIcon, float2(iconX, iconY), float2(iconW, iconH), colWhite)

  let gearDown = fmw != null ? fmw.fm.appliedCT.gear > 0.9 : false
  let gearColor = gearDown ? colGreen : colRed
  let ox = iconX + iconW * 0.5
  let gw = iconW * 0.034
  let gh = iconH * 0.040
  ctx |> set_color(gearColor)
  ctx |> render_box(ox - gw, iconY + iconH * 0.18 - gh, ox + gw, iconY + iconH * 0.18 + gh)
  ctx |> render_box(ox - iconW * 0.168 - gw, iconY + iconH * 0.58 - gh, ox - iconW * 0.168 + gw, iconY + iconH * 0.58 + gh)
  ctx |> render_box(ox + iconW * 0.168 - gw, iconY + iconH * 0.58 - gh, ox + iconW * 0.168 + gw, iconY + iconH * 0.58 + gh)

// -- Left labels --
def draw_labels_left(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.3
  let lx = pos.x + size.x * 0.02
  let ly = pos.y + size.y * 0.32

  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(colGreen)
  ctx |> goto_xy(lx, ly)
  ctx |> draw_str_scaled(1.0, "起落架", 9)
  ctx |> goto_xy(lx, ly + lineH * 1.5)
  ctx |> draw_str_scaled(1.0, "轮制动", 9)
  ctx |> goto_xy(lx, ly + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "襟翼", 6)
  ctx |> goto_xy(lx, ly + lineH * 4.5)
  ctx |> draw_str_scaled(1.0, "副翼", 6)
  ctx |> set_color(colWhite)
  ctx |> goto_xy(lx, ly + lineH * 6.5)
  ctx |> draw_str_scaled(1.0, "液压", 6)
  ctx |> goto_xy(lx, ly + lineH * 8.0)
  ctx |> draw_str_scaled(1.0, "电源", 6)
  ctx |> goto_xy(lx, ly + lineH * 9.5)
  ctx |> draw_str_scaled(1.0, "氧气", 6)
  ctx |> set_font_ht(data.fontSize)

// -- Right labels --
def draw_labels_right(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.3
  let rx = pos.x + size.x * 0.88
  let ry = pos.y + size.y * 0.32
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(colGreen)
  ctx |> goto_xy(rx, ry)
  ctx |> draw_str_scaled(1.0, "发动机", 9)
  ctx |> goto_xy(rx, ry + lineH * 1.5)
  ctx |> draw_str_scaled(1.0, "燃油", 6)
  ctx |> set_color(colWhite)
  ctx |> goto_xy(rx, ry + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "空调", 6)
  ctx |> goto_xy(rx, ry + lineH * 4.5)
  ctx |> draw_str_scaled(1.0, "增压", 6)
  ctx |> set_color(colGreen)
  ctx |> goto_xy(rx, ry + lineH * 6.5)
  ctx |> draw_str_scaled(1.0, "配平", 6)
  ctx |> goto_xy(rx, ry + lineH * 8.0)
  ctx |> draw_str_scaled(1.0, "复位", 6)
  ctx |> set_font_ht(data.fontSize)

// -- Stick indicator --
def draw_control_marker(var ctx : GuiContext&; mx : float; my : float; lw : float)
  let ds = lw * 4.5
  ctx |> set_color(colGreen)
  ctx |> render_frame(mx - ds, my - ds, mx + ds, my + ds, lw)

def draw_stick_indicator(var ctx : GuiContext&; pos : float2; size : float2; lw : float; fmw : FlightModelWrap?)
  let boxSize = size.y * 0.18
  let bx = pos.x + size.x * 0.77 - boxSize * 0.5
  let by = pos.y + size.y * 0.75
  let innerSize = boxSize * 0.45
  ctx |> set_color(colWhite)
  ctx |> render_frame(bx, by, bx + boxSize, by + boxSize, lw)
  let innerOff = (boxSize - innerSize) * 0.5
  ctx |> render_frame(bx + innerOff, by + innerOff, bx + innerOff + innerSize, by + innerOff + innerSize, lw * 0.7)
  let cx = bx + boxSize * 0.5
  let cy = by + boxSize * 0.5
  let half = boxSize * 0.5
  let lineH <- to_array_move(fixed_array<float2>(float2(bx, cy), float2(bx + boxSize, cy)))
  ctx |> render_line_aa(lineH, false, lw * 0.5, float2(0., 0.), colWhite)
  let lineV <- to_array_move(fixed_array<float2>(float2(cx, by), float2(cx, by + boxSize)))
  ctx |> render_line_aa(lineV, false, lw * 0.5, float2(0., 0.), colWhite)
  if fmw != null
    let stickX = clamp(fmw.fm.appliedCT.ailerons, -1.0, 1.0)
    let stickY = clamp(fmw.fm.appliedCT.elevators, -1.0, 1.0)
    draw_control_marker(ctx, cx + stickX * half * 0.9, cy + stickY * half * 0.9, lw)
  let rudBarY = by + boxSize + boxSize * 0.05
  let rudBarBot = rudBarY + boxSize * 0.12
  let rudPath <- to_array_move(fixed_array<float2>(float2(bx, rudBarY), float2(bx, rudBarBot), float2(bx + boxSize, rudBarBot), float2(bx + boxSize, rudBarY)))
  ctx |> render_line_aa(rudPath, false, lw * 0.5, float2(0., 0.), colWhite)
  if fmw != null
    let rudder = clamp(fmw.fm.appliedCT.rudder, -1.0, 1.0)
    draw_control_marker(ctx, cx + rudder * half * 0.9, rudBarY + boxSize * 0.06, lw)

// -- Time and G-load --
def draw_time_and_g(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fmw : FlightModelWrap?)
  let maxIconW = size.x * 0.67
  let topIconH = min(size.y * 0.65, maxIconW / 0.95)
  let topIconW = topIconH * 0.95
  let lx = pos.x + (size.x - topIconW) * 0.5 + topIconW * 0.38
  let ly = pos.y + size.y * 0.14 + topIconH + size.y * 0.07
  let lineH = float(data.fontSize - 2) * 1.2
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(colWhite)
  let now = get_local_time()
  let timeStr = "{fmt(":02d", now.x)}:{fmt(":02d", now.y)}:{fmt(":02d", now.z)}"
  ctx |> goto_xy(lx, ly)
  ctx |> draw_str_scaled(1.0, timeStr, timeStr |> length())
  if fmw != null
    let gLoad = float(fmw.fm.overload)
    let gStr = "G  {fmt(":.1f", clamp(gLoad, -5.0, 9.0))}"
    ctx |> goto_xy(lx, ly + lineH)
    ctx |> draw_str_scaled(1.0, gStr, gStr |> length())
  ctx |> set_font_ht(data.fontSize)

// -- Temperature --
def draw_cg_temp(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; hero : Unit?)
  let maxIconW = size.x * 0.67
  let topIconH = min(size.y * 0.65, maxIconW / 0.95)
  let topIconW = topIconH * 0.95
  let cx = pos.x + (size.x - topIconW) * 0.5 + topIconW * 0.5
  let cy = pos.y + size.y * 0.14 + topIconH * 0.58
  let lineH = float(data.fontSize - 2) * 1.2
  let altKm = hero != null ? hero.pos.y * 0.001 : 0.0
  let oat = roundi(clamp(15.0 - 6.5 * altKm, -56.5, 50.0))
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(colGreen)
  ctx |> goto_xy(cx, cy + lineH)
  let tempStr = "{oat}*C"
  ctx |> draw_str_scaled(1.0, tempStr, tempStr |> length())
  ctx |> set_font_ht(data.fontSize)
