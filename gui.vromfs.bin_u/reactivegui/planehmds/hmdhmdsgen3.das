require darg
require DagorDataBlock
require DagorStdGuiRender
require DagorMath
require math
require Mission
require FlightModelWrap
require GuidanceLock
require hud
require RadarHud
require Sensors
require TargetDesignation
require Unit
require Weapon
require WTCamera
require WTVr

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common
require %rGui.utils.constants_common
require %rGui.planeHmds.ilsInHmd_common
require %rGui.planeIlses.ilsVHud_common
require %gameLibs.das.math.base

let
  DISPLAY_FOV_DEG = float2(40.0, 30.0) // Skaff, SAE 2010-01-2330, doi:10.4271/2010-01-2330
  DISPLAY_HALF_FOV_TAN = float2(tan(0.5 * DISPLAY_FOV_DEG.x * DEG_TO_RAD), tan(0.5 * DISPLAY_FOV_DEG.y * DEG_TO_RAD))
  DISPLAY_HALF_SIZE = 0.5 * float2(DISPLAY_HALF_FOV_TAN.x / DISPLAY_HALF_FOV_TAN.y, 1.0)
  PROJECTION_DIST = 1.0e6

struct PropStorage
  fontId : int
  flatscreenMagnification : float
  ilsInHmdPanel : IlsInHmdPanel

class Component : VHudBase
  ilsInHmdPanel : IlsInHmdPanel
  view : IlsInHmdView
  zoomMagnification : float
  isIlsInHmd : bool

  def Component(var gui_ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; props : PropStorage&)
    VHudBase`VHudBase(self, gui_ctx, rdata, rstate, props.fontId)
    if !isValid
      return
    let camera = app.flightControlMode.cameraControl.cur
    isValid = camera != null && camera.camtype == FlightCameraType.FLIGHT_CAMERA_TYPE_FPS && measureProjection(camera)
    if !isValid
      return
    ilsInHmdPanel = props.ilsInHmdPanel
    isIlsInHmd = ilsInHmdPanel.isConfigured && fmw.cockpit.hmdEnabled && fmw.cockpit.collimatorEnabled
    zoomMagnification = camera.viewData.fov / camera.minMaxFov.x
    let flatscreenScale = is_hmd_enabled() ? 1.0 : props.flatscreenMagnification / zoomMagnification
    let displayHeightAbs = 2.0 * DISPLAY_HALF_FOV_TAN.y * view.focalLengthAbs * flatscreenScale

    initScale(displayHeightAbs, DISPLAY_FOV_DEG.y)
  def private measureProjection(camera : IFlightCamera?) : bool
    view.viewItm = camera.viewData.itm
    view.heroTm = hero.unitTm
    view.eyeLocal = app.cameraPosInHeroCoordinates
    let cameraPos = get_camera_orig_pos()
    var offsetAbs : float2
    return false if !world_to_hmd_screen(cameraPos + PROJECTION_DIST * view.viewItm[2], view.centerAbs)
    let probeTan = 0.1 * DISPLAY_HALF_FOV_TAN.y
    return false if !world_to_hmd_screen(cameraPos + PROJECTION_DIST * (view.viewItm[2] + probeTan * view.viewItm[1]), offsetAbs)
    view.focalLengthAbs = length(offsetAbs - view.centerAbs) / probeTan
    return view.focalLengthAbs > 0.0

  def drawRadarStatus(pos : float2)
    return if get_radar_hud_is_emitting() || get_radar_hud_is_emitting2()
    setFontSizeMult()
    drawStrAnchored(pos, "NO RAD", AnchorHorz.Center, AnchorVert.Bottom)

  def drawFlightData(pos : float2; data : FlightData)
    setFontSizeMult(LARGE_FONT_SIZE_MULT)
    setTextAnchorHorz(AnchorHorz.Left)
    setCaretPosition(pos)
    printStrLn("{roundi(data.ias)}")
    setFontSizeMult()
    printStrLn("G {fmt(": .1f", data.load)}")
    printStrLn("\u03B1 {fmt(": .1f", data.aoa)}")

  def drawMissileBox(pos : float2; half_size : float; spoke_end_half_size : float)
    drawBox(pos - float2(half_size), pos + float2(half_size))
    for corner in fixed_array(float2(-1.0, -1.0), float2(1.0, -1.0), float2(1.0, 1.0), float2(-1.0, 1.0))
      drawLine(pos + corner * half_size, pos + corner * spoke_end_half_size)

  def drawDashedPolygon(verts : array<float2>; dash_count : int)
    let len = length(verts)
    for i0 in range(len)
      let from = verts[i0]
      let to = verts[(i0 + 1) % len]
      let dashLength = length(to - from) / float(2 * dash_count - 1)
      drawDashedLine(from, to, dashLength, dashLength)

  def drawTrackBox(pos : float2; half_size : float; is_dashed : bool)
    if !is_dashed
      drawBox(pos - float2(half_size), pos + float2(half_size))
      return
    drawDashedPolygon(fixed_array(
      pos + float2(-half_size, -half_size),
      pos + float2(half_size, -half_size),
      pos + float2(half_size, half_size),
      pos + float2(-half_size, half_size)).to_array(), 5)

  def drawTrackTriangle(pos : float2; half_size : float; is_dashed : bool)
    let verts <- fixed_array(
      pos + float2(0.0, -half_size),
      pos + float2(half_size, half_size),
      pos + float2(-half_size, half_size)).to_array()
    if is_dashed
      drawDashedPolygon(verts, 4)
    else
      drawClosedPolyLine(verts)

  def drawTrackCircle(pos : float2; radius : float; is_dashed : bool)
    if !is_dashed
      drawCircle(pos, radius)
      return
    let dashAngle = PI / 12.0
    drawDashedEllipse(pos, float2(radius), dashAngle, dashAngle, -0.5 * dashAngle)

  def drawTargetAltitude(left_center : float2; altitude : float)
    let altitudeFt = altitude * M_TO_FT
    let altitudeRounded = roundi(altitudeFt)
    if altitudeRounded < 1000
      drawStrAnchored(left_center, "{altitudeRounded}", AnchorHorz.Left, AnchorVert.Center)
      return
    let hundreds = min(roundi(altitudeFt / 100.0), avionics::get_max_value(3))
    let thousandsStr = "{hundreds / 10}"
    let thousandsSize = getStringSize(thousandsStr)
    drawStrAnchored(left_center, thousandsStr, AnchorHorz.Left, AnchorVert.Center)
    setFontSizeMult(SMALL_FONT_SIZE_MULT)
    let topRight = left_center + float2(thousandsSize.x, -0.5 * thousandsSize.y)
    drawStrAnchored(topRight, "{hundreds % 10}", AnchorHorz.Left, AnchorVert.Top)

  def drawSelectedTargetData(pos : float2; box_half_size : float; data : SelectedTargetData; is_ground_target : bool)
    let gap = degToRel(0.25)
    let offset = box_half_size + gap
    let machTenths = min(roundi(10.0 * data.mach), avionics::get_max_value(2))
    let distanceNm = min(roundi(data.distance * metrToNavMile), avionics::get_max_value(3))
    let aspectTensDeg = roundi(data.aspect * RAD_TO_DEG / 10.0)
    setFontSizeMult()
    if !is_ground_target
      drawStrAnchored(pos - float2(offset, 0.0), "{machTenths / 10}.{machTenths % 10}", AnchorHorz.Right, AnchorVert.Center)
    drawStrAnchored(pos - float2(0.0, offset), "{distanceNm}", AnchorHorz.Center, AnchorVert.Bottom)
    if is_ground_target
      if masterMode == avionics::MasterMode.AG
        let pinGap = degToRel(0.15)
        let pinLength = degToRel(0.45)
        let pinStart = pos + float2(0.0, box_half_size + pinGap)
        drawLine(pinStart, pinStart + float2(0.0, pinLength))
    else
      drawStrAnchored(pos + float2(0.0, offset), "{aspectTensDeg}{data.isRightAspect ? "R" : "L"}", AnchorHorz.Center, AnchorVert.Top)
    if !is_ground_target
      drawTargetAltitude(pos + float2(offset, 0.0), data.altitude)
    setFontSizeMult()

  def drawTracks()
    var tracks : FusedTrack[64]
    let count = collect_fused_tracks(*hero, tracks)
    let selectedId = get_mode_selected_target_id(*hero)
    var selectedData : SelectedTargetData
    let hasSelectedData = get_selected_target_data(*hero, selectedData)
    let horizonRoll = getHorizonRoll()
    let blinksPerSecond = 4.0
    let isBlinkVisible = fract(blinksPerSecond * float(get_total_time())) < 0.5
    withAngularScale(view.focalLengthAbs * DEG_TO_RAD) <| $()
      for i in range(count)
        let isSelected = tracks[i].objectId == selectedId
        let isMissile = tracks[i].trackClass == TrackClass.MISSILE
        let isClampable = isSelected || isMissile
        let isGroundTarget = tracks[i].trackClass == TrackClass.GROUND || tracks[i].trackClass == TrackClass.SURFACE
        let projected = project_dir_to_abs(view, tracks[i].dirGlob)
        if projected.z == 0.0 || (projected.z < 0.0 && !isClampable)
          continue
        let projectedRel = toRelPos(projected.xy)
        let outsideDisplayDist = 2.0
        let behindDir = length_sq(projectedRel) > 0.0 ? -normalize(projectedRel) : float2(0.0, 1.0)
        let unclampedPos = projected.z > 0.0 ? projectedRel : behindDir * outsideDisplayDist
        let halfSize = degToRel(isMissile ? (isSelected ? 0.625 : 0.42) : (isSelected ? 1.25 : 0.625))
        let outerHalfSize = isMissile ? 1.5 * halfSize : halfSize
        let selectedMargin = isSelected ? degToRel(1.0) : 0.0
        let markerLimits = avionics::LimitsEllipse(center = float2(0.0),
          radius = DISPLAY_HALF_SIZE - float2(sqrt(2.0) * outerHalfSize + selectedMargin))
        var pos = unclampedPos
        if isClampable && !avionics::clamp_pos(unclampedPos, pos, markerLimits) && !isBlinkVisible
          continue
        let hasDataToDraw = isSelected && hasSelectedData
        if isGroundTarget
          withRotation(pos, horizonRoll) <| $()
            drawTrackTriangle(pos, halfSize, masterMode == avionics::MasterMode.AA)
            if hasDataToDraw
              drawSelectedTargetData(pos, outerHalfSize, selectedData, true)
          continue
        if isMissile
          drawMissileBox(pos, halfSize, outerHalfSize)
        elif tracks[i].isAlly && tracks[i].trackClass == TrackClass.AIRCRAFT
          drawTrackCircle(pos, halfSize, masterMode == avionics::MasterMode.AG)
        elif isSelected || tracks[i].trackClass == TrackClass.AIRCRAFT
          drawTrackBox(pos, halfSize, masterMode == avionics::MasterMode.AG)
        if hasDataToDraw
          drawSelectedTargetData(pos, outerHalfSize, selectedData, false)

  def getHorizonRoll() : float
    return atan2(view.viewItm[0].y, view.viewItm[1].y)

  def drawSensorPointOfInterest()
    var spiPos : float3
    return if !getDisplayedSpiPos(get_optic_aim(app.flightControlMode.ctrlMap), spiPos)
    let projected = project_dir_to_abs(view, normalize(spiPos - view.viewItm[3]))
    return if projected.z == 0.0
    let projectedRel = toRelPos(projected.xy)
    let outsideDisplayDist = 2.0
    let behindDir = length_sq(projectedRel) > 0.0 ? -normalize(projectedRel) : float2(0.0, 1.0)
    let unclampedPos = projected.z > 0.0 ? projectedRel : behindDir * outsideDisplayDist
    withAngularScale(view.focalLengthAbs * DEG_TO_RAD) <| $()
      let halfSize = degToRel(0.23)
      let markerLimits = avionics::LimitsEllipse(center = float2(0.0),
        radius = DISPLAY_HALF_SIZE - float2(sqrt(2.0) * halfSize))
      var pos = unclampedPos
      let isClamped = !avionics::clamp_pos(unclampedPos, pos, markerLimits)
      withRotation(pos, getHorizonRoll()) <| $()
        drawBox(pos - float2(halfSize), pos + float2(halfSize))
        drawDot(pos)
        if isClamped
          drawCross(pos, float2(2.0 * halfSize))

  def getDesignationSourceType(lock : GuidanceLock?; trigger : int) : DesignationSourceType
    var sourceType = DesignationSourceType.DESIGNATION_SOURCE_TYPE_INVALID
    using() <| $(var pos : GuidancePosition#)
      fillHeroGuidancePosition(pos)
      using() <| $(var designation : GuidanceTargetDesignation#)
        designation.sourceType = DesignationSourceType.DESIGNATION_SOURCE_TYPE_INVALID
        *lock |> makeTargetDesignation(pos, hero.targetingSystem, trigger, designation)
        sourceType = designation.sourceType
    return sourceType

  def drawAamSeeker()
    let weapon = getNextSecondaryWeapon()
    if weapon == null || weapon.trigger_no != int(WeaponTriggerType.AAM_TRIGGER)
      return
    let lock = *hero.weap |> getGuidanceLock(weapon.trigger_no)
    if lock == null || !lock.output.hasFov
      return
    let result = lock.output.result
    let isLocked = result == GuidanceLockState.RESULT_TRACKING || result == GuidanceLockState.RESULT_LOCK_AFTER_LAUNCH
    if result != GuidanceLockState.RESULT_LOCKING && !isLocked
      return
    if getDesignationSourceType(lock, weapon.trigger_no) != DesignationSourceType.DESIGNATION_SOURCE_TYPE_HELMET
      return
    let projected = project_dir_to_abs(view, lock.output.dirNorm)
    if projected.z == 0.0
      return
    let projectedRel = toRelPos(projected.xy)
    let outsideDisplayDist = 2.0
    let behindDir = length_sq(projectedRel) > 0.0 ? -normalize(projectedRel) : float2(0.0, 1.0)
    let unclampedPos = projected.z > 0.0 ? projectedRel : behindDir * outsideDisplayDist
    let blinksPerSecond = 4.0
    if isLocked && fract(blinksPerSecond * float(get_total_time())) >= 0.5
      return
    withAngularScale(view.focalLengthAbs * DEG_TO_RAD) <| $()
      let halfSize = degToRel(0.5)
      let markerLimits = avionics::LimitsEllipse(center = float2(0.0),
        radius = DISPLAY_HALF_SIZE - float2(sqrt(2.0) * halfSize))
      var pos = unclampedPos
      let isClamped = !avionics::clamp_pos(unclampedPos, pos, markerLimits)
      drawClosedPolyLine(fixed_array(
        pos + float2(0.0, -halfSize),
        pos + float2(halfSize, 0.0),
        pos + float2(0.0, halfSize),
        pos + float2(-halfSize, 0.0)).to_array())
      if isClamped
        drawCross(pos, float2(2.0 * halfSize))

  def drawSpiNavigation(index_pos : float2; slash_x : float; time_left : float)
    var spiPos : float3
    return if !getDisplayedSpiPos(get_optic_aim(app.flightControlMode.ctrlMap), spiPos)
    let nav = getSpiNavigation(spiPos, hero.unitTm[3], hero.vel)
    setFontSizeMult()
    drawStrAnchored(index_pos, "0", AnchorHorz.Right, AnchorVert.Bottom)
    drawStrAnchored(float2(slash_x, index_pos.y), fmt(":03d", nav.bearingDeg), AnchorHorz.Right, AnchorVert.Bottom)
    drawStrAnchored(float2(slash_x, index_pos.y), "/{fmt(":5.1f", nav.distNm)}", AnchorHorz.Left, AnchorVert.Bottom)
    if nav.hasTimeTo
      drawStrAnchored(float2(time_left, index_pos.y + getLineSpacing()), format_hms(nav.secondsTo), AnchorHorz.Left, AnchorVert.Bottom)

  def draw()
    return if !isValid

    setViewport(-DISPLAY_HALF_SIZE, DISPLAY_HALF_SIZE)

    drawRadarStatus(/*pos*/ float2(0.035, -0.31))
    drawCrossReticle(/*pos*/ float2(0.0), /*outerSize*/ float2(0.0125), /*innerSize*/ float2(0.0))
    drawTracks()
    drawSensorPointOfInterest()
    drawAamSeeker()
    if !fmw.cockpit.hmdBlocked
      let headingTapePos = float2(0.0, -0.105)
      let hmdHeading = atan2_est(view.viewItm[2].x, view.viewItm[2].z)
      drawHeadingTape(headingTapePos, /*size*/ float2(0.2, 0.0125), /*count*/ 3, hmdHeading)
      drawArrowHead(headingTapePos, float2(0.0, -1.0), float2(0.012, 0.02))
      let data = getFlightData()
      drawFlightData(/*pos*/ float2(-0.33, 0.115), data)
      drawAltitude(/*pos*/ float2(0.43, 0.115), quantizeBaroAltitude(data.altitude))
      drawSpiNavigation(/*indexPos*/ float2(6.95, 10.45) / DISPLAY_FOV_DEG.y, /*slashX*/ 9.04 / DISPLAY_FOV_DEG.y, /*timeLeft*/ 5.82 / DISPLAY_FOV_DEG.y)
      var zone : LaunchZone
      if getWeaponLaunchZone(getNextSecondaryWeapon(), zone)
        drawLaunchZoneScale(float2(4.4, 3.0) / DISPLAY_FOV_DEG.y, 6.0 / DISPLAY_FOV_DEG.y, zone)
    if isIlsInHmd
      draw_ils_in_hmd(self, view, ilsInHmdPanel, VHUD_FOV_DEG)

    restoreViewport()

[export]
def setup(props : Properties&; var prop_storage : PropStorage&)
  prop_storage.fontId = getInt(props, "fontId", 0)
  prop_storage.flatscreenMagnification = getFloat(props, "flatscreenMagnification", 1.0)
  let panelBlk = getBlk(props, "ilsInHmdPanelBlk")
  if panelBlk != null
    prop_storage.ilsInHmdPanel.isConfigured = true
    prop_storage.ilsInHmdPanel.isDebugDrawn = panelBlk |> datablock_getBool("debug", false)
    prop_storage.ilsInHmdPanel.center = panelBlk |> datablock_getPoint3("pos", float3(0.0))
    prop_storage.ilsInHmdPanel.size = panelBlk |> datablock_getPoint2("size", float2(0.0))

[export]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; props : PropStorage&)
  new Component(ctx, rdata, rstate, props).draw()
