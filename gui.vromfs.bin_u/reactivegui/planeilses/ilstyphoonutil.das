require darg
require DagorStdGuiRender
require hud
require RadarHud
require HeroManager
require Unit
require math
require DagorMath
require FlightModelWrap
require Mission
require Sensors
require strings
require WTCamera

require %rGui.utils.avionics_common as avionics

let transparentColor = E3DCOLOR(Color4(float4(0, 0, 0, 0)))
let dlMarkColor = E3DCOLOR(uint4(100, 100, 10, 255)) // rgba(100, 100, 10, 1)
let mawMarkColor = E3DCOLOR(uint4(255, 0, 0, 255))

struct CanvasParams
  color : E3DCOLOR = E3DCOLOR(0xFFFFFFFF)
  lineWidth : float = 2.
  markSize : float = 25.
  fontId : int = 0
  fontSize : int = 15

[export]
def setup_data(props : Properties&; var storage : CanvasParams&)
  storage.color = props |> getColor("color", E3DCOLOR(0xFFFFFFFF))
  storage.lineWidth = props |> getFloat("lineWidth", 2.)
  storage.markSize = props |> getFloat("markSize", 25.)
  storage.fontId = props.getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)

def foreach_screen_targets(blk : block<(target : RadarScreenTarget const const#) : void>)
  get_radar_hud_screen_targets() <| $(targets : array<RadarScreenTarget> const#)
    for t in targets
      invoke(blk, t)

def foreach_targets(blk : block<(unit : Unit? const const#) : void>)
  get_all_units() <| $(units : array<Unit?> const#)
    for u in units
      invoke(blk, u)

def draw_diamond(var ctx : GuiContext&; pos : float2; size : float; line_width : float; color : E3DCOLOR)
  let diamond <- to_array_move(fixed_array(
    pos + float2(size, 0.),
    pos + float2(0., size),
    pos + float2(-size, 0.),
    pos + float2(0., -size)))
  ctx |> render_line_aa(diamond, true, line_width, float2(0.), color)

def draw_radar_mark(var ctx : GuiContext&; rdata : ElemRenderData& const; data : CanvasParams&; is_ils : bool)
  let hero = get_controlled_hero()
  if hero == null || hero.isDelayed
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return
  ctx |> set_color(data.color)
  let markSize = data.markSize
  foreach_screen_targets() <| $(var target)
    var screenPos = float2(0.)
    var visible = is_ils ? true : world_to_hmd_screen(target.worldPos, screenPos)
    if is_ils
      screenPos = target.ilsPos
      visible = target.ilsPos != float2(0.)
    if visible
      let limited = (screenPos.x < rdata.pos.x + markSize * 1.5 || screenPos.y < rdata.pos.y + markSize * 1.5 ||
       screenPos.x > rdata.pos.x + rdata.size.x - markSize * 1.5 || screenPos.y > rdata.pos.y + rdata.size.y - markSize * 1.5)
      if limited
        if fract(float(get_total_time()) * 2.) < 0.5
          return
        screenPos.x = clamp(screenPos.x, rdata.pos.x + markSize * 1.5, rdata.pos.x + rdata.size.x - markSize * 1.5)
        screenPos.y = clamp(screenPos.y, rdata.pos.y + markSize * 1.5, rdata.pos.y + rdata.size.y - markSize * 1.5)
      if target.isTracked
        let lt = screenPos - float2(markSize)
        let rb = screenPos + float2(markSize)
        ctx |> render_frame(lt.x, lt.y, rb.x, rb.y, data.lineWidth)
        let l1 <- to_array_move(fixed_array(
          screenPos + float2(-markSize * 1.2, -markSize * 1.2),
          screenPos + float2(-markSize * 1.5, -markSize * 1.5)))
        let l2 <- to_array_move(fixed_array(
          screenPos + float2(markSize * 1.2, markSize * 1.2),
          screenPos + float2(markSize * 1.5, markSize * 1.5)))
        let l3 <- to_array_move(fixed_array(
          screenPos + float2(-markSize * 1.2, markSize * 1.2),
          screenPos + float2(-markSize * 1.5, markSize * 1.5)))
        let l4 <- to_array_move(fixed_array(
          screenPos + float2(markSize * 1.2, -markSize * 1.2),
          screenPos + float2(markSize * 1.5, -markSize * 1.5)))
        ctx |> render_line_aa(l1, true, data.lineWidth, float2(0.), data.color)
        ctx |> render_line_aa(l2, true, data.lineWidth, float2(0.), data.color)
        ctx |> render_line_aa(l3, true, data.lineWidth, float2(0.), data.color)
        ctx |> render_line_aa(l4, true, data.lineWidth, float2(0.), data.color)
      elif target.isEnemy
        draw_diamond(ctx, screenPos, markSize, data.lineWidth, data.color)
        if target.isDetected
          draw_diamond(ctx, screenPos, markSize * 1.3, data.lineWidth, data.color)
      else
        ctx |> render_ellipse_aa(screenPos, float2(markSize), data.lineWidth, data.color, transparentColor)
      if target.losSpeed < 3000.
        let targetSpd = sqrt(target.losHorSpeed * target.losHorSpeed + target.losSpeed * target.losSpeed)
        let targetSpdInv = 1. / max(targetSpd, 1.)
        ctx |> draw_line(screenPos.x - target.losHorSpeed * targetSpdInv * markSize,
          screenPos.y - target.losSpeed * targetSpdInv * markSize,
          screenPos.x - target.losHorSpeed * targetSpdInv * min(markSize + targetSpd * 0.5, 3. * markSize),
          screenPos.y - target.losSpeed * targetSpdInv * min(markSize + targetSpd * 0.5, 3. * markSize), ctx |> hdpx(4.))
      if target.isAttacked
        let l1 <- to_array_move(fixed_array(
          screenPos + float2(markSize, 0.),
          screenPos + float2(-markSize, 0.)))
        let l2 <- to_array_move(fixed_array(
          screenPos + float2(0., markSize),
          screenPos + float2(0., -markSize)))
        ctx |> render_line_aa(l1, false, data.lineWidth, float2(0.), data.color)
        ctx |> render_line_aa(l2, false, data.lineWidth, float2(0.), data.color)

def draw_datalink_marks(var ctx : GuiContext&, rdata : ElemRenderData& const, data : CanvasParams&)
  let hero = get_controlled_hero()
  if hero == null || hero.isDelayed
    return

  var fctx : StdGuiFontContext
  let labelFontSize = int(float(data.fontSize) * 0.9)
  get_font_context(fctx, data.fontId, 0, 0, labelFontSize)
  ctx |> set_color(dlMarkColor)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(labelFontSize)
  let markSize = data.markSize * 0.5

  foreach_targets() <| $(var unit)
    if unit != null && !unit.isDelayed && (!unit.isFarAway || !unit.isFarAwayForSensors) && unit != hero && unit.army == hero.army && unit.isFlightModelWrap
      var screenPos : float2
      if world_to_hmd_screen(unit.pos, screenPos)
        let clamped = (screenPos.x < rdata.pos.x + markSize * 1.5 || screenPos.y < rdata.pos.y + markSize * 1.5 ||
          screenPos.x > rdata.pos.x + rdata.size.x - markSize * 1.5 || screenPos.y > rdata.pos.y + rdata.size.y - markSize * 1.5)
        if clamped
          if fract(float(get_total_time()) * 2.) < 0.5
            return
          screenPos.x = clamp(screenPos.x, rdata.pos.x + markSize * 1.5, rdata.pos.x + rdata.size.x - markSize * 1.5)
          screenPos.y = clamp(screenPos.y, rdata.pos.y + markSize * 1.5, rdata.pos.y + rdata.size.y - markSize * 1.5)
        ctx |> render_rectangle_aa(screenPos - float2(markSize), screenPos + float2(markSize), ctx |> hdpx(data.lineWidth), dlMarkColor, transparentColor)
        let name = unit.shortName.to_upper()
        let strBox = get_str_bbox(name, name |> length(), fctx)
        ctx |> goto_xy(screenPos.x + markSize + ctx |> hdpx(10.0), screenPos.y + strBox.width.y * 0.5)
        ctx |> draw_str_scaled(1.0, name, name |> length())

def private is_missile_source(object_id : uint) : bool
  var isUnit = false
  var unitId = 0u
  decode_target_signature_source(object_id, isUnit, unitId)
  return !isUnit

def private draw_maw_tracks(var ctx : GuiContext&; rdata : ElemRenderData& const; data : CanvasParams&)
  let hero = get_controlled_hero()
  if hero == null || hero.isDelayed
    return
  let projectionDist = 1.0e6
  let markSize = data.markSize * 0.5
  let cameraPos = get_camera_orig_pos()
  let isBlinkVisible = fract(float(get_total_time()) * 2.) >= 0.5
  let limits = avionics::LimitsBox(center = rdata.pos + 0.5 * rdata.size, halfSize = 0.5 * rdata.size - float2(markSize * 1.5))
  for sensor in hero.sensors.getActiveSensors()
    let mlws = as_mlws(sensor)
    if mlws == null || sensor.isDamaged || !mlws.props.showWorldMarkers
      continue
    for target in mlws.state.targets
      if !is_missile_source(target.objectId)
        continue
      var screenPos : float2
      if !world_to_hmd_screen(cameraPos + projectionDist * target.dirNormGlob, screenPos, false)
        continue
      var clampedPos : float2
      if !avionics::clamp_pos(screenPos, clampedPos, limits) && !isBlinkVisible
        continue
      ctx |> render_rectangle_aa(clampedPos - float2(markSize), clampedPos + float2(markSize), ctx |> hdpx(data.lineWidth), mawMarkColor, transparentColor)

[export, unused_argument(rstate)]
def draw_hmd_radar_mark(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  draw_radar_mark(ctx, rdata, data, false)
  draw_datalink_marks(ctx, rdata, data)
  draw_maw_tracks(ctx, rdata, data)

[export, unused_argument(rstate)]
def draw_ils_radar_mark(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  draw_radar_mark(ctx, rdata, data, true)
