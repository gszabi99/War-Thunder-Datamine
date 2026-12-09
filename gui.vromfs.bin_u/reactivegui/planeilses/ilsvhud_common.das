module ilsVHud_common

require app
require darg
require DagorMath
require DagorStdGuiRender
require FlightModelWrap
require GamePhys
require HeroManager
require math
require Plane
require Sensors
require Unit

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common
require %rGui.utils.constants_common

let
  LARGE_FONT_SIZE_MULT = 1.4
  SMALL_FONT_SIZE_MULT = 0.7
  VHUD_FOV_DEG = 60.0
  VHUD_CFOV_OFFSET_DEG = float2(0.0, 3.4)

struct FlightData
  ias : float
  groundSpeed : float
  mach : float
  load : float
  aoa : float
  peakLoad : float
  altitude : float
  verticalSpeed : float
  radarAltitude : float
  roll : float
  pitch : float

enum TrackClass
  UNKNOWN
  AIRCRAFT
  MISSILE
  GROUND
  SURFACE

struct FusedTrack
  objectId : uint
  trackClass : TrackClass
  dirGlob : float3
  hasRange : bool

struct SelectedTargetData
  mach : float
  altitude : float
  distance : float
  aspect : float
  isRightAspect : bool

def private classify_source(object_id : uint) : TrackClass
  var isUnit = false
  var unitId = 0u
  decode_target_signature_source(object_id, isUnit, unitId)
  if !isUnit
    return TrackClass.MISSILE
  let unit = get_unit(int(unitId))
  if unit == null
    return TrackClass.UNKNOWN
  if unit.isFlightModelWrap
    return TrackClass.AIRCRAFT
  if unit.isShip
    return TrackClass.SURFACE
  return TrackClass.GROUND

def private merge_track(var tracks : auto(TrackArray); var count : int&; track : FusedTrack)
  return if track.objectId == INVALID_TARGET_SIGNATURE_SOURCE_ID
  for i in range(count)
    if tracks[i].objectId == track.objectId
      if track.hasRange && !tracks[i].hasRange
        tracks[i].dirGlob = track.dirGlob
        tracks[i].hasRange = true
      return
  if count < typeinfo dim(tracks)
    tracks[count] = track
    tracks[count].trackClass = classify_source(track.objectId)
    count++

def collect_fused_tracks(hero : Unit; var tracks : auto(TrackArray)) : int
  var count = 0
  let heroPos = hero.unitTm[3]
  let currTime = float(get_app().usefulTotalTime)
  let activeSensors = hero.sensors.getActiveSensors()
  for sensor in activeSensors
    let radar = as_radar(sensor)
    if radar == null || sensor.isDamaged
      continue
    let signalIndex = radar.state.signalIndex
    if signalIndex < 0 || !radar.props.signals[signalIndex].anglesFinder
      continue
    let hasRange = radar.props.signals[signalIndex].rangeFinder
    for target in radar.state.targetsOfInterest
      let age = currTime - target.time
      var losQuat : quat
      euler_heading_attitude_to_quat(target.direction.azimuth + target.directionRate.azimuth * age,
        target.direction.elevation + target.directionRate.elevation * age, losQuat)
      let losGlob = quat_get_forward(target.detectorPos.quat * losQuat)
      var track = FusedTrack(objectId = target.objectId, dirGlob = losGlob)
      if hasRange
        let distance = target.selection.distance + target.selectionRate.distance * age
        let toTarget = target.detectorPos.pos + losGlob * distance - heroPos
        track.dirGlob = normalize(toTarget)
        track.hasRange = true
      merge_track(tracks, count, track)

  for sensor in activeSensors
    if sensor.isDamaged
      continue
    let mlws = as_mlws(sensor)
    if mlws != null
      for target in mlws.state.targets
        merge_track(tracks, count, FusedTrack(objectId = target.objectId, dirGlob = target.dirNormGlob))
  return count

def get_selected_target_data(hero : Unit; var out_data : SelectedTargetData&) : bool
  var hasData = false
  using() <| $(var target : TargetOfInterest#)
    if !hero.sensors.getSelectedTargetOfInterest(hero.detector, target) || !target.hasRange
      return
    let targetPos = target.from + target.dirNorm * target.distance
    let targetVel = hero.vel + target.angVel * target.distance + target.distanceRate * target.dirNorm
    let targetSpeed = length(targetVel)
    let targetBaroAlt = targetPos.y - get_app().currentScene.waterLevel
    let targetRight = cross(float3(0.0, 1.0, 0.0), targetVel)
    out_data.mach = targetSpeed / atmosphere_sonicSpeed(targetBaroAlt)
    out_data.altitude = targetBaroAlt
    out_data.distance = target.distance
    out_data.aspect = acos(clamp(safediv(dot(targetVel, target.dirNorm), targetSpeed), -1.0, 1.0))
    out_data.isRightAspect = dot(targetRight, target.dirNorm) < 0.0
    hasData = true
  return hasData

class VHudBase : Canvas
  isValid : bool
  app : AcesApp?
  hero : Unit?
  fmw : FlightModelWrap?
  defaultFontSize : float
  absPerDeg : float

  def VHudBase(var gui_ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; font_id : int)
    Canvas`Canvas(self, gui_ctx, rdata, rstate)
    app = get_app()
    hero = get_watched_not_delayed_hero()
    if hero != null
      fmw = hero.as_fmw()
    isValid = fmw != null && fmw.cockpit != null
    if !isValid
      return
    setColor(*fmw.cockpit |> getPageColor(MfdPageType.MFD_PLANE_ILS))
    setFont(font_id)

  def initScale(abs_height : float; fov_deg : float)
    setScale(float2(abs_height))
    setAngularScale(abs_height / fov_deg)

  def setAngularScale(abs_per_deg : float)
    absPerDeg = abs_per_deg
    let lineWidthDeg = 0.06
    setLineWidthHdpx(max(1.0, lineWidthDeg * absPerDeg * fmw.cockpit.ilsLineWidthScale))
    let fontSizeDeg = 0.70
    defaultFontSize = fontSizeDeg * absPerDeg
    setFontSizeMult()

  def withAngularScale(abs_per_deg : float; blk : block<() : void>)
    let savedAbsPerDeg = absPerDeg
    setAngularScale(abs_per_deg)
    invoke(blk)
    setAngularScale(savedAbsPerDeg)

  def degToRel(deg : float) : float
    return toRelY(deg * absPerDeg)

  def setFontSizeMult(mult : float = 1.0)
    setFontSize(roundi(mult * defaultFontSize))

  def withRotation(pivot : float2; angle : float; blk : block<() : void>)
    setRotation(pivot, angle)
    invoke(blk)
    resetViewTm()

  def getFlightData() : FlightData
    let baroAlt = hero.unitTm[3].y - app.currentScene.waterLevel
    return FlightData(
      ias = fmw.ias * MPS_TO_KTS,
      groundSpeed = length(hero.vel.xz) * MPS_TO_KTS,
      mach = fmw.fm.cache.Mach,
      load = fmw.fm.overload,
      aoa = saturate(fmw.ias) * fmw.fm.aoa,
      peakLoad = fmw.cockpit.maxG,
      altitude = baroAlt * M_TO_FT,
      verticalSpeed = hero.vel.y * M_TO_FT * 60.0,
      radarAltitude = fmw.fm.input.currentAlt * M_TO_FT,
      roll = fmw.roll,
      pitch = fmw.tangage)

  def quantizeBaroAltitude(altitude_ft : float) : int
    return avionics::quantize(altitude_ft, fixed_array((20.0, 2.0), (50.0, 5.0), (FLT_MAX, 10.0)))

  def drawHeadingTape(pos : float2; size : float2; count : int; heading : float; digits_mask : bool = false)
    let halfStepRel = size.x / float(2 * count)
    let heading5 = heading * 72.0 / PI2
    let centerTick = floori(heading5)
    let ticksBottomY = pos.y - toRelY(lineWidthHdpx)
    setFontSizeMult()

    for tick in range(centerTick - count + 1, centerTick + count + 1)
      let x = pos.x + (float(tick) - heading5) * halfStepRel
      let tickDeg = ((tick % 72 + 72) % 72) * 5
      let isMajorTick = tickDeg % 10 == 0
      let tickHeight = size.y * (isMajorTick ? 1.0 : 0.5)
      let lineTop = float2(x, pos.y - tickHeight)
      drawLine(lineTop, float2(x, ticksBottomY))
      if !isMajorTick
        continue
      let tickLabel = tickDeg == 0 ? "36" : fmt(":02", tickDeg / 10)
      let labelPos = lineTop - float2(0.0, getFontDescent())
      if digits_mask
        setErase(true)
        drawBBox(getStrBbox(labelPos, tickLabel, AnchorHorz.Center, AnchorVert.Bottom))
        setErase(false)
      drawStrAnchored(labelPos, tickLabel, AnchorHorz.Center, AnchorVert.Bottom)

  def drawAltitude(right_baseline : float2; alt : int)
    let hasThousands = abs(alt) >= 1000
    let highStr = hasThousands ? "{alt / 1000}" : "{alt}"
    let lowStr = hasThousands ? fmt(":03", abs(alt) % 1000) : ""
    setFontSizeMult(1.1)
    let lowWidth = getStringSize(lowStr).x
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    let highWidth = getStringSize(highStr).x
    setCaretPosition(right_baseline - float2(highWidth + lowWidth, 0.0))
    printStr(highStr)
    if hasThousands
      setFontSizeMult(1.1)
      printStr(lowStr)
