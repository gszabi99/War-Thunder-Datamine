require darg
require DagorStdGuiRender
require DagorMath
require math
require FlightModelWrap
require HeroManager
require Unit
require Sensors
require Weapon
require app
require hud
require RadarHud
require %rGui.utils.canvas_common
require %rGui.utils.constants_common
require %rGui.utils.helpers_common
require %rGui.planeHmds.hmdNstsi50_common
require DagorMathUtils
require strings
require GuidanceLock
require Plane
require FlightControl
require WTCamera
require Localization

let rangeScaleMaxDefault = 10.0

struct PropStorage
  fontId : int

class Component : Canvas
  isValid : bool = false
  unit : Unit? = null
  fmw : FlightModelWrap? = null

  heading : float = 0.0
  altitude : float = 0.0
  ias : float = 0.0
  mach : float = 0.0
  pitch : float = 0.0
  roll : float = 0.0

  hasTrackedTarget : bool = false
  trackedTargetVisible : bool = false
  trackedTargetAbsPos : float2
  trackedTargetDist : float = 0.0

  hasLockedTarget : bool = false
  lockedTargetAbsPos : float2
  isLockAfterLaunch : bool = false

  showLaunchZone : bool = false
  launchDistMin : float = 0.0
  launchDistMax : float = 0.0
  inLaunchZone : bool = false

  hasPointOfInterest : bool = false
  poiOnScreen : bool = false
  poiAbsPos : float2

  weaponName : string = ""

  rangeScaleMax : float = rangeScaleMaxDefault

  defaultFontSize : int = 18
  baseLineW : float = 2.0

  def Component(var guiCtx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; props : PropStorage&)
    Canvas`Canvas(self, guiCtx, rdata, rstate)

    unit = get_watched_not_delayed_hero()
    fmw = as_fmw(unit)
    return if fmw == null || fmw.cockpit == null

    heading = norm_ang_deg((dir_to_angles(unit.unitTm[0]).x + PI * 0.5) * radToDeg)
    altitude = unit.unitTm[3].y - get_app().currentScene.waterLevel
    ias = fmw.ias * MPS_TO_KPH
    mach = fmw.fm.cache.Mach
    pitch = fmw.tangage
    roll = fmw.roll

    let radarDistMaxKm = get_radar_hud_distance_max()

    using() <| $(var target : TargetOfInterest#)
      if unit.sensors.getSelectedTargetOfInterest(unit.detector, target)
        hasTrackedTarget = true
        trackedTargetDist = target.distance
        let pos = target.from + target.dirNorm * target.distance
        var hmdPos : float2
        if world_to_hmd_screen(pos, hmdPos)
          trackedTargetVisible = true
          trackedTargetAbsPos = hmdPos

    if !hasTrackedTarget
      let radarDistRel = get_radar_hud_target_distance()
      if radarDistRel > 0.0 && radarDistMaxKm > 0.0
        hasTrackedTarget = true
        trackedTargetDist = radarDistRel * radarDistMaxKm * 1000.0

    let aamLockState = get_aam_guidance_lock_state()
    let guidanceType = get_cur_weapon_guidance_type()
    let lockOk = aamLockState == GuidanceLockState.RESULT_TRACKING || aamLockState == GuidanceLockState.RESULT_LOCK_AFTER_LAUNCH
    let guidanceOk = guidanceType == GuidanceType.TYPE_OPTICAL || guidanceType == GuidanceType.TYPE_SARH || guidanceType == GuidanceType.TYPE_ARH
    if lockOk && guidanceOk
      hasLockedTarget = get_hmd_aam_tracker_visible()
      lockedTargetAbsPos = hasLockedTarget ? get_hmd_aam_tracker_pos() : trackedTargetAbsPos
      isLockAfterLaunch = aamLockState == GuidanceLockState.RESULT_LOCK_AFTER_LAUNCH

    var poiWorldPos : float3
    if get_point_of_interest(poiWorldPos)
      let camDir = get_camera_orig_dir()
      let camPos = get_camera_orig_pos()
      if dot(camDir, normalize(poiWorldPos - camPos)) > 0.0
        hasPointOfInterest = true
        var hmdPos : float2
        if world_to_hmd_screen(poiWorldPos, hmdPos)
          poiOnScreen = true
          poiAbsPos = hmdPos

    let hudWpnName = get_hud_cur_weapon_name()
    if hudWpnName != ""
      weaponName = loc(hudWpnName)

    rangeScaleMax = radarDistMaxKm > 0.0 ? radarDistMaxKm : rangeScaleMaxDefault

    showLaunchZone = hasTrackedTarget && get_radar_hud_aam_launch_zone_visible()
    if showLaunchZone
      launchDistMin = get_radar_hud_aam_launch_zone_dist_min() * rangeScaleMax * 1000.0
      launchDistMax = get_radar_hud_aam_launch_zone_dist_max() * rangeScaleMax * 1000.0
      if launchDistMin > 0.0 && launchDistMax > 0.0
        inLaunchZone = trackedTargetDist >= launchDistMin && trackedTargetDist <= launchDistMax

    let baseCol = *fmw.cockpit |> getPageColor(MfdPageType.MFD_PLANE_ILS)
    let dimCol = E3DCOLOR(Color4(float4(Color4(baseCol)) * 0.5))
    setColor(dimCol)
    baseLineW = max(floor(3.0 * fmw.cockpit.ilsLineWidthScale), 2.0)
    setLineWidth(baseLineW)
    setFont(props.fontId)
    setScale(float2(canvasSize.y))
    defaultFontSize = floori(20.0 * float(rdata.size.y) / 1080.0)
    setFontSize(defaultFontSize)
    isValid = true

  def drawHeadingTape()
    let tapeY = -0.28
    let tapeHalfW = 0.20
    let tapeH = 0.05
    let tickH = 0.012
    let bigTickH = 0.018
    let smallTickH = 0.006
    let degPerUnit = 5.0
    let visibleRange = 20.0
    let pixPerDeg = tapeHalfW / visibleRange
    let lineY = tapeY + tickH + 0.002
    setViewport(float2(-tapeHalfW, tapeY - tapeH), float2(tapeHalfW, tapeY + tapeH))
    drawLine(float2(-tapeHalfW, lineY), float2(tapeHalfW, lineY))
    drawLine(float2(0.0, lineY - bigTickH), float2(0.0, lineY + bigTickH))
    let hdg = heading
    let startDeg = float(floori(hdg / degPerUnit)) * degPerUnit - visibleRange
    let endDeg = hdg + visibleRange
    var deg = startDeg
    while deg <= endDeg
      let normDeg = norm_ang_deg(deg)
      let offsetX = (deg - hdg) * pixPerDeg
      let hdgI = roundi(normDeg)
      let isMajor = (hdgI % 30) == 0
      let isMid = (hdgI % 10) == 0
      if isMajor
        drawLine(float2(offsetX, lineY - tickH), float2(offsetX, lineY))
        var hdgText = ""
        if hdgI == 0
          hdgText = "N"
        elif hdgI == 90
          hdgText = "E"
        elif hdgI == 180
          hdgText = "S"
        elif hdgI == 270
          hdgText = "W"
        else
          hdgText = "{hdgI / 10}"
        drawStrAnchored(float2(offsetX, lineY - tickH - 0.005), hdgText, AnchorHorz.Center, AnchorVert.Bottom)
      elif isMid
        drawLine(float2(offsetX, lineY - tickH * 0.6), float2(offsetX, lineY))
        let hdgLabel = "{hdgI / 10}"
        setFontSize(floori(float(defaultFontSize) * 0.85))
        drawStrAnchored(float2(offsetX, lineY - tickH * 0.6 - 0.003), hdgLabel, AnchorHorz.Center, AnchorVert.Bottom)
        setFontSize(defaultFontSize)
      else
        drawLine(float2(offsetX, lineY - smallTickH), float2(offsetX, lineY))
      deg += degPerUnit
    restoreViewport()

  def drawSpeed()
    drawStrAnchored(float2(-0.25, -0.28), "{roundi(ias)}", AnchorHorz.Right, AnchorVert.Center)

  def drawMach()
    setFontSize(floori(float(defaultFontSize) * 0.85))
    drawStrAnchored(float2(-0.25, -0.25), "{fmt(":.2f", mach)}M", AnchorHorz.Right, AnchorVert.Center)
    setFontSize(defaultFontSize)

  def drawAltitude()
    drawStrAnchored(float2(0.25, -0.27), "{roundi(altitude)}", AnchorHorz.Left, AnchorVert.Center)

  def drawAircraftSymbol()
    let ri = 0.10
    let ro = 0.125
    let rm = 0.112
    drawLine(float2(-ro, 0.0), float2(-ri, 0.0))
    drawLine(float2(ro, 0.0), float2(ri, 0.0))
    let c15 = cos(15.0 * degToRad)
    let s15 = sin(15.0 * degToRad)
    drawLine(float2(-c15 * ro, s15 * ro), float2(-c15 * rm, s15 * rm))
    drawLine(float2(c15 * ro, s15 * ro), float2(c15 * rm, s15 * rm))
    let c30 = cos(30.0 * degToRad)
    let s30 = sin(30.0 * degToRad)
    drawLine(float2(-c30 * ro, s30 * ro), float2(-c30 * ri, s30 * ri))
    drawLine(float2(c30 * ro, s30 * ro), float2(c30 * ri, s30 * ri))
    let c45 = cos(45.0 * degToRad)
    let s45 = sin(45.0 * degToRad)
    drawLine(float2(-c45 * ro, s45 * ro), float2(-c45 * rm, s45 * rm))
    drawLine(float2(c45 * ro, s45 * ro), float2(c45 * rm, s45 * rm))
    let c60 = cos(60.0 * degToRad)
    let s60 = sin(60.0 * degToRad)
    drawLine(float2(-c60 * ro, s60 * ro), float2(-c60 * ri, s60 * ri))
    drawLine(float2(c60 * ro, s60 * ro), float2(c60 * ri, s60 * ri))
    drawLine(float2(0.0, ro), float2(0.0, ri))
    let rollRad = roll * degToRad
    let ss = sin(rollRad)
    let sc = cos(rollRad)
    let s = 0.088
    let r0 = rotate(float2(-1.0 * s, 0.0), ss, sc)
    let r1 = rotate(float2(-0.6 * s, 0.0), ss, sc)
    let r2 = rotate(float2(-0.5 * s, 0.1 * s), ss, sc)
    let r3 = rotate(float2(-0.4 * s, 0.0), ss, sc)
    let r4 = rotate(float2(-0.2 * s, 0.0), ss, sc)
    let r5 = rotate(float2(0.2 * s, 0.0), ss, sc)
    let r6 = rotate(float2(0.4 * s, 0.0), ss, sc)
    let r7 = rotate(float2(0.5 * s, 0.1 * s), ss, sc)
    let r8 = rotate(float2(0.6 * s, 0.0), ss, sc)
    let r9 = rotate(float2(1.0 * s, 0.0), ss, sc)
    let rv_t = rotate(float2(0.0, -0.5 * s), ss, sc)
    let rv_b = rotate(float2(0.0, -0.05 * s), ss, sc)
    drawLine(rv_t, rv_b)
    drawLine(r0, r1)
    drawLine(r1, r2)
    drawLine(r2, r3)
    drawLine(r3, r4)
    drawLine(r5, r6)
    drawLine(r8, r7)
    drawLine(r7, r6)
    drawLine(r8, r9)

  def drawPitchScale()
    let scaleX = 0.25
    let lineLenLong = 0.05
    let lineLenShort = 0.025
    let stepDeg = 5.0
    let visibleRange = 25.0
    let pixPerDeg = 0.012
    let basePitch = pitch
    let startDeg = float(floori((basePitch - visibleRange) / stepDeg)) * stepDeg
    let endDeg = basePitch + visibleRange
    var deg = startDeg
    while deg <= endDeg
      let offsetY = -(deg - basePitch) * pixPerDeg
      if abs(offsetY) > 0.20
        deg += stepDeg
        continue
      let pitchVal = roundi(deg)
      let isMajor = (pitchVal % 10) == 0
      let lineLen = isMajor ? lineLenLong : lineLenShort
      let tickDir = pitchVal > 0 ? 0.008 : -0.008
      if pitchVal == 0
        drawLine(float2(scaleX - 0.01, offsetY), float2(scaleX + lineLenLong + 0.01, offsetY))
      elif pitchVal > 0
        drawDashedLine(float2(scaleX, offsetY), float2(scaleX + lineLen, offsetY), 0.006, 0.004)
        drawLine(float2(scaleX, offsetY), float2(scaleX, offsetY + tickDir))
      else
        drawLine(float2(scaleX, offsetY), float2(scaleX + lineLen, offsetY))
        drawLine(float2(scaleX, offsetY), float2(scaleX, offsetY + tickDir))
      if isMajor && pitchVal != 0
        setFontSize(floori(float(defaultFontSize) * 0.8))
        drawStrAnchored(float2(scaleX + lineLenLong + 0.008, offsetY), "{pitchVal}", AnchorHorz.Left, AnchorVert.Center)
        setFontSize(defaultFontSize)
      deg += stepDeg

  def drawRangeScale()
    let scaleX = -0.25
    let scaleTop = -0.20
    let scaleBot = 0.20
    let scaleH = scaleBot - scaleTop
    let tickLen = 0.018
    drawLine(float2(scaleX, scaleTop), float2(scaleX, scaleBot))
    drawLine(float2(scaleX - tickLen, scaleTop), float2(scaleX + tickLen, scaleTop))
    drawLine(float2(scaleX, scaleTop + scaleH * 0.2), float2(scaleX + tickLen, scaleTop + scaleH * 0.2))
    drawLine(float2(scaleX, scaleTop + scaleH * 0.4), float2(scaleX + tickLen, scaleTop + scaleH * 0.4))
    drawLine(float2(scaleX, scaleTop + scaleH * 0.6), float2(scaleX + tickLen, scaleTop + scaleH * 0.6))
    drawLine(float2(scaleX, scaleTop + scaleH * 0.8), float2(scaleX + tickLen, scaleTop + scaleH * 0.8))
    drawLine(float2(scaleX - tickLen, scaleBot), float2(scaleX + tickLen, scaleBot))
    drawStrAnchored(float2(scaleX - 0.015, scaleTop), "{roundi(rangeScaleMax)}", AnchorHorz.Right, AnchorVert.Center)
    drawStrAnchored(float2(scaleX - 0.015, scaleBot), "0", AnchorHorz.Right, AnchorVert.Center)
    if showLaunchZone && launchDistMax > 0.0
      let launchBarLen = tickLen + 0.025
      let minT = clamp(launchDistMin / (rangeScaleMax * 1000.0), 0.0, 1.0)
      let maxT = clamp(launchDistMax / (rangeScaleMax * 1000.0), 0.0, 1.0)
      let minY = scaleBot - minT * scaleH
      let maxY = scaleBot - maxT * scaleH
      setLineWidth(2.5)
      drawLine(float2(scaleX, maxY), float2(scaleX + launchBarLen, maxY))
      drawLine(float2(scaleX, minY), float2(scaleX + launchBarLen, minY))
      setLineWidth(baseLineW + 0.5)
    if !hasTrackedTarget
      return
    let distKm = trackedTargetDist * 0.001
    let relT = clamp(distKm / rangeScaleMax, 0.0, 1.0)
    let arrowY = scaleBot - relT * scaleH
    let arrowTip = scaleX + tickLen
    let arrowBack = arrowTip + 0.02
    let arrowTail = arrowTip + 0.05
    let arrowHH = 0.010
    drawLine(float2(arrowTip, arrowY), float2(arrowBack, arrowY - arrowHH))
    drawLine(float2(arrowTip, arrowY), float2(arrowBack, arrowY + arrowHH))
    drawLine(float2(arrowBack, arrowY - arrowHH), float2(arrowBack, arrowY - arrowHH * 0.5))
    drawLine(float2(arrowBack, arrowY - arrowHH * 0.5), float2(arrowTail, arrowY - arrowHH * 0.5))
    drawLine(float2(arrowBack, arrowY + arrowHH), float2(arrowBack, arrowY + arrowHH * 0.5))
    drawLine(float2(arrowBack, arrowY + arrowHH * 0.5), float2(arrowTail, arrowY + arrowHH * 0.5))

  def drawLaunchPermission()
    if !inLaunchZone && !hasLockedTarget
      return
    drawStrAnchored(float2(0.0, 0.14), "\xD0\x9F\xD0\xA0", AnchorHorz.Center, AnchorVert.Top)

  def drawTargetMark()
    if !trackedTargetVisible
      return
    let pos = hasLockedTarget ? toRelPos(lockedTargetAbsPos) : toRelPos(trackedTargetAbsPos)
    let szY = 0.017
    let szX = 0.01
    drawLine(float2(pos.x, pos.y - szY), float2(pos.x + szX, pos.y))
    drawLine(float2(pos.x + szX, pos.y), float2(pos.x, pos.y + szY))
    drawLine(float2(pos.x, pos.y + szY), float2(pos.x - szX, pos.y))
    drawLine(float2(pos.x - szX, pos.y), float2(pos.x, pos.y - szY))
    drawFilledPoly(to_array_move(fixed_array(
      float2(pos.x - 0.003, pos.y),
      float2(pos.x, pos.y - 0.003),
      float2(pos.x + 0.003, pos.y),
      float2(pos.x, pos.y + 0.003))))

  def drawLockedTargetMark()
    if !hasLockedTarget
      return
    let pos = toRelPos(lockedTargetAbsPos)
    let sz = 0.022
    let cr = sz * 0.85
    drawCircle(pos, cr)
    drawLine(float2(pos.x - sz, pos.y - sz), float2(pos.x, pos.y - sz))
    drawLine(float2(pos.x - sz, pos.y - sz), float2(pos.x - sz, pos.y))
    drawLine(float2(pos.x, pos.y - sz), float2(pos.x + sz, pos.y - sz))
    drawLine(float2(pos.x + sz, pos.y - sz), float2(pos.x + sz, pos.y))
    drawLine(float2(pos.x + sz, pos.y), float2(pos.x + sz, pos.y + sz))
    drawLine(float2(pos.x + sz, pos.y + sz), float2(pos.x, pos.y + sz))
    drawLine(float2(pos.x, pos.y + sz), float2(pos.x - sz, pos.y + sz))
    drawLine(float2(pos.x - sz, pos.y + sz), float2(pos.x - sz, pos.y))
    if isLockAfterLaunch
      let ci = cr * 0.707
      drawLine(float2(pos.x, pos.y), float2(pos.x - ci, pos.y - ci))
      drawLine(float2(pos.x, pos.y), float2(pos.x + ci, pos.y + ci))
      drawLine(float2(pos.x, pos.y), float2(pos.x + ci, pos.y - ci))
      drawLine(float2(pos.x, pos.y), float2(pos.x - ci, pos.y + ci))
    let dist = length(pos)
    let maxLineLen = 0.16
    let lineLen = clamp(dist - sz * 2.0, 0.0, maxLineLen)
    if lineLen > 0.005
      let dir = normalize(float2(0.0) - pos)
      let lineStart = pos + dir * sz
      let lineEnd = lineStart + dir * lineLen
      drawLine(lineStart, lineEnd)

  def drawPointOfInterest()
    if !hasPointOfInterest
      return
    if !poiOnScreen
      return
    let pos = toRelPos(poiAbsPos)
    let halfX = canvasSize.x * 0.5 / axesScale.x
    let halfY = canvasSize.y * 0.5 / axesScale.y
    let border = 0.15
    let innerX = halfX * (1.0 - border)
    let innerY = halfY * (1.0 - border)
    let isInner = abs(pos.x) < innerX && abs(pos.y) < innerY
    let sz = 0.020
    let leg = sz * 0.5
    let dirs = fixed_array(float2(-1.0, -1.0), float2(1.0, -1.0), float2(-1.0, 1.0), float2(1.0, 1.0))
    for dir in dirs
      let corner = pos + float2(dir.x * sz, dir.y * sz)
      drawLine(corner, corner + float2(dir.x * -leg, 0.0))
      drawLine(corner, corner + float2(0.0, dir.y * -leg))
    if isInner
      let dotSz = 0.003
      drawFilledPoly(to_array_move(fixed_array(
        float2(pos.x - dotSz, pos.y),
        float2(pos.x, pos.y - dotSz),
        float2(pos.x + dotSz, pos.y),
        float2(pos.x, pos.y + dotSz))))

  def drawWeaponType()
    if weaponName == ""
      return
    drawStrAnchored(float2(0.32, 0.25), weaponName, AnchorHorz.Left, AnchorVert.Center)

  def drawPitchDial()
    let cx = -0.22
    let cy = 0.28
    let cr = 0.05
    let tickO = cr + 0.006
    let tickI = cr + 0.001
    let tickOL = cr + 0.009
    drawCircle(float2(cx, cy), cr)
    drawLine(float2(cx, cy - tickOL), float2(cx, cy - tickI))
    drawLine(float2(cx, cy + tickOL), float2(cx, cy + tickI))
    drawLine(float2(cx - tickOL, cy), float2(cx - tickI, cy))
    drawLine(float2(cx + tickOL, cy), float2(cx + tickI, cy))
    for tickDeg in range(12)
      let a = float(tickDeg) * 30.0 * degToRad
      let ca = cos(a)
      let sa = sin(a)
      if tickDeg % 3 != 0
        drawLine(float2(cx + sa * tickI, cy - ca * tickI), float2(cx + sa * tickO, cy - ca * tickO))
    let pitchClamped = clamp(pitch, -90.0, 90.0)
    let needleAng = PI + pitchClamped * degToRad
    let arrowLen = cr * 0.85
    let arrowX = cx + cos(needleAng) * arrowLen
    let arrowY = cy + sin(needleAng) * arrowLen
    drawLine(float2(cx, cy), float2(arrowX, arrowY))
    let headLen = 0.008
    let headAng = 0.4
    let bx1 = arrowX - headLen * cos(needleAng - headAng)
    let by1 = arrowY - headLen * sin(needleAng - headAng)
    let bx2 = arrowX - headLen * cos(needleAng + headAng)
    let by2 = arrowY - headLen * sin(needleAng + headAng)
    drawLine(float2(arrowX, arrowY), float2(bx1, by1))
    drawLine(float2(arrowX, arrowY), float2(bx2, by2))

  def draw()
    return if !isValid
    pushLocalAxes(float2(0.0), float2(0.67, 0.67))
    setFullCanvasViewport()
    setLineWidth(baseLineW + 0.5)
    drawHeadingTape()
    drawSpeed()
    drawMach()
    drawAltitude()
    drawAircraftSymbol()
    drawPitchScale()
    drawRangeScale()
    drawLaunchPermission()
    drawWeaponType()
    drawPitchDial()
    drawTargetMark()
    drawLockedTargetMark()
    drawPointOfInterest()
    draw_das_tracks(self, *unit, float2(0.4))
    restoreViewport()
    popAxes()

[export]
def render(var guiCtx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; props : PropStorage&)
  new Component(guiCtx, rdata, rstate, props).draw()

[export]
def setup(props : Properties&; var propStorage : PropStorage&)
  propStorage.fontId = getInt(props, "fontId", 0)
