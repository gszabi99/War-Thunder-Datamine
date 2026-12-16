require app
require darg
require DagorMath
require DagorMathUtils
require DagorStdGuiRender
require DagorTime
require FlightModelWrap
require GuidanceLock
require hud
require math
require Plane
require strings
require Unit
require Weapon
require WTCamera

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common
require %rGui.utils.constants_common
require %rGui.utils.helpers_common
require %rGui.planeIlses.ilsVHud_common
require %gameLibs.das.math.base

struct PropStorage
  fontId : int

struct VHudState
  flightPathMarker : avionics::FlightPathMarker
  isFpmClamped : bool
  rollSin : float
  rollCos : float
  fpmInLadder : float2
  flightData : FlightData
  secondaryWeapon : Weapon const?
  isLaunching : bool
  weaponTarget : WeaponTarget
  hasWeaponTarget : bool
  launchZone : LaunchZone
  hasLaunchZone : bool

def private get_weapon_category(trigger : int) : string
  if trigger == int(WeaponTriggerType.AAM_TRIGGER)
    return "AIM"
  if trigger == int(WeaponTriggerType.AGM_TRIGGER) || trigger == int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER)
    return "GSW"
  if trigger == int(WeaponTriggerType.BOMBS_TRIGGER)
    return "BOMB"
  return ""

class Component : VHudBase
  visual : avionics::Visual
  visualTm : float3x4
  wc : WeaponController?
  state : VHudState

  def Component(var gui_ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; props : PropStorage&)
    VHudBase`VHudBase(self, gui_ctx, rdata, rstate, props.fontId)
    if !isValid
      return
    wc = hero.weap
    isValid = wc != null
    if !isValid
      return

    visual = avionics::get_visual(app.usefulTotalTime, hero)
    make_tm(visual.quat, visualTm)
    initScale(canvasSize.y, VHUD_FOV_DEG)
    initState()

  def initState()
    var isFpmClamped = false
    var flightPathMarker <- getClampedFpm(isFpmClamped)
    state.flightPathMarker <- flightPathMarker
    state.isFpmClamped = isFpmClamped
    sincos(visual.euler.z, state.rollSin, state.rollCos)
    state.fpmInLadder = rotate(state.flightPathMarker.screenPos, -state.rollSin, state.rollCos)
    let flightData = getFlightData()
    state.flightData = flightData
    state.secondaryWeapon = getNextSecondaryWeapon()
    state.isLaunching = isTriggerLaunching(getSecondaryTrigger())
    state.hasWeaponTarget = getWeaponTarget(state.secondaryWeapon, state.weaponTarget)
    state.hasLaunchZone = getWeaponLaunchZone(state.secondaryWeapon, state.launchZone)

  def draw()
    if !isValid
      return
    drawWaterline()
    drawFpm()
    drawPitchLadder()
    drawHorizon()
    drawRollIndicator()
    drawFlightData(float2(-8.1, 3.6) / VHUD_FOV_DEG)
    drawVHudAltitude(float2(8.1, 3.6) / VHUD_FOV_DEG)
    drawVHudHeadingTape(float2(0.0, degToRel(-4.7)))
    drawNavigationData(float2(6.27, 10.87) / VHUD_FOV_DEG, 8.85 / VHUD_FOV_DEG)
    drawWeaponData(float2(-6.55, 12.68) / VHUD_FOV_DEG, -5.69 / VHUD_FOV_DEG)
    if state.hasWeaponTarget
      drawTargetDirectionCue()
      if state.secondaryWeapon != null
        drawAgTargetData(float2(-3.1, 8.83) / VHUD_FOV_DEG)
    if !drawCcrpSteering()
      drawGreatCircleSteeringCue()
    if state.hasLaunchZone
      drawLaunchZoneScale(float2(4.4, 7.0) / VHUD_FOV_DEG, 6.0 / VHUD_FOV_DEG, state.launchZone)
      drawSteeringCircles()
      drawShootCue(11.5 / VHUD_FOV_DEG)
    drawMaskWarning(10.8 / VHUD_FOV_DEG)
    drawGunsight()

  def drawShootCue(baseline_y : float)
    assume zone = state.launchZone
    if !zone.isZoneValid || zone.targetRange < zone.rangeMin || zone.targetRange > zone.rangeCurrent
      return
    let blinkPeriodSec = 14.0 / 30.0
    let blinkOnFraction = 10.0 / 14.0
    let isInNoEscape = zone.targetRange <= zone.rangeNoEscape
    if isInNoEscape && fract(float(app.usefulTotalTime) / blinkPeriodSec) >= blinkOnFraction
      return
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    drawStrAnchored(float2(0.0, baseline_y), "SHOOT", AnchorHorz.Center, AnchorVert.Bottom)
    setFontSizeMult()

  def drawMaskWarning(baseline_y : float)
    if app.flightControlMode.ctrlMap.isAimLockInGimbals
      var gimbalMargin : float
      if !getTargetingOpticGimbalMargin(gimbalMargin) || gimbalMargin > 5.0 * DEG_TO_RAD
        return
      let blinksPerSec = 3.75
      if fract(blinksPerSec * float(app.usefulTotalTime)) >= 0.5
        return
    setFontSizeMult()
    drawStrAnchored(float2(0.0, baseline_y), "MASK", AnchorHorz.Center, AnchorVert.Bottom)

  def getTargetingOpticGimbalMargin(var out_margin : float&) : bool
    assume ctrlMap = app.flightControlMode.ctrlMap
    if !ctrlMap.isAimLockEnabled
      return false
    for optic in hero.props.gunnerOpticFps
      if optic.opticType != OpticType.TARGET_OPTIC
        continue
      var limits = optic.gunnerOpticFpsAngularLimits
      if length_sq(limits) <= 1e-4
        return false
      var aimDirLocal = rotate(inverse(hero.unitTm), ctrlMap.aimLockPos - hero.unitTm[3])
      var neutralPitch = limits.z + HALF_PI
      if neutralPitch > 0.0
        neutralPitch = max(limits.w - HALF_PI, 0.0)
      if neutralPitch != 0.0
        limits.z -= neutralPitch
        limits.w -= neutralPitch
        var neutralPitchTm : float3x4
        rotzTM(neutralPitch, neutralPitchTm)
        aimDirLocal = rotate(neutralPitchTm, aimDirLocal)
      let angles = dir_to_angles(aimDirLocal)
      let azimuthMargin = min(angles.x - limits.x, limits.y - angles.x)
      out_margin = azimuthMargin * cos(angles.y)
      let poleTolerance = 1e-3
      if limits.z > -HALF_PI + poleTolerance
        out_margin = min(out_margin, angles.y - limits.z)
      if limits.w < HALF_PI - poleTolerance
        out_margin = min(out_margin, limits.w - angles.y)
      return true
    return false

  def drawGunsight()
    let isAirCannons = fmw.sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_AIR_CANNONS)
    if !isAirCannons && fmw.sightMode != int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_CANNONS)
      return
    let fcm = app.flightControlMode
    var aimDir = hero.unitTm[0]
    if isAirCannons
      if fcm.isCannonFireDirectionValid
        aimDir = (hero.unitTm * fcm.averageCannonPosition) + fcm.cannonAimDirection - visual.pos
      elif fcm.isCannonAimValid
        var staticAimPitchTm : float3x4
        rotzTM(fmw.props.staticAimPitch, staticAimPitchTm)
        aimDir = hero.unitTm * (staticAimPitchTm * (inverse(hero.unitTm) * fcm.cannonAimPosition)) - visual.pos
    elif fcm.isCannonImpactValid
      aimDir = fcm.cannonImpactPosition - visual.pos
    let pos = projectWorldDir(aimDir)
    drawCircle(pos, degToRel(1.5))
    drawCircle(pos, degToRel(1.3))
    drawCircle(pos, degToRel(0.2))
    drawDot(pos)
    for pinDir in fixed_array(float2(-1.0, 0.0), float2(1.0, 0.0), float2(0.0, 1.0))
      drawLine(pos + pinDir * degToRel(1.5), pos + pinDir * degToRel(1.8))
    drawLine(pos - float2(0.0, degToRel(1.8)), pos - float2(0.0, degToRel(0.95)))

  def drawTargetDirectionCue()
    let targetDir = state.weaponTarget.hasRange ? state.weaponTarget.point - visual.pos : state.weaponTarget.los
    let localDir = fast_normalize(quat_mul_vec(math::quat(inverse(visualTm)), targetDir))
    let fpmLimits = getFpmLimits()
    if localDir.x > 0.0 && !is_out_of_ellipse(projectWorldDir(targetDir), fpmLimits.center, fpmLimits.radius)
      return
    let screenOffset = float2(-localDir.z, -localDir.y)
    let screenDir = length_sq(screenOffset) > 1e-8 ? fast_normalize(screenOffset) : float2(0.0, -1.0)
    let cueStart = degToRel(0.8)
    drawLine(screenDir * cueStart, screenDir * (cueStart + degToRel(2.0)))
    let angleDeg = roundi(acos(clamp(localDir.x, -1.0, 1.0)) * RAD_TO_DEG)
    setFontSizeMult()
    drawStrAnchored(float2(0.0, -degToRel(0.5)), "{angleDeg}", AnchorHorz.Center, AnchorVert.Bottom)

  def drawCcrpSteering() : bool
    if !state.hasWeaponTarget || state.secondaryWeapon == null || !fmw.props.hasCCRPForBombs
      return false
    let trigger = state.secondaryWeapon.trigger_no
    if trigger != int(WeaponTriggerType.BOMBS_TRIGGER) && trigger != int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER)
      return false
    var timeToRelease : float
    if !getTimeToRelease(timeToRelease)
      return false
    let targetDir = state.weaponTarget.hasRange ? state.weaponTarget.point - visual.pos : state.weaponTarget.los
    let targetInLadder = rotate(projectWorldDir(targetDir), -state.rollSin, state.rollCos)
    let center = rotate(float2(targetInLadder.x, state.fpmInLadder.y), state.rollSin, state.rollCos)
    var pos : float2
    clampHorizonPos(center, pos)

    let dropCueTime = 10.0
    let aslHalfHeight = degToRel(6.0)
    let barHalfWidth = 3.0 * fpmRadius()
    withRotation(pos, visual.euler.z) <| $()
      drawLine(pos - float2(0.0, aslHalfHeight), pos + float2(0.0, aslHalfHeight))
      if timeToRelease <= dropCueTime
        let cueY = pos.y - aslHalfHeight * saturate(timeToRelease / dropCueTime)
        drawLine(float2(pos.x - barHalfWidth, cueY), float2(pos.x + barHalfWidth, cueY))
    return true

  def drawGreatCircleSteeringCue()
    var steerpointPos : float3
    if !getDisplayedSpiPos(get_optic_aim(app.flightControlMode.ctrlMap), steerpointPos)
      return
    let track = visual.vel.xz
    let toSteerpoint = (steerpointPos - visual.pos).xz
    if length_sq(track) < 1e-6 || length_sq(toSteerpoint) < 1e-6
      return
    let steeringError = atan2(track.y * toSteerpoint.x - track.x * toSteerpoint.y, dot(track, toSteerpoint))
    let maxOffsetDeg = 6.0
    let offsetDeg = maxOffsetDeg * tanh(steeringError * RAD_TO_DEG / maxOffsetDeg)
    let errorInLadder = float2(state.fpmInLadder.x + degToRel(offsetDeg), state.fpmInLadder.y)
    var pos : float2
    clampHorizonPos(rotate(errorInLadder, state.rollSin, state.rollCos), pos, 50.0)

    let radius = mradToRel(3.0)
    let tailDir = float2(sin(steeringError), -cos(steeringError))
    withRotation(pos, visual.euler.z) <| $()
      drawCircle(pos, radius)
      drawLine(pos + tailDir * radius, pos + tailDir * (radius + mradToRel(12.0)))

  def getTimeToRelease(var out_time : float&) : bool
    let fcm = app.flightControlMode
    if !fcm.isBombReleasePointValid
      return false
    let isReleasePointAhead = dot(hero.unitTm[0].xz, (fcm.bombReleasePoint - hero.unitTm[3]).xz) > 0.0
    out_time = isReleasePointAhead ? fcm.timeBeforeBombRelease : 0.0
    return true

  def projectWorldDir(dir : float3) : float2
    return avionics::world_vec_to_hud(dir, visualTm, float2(VHUD_FOV_DEG * DEG_TO_RAD))

  def getAsecRadius() : float
    assume zone = state.launchZone
    let targetRange = zone.targetRange
    let noEscapeMid = 0.5 * (zone.rangeNoEscape + zone.rangeMin)
    let radiusMaxDeg = 2.5
    let radiusMinDeg = radiusMaxDeg * 12.0 / 56.0
    if !zone.isZoneValid || targetRange >= zone.rangeOpt || targetRange <= zone.rangeMin
      return degToRel(radiusMinDeg)
    var size = 1.0
    if targetRange >= zone.rangeCurrent
      size = zone.rangeOpt > zone.rangeCurrent ? (zone.rangeOpt - targetRange) / (zone.rangeOpt - zone.rangeCurrent) : 1.0
    elif targetRange < noEscapeMid
      size = safediv(targetRange - zone.rangeMin, noEscapeMid - zone.rangeMin)
    return degToRel(lerp(radiusMinDeg, radiusMaxDeg, saturate(size)))

  def drawSteeringCircles()
    assume zone = state.launchZone
    let radius = getAsecRadius()
    drawCircle(float2(0.0), radius)

    if length_sq(visual.vel) < 1e-6
      return
    let velDir = fast_normalize(visual.vel)
    let errorScreen = projectWorldDir(zone.optimalDir) - projectWorldDir(velDir)
    let steeringError = acos(clamp(dot(velDir, zone.optimalDir), -1.0, 1.0))
    var ascPos = float2(0.0)
    if length_sq(errorScreen) > 0.0
      ascPos = fast_normalize(errorScreen) * radius * safediv(steeringError, zone.steeringLimit)
    avionics::clamp_pos(ascPos, ascPos, getFpmLimits())
    drawCircle(ascPos, mradToRel(4.0))

  def drawNavigationData(first_baseline_left : float2; slash_x : float)
    setFontSizeMult()
    let rowPitch = getLineSpacing()
    let tacticalMap = get_tactical_map()
    if tacticalMap != null
      assume airMap = tacticalMap.mapProps[HUD_TYPE_AIRPLANE]
      let bullseye = 0.5 * (airMap.minCoord + airMap.maxCoord)
      let fromBullseye = visual.pos.xz - bullseye
      let bullseyeDistNm = min(roundi(length(fromBullseye) * metrToNavMile), 999)
      drawStrAnchored(first_baseline_left, fmt(":03d", bearing_deg(fromBullseye)), AnchorHorz.Left, AnchorVert.Bottom)
      drawStrAnchored(float2(slash_x, first_baseline_left.y), "{bullseyeDistNm}", AnchorHorz.Right, AnchorVert.Bottom)

    var spiPos : float3
    return if !getDisplayedSpiPos(get_optic_aim(app.flightControlMode.ctrlMap), spiPos)
    let nav = getSpiNavigation(spiPos, visual.pos, visual.vel)
    let secondRowLeft = first_baseline_left + float2(0.0, rowPitch)
    drawStrAnchored(secondRowLeft, "001", AnchorHorz.Left, AnchorVert.Bottom)
    drawStrAnchored(float2(slash_x, secondRowLeft.y), fmt(":03d", nav.bearingDeg), AnchorHorz.Right, AnchorVert.Bottom)
    drawStrAnchored(float2(slash_x, secondRowLeft.y), "/{fmt(":.1f", nav.distNm)}", AnchorHorz.Left, AnchorVert.Bottom)
    if nav.hasTimeTo
      drawStrAnchored(first_baseline_left + float2(0.0, 2.0 * rowPitch), format_hms(nav.secondsTo), AnchorHorz.Left, AnchorVert.Bottom)

  def drawAgTargetData(first_baseline_right : float2)
    if state.secondaryWeapon.trigger_no == int(WeaponTriggerType.AAM_TRIGGER) || !state.weaponTarget.hasRange
      return
    let nav = getSpiNavigation(state.weaponTarget.point, visual.pos, visual.vel)
    setFontSizeMult()
    let rowPitch = getLineSpacing()
    drawStrAnchored(first_baseline_right, "{fmt(":03d", nav.bearingDeg)}/{fmt(":4.1f", nav.distNm)}", AnchorHorz.Right, AnchorVert.Bottom)
    let timeToImpact = (*wc |> getLastGuidedWeaponHitTime(state.secondaryWeapon.trigger_no)) - float(app.usefulTotalTime)
    let secondRowPos = first_baseline_right + float2(0.0, rowPitch)
    var timeToRelease : float
    let hasTimeToRelease = getTimeToRelease(timeToRelease) && timeToRelease > 0.0
    if timeToImpact > 0.0
      drawStrAnchored(secondRowPos, format_short_hms(ceili(timeToImpact)), AnchorHorz.Right, AnchorVert.Bottom)
    elif hasTimeToRelease
      drawStrAnchored(secondRowPos, format_short_hms(ceili(timeToRelease)), AnchorHorz.Right, AnchorVert.Bottom)
    if !hasTimeToRelease
      return
    let now = get_local_time()
    let releaseSeconds = (now.x * 3600 + now.y * 60 + now.z + ceili(timeToRelease)) % (24 * 3600)
    drawStrAnchored(first_baseline_right + float2(0.0, 2.0 * rowPitch), format_hms(releaseSeconds), AnchorHorz.Right, AnchorVert.Bottom)

  def drawWeaponData(first_baseline_left : float2; type_left : float)
    var mode = masterMode == avionics::MasterMode.AA ? "A-A" : "A-S"
    var typeName = "PG23"
    var count = 0
    let weapon = state.secondaryWeapon
    if weapon == null
      assume weapons = wc.Weapons
      count = (weapons.countBullets(int(WeaponTriggerType.MACHINE_GUNS_TRIGGER)) +
        weapons.countBullets(int(WeaponTriggerType.CANNONS_TRIGGER)) +
        weapons.countBullets(int(WeaponTriggerType.ADDITIONAL_GUNS_TRIGGER)))
    else
      count = countSameWeaponBullets(weapon)
      typeName = getWeaponLabel(weapon)
      if weapon.trigger_no == int(WeaponTriggerType.AAM_TRIGGER)
        mode = "AA1"

    setFontSizeMult()
    let rowPitch = getLineSpacing()
    drawStrAnchored(float2(first_baseline_left.x, first_baseline_left.y - rowPitch), getReleaseStatus(count), AnchorHorz.Left, AnchorVert.Bottom)
    drawStrAnchored(first_baseline_left, mode, AnchorHorz.Left, AnchorVert.Bottom)
    let secondBaseline = first_baseline_left.y + rowPitch
    if !typeName.empty()
      drawStrAnchored(float2(type_left - getStringSize("0").x, secondBaseline), "{count}", AnchorHorz.Right, AnchorVert.Bottom)
      drawStrAnchored(float2(type_left, secondBaseline), typeName, AnchorHorz.Left, AnchorVert.Bottom)
    let armStatus = avionics::get_armed_status(fmw) ? "ARM" : "SAFE"
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    drawStrAnchored(float2(type_left, secondBaseline + rowPitch), armStatus, AnchorHorz.Left, AnchorVert.Bottom)
    setFontSizeMult()

  def getReleaseStatus(count : int) : string
    if state.isLaunching
      return "LNCH"
    if count == 0 || hero.cannotShoot || !avionics::get_armed_status(fmw)
      return "OFF"
    if state.secondaryWeapon != null && !isWeaponReleaseAllowed(state.secondaryWeapon)
      return "OFF"
    return "RDY"

  def isTriggerLaunching(trigger : int) : bool
    if trigger < 0
      return false
    let launchHoldTime = 5.0
    let currentTime = float(app.usefulTotalTime)
    var weapons = wc.Weapons.getWeaponsByTrigType(trigger)
    for weapon in weapons
      if weapon == null
        continue
      let launchAnimation = weapon.launchAnimation
      if launchAnimation != null && *launchAnimation |> isActive()
        return true
      if weapon.lastShotAtTime > 0.0 && currentTime - weapon.lastShotAtTime < launchHoldTime
        return true
    return false

  def isWeaponReleaseAllowed(weapon : Weapon const?) : bool
    let trigger = weapon.trigger_no
    var isBlocked = false
    var machLimit = VERY_BIG_NUMBER
    var verAccelLimit = VERY_BIG_NUMBER
    var gearLimit = float2(0.0, 1.0)
    var bayDoorLimit = float2(0.0, 1.0)
    var iasLimit = float2(-VERY_BIG_NUMBER, VERY_BIG_NUMBER)
    *wc |> getNextGunLimits(trigger, isBlocked, machLimit, verAccelLimit, gearLimit, bayDoorLimit, iasLimit)
    let gear = fmw.fm.appliedCT.gear
    if (isBlocked || fmw.fm.cache.Mach > machLimit || float(fmw.fm.localAccel.y) > verAccelLimit ||
        fmw.ias < iasLimit.x || fmw.ias > iasLimit.y || gear < gearLimit.x || gear > gearLimit.y)
      return false
    if trigger == int(WeaponTriggerType.BOMBS_TRIGGER) || trigger == int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER) || trigger == int(WeaponTriggerType.TORPEDOES_TRIGGER)
      let forward = hero.unitTm[0]
      let left = hero.unitTm[2]
      let roll = atan2(left.y, length(left.xz)) * RAD_TO_DEG
      let pitch = atan2(forward.y, length(forward.xz)) * RAD_TO_DEG
      let dropPitch = hero.unitTm[1].y < 0.0 ? -180.0 - pitch : pitch
      if !(*wc |> getBombingLimits(!weapon.isExternal) |> isDropAllowed(fmw.fm.input.currentAlt, dropPitch, roll, false))
        return false
    let lock = *wc |> getGuidanceLock(trigger)
    if lock == null || weapon.prop.shellProps == null || weapon.prop.shellProps.operated
      return true
    let result = lock.output.result
    return result == GuidanceLockState.RESULT_TRACKING || result == GuidanceLockState.RESULT_LOCK_AFTER_LAUNCH

  def countSameWeaponBullets(weapon : Weapon const?) : int
    var count = 0
    var weapons = wc.Weapons.getWeaponsByTrigType(weapon.trigger_no)
    for w in weapons
      if w != null && isShellEqualsForWeapSelector(w.prop.shellProps, weapon.prop.shellProps)
        count += w.countBullets
    return count

  def getWeaponLabel(weapon : Weapon const?) : string
    let category = get_weapon_category(weapon.trigger_no)
    if category.empty()
      return category
    var variants : BaseShellProperties const? ['Z' - 'A' + 1]
    var variantCount = 0
    var variantIndex = -1
    for trigger in int(WeaponTriggerType.FIRST_SECONDARY_TRIGGER)..int(WeaponTriggerType.LAST_SECONDARY_TRIGGER) + 1
      if get_weapon_category(trigger) != category
        continue
      var weapons = wc.Weapons.getWeaponsByTrigType(trigger)
      for w in weapons
        if w == null || variantCount == length(variants)
          continue
        var isKnown = false
        for v in 0 .. variantCount
          isKnown ||= isShellEqualsForWeapSelector(variants[v], w.prop.shellProps)
        if isKnown
          continue
        if isShellEqualsForWeapSelector(w.prop.shellProps, weapon.prop.shellProps)
          variantIndex = variantCount
        variants[variantCount] = w.prop.shellProps
        variantCount++
    if variantCount < 2 || variantIndex < 0
      return category
    return "{category}-{to_char('A' + variantIndex)}"

  def mradToRel(mrad : float) : float
    return degToRel(0.001 * mrad * RAD_TO_DEG)

  def drawRollIndicator()
    let center = float2(0.0, degToRel(11.4))
    let radius = degToRel(4.5)
    let maxRollDeg = 30.0
    var sina, cosa : float
    let ticksOuter = radius - toRelY(lineWidthHdpx)
    for tickDeg in fixed_array(10.0, 20.0, maxRollDeg)
      let isEndTick = tickDeg == maxRollDeg
      let tickInner = ticksOuter - degToRel(isEndTick ? 0.32 : 0.2)
      for side in fixed_array(-1.0, 1.0)
        sincos(side * tickDeg * DEG_TO_RAD, sina, cosa)
        let dir = rotate(float2(0.0, 1.0), sina, cosa)
        drawLine(center + tickInner * dir, center + ticksOuter * dir)

    let pinHalfWidth = degToRel(0.09)
    let pinOuter = radius
    let pinLeftTop = center + float2(-pinHalfWidth, pinOuter - degToRel(0.45))
    let pinRightBottom = center + float2(pinHalfWidth, pinOuter)
    drawRoundedBox(pinLeftTop, pinRightBottom, float4(pinHalfWidth))

    let maxRoll = maxRollDeg * DEG_TO_RAD
    sincos(clamp(visual.euler.z, -maxRoll, maxRoll), sina, cosa)
    let triangleHalfWidth = degToRel(0.16)
    let triangleApexDist = radius + toRelY(lineWidthHdpx)
    let triangleBaseDist = triangleApexDist + degToRel(0.24)
    var triangle = fixed_array(
      float2(0.0, triangleApexDist),
      float2(-triangleHalfWidth, triangleBaseDist),
      float2(triangleHalfWidth, triangleBaseDist))
    drawClosedPolyLine(triangle.rotate(sina, cosa).translate(center).to_array())

  def drawVHudHeadingTape(pos : float2)
    let tapeSize = float2(degToRel(7.7), degToRel(0.32))
    let headingTicksPerSide = 4
    let heading = atan2_est(visualTm[0].x, visualTm[0].z)
    setFontSizeMult()
    let padding = float2(degToRel(0.18), degToRel(0.22))
    let boxBottom = pos.y - tapeSize.y - getFontDescent()
    let textPos = float2(pos.x, boxBottom - padding.y)
    let box = getStrBbox(textPos, "000", AnchorHorz.Center, AnchorVert.Bottom)
    drawHeadingTape(pos, tapeSize, headingTicksPerSide, heading, true)
    setErase(true)
    drawBBoxPadded(box, padding)
    setErase(false)
    drawBBoxPadded(box, padding)
    let headingDeg = (roundi(heading * RAD_TO_DEG) % 360 + 360) % 360
    drawStrAnchored(textPos, fmt(":03", headingDeg), AnchorHorz.Center, AnchorVert.Bottom)
    drawLine(float2(pos.x, boxBottom), float2(pos.x, pos.y))

  def drawVHudAltitude(box_top_center : float2)
    assume data = state.flightData
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    let padding = getValueBoxPadding()
    let box = getValueBox(box_top_center, "00000")
    let textRightBottom = toRelPos(box.rightBottom)
    let altitudePerRevolution = 1000.0
    if drawValueFrame(box, padding, data.altitude / altitudePerRevolution)
      let verticalSpeedPerRevolution = 6000.0
      drawFrameVerticalSpeed(box, padding, data.verticalSpeed / verticalSpeedPerRevolution)
    drawAltitude(textRightBottom, min(quantizeBaroAltitude(data.altitude), avionics::get_max_value(5)))
    setFontSizeMult()

    let maxVerticalSpeed = avionics::get_max_value(4)
    let verticalSpeed = clamp(avionics::quantize(data.verticalSpeed, fixed_array((FLT_MAX, 10.0))), -maxVerticalSpeed, maxVerticalSpeed)
    let verticalSpeedPos = float2(textRightBottom.x, getFirstRowTop(textRightBottom.y, padding.y))
    drawStrAnchored(verticalSpeedPos, "{verticalSpeed}", AnchorHorz.Right, AnchorVert.Top)

    let verticalSpeedCenterY = verticalSpeedPos.y + 0.5 * getStringSize("0").y
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    let radarAltitudeCenterY = verticalSpeedCenterY + degToRel(0.95)
    let radarAltitudeRight = textRightBottom.x + padding.x + degToRel(0.5)
    let radarAltitudeBaseline = float2(radarAltitudeRight, radarAltitudeCenterY + 0.5 * getStringSize("0").y)
    let radarAltitudeLabelRight = radarAltitudeBaseline.x - getStringSize("00000").x
    if data.radarAltitude <= 30000.0 && abs(data.roll) <= 50.0 && abs(data.pitch) <= 40.0
      drawAltitude(radarAltitudeBaseline, min(avionics::quantize(data.radarAltitude, fixed_array((200.0, 1.0), (FLT_MAX, 10.0))), avionics::get_max_value(5)))
    setFontSizeMult()
    setCaretPosition(float2(radarAltitudeLabelRight - getStringSize("R").x, radarAltitudeBaseline.y))
    printStr("R")

  def getValueBoxPadding() : float2
    return float2(degToRel(0.30), degToRel(0.28))

  def getValueBox(box_top_center : float2; digits : string) : BBox2
    let textTopCenter = box_top_center + float2(0.0, getValueBoxPadding().y)
    return getStrBbox(textTopCenter, digits, AnchorHorz.Center, AnchorVert.Top)

  def drawValueFrame(box : BBox2; padding : float2; pin_revolutions : float) : bool
    if fmw.fm.input.GearControl < 0.5
      drawBBoxPadded(box, padding)
      return false
    let center = getFrameCenter(box)
    let radius = getFrameRadius(box, padding)
    let dotCount = 10
    let prevFillColor = fillColor
    setFillColor(color)
    var sina, cosa : float
    for i in range(dotCount)
      sincos(1.5 * PI + float(i) * 2.0 * PI / float(dotCount), sina, cosa)
      drawCircle(center + radius * float2(cosa, sina), getFrameDotRadius())
    setFillColor(prevFillColor)
    let pinTip = radius - getFrameDotClearance()
    drawFramePin(center, pinTip - 0.2 * radius, pinTip, pin_revolutions)
    return true

  def drawFrameVerticalSpeed(box : BBox2; padding : float2; revolutions : float)
    let center = getFrameCenter(box)
    let radius = getFrameRadius(box, padding)
    let outsideDots = radius + getFrameDotClearance()
    let zeroRevolutions = 0.75
    drawFramePin(center, outsideDots, outsideDots + 0.2 * radius, zeroRevolutions)
    let currentRevolution = revolutions - float(trunci(revolutions))
    let sectorStart = 2.0 * PI * (zeroRevolutions - 0.25)
    let sectorEnd = sectorStart + 2.0 * PI * currentRevolution
    drawSector(center, float2(outsideDots), float2(min(sectorStart, sectorEnd), max(sectorStart, sectorEnd)))

  def getFrameCenter(box : BBox2) : float2
    return toRelPos(0.5 * (box.leftTop + box.rightBottom))

  def getFrameRadius(box : BBox2; padding : float2) : float
    return 0.5 * toRelX(box.rightBottom.x - box.leftTop.x) + padding.x

  def getFrameDotRadius() : float
    return 0.5 * toRelY(lineWidthHdpx)

  def getFrameDotClearance() : float
    return getFrameDotRadius() + 2.0 * toRelY(lineWidthHdpx)

  def drawFramePin(center : float2; from_radius : float; to_radius : float; revolutions : float)
    var sina, cosa : float
    sincos(1.5 * PI + 2.0 * PI * revolutions, sina, cosa)
    let dir = float2(cosa, sina)
    drawLine(center + from_radius * dir, center + to_radius * dir)

  def getFirstRowTop(box_text_bottom : float; box_padding_y : float) : float
    let rowsGapDeg = 1.65
    return box_text_bottom + box_padding_y + degToRel(rowsGapDeg)

  def drawFlightData(box_top_center : float2)
    assume data = state.flightData
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    let padding = getValueBoxPadding()
    let box = getValueBox(box_top_center, "0000")
    let textRightBottom = toRelPos(box.rightBottom)
    let iasPerRevolution = 100.0
    drawValueFrame(box, padding, data.ias / iasPerRevolution)
    drawStrAnchored(textRightBottom, "{min(roundi(data.ias), avionics::get_max_value(4))}", AnchorHorz.Right, AnchorVert.Bottom)
    setFontSizeMult()

    let digitSize = getStringSize("0")
    let valueRight = textRightBottom.x + padding.x
    let labelCenter = valueRight - 5.8 * digitSize.x
    let rows = fixed_array(
      ("GS", 1.0, "{roundi(data.groundSpeed)}", 0.0),
      ("M", 1.0, fmt(":.2f", data.mach), -0.7),
      ("G", 1.0, fmt(":.1f", data.load), -0.25),
      ("α", SMALL_FONT_SIZE_MULT, fmt(":.1f", data.aoa), -0.55),
      ("", 1.0, fmt(":.1f", data.peakLoad), -1.55))
    let rowPitch = getLineSpacing()
    var baselineY = getFirstRowTop(textRightBottom.y, padding.y) + digitSize.y
    for row in rows
      let rowValueRight = valueRight + row._3 * digitSize.x
      drawLabelValueRow(baselineY, labelCenter, row._0, row._1, rowValueRight, row._2)
      baselineY += rowPitch

  def drawLabelValueRow(baseline_y : float; label_center : float; label_text : string; label_font_mult : float; value_right : float; value : string)
    setFontSizeMult(label_font_mult)
    drawStrAnchored(float2(label_center, baseline_y), label_text, AnchorHorz.Center, AnchorVert.Bottom)
    setFontSizeMult()
    drawStrAnchored(float2(value_right, baseline_y), value, AnchorHorz.Right, AnchorVert.Bottom)

  def getClampedFpm(var is_clamped : bool&) : avionics::FlightPathMarker
    let hudFovRad = float2(VHUD_FOV_DEG * DEG_TO_RAD)
    var fpm <- avionics::get_flight_path_marker(visual.vel) <| $(world_vec : float3 const&; var screen_pos : float2&)
      screen_pos = avionics::world_vec_to_hud(world_vec, visualTm, hudFovRad)
      return true
    var limits = getFpmLimits()
    limits.radius -= float2(2.0) * fpmRadius()
    is_clamped = !avionics::clamp_pos(fpm.screenPos, fpm.screenPos, limits)
    return <- fpm

  def getFpmLimits() : avionics::LimitsEllipse
    return avionics::LimitsEllipse(center = VHUD_CFOV_OFFSET_DEG / VHUD_FOV_DEG, radius = float2(degToRel(13.2)))

  def fpmRadius() : float
    return mradToRel(5.0)

  def drawWaterline()
    let halfWidth = degToRel(0.6)
    let notchHalfWidth = degToRel(0.3)
    let notchDepth = degToRel(0.27)
    let rightHalf = fixed_array<float2>(
      float2(0.0, 0.0),
      float2(0.5 * notchHalfWidth, notchDepth),
      float2(notchHalfWidth, 0.0),
      float2(halfWidth, 0.0))
    drawPolyLine(rightHalf.to_array())
    drawPolyLine(rightHalf.to_array().inv_x())

  def drawFpm()
    assume fpm = state.flightPathMarker
    if !fpm.isScreenPosValid
      return
    let launchBlinksPerSec = 3.75
    if state.isLaunching && fract(launchBlinksPerSec * float(app.usefulTotalTime)) >= 0.5
      return
    let pos = fpm.screenPos
    let radius = fpmRadius()
    drawCircle(pos, radius)
    let right0 = float2(radius, 0.0)
    let right1 = float2(3.0 * radius, 0.0)
    let up0 = float2(0.0, radius)
    let up1 = float2(0.0, 1.75 * radius)
    drawLine(pos - right0, pos - right1)
    drawLine(pos + right0, pos + right1)
    drawLine(pos - up0, pos - up1)
    if state.isFpmClamped
      drawCross(pos, float2(2.4 * radius))

  def drawPitchLadder()
    assume euler = visual.euler
    let stepDeg = 5.0
    let stepRel = stepDeg / VHUD_FOV_DEG
    let stepsToVertical = 18
    let count = ceili(1.0 / stepRel)
    let tangage5deg = euler.y * RAD_TO_DEG / stepDeg
    let marksVertOffset = fract(tangage5deg) * stepRel

    for i in -count..count + 1
      let markTangage5deg = floori(tangage5deg) - i
      if markTangage5deg == 0
        continue
      let isBeyondVertical = abs(markTangage5deg) > stepsToVertical
      let rungTangage5deg = isBeyondVertical ? sign(markTangage5deg) * 2 * stepsToVertical - markTangage5deg : markTangage5deg
      let center = rotate(float2(state.fpmInLadder.x, marksVertOffset + float(i) * stepRel), state.rollSin, state.rollCos)
      let rungRotation = isBeyondVertical ? euler.z + PI : euler.z
      withRotation(center, rungRotation) <| $()
        drawPitchRung(center, rungTangage5deg * int(stepDeg))

  def clampHorizonPos(pos : float2; var out_pos : float2&; inset_mrad : float = 20.0) : bool
    var limits = getFpmLimits()
    limits.radius -= float2(mradToRel(inset_mrad))
    return avionics::clamp_pos(pos, out_pos, limits)

  def drawHorizon()
    assume euler = visual.euler
    let center = rotate(float2(state.fpmInLadder.x, euler.y * RAD_TO_DEG / VHUD_FOV_DEG), state.rollSin, state.rollCos)
    var pos : float2
    let isClamped = !clampHorizonPos(center, pos)

    let halfLength = mradToRel(175.0)
    let centerHalfLength = mradToRel(5.0)
    withRotation(pos, euler.z) <| $()
      if isClamped
        let dashesPerSide = 3
        let gapToDashRatio = 0.6
        let dashLength = (halfLength - centerHalfLength) / (float(dashesPerSide) * (1.0 + gapToDashRatio))
        let gapLength = gapToDashRatio * dashLength
        let dashesStart = float2(centerHalfLength + gapLength, 0.0)
        let dashesEnd = float2(halfLength, 0.0)
        drawLine(pos - float2(centerHalfLength, 0.0), pos + float2(centerHalfLength, 0.0))
        drawDashedLine(pos + dashesStart, pos + dashesEnd, dashLength, gapLength)
        drawDashedLine(pos - dashesStart, pos - dashesEnd, dashLength, gapLength)
      else
        let fpmHalfSpan = 3.0 * fpmRadius()
        let lineWidthRel = toRelX(lineWidthHdpx)
        let capsOverlap = lineWidthRel
        let clearance = lineWidthRel
        let gapHalfLength = fpmHalfSpan + capsOverlap + clearance
        drawLine(pos + float2(gapHalfLength, 0.0), pos + float2(halfLength, 0.0))
        drawLine(pos - float2(gapHalfLength, 0.0), pos - float2(halfLength, 0.0))

  def drawPitchRung(pos : float2; pitch_deg : int)
    if pitch_deg == 90
      drawZenithMarker(pos)
      return
    if pitch_deg == -90
      drawNadirMarker(pos)
      return
    let markStartX = degToRel(1.05)
    let markLength = degToRel(1.8)
    let dashWidth = degToRel(0.36)
    let serifHeight = degToRel(0.36)
    let labelGap = degToRel(0.15)
    let innerEnd = float2(markStartX, 0.0)

    var sinBend, cosBend : float
    sincos(0.4 * float(min(pitch_deg, 0)) * DEG_TO_RAD, sinBend, cosBend)
    let outerEnd = innerEnd + markLength * float2(cosBend, -sinBend)
    let str = "{pitch_deg}"
    if pitch_deg > 0
      let serif = float2(0.0, serifHeight)
      drawLine(pos + innerEnd, pos + outerEnd)
      drawLine(pos + inv_x(innerEnd), pos + inv_x(outerEnd))
      drawLine(pos + outerEnd, pos + outerEnd + serif)
      drawLine(pos + inv_x(outerEnd), pos + inv_x(outerEnd + serif))
      drawStrAnchored(pos + inv_x(outerEnd) + float2(labelGap), str, AnchorHorz.Left, AnchorVert.Top)
    else
      let serif = float2(0.0, -serifHeight)
      drawDashedLine(pos + innerEnd, pos + outerEnd, dashWidth, dashWidth)
      drawDashedLine(pos + inv_x(innerEnd), pos + inv_x(outerEnd), dashWidth, dashWidth)
      drawLine(pos + innerEnd, pos + innerEnd + serif)
      drawLine(pos + inv_x(innerEnd), pos + inv_x(innerEnd + serif))
      let digitWidth = getStringSize("0").x
      drawStrAnchored(pos + inv_x(outerEnd) + float2(digitWidth, -labelGap), str, AnchorHorz.Right, AnchorVert.Bottom)

  def drawZenithMarker(pos : float2)
    let halfSize = degToRel(0.3)
    let longSpike = degToRel(1.2)
    let shortSpike = degToRel(0.4)
    let spikeHalfWidth = degToRel(0.06)
    drawBox(pos - float2(halfSize), pos + float2(halfSize))
    for dir in fixed_array(float2(0.0, -1.0), float2(0.0, 1.0), float2(-1.0, 0.0), float2(1.0, 0.0))
      let length = dir.y > 0.0 ? longSpike : shortSpike
      let side = float2(-dir.y, dir.x) * spikeHalfWidth
      let base = pos + dir * halfSize
      let tip = base + dir * length
      drawLine(base + side, tip)
      drawLine(base - side, tip)

  def drawNadirMarker(pos : float2)
    let radius = degToRel(0.45)
    let stalkLength = degToRel(0.55)
    let hatchCount = 7
    drawCircle(pos, radius)
    drawLine(pos - float2(0.0, radius), pos - float2(0.0, radius + stalkLength))
    for i in range(hatchCount)
      let y = radius * (2.0 * float(i + 1) / float(hatchCount + 1) - 1.0)
      let halfWidth = sqrt(radius * radius - y * y)
      drawLine(pos + float2(-halfWidth, y), pos + float2(halfWidth, y))

[export]
def setup(props : Properties&; var prop_storage : PropStorage&)
  prop_storage.fontId = getInt(props, "fontId", 0)

[export]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; props : PropStorage&)
  new Component(ctx, rdata, rstate, props).draw()
