require darg
require DagorDataBlock
require DagorStdGuiRender
require DagorMath
require math
require Mission
require FlightModelWrap
require hud
require RadarHud
require Sensors
require Unit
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
  isBlanked : bool

class Component : VHudBase
  ilsInHmdPanel : IlsInHmdPanel
  view : IlsInHmdView
  zoomMagnification : float
  isIlsInHmd : bool
  isBlanked : bool

  def Component(var gui_ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; props : PropStorage&)
    VHudBase`VHudBase(self, gui_ctx, rdata, rstate, props.fontId)
    if !isValid
      return
    let camera = app.flightControlMode.cameraControl.cur
    isValid = camera != null && measureProjection(camera)
    if !isValid
      return
    ilsInHmdPanel = props.ilsInHmdPanel
    isIlsInHmd = ilsInHmdPanel.isConfigured && fmw.cockpit.hmdEnabled && fmw.cockpit.collimatorEnabled
    isBlanked = isIlsInHmd && isLosBlanked(props.isBlanked)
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

  def getDisplayLimits() : avionics::LimitsEllipse
    let marginDeg = 1.0
    let halfFovRad = (0.5 * DISPLAY_FOV_DEG - float2(marginDeg)) * DEG_TO_RAD
    return avionics::LimitsEllipse(center = float2(0.0), radius = 0.5 * float2(tan(halfFovRad.x), tan(halfFovRad.y)) / DISPLAY_HALF_FOV_TAN.y)

  def isLosBlanked(was_blanked : bool) : bool
    let halfFovDeg = float2(12.0)
    let hysteresisDeg = was_blanked ? 1.0 : 0.0
    return is_los_in_ellipse(view, VHUD_CFOV_OFFSET_DEG, halfFovDeg + float2(hysteresisDeg))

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

  def drawGroundTriangle(pos : float2; half_size : float)
    let apex = pos + float2(0.0, -half_size)
    let baseLeft = pos + float2(-half_size, half_size)
    let baseRight = pos + float2(half_size, half_size)
    drawLine(apex, baseRight)
    drawLine(baseRight, baseLeft)
    drawLine(baseLeft, apex)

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
    drawStrAnchored(pos + float2(0.0, offset), "{aspectTensDeg}{data.isRightAspect ? "R" : "L"}", AnchorHorz.Center, AnchorVert.Top)
    if !is_ground_target
      drawTargetAltitude(pos + float2(offset, 0.0), data.altitude)
    setFontSizeMult()

  def drawTracks()
    var tracks : FusedTrack[64]
    let count = collect_fused_tracks(*hero, tracks)
    let selectedId = hero.sensors |> getSelectedTargetOfInterestId(ALL_TARGET_SIGNATURE_FLAGS)
    var selectedData : SelectedTargetData
    let hasSelectedData = get_selected_target_data(*hero, selectedData)
    let horizonRoll = atan2(view.viewItm[0].y, view.viewItm[1].y)
    let blinksPerSecond = 4.0
    let isBlinkVisible = fract(blinksPerSecond * float(get_total_time())) < 0.5
    let displayLimits = getDisplayLimits()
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
        let markerLimits = avionics::LimitsEllipse(center = displayLimits.center,
          radius = displayLimits.radius - float2(sqrt(2.0) * outerHalfSize))
        var pos = unclampedPos
        if isClampable && !avionics::clamp_pos(unclampedPos, pos, markerLimits) && !isBlinkVisible
          continue
        let hasDataToDraw = isSelected && hasSelectedData
        if isGroundTarget
          withRotation(pos, horizonRoll) <| $()
            drawGroundTriangle(pos, halfSize)
            if hasDataToDraw
              drawSelectedTargetData(pos, outerHalfSize, selectedData, true)
          continue
        if isMissile
          drawMissileBox(pos, halfSize, outerHalfSize)
        elif isSelected || tracks[i].trackClass == TrackClass.AIRCRAFT
          drawBox(pos - float2(halfSize), pos + float2(halfSize))
        if hasDataToDraw
          drawSelectedTargetData(pos, outerHalfSize, selectedData, false)

  def draw()
    return if !isValid

    setViewport(-DISPLAY_HALF_SIZE, DISPLAY_HALF_SIZE)

    drawRadarStatus(/*pos*/ float2(0.035, -0.31))
    drawCrossReticle(/*pos*/ float2(0.0), /*outerSize*/ float2(0.0125), /*innerSize*/ float2(0.0))
    drawTracks()
    if !isBlanked
      let headingTapePos = float2(0.0, -0.105)
      let hmdHeading = atan2_est(view.viewItm[2].x, view.viewItm[2].z)
      drawHeadingTape(headingTapePos, /*size*/ float2(0.2, 0.0125), /*count*/ 3, hmdHeading)
      drawArrowHead(headingTapePos, float2(0.0, -1.0), float2(0.012, 0.02))
      let data = getFlightData()
      drawFlightData(/*pos*/ float2(-0.33, 0.115), data)
      drawAltitude(/*pos*/ float2(0.43, 0.115), quantizeBaroAltitude(data.altitude))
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
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; var props : PropStorage&)
  var component = new Component(ctx, rdata, rstate, props)
  component.draw()
  props.isBlanked = component.isBlanked
