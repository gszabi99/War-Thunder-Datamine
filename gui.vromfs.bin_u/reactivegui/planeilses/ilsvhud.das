require app
require darg
require DagorMath
require DagorStdGuiRender
require math
require Plane

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common
require %rGui.utils.helpers_common
require %rGui.planeIlses.ilsVHud_common
require %gameLibs.das.math.base

struct PropStorage
  fontId : int

class Component : VHudBase
  visual : avionics::Visual
  visualTm : float3x4

  def Component(var gui_ctx : GuiContext&; rdata : ElemRenderData& const; rstate : darg::RenderState& const; props : PropStorage&)
    VHudBase`VHudBase(self, gui_ctx, rdata, rstate, props.fontId)
    if !isValid
      return

    visual = avionics::get_visual(app.usefulTotalTime, hero)
    make_tm(visual.quat, visualTm)
    initScale(canvasSize.y, VHUD_FOV_DEG)
  def draw()
    if !isValid
      return
    var isFpmClamped = false
    let fpm <- getClampedFpm(isFpmClamped)
    drawWaterline()
    drawFpm(fpm, isFpmClamped)
    var rollSin, rollCos : float
    sincos(visual.euler.z, rollSin, rollCos)
    let fpmInLadder = rotate(fpm.screenPos, -rollSin, rollCos)
    drawPitchLadder(fpmInLadder, rollSin, rollCos)
    drawHorizon(fpmInLadder, rollSin, rollCos)
    drawRollIndicator()
    let data = getFlightData()
    drawFlightData(float2(-8.1, 3.6) / VHUD_FOV_DEG, data)
    drawVHudAltitude(float2(8.1, 3.6) / VHUD_FOV_DEG, data)
    drawVHudHeadingTape(float2(0.0, degToRel(-4.7)))

  def degToRel(deg : float) : float
    return deg / VHUD_FOV_DEG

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

  def drawVHudAltitude(box_top_center : float2; data : FlightData)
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

  def drawFlightData(box_top_center : float2; data : FlightData)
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
    let rowPitch = 1.4 * digitSize.y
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

  def drawFpm(fpm : avionics::FlightPathMarker; is_clamped : bool)
    if !fpm.isScreenPosValid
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
    if is_clamped
      drawCross(pos, float2(2.4 * radius))

  def drawPitchLadder(fpm_in_ladder : float2; sina : float; cosa : float)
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
      let center = rotate(float2(fpm_in_ladder.x, marksVertOffset + float(i) * stepRel), sina, cosa)
      let rungRotation = isBeyondVertical ? euler.z + PI : euler.z
      withRotation(center, rungRotation) <| $()
        drawPitchRung(center, rungTangage5deg * int(stepDeg))

  def drawHorizon(fpm_in_ladder : float2; sina : float; cosa : float)
    assume euler = visual.euler
    let center = rotate(float2(fpm_in_ladder.x, euler.y * RAD_TO_DEG / VHUD_FOV_DEG), sina, cosa)
    var limits = getFpmLimits()
    limits.radius -= float2(mradToRel(20.0))
    var pos : float2
    let isClamped = !avionics::clamp_pos(center, pos, limits)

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
