require darg
require DagorDataBlock
require DagorStdGuiRender
require DagorMath
require math
require FlightModelWrap
require hud
require RadarHud
require Unit
require WTCamera
require WTVr

require %rGui.utils.canvas_common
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

  def draw()
    return if !isValid

    setViewport(-DISPLAY_HALF_SIZE, DISPLAY_HALF_SIZE)

    drawRadarStatus(/*pos*/ float2(0.035, -0.31))
    drawCrossReticle(/*pos*/ float2(0.0), /*outerSize*/ float2(0.0125), /*innerSize*/ float2(0.0))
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
