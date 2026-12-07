require %gameLibs.das.math
require %gameLibs.das.math.base
require %rGui.utils.canvas_common
require %rGui.utils.constants_common
require %rGui.utils.helpers_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require app
require DagorMath
require DagorStdGuiRender
require darg
require FlightModelWrap
require GamePhys
require HeroManager
require math
require Plane
require strings
require Unit

struct PropStorage
  fontId : int
  fontSize : int = 20
  spdDevImage : Picture?
  altDevImage : Picture?

let
  COLOR_BLACK  = E3DCOLOR(uint4(0, 0, 0, 255))
  COLOR_WHITE  = E3DCOLOR(uint4(255, 255, 255, 255))
  COLOR_SKY    = E3DCOLOR(uint4(0, 50, 200, 255))
  COLOR_GROUND = E3DCOLOR(uint4(255, 60, 0, 255))
  COLOR_YELLOW = E3DCOLOR(uint4(255, 200, 0, 255))
  COLOR_RED    = E3DCOLOR(uint4(220, 30, 30, 255))
  COLOR_TRI     = E3DCOLOR(uint4(0, 10, 200, 255))
  COLOR_TRI_GND   = E3DCOLOR(uint4(255, 20, 0, 255))
  COLOR_NULL      = E3DCOLOR(0x0)
  COLOR_GREEN = E3DCOLOR(uint4(55, 255, 55, 255))
  COLOR_CYAN  = E3DCOLOR(uint4(0, 217, 255, 255))

  BALL_R       = 0.22
  RING_R_IN    = 0.255
  RING_R_OUT   = 0.280

  CLIMB_CTR    = float2(RING_R_OUT - 0.255, 0.0)
  CLIMB_SZ     = float2(0.34, 0.34)
  CLIMB_ARC_TOP = PI * 1.25
  CLIMB_ARC_BOT = PI * 0.92
  VARIO_BAR_X  = -(RING_R_OUT + 0.16)

class Component : Canvas
  isValid      : bool             = false
  hero         : Unit?            = null
  fmw          : FlightModelWrap? = null
  app          : AcesApp?         = null
  pitchDeg     : float            = 0.0
  rollDeg      : float            = 0.0
  headingRad   : float            = 0.0
  iasMps       : float            = 0.0
  altM         : float            = 0.0
  aoaDeg       : float            = 0.0
  fontSize     : int              = 20
  spdDevImage  : Picture?         = null
  altDevImage  : Picture?         = null

  def Component(var guiCtx : GuiContext&; rdata : ElemRenderData& const;
                rstate : RenderState& const; var props : PropStorage&)
    Canvas`Canvas(self, guiCtx, rdata, rstate)
    hero = get_watched_not_delayed_hero()
    if hero == null
      return
    fmw = hero.as_fmw()
    if fmw == null
      return
    app = get_app()
    if app == null
      return
    isValid = true
    fontSize = props.fontSize
    pitchDeg = fmw.tangage
    rollDeg  = fmw.roll
    let fwd = hero.unitTm[0]
    headingRad = atan2(fwd.x, fwd.z)
    iasMps  = fmw.ias
    altM    = hero.unitTm[3].y - app.currentScene.waterLevel
    aoaDeg  = fmw.fm.aoa
    spdDevImage = props.spdDevImage
    altDevImage = props.altDevImage
    setColor(COLOR_WHITE)
    setLineWidth(1.0)
    setFont(props.fontId)
    setFontSize(fontSize)
    setOrigin(canvasPos + 0.5 * canvasSize)
    let side = min(canvasSize.x, canvasSize.y)
    setScale(float2(side))

  def drawBackground()
    setColor(COLOR_BLACK)
    setFillColor(COLOR_BLACK)
    drawBox(float2(-0.5, -0.5), float2(0.5, 0.5))

  def drawAviaHorizont()
    let horY = BALL_R * cvt_ex(pitchDeg, -30.0, 30.0, -1.0, 1.0)
    setViewport(float2(-BALL_R * 0.75, -BALL_R), float2(BALL_R * 0.75, BALL_R))
    setColor(COLOR_SKY)
    setFillColor(COLOR_SKY)
    drawBox(float2(-0.5, -0.5), float2(0.5, horY))
    setColor(COLOR_GROUND)
    setFillColor(COLOR_GROUND)
    drawBox(float2(-0.5, horY), float2(0.5, 0.5))
    setColor(COLOR_WHITE)
    setFillColor(COLOR_NULL)
    drawLine(float2(-BALL_R, horY), float2(BALL_R, horY))
    let triRatio = 0.3 / 2.1
    let upW = (horY + BALL_R) * triRatio
    let dnW = (BALL_R - horY) * triRatio
    setColor(COLOR_TRI)
    setFillColor(COLOR_TRI)
    var triUp = array<float2>()
    triUp |> push(float2(0.0,   horY))
    triUp |> push(float2(-upW,  -BALL_R))
    triUp |> push(float2(upW,  -BALL_R))
    drawFilledPolyOutlined(triUp)
    setColor(COLOR_TRI_GND)
    setFillColor(COLOR_TRI_GND)
    var triDn = array<float2>()
    triDn |> push(float2(0.0,   horY))
    triDn |> push(float2(-dnW,   BALL_R))
    triDn |> push(float2(dnW,   BALL_R))
    drawFilledPolyOutlined(triDn)
    setColor(COLOR_WHITE)
    setFillColor(COLOR_NULL)
    let pitchFontSize = int(float(fontSize) * 0.8)
    setFontSize(pitchFontSize)
    for i in range(-5, 7)
      let markVal = floori(pitchDeg / 5.0) * 5 + i * 5
      let markY = (pitchDeg - float(markVal)) * BALL_R / 30.0
      setColor(COLOR_WHITE)
      if markVal != 0
        if abs(markVal % 10) > 0
          drawLine(float2(-BALL_R * 0.12, markY), float2(BALL_R * 0.12, markY))
        else
          drawLine(float2(-BALL_R * 0.30, markY), float2(-BALL_R * 0.12, markY))
          drawLine(float2(BALL_R * 0.12, markY), float2(BALL_R * 0.30, markY))
        if abs(markVal % 10) == 0
          drawStrAnchored(float2(0.0, markY), "{abs(markVal)}", AnchorHorz.Center, AnchorVert.Center)
    setFontSize(fontSize)
    resetViewTm()
    let frameR = BALL_R
    let frameOuter = BALL_R * 1.5
    let arcN = 20
    setColor(COLOR_BLACK)
    setFillColor(COLOR_BLACK)
    var topHalf = array<float2>()
    topHalf |> push(float2(-frameOuter, frameOuter))
    topHalf |> push(float2(-frameOuter, 0.0))
    topHalf |> push(float2(-frameR, 0.0))
    for i in range(arcN + 1)
      let a = PI * float(i) / float(arcN)
      topHalf |> push(float2(-cos(a) * frameR, sin(a) * frameR))
    topHalf |> push(float2(frameR, 0.0))
    topHalf |> push(float2(frameOuter, 0.0))
    topHalf |> push(float2(frameOuter, frameOuter))
    drawFilledPoly(topHalf)
    var bottomHalf = array<float2>()
    bottomHalf |> push(float2(-frameOuter, -frameOuter))
    bottomHalf |> push(float2(-frameOuter, 0.0))
    bottomHalf |> push(float2(-frameR, 0.0))
    for i in range(arcN + 1)
      let a = -PI * float(i) / float(arcN)
      bottomHalf |> push(float2(-cos(a) * frameR, sin(a) * frameR))
    bottomHalf |> push(float2(frameR, 0.0))
    bottomHalf |> push(float2(frameOuter, 0.0))
    bottomHalf |> push(float2(frameOuter, -frameOuter))
    drawFilledPoly(bottomHalf)
    restoreViewport()
    setRotation(float2(0.0, 0.0), rollDeg * degToRad)
    setColor(COLOR_WHITE)
    setFillColor(COLOR_NULL)
    let cirR = 0.028
    let wingEnd = 0.195
    let wing = fixed_array(
      float2(-cirR,    0.0),
      float2(-0.027,   0.0),
      float2(-0.07,   0.033),
      float2(-0.1,   0.0),
      float2(-wingEnd, 0.0))
    let stab = fixed_array(
      float2(0.0, -cirR),
      float2(0.0, -0.11))
    setLineWidth(2.0)
    drawPolyLine(wing.to_array())
    drawPolyLine(wing.to_array().inv_x())
    drawPolyLine(stab.to_array())
    drawCircle(float2(0.0), cirR)
    setFillColor(COLOR_WHITE)
    drawCircle(float2(0.0), cirR * 0.15)
    setLineWidth(2.0)
    resetViewTm()
    setColor(COLOR_WHITE)
    setFillColor(COLOR_NULL)

  def drawCircleFrame()
    let n = 32
    let outerHw = 0.7
    var topH = array<float2>()
    var botH = array<float2>()
    topH |> push(float2(-outerHw, 0.0))
    topH |> push(float2(-outerHw, -outerHw))
    topH |> push(float2(outerHw, -outerHw))
    topH |> push(float2(outerHw, 0.0))
    botH |> push(float2(-outerHw, 0.0))
    botH |> push(float2(-outerHw, outerHw))
    botH |> push(float2(outerHw, outerHw))
    botH |> push(float2(outerHw, 0.0))
    for i in range(n + 1)
      let angle = PI * float(i) / float(n)
      var s, c : float
      sincos(angle, s, c)
      topH |> push(float2(RING_R_OUT * c, -RING_R_OUT * s))
      botH |> push(float2(RING_R_OUT * c,  RING_R_OUT * s))
    setColor(COLOR_BLACK)
    setFillColor(COLOR_BLACK)
    drawFilledPoly(topH)
    drawFilledPoly(botH)
    setColor(COLOR_WHITE)
    setFillColor(COLOR_NULL)
    drawCircle(float2(0.0), RING_R_OUT)

  def drawCompassRing()
    setFontSize(int(float(fontSize) * 0.90))
    var hrSin, hrCos : float
    sincos(-headingRad, hrSin, hrCos)
    let majorTickR = RING_R_IN + (RING_R_OUT - RING_R_IN) * 0.54
    let minorTickR = RING_R_IN + (RING_R_OUT - RING_R_IN) * 0.77
    for i in range(72)
      let angleDeg = float(i) * 5.0
      var s, c : float
      sincos(angleDeg * degToRad, s, c)
      let tickR = (i % 2 == 0) ? majorTickR : minorTickR
      let lxIn  =  s * tickR
      let lyIn  = -c * tickR
      let lxOut =  s * RING_R_OUT
      let lyOut = -c * RING_R_OUT
      drawLine(float2(lxIn  * hrCos - lyIn  * hrSin, lxIn  * hrSin + lyIn  * hrCos),
               float2(lxOut * hrCos - lyOut * hrSin, lxOut * hrSin + lyOut * hrCos))
      if i % 6 == 0
        let hdg = (int(angleDeg) + 360) % 360
        let lx = s * (RING_R_IN - 0.001)
        let ly = -c * (RING_R_IN - 0.001)
        drawStrAnchored(float2(lx * hrCos - ly * hrSin, lx * hrSin + ly * hrCos),
                        "{hdg / 10}", AnchorHorz.Center, AnchorVert.Center)
    setFontSize(fontSize)
    let ring1R = BALL_R * 1.0
    let ring2R = BALL_R * 1.05
    setLineWidth(2.5)
    drawCircle(float2(0.0), ring1R)
    setLineWidth(1.0)
    drawCircle(float2(0.0), ring2R)
    setLineWidth(2.0)
    setColor(COLOR_WHITE)
    setFillColor(COLOR_WHITE)
    let majLen = 0.0072
    let minLen = 0.0048
    let rectHW = 0.0024
    for i in range(7)
      let angDeg = 90.0 + float(i) * 30.0
      var s, c : float
      sincos(angDeg * degToRad, s, c)
      let r1 = ring1R
      let r2 = ring1R - 2.0 * majLen
      var rect = array<float2>()
      rect |> push(float2(s * r1 - c * rectHW, -c * r1 - s * rectHW))
      rect |> push(float2(s * r1 + c * rectHW, -c * r1 + s * rectHW))
      rect |> push(float2(s * r2 + c * rectHW, -c * r2 + s * rectHW))
      rect |> push(float2(s * r2 - c * rectHW, -c * r2 - s * rectHW))
      drawFilledPolyOutlined(rect)
    for i in range(6)
      let angDeg = 105.0 + float(i) * 30.0
      var s, c : float
      sincos(angDeg * degToRad, s, c)
      let r1 = ring1R
      let r2 = ring1R - 2.0 * minLen
      var rect = array<float2>()
      rect |> push(float2(s * r1 - c * rectHW, -c * r1 - s * rectHW))
      rect |> push(float2(s * r1 + c * rectHW, -c * r1 + s * rectHW))
      rect |> push(float2(s * r2 + c * rectHW, -c * r2 + s * rectHW))
      rect |> push(float2(s * r2 - c * rectHW, -c * r2 - s * rectHW))
      drawFilledPolyOutlined(rect)
    let triH  = 0.018
    let triW  = 0.011
    let triY  = -(RING_R_OUT + 0.007)
    var tri = array<float2>()
    tri |> push(float2(0.0, triY))
    tri |> push(float2(-triW, triY - triH))
    tri |> push(float2(triW, triY - triH))
    setColor(COLOR_WHITE)
    drawFilledPoly(tri)

  def drawHeadingBox()
    let hdgDeg = norm_ang(headingRad) * radToDeg
    let hdg = roundi(hdgDeg) % 360
    let str = fmt(":03d", hdg)
    let boxPos = float2(0.0, -RING_R_OUT - 0.04)
    let halfSz = getStringSize(str) * 0.5 + float2(0.022, 0.010)
    pushLocalAxes(boxPos, halfSz)
    setFillColor(COLOR_BLACK)
    drawBox(float2(-1.0), float2(1.0))
    setColor(COLOR_WHITE)
    setFillColor(COLOR_NULL)
    drawBox(float2(-1.0), float2(1.0))
    drawStrAnchored(float2(0.0), str, AnchorHorz.Center, AnchorVert.Center)
    popAxes()

  def drawClimbArc()
    let ctr = CLIMB_CTR
    let sz = CLIMB_SZ
    let minDeg = -10.0
    let maxDeg = 40.0
    let arcTop = CLIMB_ARC_TOP
    let arcBot = CLIMB_ARC_BOT
    let negSpan = PI - arcBot
    let posSpan = arcTop - PI
    setColor(COLOR_GREEN)
    drawSector(ctr, sz, float2(arcBot, arcTop))
    setFontSize(int(float(fontSize) * 0.7))
    for i in range(11)
      let deg = minDeg + float(i) * 5.0
      var angle = 0.0
      if deg <= 0.0
        angle = PI + deg * (negSpan / 10.0)
      else
        angle = PI + deg * (posSpan / 40.0)
      var sn, cs : float
      sincos(angle, sn, cs)
      let isMajor = int(abs(deg)) % 10 == 0
      let tickOuter = isMajor ? 1.08 : 1.04
      let outP = ctr + float2(cs * sz.x, sn * sz.y)
      let extP = ctr + float2(cs * sz.x * tickOuter, sn * sz.y * tickOuter)
      drawLine(outP, extP)
      if isMajor
        let lblPt = ctr + float2(cs * sz.x * 1.15, sn * sz.y * 1.15)
        drawStrAnchored(lblPt, "{int(deg)}", AnchorHorz.Center, AnchorVert.Center)
    setFontSize(fontSize)
    setColor(COLOR_RED)
    let redAngle = PI + 35.0 * (posSpan / 40.0)
    drawSector(ctr, sz + float2(0.002), float2(redAngle, arcTop))
    let clampedT = clamp(aoaDeg, minDeg, maxDeg)
    var ptrAngle = 0.0
    if clampedT <= 0.0
      ptrAngle = PI + clampedT * (negSpan / 10.0)
    else
      ptrAngle = PI + clampedT * (posSpan / 40.0)
    var pSn, pCs : float
    sincos(ptrAngle, pSn, pCs)
    setColor(COLOR_WHITE)
    setFillColor(COLOR_WHITE)
    let pOuter = ctr + float2(pCs * sz.x, pSn * sz.y)
    let pLen = 0.012
    let tX = -pSn
    let tY = pCs
    drawFilledPoly([pOuter,
                    pOuter - float2(pCs * pLen * 2.5 + tX * pLen, pSn * pLen * 2.5 + tY * pLen),
                    pOuter - float2(pCs * pLen * 2.5 - tX * pLen, pSn * pLen * 2.5 - tY * pLen)])
    setFillColor(COLOR_NULL)

  def drawVarioBar()
    let barX = VARIO_BAR_X
    let barTop = -0.24
    let barBot = 0.085
    let barH = barBot - barTop
    let vertSpd = fmw.fm.vertSpeed
    setColor(COLOR_RED)
    setLineWidth(1.5)
    drawLine(float2(barX, barTop), float2(barX, barBot))
    let zeroY = barTop + barH * 0.5
    drawLine(float2(barX - 0.01, zeroY), float2(barX + 0.01, zeroY))
    setFontSize(int(float(fontSize) * 0.6))
    for i in range(-2, 3)
      let val = float(i) * 10.0
      let yPos = barTop + barH * (1.0 - (val + 20.0) / 40.0)
      setColor(COLOR_GREEN)
      drawLine(float2(barX - 0.008, yPos), float2(barX + 0.008, yPos))
      drawStrAnchored(float2(barX + 0.02, yPos), "{int(val)}", AnchorHorz.Left, AnchorVert.Center)
    for i in range(-2, 2)
      let val = float(i) * 10.0 + 5.0
      let yPos = barTop + barH * (1.0 - (val + 20.0) / 40.0)
      setColor(COLOR_RED)
      drawLine(float2(barX - 0.005, yPos), float2(barX + 0.005, yPos))
    setFontSize(fontSize)
    let maxVario = 20.0
    let varioRel = clamp(vertSpd / maxVario, -1.0, 1.0)
    let ptrY = barTop + barH * (1.0 - (varioRel * maxVario + 20.0) / 40.0)
    setColor(COLOR_WHITE)
    setFillColor(COLOR_WHITE)
    drawFilledPoly([float2(barX - 0.015, ptrY), float2(barX - 0.005, ptrY - 0.008), float2(barX - 0.005, ptrY + 0.008)])
    setFillColor(COLOR_NULL)
    setLineWidth(1.0)

  def drawSpeedDevice(pos : float2; sz : float2)
    if spdDevImage != null
      setColor(COLOR_WHITE)
      drawPicture(pos, sz, spdDevImage)
    let ctr = pos + sz * 0.5
    var rotSp = 0.0
    let spd = iasMps
    if spd < 55.55
      rotSp = cvt(spd, 0.0, 55.55, PI * 0.5, PI * 0.69)
    elif spd < 111.11
      rotSp = cvt(spd, 55.55, 111.11, PI * 0.69, PI * 1.165)
    elif spd < 166.67
      rotSp = cvt(spd, 111.11, 166.67, PI * 1.165, PI * 1.5)
    elif spd < 277.78
      rotSp = cvt(spd, 166.67, 277.78, PI * 1.5, PI * 2.0)
    else
      rotSp = cvt(spd, 277.78, 416.67, PI * 2.0, PI * 2.5)
    setRotation(ctr, rotSp)
    setColor(COLOR_WHITE)
    setLineWidth(2.0)
    drawLine(ctr + float2(-sz.x * 0.45, 0.0), ctr)
    setFillColor(COLOR_WHITE)
    drawFilledPoly([ctr + float2(-sz.x * 0.45, 0.0), ctr + float2(-sz.x * 0.38, -sz.y * 0.02), ctr + float2(-sz.x * 0.38, sz.y * 0.02)])
    setFillColor(COLOR_NULL)
    setLineWidth(1.0)
    resetViewTm()
    setFontSize(int(float(fontSize) * 1.3))
    let spdValCtr = ctr + float2(0.0, sz.y * 0.12)
    setFillColor(COLOR_BLACK)
    setColor(COLOR_WHITE)
    drawBox(spdValCtr - float2(sz.x * 0.20, sz.y * 0.09), spdValCtr + float2(sz.x * 0.20, sz.y * 0.09))
    setFillColor(COLOR_NULL)
    setColor(COLOR_WHITE)
    drawStrAnchored(spdValCtr, "{roundi(iasMps * MPS_TO_KPH)}", AnchorHorz.Center, AnchorVert.Center)
    setFontSize(fontSize)

  def drawAltDevice(pos : float2; sz : float2)
    if altDevImage != null
      setColor(COLOR_WHITE)
      drawPicture(pos, sz, altDevImage)
    let ctr = pos + sz * 0.5
    let rotKm = cvt(altM, 0.0, 10000.0, PI * 0.5, PI * 2.5)
    setRotation(ctr, rotKm)
    setColor(COLOR_WHITE)
    setLineWidth(2.5)
    drawLine(ctr + float2(-sz.x * 0.3, 0.0), ctr)
    setFillColor(COLOR_WHITE)
    drawFilledPoly([ctr + float2(-sz.x * 0.30, 0.0), ctr + float2(-sz.x * 0.23, -sz.y * 0.03), ctr + float2(-sz.x * 0.23, sz.y * 0.03)])
    setFillColor(COLOR_NULL)
    setLineWidth(1.0)
    resetViewTm()
    let rotH = cvt(altM % 1000.0, 0.0, 1000.0, PI * 0.5, PI * 2.5)
    setRotation(ctr, rotH)
    setColor(COLOR_WHITE)
    setLineWidth(1.5)
    drawLine(ctr + float2(-sz.x * 0.45, 0.0), ctr)
    setFillColor(COLOR_WHITE)
    drawFilledPoly([ctr + float2(-sz.x * 0.45, 0.0), ctr + float2(-sz.x * 0.38, -sz.y * 0.02), ctr + float2(-sz.x * 0.38, sz.y * 0.02)])
    setFillColor(COLOR_NULL)
    setLineWidth(1.0)
    resetViewTm()
    setFontSize(int(float(fontSize) * 1.3))
    let valBoxCtr = ctr + float2(0.0, sz.y * 0.12)
    setColor(COLOR_YELLOW)
    setFillColor(COLOR_YELLOW)
    drawBox(valBoxCtr - float2(sz.x * 0.20, sz.y * 0.09), valBoxCtr + float2(sz.x * 0.20, sz.y * 0.09))
    setColor(COLOR_BLACK)
    drawStrAnchored(valBoxCtr, "{int(altM % 1000.0)}", AnchorHorz.Center, AnchorVert.Center)
    setFillColor(COLOR_NULL)
    setFontSize(fontSize)

  def drawUpperChineseLabels()
    let lblFs = int(float(fontSize) * 0.65)
    setFontSize(lblFs)
    setColor(COLOR_GREEN)
    // 迎角 (AOA) above digit 40 on climb arc
    var sn40, cs40 : float
    sincos(CLIMB_ARC_TOP, sn40, cs40)
    let pos40 = CLIMB_CTR + float2(cs40 * CLIMB_SZ.x * 1.15, sn40 * CLIMB_SZ.y * 1.15)
    drawStrAnchored(float2(pos40.x, pos40.y - 0.035), "迎角", AnchorHorz.Center, AnchorVert.Center)
    // 升降 (Vertical speed) above vario bar
    drawStrAnchored(float2(VARIO_BAR_X, -0.27), "升降", AnchorHorz.Center, AnchorVert.Center)
    setFontSize(fontSize)

  def drawLowerChineseLabels(spd_pos : float2; alt_pos : float2; dev_sz : float2)
    let lblFs = int(float(fontSize) * 0.65)
    setFontSize(lblFs)
    setColor(COLOR_GREEN)
    // 表速 (IAS) above speed device
    drawStrAnchored(float2(spd_pos.x + dev_sz.x * 0.5, spd_pos.y - 0.02), "表速", AnchorHorz.Center, AnchorVert.Center)
    // 高度 (Altitude) above alt device
    drawStrAnchored(float2(alt_pos.x + dev_sz.x * 0.5, alt_pos.y - 0.02), "高度", AnchorHorz.Center, AnchorVert.Center)
    setFontSize(fontSize)

  def drawCornerLabels()
    let smallSz = int(float(fontSize) * 0.75)
    setFontSize(smallSz)
    let iasKph = iasMps * MPS_TO_KPH
    let machNum = fmw.fm.cache.Mach
    let headingDeg = roundi(norm_ang(headingRad) * radToDeg) % 360
    let altFt = altM * metrToFeet
    // Left bottom
    setColor(COLOR_GREEN)
    drawStrAnchored(float2(-0.48, 0.15), "M{fmt(":.2f", machNum)}", AnchorHorz.Left, AnchorVert.Center)
    drawStrAnchored(float2(-0.48, 0.19), "T {roundi(iasKph)}", AnchorHorz.Left, AnchorVert.Center)
    drawStrAnchored(float2(-0.48, 0.46), "C {headingDeg}", AnchorHorz.Left, AnchorVert.Center)
    // Right bottom
    drawStrAnchored(float2(0.48, 0.15), "H{roundi(altM)}", AnchorHorz.Right, AnchorVert.Center)
    drawStrAnchored(float2(0.48, 0.46), "R{roundi(altFt / 100.0) * 100}", AnchorHorz.Right, AnchorVert.Center)
    setFontSize(fontSize)

  def draw()
    return if !isValid
    setFullCanvasViewport()
    let isCompact = canvasSize.y < 350.0
    let savedOrigin = axesOrigin
    if !isCompact
      setOrigin(axesOrigin + float2(0.0, -0.10 * axesScale.y))
    if isCompact
      let side = min(canvasSize.x, canvasSize.y)
      setScale(float2(side) * 1.75)
    drawBackground()
    drawAviaHorizont()
    if !isCompact
      drawCircleFrame()
    if !isCompact
      drawCompassRing()
      drawHeadingBox()
      drawClimbArc()
      drawVarioBar()
      drawUpperChineseLabels()
      setOrigin(savedOrigin)
      let devSz = float2(0.253, 0.253)
      let spdPos = float2(-0.38, 0.17)
      let altPos = float2(0.16, 0.17)
      drawSpeedDevice(spdPos, devSz)
      drawAltDevice(altPos, devSz)
      drawLowerChineseLabels(spdPos, altPos, devSz)
      drawCornerLabels()
    // Cyan border frame
    setColor(COLOR_CYAN)
    setLineWidth(1.5)
    let halfW = canvasSize.x * 0.5 / axesScale.x
    let halfH = canvasSize.y * 0.5 / axesScale.y
    drawBox(float2(-halfW, -halfH), float2(halfW, halfH))
    setLineWidth(1.0)
    restoreViewport()

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

[export]
def render(var guiCtx : GuiContext&; rdata : ElemRenderData& const;
           rstate : RenderState& const; var props : PropStorage&)
  new Component(guiCtx, rdata, rstate, props).draw()

[export]
def setup(props : Properties&; var propStorage : PropStorage&)
  propStorage.fontId     = getInt(props, "fontId", 0)
  propStorage.fontSize   = getInt(props, "fontSize", 20)
  propStorage.spdDevImage = getPicture(props, "spdDevImage")
  propStorage.altDevImage = getPicture(props, "altDevImage")
