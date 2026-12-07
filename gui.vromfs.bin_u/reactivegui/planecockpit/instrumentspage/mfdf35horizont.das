require darg
require DagorStdGuiRender
require FlightModelWrap
require HeroManager
require Unit
require math
require DagorMath
require strings
require %rGui.utils.constants_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require app
require Plane

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let yellow = E3DCOLOR(0xFFFFDD00)
let skyColor = E3DCOLOR(uint4(0, 32, 210, 255))
let groundColor = E3DCOLOR(uint4(151, 15, 0, 255))
let transparent = E3DCOLOR(0x00000000)
let fullPageMinHeight = 350.0
let defaultFontSize = 20

struct CanvasParams
  fontId : int = -1
  fontSize : int = defaultFontSize
  lineWidth : float = 1.5

[export]
def setup(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", defaultFontSize)
  storage.lineWidth = props |> getFloat("lineWidth", 1.5)

def cntl_rect(size : float2; font_size : int) : float4
  return float4(size.x * 0.90, 0.0, size.x, float(font_size - 2) * 1.3)

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let hero = get_controlled_hero()
  if hero == null || hero.isDelayed
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return

  let pos = rdata.pos
  let size = rdata.size
  assume lw = data.lineWidth
  draw_dashed_border(ctx, pos, size, lw)

  let tangage = fmw.tangage
  let roll = fmw.roll
  let mach = fmw.fm.cache.Mach
  let aoa = fmw.fm.aoa
  let gLoad = float(fmw.fm.localAccel.y) / 9.81f + 1.0f
  let alt = (hero.unitTm[3].y - get_app().currentScene.waterLevel) * metrToFeet

  let isCompact = size.y < fullPageMinHeight
  let horizArea = isCompact ? float4(0.0, 0.0, 1.0, 1.0) : float4(0.15, 0.08, 0.85, 0.98)
  let horizPos = pos + float2(size.x * horizArea.x, size.y * horizArea.y)
  let horizSize = float2(size.x * (horizArea.z - horizArea.x), size.y * (horizArea.w - horizArea.y))
  draw_sky_ground(ctx, horizPos, horizSize, data, tangage, roll)
  draw_pitch_marks(ctx, horizPos, horizSize, data, tangage, roll)
  draw_waterline(ctx, horizPos, horizSize, lw)
  if !isCompact
    let compass = (norm_ang(2.0 * PI + atan2(hero.unitTm[0].x, hero.unitTm[0].z))) * 180.0 / PI
    let speedKts = hero.speed * mpsToKnots
    draw_heading(ctx, pos, size, data, compass)
    let dialR = min(size.x, size.y) * 0.065
    draw_dial(ctx, pos + float2(size.x * 0.07, size.y * 0.45), dialR, data, speedKts, 800.0f)
    draw_dial(ctx, pos + float2(size.x * 0.93, size.y * 0.45), dialR, data, abs(alt), 60000.0f)
    draw_flight_data(ctx, pos, size, data, speedKts, mach, aoa, gLoad)
    draw_labels(ctx, pos, size, data)


def draw_sky_ground(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; tangage : float; roll : float)
  let origin = pos + size * 0.5
  let horLevel = origin.y + tangage * size.y / 50.0

  ctx |> set_viewport(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> setRotViewTm(origin.x, origin.y, -roll * degToRad, 0., false)

  let dim = max(size.x, size.y) * 3.0
  ctx |> set_color(skyColor)
  ctx |> render_box(origin.x - dim, origin.y - dim, origin.x + dim, horLevel)
  ctx |> set_color(groundColor)
  ctx |> render_box(origin.x - dim, horLevel, origin.x + dim, origin.y + dim)

  let halfW = size.x * 0.33
  let centerGap = size.x * 0.13
  let horLw = data.lineWidth + 1.0
  let hlL <- to_array_move(fixed_array<float2>(float2(origin.x - halfW, horLevel), float2(origin.x - centerGap, horLevel)))
  ctx |> render_line_aa(hlL, false, horLw, float2(0., 0.), white)
  let hlR <- to_array_move(fixed_array<float2>(float2(origin.x + centerGap, horLevel), float2(origin.x + halfW, horLevel)))
  ctx |> render_line_aa(hlR, false, horLw, float2(0., 0.), white)

  ctx |> resetViewTm()
  ctx |> restore_viewport()


def draw_pitch_marks(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; tangage : float; roll : float)
  let origin = pos + size * 0.5
  assume lw = data.lineWidth

  ctx |> set_viewport(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> setRotViewTm(origin.x, origin.y, -roll * degToRad, 0., false)

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)
  var fctx : StdGuiFontContext
  get_font_context(fctx, data.fontId, 0, 0, data.fontSize)

  let pixPerDeg = size.y / 50.0
  let centerGap = size.x * 0.13

  for i in range(-18, 19)
    let markVal = (int(tangage) / 5) * 5 + i * 5
    let posY = origin.y + (tangage - float(markVal)) * pixPerDeg

    if markVal == 0
      continue

    let isMajor = abs(markVal) % 10 == 0
    let halfW = size.x * (isMajor ? 0.33 : 0.25)
    let endDrop = size.y * 0.02

    if markVal > 0
      let lineLL <- to_array_move(fixed_array<float2>(float2(origin.x - halfW, posY), float2(origin.x - centerGap, posY)))
      ctx |> render_line_aa(lineLL, false, lw, float2(0., 0.), white)
      let lineLR <- to_array_move(fixed_array<float2>(float2(origin.x + centerGap, posY), float2(origin.x + halfW, posY)))
      ctx |> render_line_aa(lineLR, false, lw, float2(0., 0.), white)
      if isMajor
        let endL <- to_array_move(fixed_array<float2>(float2(origin.x - halfW, posY), float2(origin.x - halfW, posY + endDrop)))
        ctx |> render_line_aa(endL, false, lw, float2(0., 0.), white)
        let endR <- to_array_move(fixed_array<float2>(float2(origin.x + halfW, posY), float2(origin.x + halfW, posY + endDrop)))
        ctx |> render_line_aa(endR, false, lw, float2(0., 0.), white)
        let text = "{abs(markVal)}"
        let strBox = get_str_bbox(text, text |> length(), fctx)
        ctx |> set_color(white)
        ctx |> goto_xy(origin.x - halfW + size.x * 0.02, posY + strBox.width.y * 1.1)
        ctx |> draw_str_scaled(1.0, text, text |> length())
        ctx |> goto_xy(origin.x + halfW - strBox.width.x - size.x * 0.02, posY + strBox.width.y * 1.1)
        ctx |> draw_str_scaled(1.0, text, text |> length())
    else
      let endUp = endDrop * 1.5
      if isMajor
        let stubUpL <- to_array_move(fixed_array<float2>(float2(origin.x - centerGap, posY), float2(origin.x - centerGap, posY - endUp)))
        ctx |> render_line_aa(stubUpL, false, lw, float2(0., 0.), white)
        let stubUpR <- to_array_move(fixed_array<float2>(float2(origin.x + centerGap, posY), float2(origin.x + centerGap, posY - endUp)))
        ctx |> render_line_aa(stubUpR, false, lw, float2(0., 0.), white)
        let dashW = (halfW - centerGap) / 4.0
        let dashGapW = dashW * 0.5
        for di in range(0, 3)
          let off = centerGap + float(di) * (dashW + dashGapW)
          let dlL <- to_array_move(fixed_array<float2>(float2(origin.x - off - dashW, posY), float2(origin.x - off, posY)))
          ctx |> render_line_aa(dlL, false, lw, float2(0., 0.), white)
          let dlR <- to_array_move(fixed_array<float2>(float2(origin.x + off, posY), float2(origin.x + off + dashW, posY)))
          ctx |> render_line_aa(dlR, false, lw, float2(0., 0.), white)
      else
        let stubW = size.x * 0.03
        let stubL <- to_array_move(fixed_array<float2>(float2(origin.x - centerGap - stubW, posY), float2(origin.x - centerGap, posY)))
        ctx |> render_line_aa(stubL, false, lw, float2(0., 0.), white)
        let stubLup <- to_array_move(fixed_array<float2>(float2(origin.x - centerGap, posY), float2(origin.x - centerGap, posY - endUp)))
        ctx |> render_line_aa(stubLup, false, lw, float2(0., 0.), white)
        let stubR <- to_array_move(fixed_array<float2>(float2(origin.x + centerGap, posY), float2(origin.x + centerGap + stubW, posY)))
        ctx |> render_line_aa(stubR, false, lw, float2(0., 0.), white)
        let stubRup <- to_array_move(fixed_array<float2>(float2(origin.x + centerGap, posY), float2(origin.x + centerGap, posY - endUp)))
        ctx |> render_line_aa(stubRup, false, lw, float2(0., 0.), white)
      if isMajor
        let text = "-{abs(markVal)}"
        let strBox = get_str_bbox(text, text |> length(), fctx)
        ctx |> set_color(white)
        ctx |> goto_xy(origin.x - halfW + size.x * 0.02, posY - strBox.width.y * 0.2)
        ctx |> draw_str_scaled(1.0, text, text |> length())
        ctx |> goto_xy(origin.x + halfW - strBox.width.x - size.x * 0.02, posY - strBox.width.y * 0.2)
        ctx |> draw_str_scaled(1.0, text, text |> length())

  ctx |> resetViewTm()
  ctx |> restore_viewport()


def draw_waterline(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  let origin = pos + size * 0.5
  let wingW = size.x * 0.02
  let wHalfW = size.x * 0.025
  let wH = size.y * 0.012

  let wl <- to_array_move(fixed_array<float2>(
    origin - float2(wingW + wHalfW, 0.),
    origin - float2(wHalfW, 0.)))
  ctx |> render_line_aa(wl, false, lw * 1.5, float2(0., 0.), white)

  let wShape <- to_array_move(fixed_array<float2>(
    origin + float2(-wHalfW, 0.),
    origin + float2(-wHalfW * 0.5, wH),
    origin + float2(0., 0.),
    origin + float2(wHalfW * 0.5, wH),
    origin + float2(wHalfW, 0.)))
  ctx |> render_line_aa(wShape, false, lw * 1.5, float2(0., 0.), white)

  let wr <- to_array_move(fixed_array<float2>(
    origin + float2(wHalfW, 0.),
    origin + float2(wingW + wHalfW, 0.)))
  ctx |> render_line_aa(wr, false, lw * 1.5, float2(0., 0.), white)



def draw_heading(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; compass : float)
  let hdgStr = "{fmt(":03d", roundi(compass) % 360)}"

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize + 2)
  var fctx : StdGuiFontContext
  get_font_context(fctx, data.fontId, 0, 0, data.fontSize + 2)

  let by = pos.y + size.y * 0.88

  let strBox = get_str_bbox(hdgStr, hdgStr |> length(), fctx)
  ctx |> set_color(white)
  ctx |> goto_xy(pos.x + size.x * 0.5 - strBox.width.x * 0.5, by + strBox.width.y)
  ctx |> draw_str_scaled(1.0, hdgStr, hdgStr |> length())


def draw_dial(var ctx : GuiContext&; center : float2; radius : float; data : CanvasParams&; value : float; maxVal : float)
  assume lw = data.lineWidth
  let dotR = lw * 1.5

  for i in range(0, 12)
    let a = -PI * 0.5 + float(i) * PI * 2.0 / 12.0
    let dotPos = center + float2(cos(a), sin(a)) * radius
    ctx |> render_ellipse_aa(dotPos, float2(dotR), lw * 0.5, white, white)

  let valClamped = clamp(value, 0.0f, maxVal)
  let needleAngle = -PI * 0.5 + valClamped / maxVal * PI * 2.0
  let triSize = radius * 0.15
  let triDist = radius * 0.7
  let triTip = center + float2(cos(needleAngle), sin(needleAngle)) * (triDist + triSize)
  let triBase = center + float2(cos(needleAngle), sin(needleAngle)) * triDist
  let perpX = -sin(needleAngle) * triSize * 0.5
  let perpY = cos(needleAngle) * triSize * 0.5
  let tri <- to_array_move(fixed_array<float2>(triTip, triBase + float2(perpX, perpY), triBase - float2(perpX, perpY)))
  ctx |> render_poly(tri, white)

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize + 2)
  var fctx : StdGuiFontContext
  get_font_context(fctx, data.fontId, 0, 0, data.fontSize + 2)

  let valStr = "{fmt(":03d", roundi(value))}"
  let strBox = get_str_bbox(valStr, valStr |> length(), fctx)
  ctx |> set_color(white)
  ctx |> goto_xy(center.x - strBox.width.x * 0.5, center.y + strBox.width.y * 0.5)
  ctx |> draw_str_scaled(1.0, valStr, valStr |> length())



def draw_flight_data(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; gs : float; mach : float; aoa : float; gLoad : float)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize - 2)

  let lineH = float(data.fontSize - 2) * 1.3
  let lx = pos.x + size.x * 0.03
  let ly = pos.y + size.y * 0.60

  ctx |> set_color(green)
  let gsStr = "GS  {fmt(":d", roundi(gs))}"
  ctx |> goto_xy(lx, ly)
  ctx |> draw_str_scaled(1.0, gsStr, gsStr |> length())

  let machStr = "M {fmt(":.2f", mach)}"
  ctx |> goto_xy(lx, ly + lineH)
  ctx |> draw_str_scaled(1.0, machStr, machStr |> length())

  let aoaVal = gs > 10.0f ? aoa : 0.0f
  let aoaStr = "\u03B1 {fmt(":.1f", aoaVal)}"
  ctx |> goto_xy(lx, ly + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, aoaStr, aoaStr |> length())

  let gStr = "G {fmt(":.1f", gLoad)}"
  ctx |> goto_xy(lx, ly + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, gStr, gStr |> length())


def draw_labels(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize - 2)

  let lineH = float(data.fontSize - 2) * 1.3

  ctx |> set_color(green)
  let efiStr = "EFI"
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, efiStr, efiStr |> length())
  let navStr = "NAV"
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, navStr, navStr |> length())

  let jpalsStr = "JPALS"
  ctx |> goto_xy(pos.x + size.x * 0.25, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, jpalsStr, jpalsStr |> length())

  let ilsStr = "ILS"
  ctx |> goto_xy(pos.x + size.x * 0.50, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, ilsStr, ilsStr |> length())

  let cntlStr = "CNTL>"
  let cntl = cntl_rect(size, data.fontSize)
  ctx |> goto_xy(pos.x + cntl.x, pos.y + cntl.w)
  ctx |> draw_str_scaled(1.0, cntlStr, cntlStr |> length())

  ctx |> set_color(yellow)
  let cdiStr = "CDI"
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + size.y * 0.18)
  ctx |> draw_str_scaled(1.0, cdiStr, cdiStr |> length())
  let offStr = "OFF"
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + size.y * 0.18 + lineH)
  ctx |> draw_str_scaled(1.0, offStr, offStr |> length())

  ctx |> set_color(white)
  let adiStr = "ADI"
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + size.y * 0.32)
  ctx |> draw_str_scaled(1.0, adiStr, adiStr |> length())

  ctx |> set_color(green)
  let edStr = "ED"
  ctx |> goto_xy(pos.x + size.x * 0.88, pos.y + size.y * 0.18)
  ctx |> draw_str_scaled(1.0, edStr, edStr |> length())
  let edOffStr = "OFF"
  ctx |> goto_xy(pos.x + size.x * 0.88, pos.y + size.y * 0.18 + lineH)
  ctx |> draw_str_scaled(1.0, edOffStr, edOffStr |> length())

  let lwpStr = "LWP 1PT"
  ctx |> goto_xy(pos.x + size.x * 0.00, pos.y + size.y * 0.95)
  ctx |> draw_str_scaled(1.0, lwpStr, lwpStr |> length())
