require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath
require FlightModelWrap
require HeroManager
require Unit
require math
require strings
require app
require Plane
require DagorTime

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let cyan = E3DCOLOR(0xFF00C8FF)
let red = E3DCOLOR(0xFFFF2020)
let bgColor = E3DCOLOR(0xFF000000)

struct CanvasParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5
  planeIcon : Picture?
  planeSideIcon : Picture?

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
  storage.planeSideIcon = props |> getPicture("planeSideIcon")

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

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

  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  draw_dashed_border(ctx, pos, size, lw)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)

  let vtol = fmw.fm.appliedCT.vtolAverage
  let thr = clamp(fmw.fm.appliedCT.getPower(0), 0.0, 1.0)
  let isStovl = vtol > 0.01
  let isHover = hero.speed < 5.0 && isStovl

  let isCompact = size.y < 350.0
  draw_plane_side(ctx, pos, size, data, lw, vtol, thr, isStovl)
  draw_plane_top(ctx, pos, size, data, fmw, lw, isStovl)
  if !isCompact
    draw_fcs_nav(ctx, pos, size, data)
    draw_mode_label(ctx, pos, size, data, isStovl, isHover)
    draw_labels_left(ctx, pos, size, data)
    draw_trim_reset(ctx, pos, size, data)
    draw_stick_indicator(ctx, pos, size, lw, fmw)
    draw_time_and_g(ctx, pos, size, data, fmw)
    draw_cg_temp(ctx, pos, size, data, hero)


def draw_fcs_nav(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.2
  ctx |> set_font_ht(data.fontSize)
  ctx |> set_color(white)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "FCS", 3)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "NAV", 3)


def draw_mode_label(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; is_stovl : bool; is_hover : bool)
  ctx |> set_font_ht(data.fontSize)
  if is_hover
    ctx |> set_color(red)
    ctx |> goto_xy(pos.x + size.x * 0.03, pos.y + size.y * 0.25)
    ctx |> draw_str_scaled(1.0, "HOVER", 5)

  let modeStr = is_stovl ? "STOVL" : "EXER"
  ctx |> set_color(white)
  ctx |> goto_xy(pos.x + size.x * 0.45, pos.y + size.y * 0.06)
  ctx |> draw_str_scaled(1.0, modeStr, modeStr |> length())
  ctx |> goto_xy(pos.x + size.x * 0.45, pos.y + size.y * 0.06 + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, "MODE", 4)


def draw_plane_side(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; lw : float; vtol : float; thr : float; is_stovl : bool)
  let cx = pos.x + size.x * 0.5
  let cy = pos.y + size.y * 0.15

  let iconW = size.x * 0.6
  let iconH = iconW * (210.0 / 985.0)
  let iconX = cx - iconW * 0.5
  let iconY = cy - iconH * 0.5
  if data.planeSideIcon != null
    render_picture(ctx, data.planeSideIcon, float2(iconX, iconY), float2(iconW, iconH), white)

  if is_stovl
    let arrowH = size.y * 0.18
    let arrowW = arrowH * 0.45
    let vtolClamped = clamp(vtol, 0.0, 1.0)
    let angle = vtolClamped * PI * 0.5

    let nozzleBaseX = iconX + iconW * 0.55
    let nozzleBaseY = iconY + iconH * 0.75
    let gap = size.x * 0.12

    let vtolPct = roundi(vtolClamped * 100.0)
    let vtolStr = "{vtolPct}"
    ctx |> set_font_ht(data.fontSize - 2)
    let sides = fixed_array(-1.0, 1.0)
    for side in sides
      draw_nozzle_arrow(ctx, nozzleBaseX + side * gap, nozzleBaseY, arrowH, arrowW, angle, lw)
      ctx |> set_color(green)
      ctx |> goto_xy(nozzleBaseX + side * (gap + size.x * 0.025), nozzleBaseY + arrowH * 1.2)
      ctx |> draw_str_scaled(1.0, vtolStr, vtolStr |> length())
    ctx |> set_font_ht(data.fontSize)

    let thrPct = roundi(thr * 100.0)
    let thrStr = "{thrPct}"
    ctx |> set_font_ht(data.fontSize + 2)
    ctx |> set_color(green)
    var fctx : StdGuiFontContext
    get_font_context(fctx, data.fontId, 0, 0, data.fontSize + 2)
    let thrBox = get_str_bbox(thrStr, thrStr |> length(), fctx)
    ctx |> goto_xy(cx - thrBox.width.x * 0.5, pos.y + size.y * 0.185)
    ctx |> draw_str_scaled(1.0, thrStr, thrStr |> length())
    ctx |> set_font_ht(data.fontSize)


def draw_nozzle_arrow(var ctx : GuiContext&; ox : float; oy : float; h : float; w : float; angle : float; lw : float)
  let dir = float2(cos(angle), sin(angle))
  let perp = float2(-sin(angle), cos(angle))

  let stemW = w * 0.11
  let headW = w * 0.28
  let stemLen = h * 0.55
  let headLen = h * 0.45

  let s0 = float2(ox, oy) + perp * stemW
  let s1 = float2(ox, oy) - perp * stemW
  let s2 = float2(ox, oy) + dir * stemLen - perp * stemW
  let s3 = float2(ox, oy) + dir * stemLen + perp * stemW

  let hBase = float2(ox, oy) + dir * stemLen
  let h0 = hBase + perp * headW
  let h1 = hBase - perp * headW
  let tip = float2(ox, oy) + dir * (stemLen + headLen)

  let outline <- to_array_move(fixed_array<float2>(s0, s3, h0, tip, h1, s2, s1, s0))
  ctx |> render_line_aa(outline, false, lw * 1.5, float2(0., 0.), green)


def draw_plane_top(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fmw : FlightModelWrap?; lw : float; is_stovl : bool)
  let maxIconW = size.x * 0.47
  let iconH = min(size.y * 0.55, maxIconW / 0.95)
  let iconW = iconH * 0.95
  let iconX = pos.x + size.x * 0.25
  let iconY = pos.y + size.y * 0.4

  if data.planeIcon != null
    render_picture(ctx, data.planeIcon, float2(iconX, iconY), float2(iconW, iconH), white)

  let gearDown = fmw != null ? fmw.fm.appliedCT.gear > 0.9 : false
  let gearColor = gearDown ? green : red
  let ox = iconX + iconW * 0.5
  let gw = iconW * 0.038
  let gh = iconH * 0.044
  ctx |> set_color(gearColor)
  ctx |> render_box(ox - gw, iconY + iconH * 0.18 - gh, ox + gw, iconY + iconH * 0.18 + gh)
  ctx |> render_box(ox - iconW * 0.168 - gw, iconY + iconH * 0.53 - gh, ox - iconW * 0.168 + gw, iconY + iconH * 0.53 + gh)
  ctx |> render_box(ox + iconW * 0.168 - gw, iconY + iconH * 0.53 - gh, ox + iconW * 0.168 + gw, iconY + iconH * 0.53 + gh)

  if is_stovl
    let fanS = iconH * 0.068
    draw_lift_fan(ctx, ox, iconY + iconH * 0.32, fanS, lw)


def draw_lift_fan(var ctx : GuiContext&; cx : float; cy : float; s : float; lw : float)
  ctx |> set_color(cyan)
  ctx |> render_frame(cx - s, cy - s, cx + s, cy + s, lw)
  let r = s * 0.8
  ctx |> render_ellipse_aa(float2(cx, cy), float2(r), lw, cyan, E3DCOLOR(0x00000000))
  let hub = s * 0.18
  ctx |> render_ellipse_aa(float2(cx, cy), float2(hub), lw * 0.5, cyan, cyan)
  for i in range(0, 8)
    let a = float(i) * PI * 0.25
    let bx = cx + cos(a) * hub
    let by = cy + sin(a) * hub
    let ex = cx + cos(a) * r * 0.95
    let ey = cy + sin(a) * r * 0.95
    let blade <- to_array_move(fixed_array<float2>(float2(bx, by), float2(ex, ey)))
    ctx |> render_line_aa(blade, false, lw, float2(0., 0.), cyan)


def draw_labels_left(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.3
  let lx = pos.x + size.x * 0.02
  let ly = pos.y + size.y * 0.40

  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(cyan)
  ctx |> goto_xy(lx, ly)
  ctx |> draw_str_scaled(1.0, "A/P", 3)
  ctx |> goto_xy(lx, ly + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "AUTO T/O", 8)
  ctx |> goto_xy(lx, ly + lineH * 5.0)
  ctx |> draw_str_scaled(1.0, "ALT", 3)
  ctx |> goto_xy(lx, ly + lineH * 6.0)
  ctx |> draw_str_scaled(1.0, "PA", 2)
  ctx |> goto_xy(lx, ly + lineH * 8.0)
  ctx |> draw_str_scaled(1.0, "INTEG", 5)
  ctx |> goto_xy(lx, ly + lineH * 9.0)
  ctx |> draw_str_scaled(1.0, "FCS", 3)
  ctx |> goto_xy(lx, ly + lineH * 10.0)
  ctx |> draw_str_scaled(1.0, "FADEC", 5)
  ctx |> set_font_ht(data.fontSize)


def draw_trim_reset(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  let rx = pos.x + size.x * 0.82
  let ry = pos.y + size.y * 0.85
  let lineH = float(data.fontSize) * 1.3

  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(cyan)
  ctx |> goto_xy(rx, ry)
  ctx |> draw_str_scaled(1.0, "TRIM", 4)
  ctx |> goto_xy(rx, ry + lineH)
  ctx |> draw_str_scaled(1.0, "RESET", 5)
  ctx |> set_font_ht(data.fontSize)


def draw_control_marker(var ctx : GuiContext&; mx : float; my : float; lw : float)
  let ds = lw * 4.5
  ctx |> set_color(green)
  ctx |> render_frame(mx - ds, my - ds, mx + ds, my + ds, lw)


def draw_stick_indicator(var ctx : GuiContext&; pos : float2; size : float2; lw : float; fmw : FlightModelWrap?)
  let boxSize = size.y * 0.22
  let bx = pos.x + size.x * 0.75
  let by = pos.y + size.y * 0.38
  let innerSize = boxSize * 0.45

  ctx |> set_color(white)
  ctx |> render_frame(bx, by, bx + boxSize, by + boxSize, lw)

  let innerOff = (boxSize - innerSize) * 0.5
  ctx |> render_frame(bx + innerOff, by + innerOff, bx + innerOff + innerSize, by + innerOff + innerSize, lw * 0.7)

  let cx = bx + boxSize * 0.5
  let cy = by + boxSize * 0.5
  let half = boxSize * 0.5
  let lineH <- to_array_move(fixed_array<float2>(float2(bx, cy), float2(bx + boxSize, cy)))
  ctx |> render_line_aa(lineH, false, lw * 0.5, float2(0., 0.), white)
  let lineV <- to_array_move(fixed_array<float2>(float2(cx, by), float2(cx, by + boxSize)))
  ctx |> render_line_aa(lineV, false, lw * 0.5, float2(0., 0.), white)

  if fmw != null
    let stickX = clamp(fmw.fm.appliedCT.ailerons, -1.0, 1.0)
    let stickY = clamp(fmw.fm.appliedCT.elevators, -1.0, 1.0)
    draw_control_marker(ctx, cx + stickX * half * 0.9, cy + stickY * half * 0.9, lw)

  let rudBarY = by + boxSize + boxSize * 0.05
  let rudBarBot = rudBarY + boxSize * 0.12
  let rudPath <- to_array_move(fixed_array<float2>(float2(bx, rudBarY), float2(bx, rudBarBot), float2(bx + boxSize, rudBarBot), float2(bx + boxSize, rudBarY)))
  ctx |> render_line_aa(rudPath, false, lw * 0.5, float2(0., 0.), white)

  if fmw != null
    let rudder = clamp(fmw.fm.appliedCT.rudder, -1.0, 1.0)
    draw_control_marker(ctx, cx + rudder * half * 0.9, rudBarY + boxSize * 0.06, lw)


def draw_time_and_g(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fmw : FlightModelWrap?)
  let lx = pos.x + size.x * 0.25
  let ly = pos.y + size.y * 0.48
  let lineH = float(data.fontSize - 2) * 1.2

  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(white)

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


def draw_cg_temp(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; hero : Unit?)
  let maxIconW = size.x * 0.47
  let topIconH = min(size.y * 0.55, maxIconW / 0.95)
  let topIconW = topIconH * 0.95
  let cx = pos.x + size.x * 0.25 + topIconW * 0.5
  let cy = pos.y + size.y * 0.4 + topIconH * 0.58
  let lineH = float(data.fontSize - 2) * 1.2

  let altKm = hero != null ? hero.pos.y * 0.001 : 0.0
  let oat = roundi(clamp(15.0 - 6.5 * altKm, -56.5, 50.0))

  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(green)
  ctx |> goto_xy(cx, cy + lineH)
  let tempStr = "{oat}*C"
  ctx |> draw_str_scaled(1.0, tempStr, tempStr |> length())
  ctx |> set_font_ht(data.fontSize)
