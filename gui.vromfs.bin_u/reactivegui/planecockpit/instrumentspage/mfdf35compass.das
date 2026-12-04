require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath
require FlightModelWrap
require HeroManager
require Unit
require math
require strings
require %rGui.utils.constants_common
require app

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let white = E3DCOLOR(0xFFFFFFFF)
let green = E3DCOLOR(0xFF00DD00)
let cyan = E3DCOLOR(0xFF66D9FF)
let transparent = E3DCOLOR(0x00000000)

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
  let hero = get_controlled_hero()
  if hero == null || hero.isDelayed
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return

  let pos = rdata.pos
  let size = rdata.size
  let lw = data.lineWidth
  draw_dashed_border(ctx, pos, size, lw)

  let heading = norm_ang(atan2(hero.unitTm[0].x, hero.unitTm[0].z)) * 180.0 / PI

  let center = pos + float2(size.x * 0.5, size.y * 0.48)
  let radius = min(size.x, size.y) * 0.38

  let isCompact = size.y < 350.0
  draw_compass_rose(ctx, center, radius, data, heading)
  draw_heading_triangle(ctx, center, radius)
  draw_center_cross(ctx, center, radius, lw)
  if !isCompact
    draw_labels(ctx, pos, size, data, heading)


def draw_compass_rose(var ctx : GuiContext&; center : float2; radius : float; data : CanvasParams&; heading : float)
  let lw = data.lineWidth

  ctx |> render_ellipse_aa(center, float2(radius), lw, white, transparent)

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)
  var fctx : StdGuiFontContext
  get_font_context(fctx, data.fontId, 0, 0, data.fontSize)

  let tickOuter = radius
  let tickMajor = radius * 0.08
  let tickMinor = radius * 0.04
  let labelR = radius * 0.82

  for i in range(0, 72)
    let deg = float(i) * 5.0
    let angle = (deg - heading - 90.0) * degToRad
    let ca = cos(angle)
    let sa = sin(angle)

    let is10 = i % 2 == 0
    let is30 = i % 6 == 0
    let tickLen = is10 ? tickMajor : tickMinor

    let p1 = center + float2(ca * tickOuter, sa * tickOuter)
    let p2 = center + float2(ca * (tickOuter - tickLen), sa * (tickOuter - tickLen))
    let tk <- to_array_move(fixed_array<float2>(p1, p2))
    ctx |> render_line_aa(tk, false, lw, float2(0., 0.), white)

    if is30
      let degI = i * 5
      var lbl = "{degI / 10}"
      if degI == 0
        lbl = "N"
      elif degI == 90
        lbl = "E"
      elif degI == 180
        lbl = "S"
      elif degI == 270
        lbl = "W"
      let strBox = get_str_bbox(lbl, lbl |> length(), fctx)
      let lp = center + float2(ca * labelR, sa * labelR)
      ctx |> set_color(white)
      ctx |> goto_xy(lp.x - strBox.width.x * 0.5, lp.y + strBox.width.y * 0.5)
      ctx |> draw_str_scaled(1.0, lbl, lbl |> length())


def draw_heading_triangle(var ctx : GuiContext&; center : float2; radius : float)
  let triSize = float2(radius * 0.06, radius * 0.1)
  let triTop = center + float2(0., -radius - triSize.y * 0.3)
  let triL = center + float2(-triSize.x, -radius + triSize.y * 0.5)
  let triR = center + float2(triSize.x, -radius + triSize.y * 0.5)
  let tri <- to_array_move(fixed_array<float2>(triTop, triL, triR))
  ctx |> render_poly(tri, white)


def draw_center_cross(var ctx : GuiContext&; center : float2; radius : float; lw : float)
  let crossLen = radius * 0.208
  let crossL <- to_array_move(fixed_array<float2>(center + float2(-crossLen, 0.), center + float2(crossLen, 0.)))
  ctx |> render_line_aa(crossL, false, lw, float2(0., 0.), white)
  let crossV <- to_array_move(fixed_array<float2>(center + float2(0., -crossLen), center + float2(0., crossLen)))
  ctx |> render_line_aa(crossV, false, lw, float2(0., 0.), white)

  let circR = radius * 0.05
  ctx |> render_ellipse_aa(center, float2(circR), lw, white, white)

  let dotOff = radius * 0.24
  let dotDiag = dotOff * 0.7071
  let dotR = lw * 2.4
  ctx |> render_ellipse_aa(center + float2(dotDiag, -dotDiag), float2(dotR), lw * 0.5, white, white)
  ctx |> render_ellipse_aa(center + float2(dotDiag, dotDiag), float2(dotR), lw * 0.5, white, white)
  ctx |> render_ellipse_aa(center + float2(-dotDiag, dotDiag), float2(dotR), lw * 0.5, white, white)
  ctx |> render_ellipse_aa(center + float2(-dotDiag, -dotDiag), float2(dotR), lw * 0.5, white, white)


def draw_labels(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; heading : float)
  let smallFs = data.fontSize - 2

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(smallFs)

  let lineH = float(smallFs) * 1.3
  let lx = pos.x + size.x * 0.02
  let rx = pos.x + size.x * 0.82

  ctx |> set_color(green)
  ctx |> goto_xy(lx, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "NAV 1", "NAV 1" |> length())
  ctx |> goto_xy(lx, pos.y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "AUG", "AUG" |> length())
  ctx |> goto_xy(lx, pos.y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "DME 0.0", "DME 0.0" |> length())

  let hdgVal = roundi(heading) % 360
  let hdgNumStr = "{fmt(":03d", hdgVal)}"
  ctx |> goto_xy(lx, pos.y + size.y * 0.38)
  ctx |> draw_str_scaled(1.0, "HDG", "HDG" |> length())
  ctx |> goto_xy(lx, pos.y + size.y * 0.38 + lineH)
  ctx |> draw_str_scaled(1.0, hdgNumStr, hdgNumStr |> length())

  ctx |> goto_xy(rx, pos.y + size.y * 0.15)
  ctx |> draw_str_scaled(1.0, "CRS", "CRS" |> length())
  ctx |> goto_xy(rx, pos.y + size.y * 0.15 + lineH)
  ctx |> draw_str_scaled(1.0, "---", "---" |> length())

  ctx |> goto_xy(lx, pos.y + size.y * 0.78)
  ctx |> draw_str_scaled(1.0, "WPT 0", "WPT 0" |> length())
  ctx |> goto_xy(lx, pos.y + size.y * 0.78 + lineH)
  ctx |> draw_str_scaled(1.0, "000 / 0", "000 / 0" |> length())

  ctx |> set_color(cyan)
  ctx |> goto_xy(lx, pos.y + size.y * 0.78 + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "ETA 00:00:00", "ETA 00:00:00" |> length())
