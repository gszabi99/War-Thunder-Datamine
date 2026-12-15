module mlwsSymbols_common

require DagorStdGuiRender
require DagorMath
require math
require hud
require RadarHud
require %rGui.radarIndication_common

def draw_aircraft_frame(var ctx : GuiContext&; center : float2; halfSize : float; lineWidth : float; e3dColor : E3DCOLOR)
  let top = center + float2(0., -halfSize)
  let right = center + float2(halfSize, 0.)
  let bottom = center + float2(0., halfSize)
  let left = center + float2(-halfSize, 0.)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(top, right, bottom, left)), true, lineWidth, float2(0, 0), e3dColor)

def draw_rocket_frame(var ctx : GuiContext&; center : float2; halfSize : float; lineWidth : float; e3dColor : E3DCOLOR)
  // central dot
  ctx |> render_ellipse_aa(center, float2(halfSize * 0.12), lineWidth, e3dColor, e3dColor)
  // X petals with a gap from the dot
  let gap = halfSize * 0.25 / 1.5
  let outer = gap + (halfSize - gap) * 0.5
  let s = 0.70710678
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(s * gap, -s * gap), center + float2(s * outer, -s * outer))), false, lineWidth, float2(0, 0), e3dColor)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(-s * gap, -s * gap), center + float2(-s * outer, -s * outer))), false, lineWidth, float2(0, 0), e3dColor)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(-s * gap, s * gap), center + float2(-s * outer, s * outer))), false, lineWidth, float2(0, 0), e3dColor)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(s * gap, s * gap), center + float2(s * outer, s * outer))), false, lineWidth, float2(0, 0), e3dColor)

def draw_friend_frame(var ctx : GuiContext&; center : float2; halfSize : float; lineWidth : float; e3dColor : E3DCOLOR)
  ctx |> render_ellipse_aa(center, float2(halfSize * 0.8), lineWidth, e3dColor, E3DCOLOR(0x00000000))

def draw_chevron(var ctx : GuiContext&; center : float2; dir : float2; size : float; lineWidth : float; e3dColor : E3DCOLOR)
  let h = size * 0.5
  let tip = center + float2(dir.x * h, dir.y * h)
  let backL = center + float2(-dir.x * h - dir.y * h, -dir.y * h + dir.x * h)
  let backR = center + float2(-dir.x * h + dir.y * h, -dir.y * h - dir.x * h)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(backL, tip, backR)), false, lineWidth, float2(0, 0), e3dColor)

def draw_mlws_range(var ctx : GuiContext&; center : float2; dist, halfSize : float; drawLeft : bool; color : E3DCOLOR; fontId, fontSize : int)
  let text = get_measure_units_text(MeasureUnitsTypes.MEASURE_UNIT_DIST, dist, true, 0.1, 1)
  var fctx : StdGuiFontContext
  get_font_context(fctx, fontId, 0, 0, fontSize)
  let bounds = get_str_bbox(text, text |> length(), fctx)
  let offset = halfSize + (ctx |> hdpx(5.))
  let x = drawLeft ? center.x - offset - bounds.width.x : center.x + offset
  let dark = is_dark_color(color)
  let glowColor = dark ? E3DCOLOR(0x78FFFFFF) : E3DCOLOR(0x78000000)
  let glowFactor = int(max(70., ctx |> hdpx(90.)) * (dark ? 0.15 : 1.))
  ctx |> goto_xy(x, center.y - halfSize + bounds.width.y)
  ctx |> set_font(fontId, 0, 0)
  ctx |> set_font_ht(fontSize)
  ctx |> set_color(color)
  ctx |> set_draw_str_attr(FontFxType.FFT_GLOW, 0, 0, glowColor, glowFactor)
  ctx |> draw_str_scaled(1.0, text, text |> length())
  ctx |> reset_draw_str_attr()

def draw_mlws_symbols(var ctx : GuiContext&; targets; color : E3DCOLOR)
  if length(targets) == 0
    return
  let fontId = get_font_id("hud")
  let fontSize = max(1, int(ctx |> hdpx(20.)))
  let halfSize = ctx |> hdpx(16.)
  let lineWidth = ctx |> hdpx(2.4)
  let chevronSize = ctx |> hdpx(18.)
  for t in targets
    let isAllyAircraft = !t.isRocket && !t.isEnemy
    if t.isOffScreen && isAllyAircraft
      continue
    var center = t.pos
    if t.isOffScreen
      draw_chevron(ctx, t.pos, t.screenDir, chevronSize, lineWidth, color)
      let offset = chevronSize + halfSize
      center = t.pos - float2(t.screenDir.x * offset, t.screenDir.y * offset)
    if t.isRocket
      draw_rocket_frame(ctx, center, halfSize, lineWidth, color)
    elif t.isEnemy
      draw_aircraft_frame(ctx, center, halfSize, lineWidth, color)
    else
      draw_friend_frame(ctx, center, halfSize, lineWidth, color)
    if t.isRocket && t.dist >= 0. && fontId >= 0 && !radar_indicator_shows_distance_to_target(t.sourceObjectId)
      draw_mlws_range(ctx, center, t.dist, halfSize, t.isOffScreen && t.screenDir.x > 0., color, fontId, fontSize)
