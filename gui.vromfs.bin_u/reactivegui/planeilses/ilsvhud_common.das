module ilsVHud_common

require app
require darg
require DagorMath
require DagorStdGuiRender
require FlightModelWrap
require GamePhys
require GuidanceLock
require HeroManager
require math
require Plane
require RadarHud
require Sensors
require TargetDesignation
require Unit
require Weapon
require WTCamera

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common
require %rGui.utils.constants_common
require %gameLibs.das.math.base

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
  isAlly : bool

struct SelectedTargetData
  mach : float
  altitude : float
  distance : float
  aspect : float
  isRightAspect : bool

struct LaunchRanges
  distance : float2
  distanceDgft : float2
  distanceOpt : float
  tofMax : float

struct WeaponTarget
  los : float3
  hasRange : bool
  point : float3

struct LaunchZone
  rangeMin : float
  rangeNoEscape : float
  rangeCurrent : float
  rangeOpt : float
  rangeAero : float
  targetRange : float
  radarRangeMax : float
  closure : float
  fPole : float
  aspect : float
  machDifference : float
  inFlightTimeToImpact : float
  inFlightFPole : float
  optimalDir : float3
  steeringLimit : float
  isZoneValid : bool

struct NavData
  bearingDeg : int
  distNm : float
  secondsTo : int
  hasTimeTo : bool

def bearing_deg(dir_xz : float2) : int
  return (roundi(atan2(dir_xz.x, dir_xz.y) * RAD_TO_DEG) + 360) % 360

def format_hms(seconds : int) : string
  return "{fmt(":02d", seconds / 3600)}:{fmt(":02d", (seconds / 60) % 60)}:{fmt(":02d", seconds % 60)}"

def format_short_hms(seconds : int) : string
  if seconds >= 3600
    return format_hms(seconds)
  let minutes = seconds / 60
  let secondsStr = fmt(":02d", seconds % 60)
  if minutes > 0
    return "{fmt(":02d", minutes)}:{secondsStr}"
  return ":{secondsStr}"

def private time_to_cover(dist : float; speed : float; accel : float) : float
  let discriminant = speed * speed + 2.0 * accel * dist
  if discriminant >= 0.0
    let denominator = speed + sqrt(discriminant)
    return denominator > 0.1 ? 2.0 * dist / denominator : FLT_MAX
  return speed > 0.1 ? dist / speed : FLT_MAX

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
      tracks[i].isAlly ||= track.isAlly
      return
  if count < typeinfo dim(tracks)
    tracks[count] = track
    tracks[count].trackClass = classify_source(track.objectId)
    count++

def get_mode_selected_target_id(hero : Unit) : uint
  for sensor in hero.sensors |> getModeSensors()
    let id = *sensor |> getSelectedTargetOfInterestId(ALL_TARGET_SIGNATURE_FLAGS)
    if id != INVALID_TARGET_SIGNATURE_SOURCE_ID
      return id
  return INVALID_TARGET_SIGNATURE_SOURCE_ID

def with_mode_selected_target(hero : Unit; blk : block<(sensor : Sensor?; target : TargetOfInterest#) : void>)
  let currTime = float(get_app().usefulTotalTime)
  using() <| $(var target : TargetOfInterest#)
    for sensor in hero.sensors |> getModeSensors()
      if *sensor |> getSelectedTargetOfInterest(hero.detector, currTime, target)
        invoke(blk, sensor, target)
        break

def collect_fused_tracks(hero : Unit; var tracks : auto(TrackArray)) : int
  var count = 0
  let heroPos = hero.unitTm[3]
  let currTime = float(get_app().usefulTotalTime)
  let activeSensors = hero.sensors.getActiveSensors()
  let iffFilterMask = get_radar_iff_filter()
  let selectedId = get_mode_selected_target_id(hero)
  for sensor in hero.sensors |> getModeSensors()
    let radar = as_radar(sensor)
    if radar == null || sensor.isDamaged
      continue
    let signalIndex = radar.state.signalIndex
    if signalIndex < 0 || !radar.props.signals[signalIndex].anglesFinder
      continue
    let hasRange = radar.props.signals[signalIndex].rangeFinder
    for target in radar.state.targetsOfInterest
      var typeIdCategory = NO_TYPE_ID_CATEGORY
      if target.typeId >= 0 && target.typeId < length(radar.props.targetIds)
        typeIdCategory = radar.props.targetIds[target.typeId].typeIdCategory
      if target.objectId != selectedId && !can_choose_as_radar_target(radar.state, radar.props, typeIdCategory, target.enemy, target.genericSignatureCategory)
        continue
      let age = currTime - target.time
      var losQuat : quat
      euler_heading_attitude_to_quat(target.direction.azimuth + target.directionRate.azimuth * age,
        target.direction.elevation + target.directionRate.elevation * age, losQuat)
      let losGlob = quat_get_forward(target.detectorPos.quat * losQuat)
      var track = FusedTrack(objectId = target.objectId, dirGlob = losGlob, isAlly = !target.enemy)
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
        let iffBit = target.enemy ? int(RadarTargetsIffFilterMask.ENEMY) : int(RadarTargetsIffFilterMask.ALLY)
        if iffFilterMask != 0 && (iffFilterMask & iffBit) == 0 && classify_source(target.objectId) == TrackClass.AIRCRAFT
          continue
        merge_track(tracks, count, FusedTrack(objectId = target.objectId, dirGlob = target.dirNormGlob, isAlly = !target.enemy))

  if iffFilterMask == 0 || (iffFilterMask & int(RadarTargetsIffFilterMask.ALLY)) != 0
    get_all_units() <| $(units : array<Unit?> const#)
      for unit in units
        if (unit != null && !unit.isDelayed && (!unit.isFarAway || !unit.isFarAwayForSensors) && unit.id != hero.id &&
            unit.army == hero.army && unit.isFlightModelWrap)
          let objectId = encode_unit_signature_source(int(unit.id))
          merge_track(tracks, count, FusedTrack(objectId = objectId, dirGlob = normalize(unit.pos - heroPos), hasRange = true, isAlly = true))
  return count

def get_selected_target_data(hero : Unit; var out_data : SelectedTargetData&) : bool
  var hasData = false
  with_mode_selected_target(hero) <| $ [unused_argument(sensor)] (sensor : Sensor?; target : TargetOfInterest#)
    if !target.hasRange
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
  masterMode : avionics::MasterMode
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
    masterMode = getMasterMode()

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

  def getDisplayedSpiPos(optic_aim : OpticCamAimCtrl; var out_pos : float3&) : bool
    return false if !optic_aim.interestData.isPointSet
    let sensorIndex = optic_aim.unitAim.sensorIndex
    let activeSensors = hero.sensors.getActiveSensors()
    if sensorIndex >= 0 && sensorIndex < length(activeSensors)
      let slavedTargetId = *activeSensors[sensorIndex] |> getSelectedTargetOfInterestId(ALL_TARGET_SIGNATURE_FLAGS)
      return false if slavedTargetId == get_mode_selected_target_id(*hero)
    out_pos = optic_aim.interestData.pointPos
    return true

  def getSpiNavigation(spi_pos : float3; from_pos : float3; vel : float3) : NavData
    let toSpi = (spi_pos - from_pos).xz
    let horizontalDist = length(toSpi)
    let dirToSpi = toSpi / max(horizontalDist, 1.0)
    let closingSign = dot(vel.xz, dirToSpi) >= 0.0 ? 1.0 : -1.0
    let closureSpeed = closingSign * dot(vel.xz, dirToSpi)
    let closureAccel = closingSign * dot(float3(fmw.fm.accel).xz, dirToSpi)
    let maxSeconds = 99 * 3600 + 59 * 60 + 59
    let minClosureToGroundSpeed = 0.25
    let minClosureSpeed = 10.0
    let secondsTo = roundi(min(time_to_cover(horizontalDist, closureSpeed, closureAccel), float(maxSeconds)))
    return NavData(
      bearingDeg = bearing_deg(toSpi),
      distNm = min(horizontalDist * metrToNavMile, 0.1 * float(avionics::get_max_value(3))),
      secondsTo = secondsTo,
      hasTimeTo = secondsTo == 0 || closureSpeed >= max(minClosureSpeed, minClosureToGroundSpeed * length(vel.xz)))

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

  def getMasterMode() : avionics::MasterMode
    let sightMode = fmw.sightMode
    if sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_AIR_TARGET) || sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_AIR_CANNONS)
      return avionics::MasterMode.AA
    return avionics::MasterMode.AG

  def getSecondaryTrigger() : int
    let sightMode = fmw.sightMode
    if sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_AIR_CANNONS) || sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_CANNONS)
      return -1
    assume weapons = hero.weap.Weapons
    if app.flightControlMode.isWeaponSelectorOn
      let secondaryWeapons = weapons.getSecondaryWeapons()
      return secondaryWeapons.length() > 0 && secondaryWeapons[0] != null ? secondaryWeapons[0].trigger_no : -1
    if sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_AIR_TARGET)
      return int(WeaponTriggerType.AAM_TRIGGER)
    if sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_ROCKET)
      return int(WeaponTriggerType.AGM_TRIGGER)
    return int(weapons.countBullets(int(WeaponTriggerType.BOMBS_TRIGGER)) > 0 ?
      WeaponTriggerType.BOMBS_TRIGGER : WeaponTriggerType.GUIDED_BOMBS_TRIGGER)

  def getNextSecondaryWeapon() : Weapon const?
    if hero.weap == null
      return null
    let trigger = getSecondaryTrigger()
    if trigger < 0
      return null
    return *hero.weap->getNextGun(trigger, true)

  def getWeaponLaunchZone(weapon : Weapon const?; var out_zone : LaunchZone&) : bool
    if weapon == null || weapon.trigger_no != int(WeaponTriggerType.AAM_TRIGGER)
      return false
    return getAamLaunchZone(out_zone)

  def fillHeroGuidancePosition(var pos : GuidancePosition#)
    pos.pos = hero.pos
    pos.quat = DagorMath::quat(hero.unitTm)
    pos.vel = hero.vel
    pos.omega = float3(0.0)
    pos.time = float(app.usefulTotalTime)

  def getWeaponTarget(weapon : Weapon const?; var out_target : WeaponTarget&) : bool
    let lock = weapon != null ? *hero.weap |> getGuidanceLock(weapon.trigger_no) : null
    var sourceType = DesignationSourceType.DESIGNATION_SOURCE_TYPE_INVALID
    using() <| $(var pos : GuidancePosition#)
      fillHeroGuidancePosition(pos)
      using() <| $(var designation : GuidanceTargetDesignation#)
        designation.sourceType = DesignationSourceType.DESIGNATION_SOURCE_TYPE_INVALID
        if lock != null
          *lock |> makeTargetDesignation(pos, hero.targetingSystem, -1, designation)
        else
          make_target_designation(pos, -1, hero.targetingSystem.targetDesignations, 0xFFFFu, designation)
        sourceType = designation.sourceType
        out_target.los = designation.los
        out_target.hasRange = designation.hasRange
        out_target.point = designation.point
    return sourceType != DesignationSourceType.DESIGNATION_SOURCE_TYPE_INVALID && sourceType != DesignationSourceType.DESIGNATION_SOURCE_TYPE_HELMET

  def getCollisionDir(los : float3; target_vel : float3) : float3
    let targetVelAcross = target_vel - dot(target_vel, los) * los
    let targetSpeedAcross = length(targetVelAcross)
    let acrossRatio = saturate(safediv(targetSpeedAcross, length(hero.vel)))
    return los * sqrt(1.0 - acrossRatio * acrossRatio) + targetVelAcross * safediv(acrossRatio, targetSpeedAcross)

  def getAamLaunchZone(var out_zone : LaunchZone&) : bool
    var hasTrack = false
    with_mode_selected_target(*hero) <| $(sensor : Sensor?; target : TargetOfInterest#)
      if !target.hasRange || !target.hasDirection
        return
      let radar = as_radar(sensor)
      let lock = *hero.weap |> getGuidanceLock(int(WeaponTriggerType.AAM_TRIGGER))
      if radar == null || lock == null || !radar.props.showMissileLaunchZone
        return
      hasTrack = true
      let los = target.dirNorm
      let speed = length(hero.vel)
      let targetPos = target.from + los * target.distance
      let targetVel = hero.vel + target.angVel * target.distance + target.distanceRate * los
      let collisionDir = getCollisionDir(los, targetVel)
      out_zone.targetRange = target.distance
      out_zone.radarRangeMax = get_radar_distance_max(radar).y
      out_zone.closure = -target.distanceRate
      out_zone.optimalDir = collisionDir
      let targetSpeed = length(targetVel)
      let targetMach = targetSpeed / atmosphere_sonicSpeed(targetPos.y - app.currentScene.waterLevel)
      out_zone.aspect = acos(clamp(safediv(dot(targetVel, los), targetSpeed), -1.0, 1.0))
      let inFlightTimeToImpact = (*hero.weap |> getLastGuidedWeaponHitTime(int(WeaponTriggerType.AAM_TRIGGER))) - float(app.usefulTotalTime)
      out_zone.inFlightTimeToImpact = max(inFlightTimeToImpact, 0.0)
      out_zone.inFlightFPole = max(target.distance + target.distanceRate * out_zone.inFlightTimeToImpact, 0.0)
      out_zone.machDifference = fmw.fm.cache.Mach - targetMach

      var current, ideal : LaunchRanges
      var angleMax : float2
      var hasLaunchZone = false
      let isLockAfterLaunch = lock.output.result == GuidanceLockState.RESULT_LOCK_AFTER_LAUNCH
      using() <| $(var pos : GuidancePosition#)
        fillHeroGuidancePosition(pos)
        using() <| $(var designation : GuidanceTargetDesignation#)
          designation.sourceType = *sensor |> getDesignationSourceType()
          designation.from = target.from
          designation.los = los
          designation.losOmega = float3(0.0)
          designation.hasRange = true
          designation.distance = target.distance
          designation.distanceRate = target.distanceRate
          designation.hasDopplerSpeed = target.hasDopplerSpeed
          designation.dopplerSpeed = target.dopplerSpeed
          designation.point = float3(0.0)
          designation.vel = float3(0.0)
          designation.targetUid = uint8(0)
          designation.radarIllumination = false
          designation.targetId = INVALID_TARGET_SIGNATURE_SOURCE_ID
          if !(*lock.desc |> getLaunchZone(pos, designation, isLockAfterLaunch, angleMax, current.distance, current.tofMax, current.distanceDgft, current.distanceOpt))
            return
          pos.vel = speed * los
          designation.distanceRate = target.distanceRate - (speed - dot(hero.vel, los))
          hasLaunchZone = *lock.desc |> getLaunchZone(pos, designation, isLockAfterLaunch, angleMax, ideal.distance, ideal.tofMax, ideal.distanceDgft, ideal.distanceOpt)

      let asecSteeringErrorMax = 45.0 * DEG_TO_RAD
      let hasLaunchAngle = angleMax.x > 0.0
      let losLocal = rotate(inverse(hero.unitTm), los)
      let isWithinAzimuth = angleMax.x >= PI || atan2(abs(losLocal.z), losLocal.x) <= angleMax.x
      let isWithinElevation = angleMax.y >= HALF_PI || losLocal.y * losLocal.y <= tan(angleMax.y) * tan(angleMax.y) * length_sq(losLocal.xz)
      let isWithinLaunchAngle = !hasLaunchAngle || (isWithinAzimuth && isWithinElevation)
      out_zone.steeringLimit = hasLaunchAngle ? min(angleMax.x, asecSteeringErrorMax) : asecSteeringErrorMax

      let rangeAero = max(ideal.distance.y, 0.0)
      let rangeMin = max(current.distance.x, 0.0)
      if !hasLaunchZone || rangeAero <= rangeMin
        return
      out_zone.isZoneValid = true
      let rangeOpt = clamp(ideal.distanceOpt, rangeMin, rangeAero)
      let rangeCurrent = isWithinLaunchAngle ? clamp(current.distance.y, rangeMin, rangeOpt) : rangeMin
      out_zone.rangeAero = rangeAero
      out_zone.rangeOpt = rangeOpt
      out_zone.rangeMin = rangeMin
      out_zone.rangeCurrent = rangeCurrent
      out_zone.rangeNoEscape = clamp(current.distanceDgft.y, rangeMin, rangeCurrent)
      var distanceRatio = safediv(target.distance, current.distance.y)
      let missileTime = distanceRatio * (*lock.desc |> getTimeTableCorrectionCoefficient(distanceRatio)) * current.tofMax
      out_zone.fPole = max(target.distance + target.distanceRate * missileTime, 0.0)
      let leadDir = fast_normalize(targetPos + missileTime * targetVel - hero.pos)
      let collisionBlend = saturate(safediv(target.distance - rangeAero, 0.2 * rangeAero))
      out_zone.optimalDir = fast_normalize(lerp(leadDir, collisionDir, float3(collisionBlend)))
    return hasTrack

  def rangeToY(bottom_y : float; height : float; range_top : float; distance : float) : float
    return bottom_y - saturate(safediv(distance, range_top)) * height

  def drawLaunchZoneScale(right_bottom : float2; height : float; zone : LaunchZone)
    if !zone.isZoneValid
      return
    let expandedRangeTop = 1.25 * zone.rangeAero
    let isExpanded = zone.targetRange <= expandedRangeTop || zone.radarRangeMax <= 0.0
    let rangeTop = isExpanded ? expandedRangeTop : max(zone.radarRangeMax, expandedRangeTop)

    let x = right_bottom.x
    let bottomY = right_bottom.y
    let tickLength = degToRel(0.4)
    let topY = bottomY - height
    let minY = rangeToY(bottomY, height, rangeTop, zone.rangeMin)
    let currentY = rangeToY(bottomY, height, rangeTop, zone.rangeCurrent)
    let noEscapeY = rangeToY(bottomY, height, rangeTop, zone.rangeNoEscape)
    let optY = rangeToY(bottomY, height, rangeTop, zone.rangeOpt)
    let aeroY = rangeToY(bottomY, height, rangeTop, zone.rangeAero)
    let targetY = rangeToY(bottomY, height, rangeTop, zone.targetRange)
    setFontSizeMult()

    if !isExpanded
      drawLine(float2(x - tickLength, topY), float2(x, topY))
      drawLine(float2(x - tickLength, bottomY), float2(x, bottomY))
      drawStrAnchored(float2(x, topY - getFontDescent()), "{roundi(rangeTop * metrToNavMile)}", AnchorHorz.Center, AnchorVert.Bottom)

    let triangleSize = float2(degToRel(0.3), degToRel(0.36))
    drawClosedPolyLine(fixed_array(
      float2(x, aeroY),
      float2(x + triangleSize.x, aeroY - 0.5 * triangleSize.y),
      float2(x + triangleSize.x, aeroY + 0.5 * triangleSize.y)).to_array())
    let optRadius = degToRel(0.14)
    drawCircle(float2(x - optRadius, optY), optRadius)

    drawLine(float2(x, currentY), float2(x + tickLength, currentY))
    drawLine(float2(x, currentY), float2(x, minY))
    if zone.rangeNoEscape > zone.rangeMin
      drawBox(float2(x, noEscapeY), float2(x + tickLength, minY))

    let caretSize = float2(degToRel(0.4), degToRel(0.18))
    drawLine(float2(x, targetY), float2(x - caretSize.x, targetY - caretSize.y))
    drawLine(float2(x, targetY), float2(x - caretSize.x, targetY + caretSize.y))
    let textX = x - caretSize.x - degToRel(0.1)
    let rowPitch = getLineSpacing()
    drawStrAnchored(float2(textX, targetY - rowPitch), "{avionics::quantize(zone.aspect * RAD_TO_DEG, fixed_array((FLT_MAX, 10.0)))}°", AnchorHorz.Right, AnchorVert.Center)
    drawStrAnchored(float2(textX, targetY), "{roundi(zone.closure * MPS_TO_KTS)}", AnchorHorz.Right, AnchorVert.Center)
    if zone.targetRange <= zone.rangeAero && zone.targetRange >= zone.rangeMin
      drawStrAnchored(float2(textX, targetY + rowPitch), "{roundi(zone.fPole * metrToNavMile)}F", AnchorHorz.Right, AnchorVert.Center)
    drawStrAnchored(float2(textX, targetY + 2.0 * rowPitch), fmt(":.1f", zone.machDifference), AnchorHorz.Right, AnchorVert.Center)

    let maxRangeNm = 0.1 * float(avionics::get_max_value(3))
    let rangeWidth = getStringSize(fmt(":.1f", maxRangeNm)).x
    drawStrAnchored(float2(x + rangeWidth, bottomY + rowPitch), fmt(":.1f", min(zone.targetRange * metrToNavMile, maxRangeNm)), AnchorHorz.Right, AnchorVert.Bottom)

    if zone.inFlightTimeToImpact <= 0.0
      return
    let inFlightSeconds = ceili(zone.inFlightTimeToImpact)
    let inFlightCenterX = x + 0.5 * rangeWidth
    let inFlightFirstBaselineY = bottomY + 2.0 * rowPitch
    drawStrAnchored(float2(inFlightCenterX, inFlightFirstBaselineY), "{roundi(zone.inFlightFPole * metrToNavMile)}F", AnchorHorz.Center, AnchorVert.Bottom)
    drawStrAnchored(float2(inFlightCenterX, inFlightFirstBaselineY + rowPitch), "T{inFlightSeconds / 60}:{fmt(":02d", inFlightSeconds % 60)}", AnchorHorz.Center, AnchorVert.Bottom)
