module ilsVHud_common

require app
require darg
require DagorStdGuiRender
require FlightModelWrap
require HeroManager
require math
require Plane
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

class VHudBase : Canvas
  isValid : bool
  app : AcesApp?
  hero : Unit?
  fmw : FlightModelWrap?
  defaultFontSize : float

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
    let absPerDeg = abs_height / fov_deg
    let lineWidthDeg = 0.06
    setLineWidthHdpx(max(1.0, lineWidthDeg * absPerDeg * fmw.cockpit.ilsLineWidthScale))
    let fontSizeDeg = 0.70
    defaultFontSize = fontSizeDeg * absPerDeg
    setFontSizeMult()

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
