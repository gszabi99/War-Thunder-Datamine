require darg
require DagorStdGuiRender
require DagorMath
require FlightModelWrap
require strings
require HeroManager
require Unit
require IGroundModel
require math
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common

// J-35 HSDI (Horizontal Situation Display Indicator)

let colGreen      = E3DCOLOR(Color4(float4(0.0, 0.85, 0.0, 1.)))
let colCyan       = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let colCyanDim    = E3DCOLOR(Color4(float4(0.0, 0.55, 0.7, 1.)))
let colWhite      = E3DCOLOR(0xFFFFFFFF)
let colRed        = E3DCOLOR(Color4(float4(1.0, 0.15, 0.1, 1.)))
let colTransp     = E3DCOLOR(Color4(float4(0., 0., 0., 0.)))

let FONT_SZ = 20
let RANGE_M = 18520.0
let fullPageMinHeight = 350.0
let radarArea = float4(0.03, 0., 0.97, 1.0)

struct CanvasParams
  fontId : int = -1
  radarFontSize : int = 20
  useArea : float4 = float4(0., 0., 1., 1.)
  lineWidth : float = 1.
  planeIcon : Picture?
  // Air
  allyFighter : Picture?
  allyBomber : Picture?
  allyHelicopter : Picture?
  enemyFighter : Picture?
  enemyBomber : Picture?
  enemyHelicopter : Picture?
  // Ground
  allyTank : Picture?
  allyTankDestroyer : Picture?
  allySpaa : Picture?
  allySam : Picture?
  allyIfv : Picture?
  allyMlrs : Picture?
  allyArtillery : Picture?
  allyTruck : Picture?
  enemyTank : Picture?
  enemyTankDestroyer : Picture?
  enemySpaa : Picture?
  enemySam : Picture?
  enemyIfv : Picture?
  enemyMlrs : Picture?
  enemyArtillery : Picture?
  enemyTruck : Picture?
  // Naval
  allyShip : Picture?
  allyBoat : Picture?
  allyDestroyer : Picture?
  allyCruiser : Picture?
  allyBattleship : Picture?
  enemyShip : Picture?
  enemyBoat : Picture?
  enemyDestroyer : Picture?
  enemyCruiser : Picture?
  enemyBattleship : Picture?

// -- Setup ---------------------------------------------------------------

[export]
def setup_radar_data(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.radarFontSize = props |> getInt("fontSize", FONT_SZ)
  storage.useArea = radarArea
  storage.lineWidth = props |> getFloat("lineWidth", 1.)
  storage.planeIcon = props |> getPicture("planeIcon")
  storage.allyFighter = props |> getPicture("allyFighter")
  storage.allyBomber = props |> getPicture("allyBomber")
  storage.allyHelicopter = props |> getPicture("allyHelicopter")
  storage.enemyFighter = props |> getPicture("enemyFighter")
  storage.enemyBomber = props |> getPicture("enemyBomber")
  storage.enemyHelicopter = props |> getPicture("enemyHelicopter")
  storage.allyTank = props |> getPicture("allyTank")
  storage.allyTankDestroyer = props |> getPicture("allyTankDestroyer")
  storage.allySpaa = props |> getPicture("allySpaa")
  storage.allySam = props |> getPicture("allySam")
  storage.allyIfv = props |> getPicture("allyIfv")
  storage.allyMlrs = props |> getPicture("allyMlrs")
  storage.allyArtillery = props |> getPicture("allyArtillery")
  storage.allyTruck = props |> getPicture("allyTruck")
  storage.enemyTank = props |> getPicture("enemyTank")
  storage.enemyTankDestroyer = props |> getPicture("enemyTankDestroyer")
  storage.enemySpaa = props |> getPicture("enemySpaa")
  storage.enemySam = props |> getPicture("enemySam")
  storage.enemyIfv = props |> getPicture("enemyIfv")
  storage.enemyMlrs = props |> getPicture("enemyMlrs")
  storage.enemyArtillery = props |> getPicture("enemyArtillery")
  storage.enemyTruck = props |> getPicture("enemyTruck")
  storage.allyShip = props |> getPicture("allyShip")
  storage.allyBoat = props |> getPicture("allyBoat")
  storage.allyDestroyer = props |> getPicture("allyDestroyer")
  storage.allyCruiser = props |> getPicture("allyCruiser")
  storage.allyBattleship = props |> getPicture("allyBattleship")
  storage.enemyShip = props |> getPicture("enemyShip")
  storage.enemyBoat = props |> getPicture("enemyBoat")
  storage.enemyDestroyer = props |> getPicture("enemyDestroyer")
  storage.enemyCruiser = props |> getPicture("enemyCruiser")
  storage.enemyBattleship = props |> getPicture("enemyBattleship")

// -- Helpers -------------------------------------------------------------

def osb_line_height(font_size : int) : float
  return float(font_size) * 1.2

def cntl_rect(page_width : float; font_size : int) : float4
  let radarWidth = page_width * (radarArea.z - radarArea.x)
  return float4(radarWidth * (0.08 + 4.0 * 0.2), 0.0, page_width, osb_line_height(font_size))

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

def draw_osb_slot(var ctx : GuiContext&; fctx : StdGuiFontContext; text : string; px : float; py : float; lineH : float; color : E3DCOLOR; right_align : bool = false)
  if text |> length() == 0
    return
  let nl = find(text, "\n")
  if nl >= 0
    let line1 = slice(text, 0, nl)
    let line2 = slice(text, nl + 1)
    ctx |> set_color(color)
    if right_align
      let box1 = get_str_bbox(line1, line1 |> length(), fctx)
      let box2 = get_str_bbox(line2, line2 |> length(), fctx)
      ctx |> goto_xy(px - box1.width.x, py)
      ctx |> draw_str_scaled(1.0, line1, line1 |> length())
      ctx |> goto_xy(px - box2.width.x, py + lineH)
      ctx |> draw_str_scaled(1.0, line2, line2 |> length())
    else
      ctx |> goto_xy(px, py)
      ctx |> draw_str_scaled(1.0, line1, line1 |> length())
      ctx |> goto_xy(px, py + lineH)
      ctx |> draw_str_scaled(1.0, line2, line2 |> length())
  else
    ctx |> set_color(color)
    if right_align
      let box = get_str_bbox(text, text |> length(), fctx)
      ctx |> goto_xy(px - box.width.x, py)
    else
      ctx |> goto_xy(px, py)
    ctx |> draw_str_scaled(1.0, text, text |> length())

// -- Draw ground/naval unit by typeForRadar ------------------------------

def draw_ground_icon(var ctx : GuiContext&; data : CanvasParams&; rtt : int; flags : uint; is_ally : bool; iPos : float2; iSize : float2; color : E3DCOLOR)
  let RTT_SAM = int(RadarTypeTag.RTT_SAM)
  let RTT_SPAA = int(RadarTypeTag.RTT_SPAA)
  let RTT_IFV = int(RadarTypeTag.RTT_IFV)
  let RTT_MLRS = int(RadarTypeTag.RTT_MLRS)
  let RTT_ARTILLERY = int(RadarTypeTag.RTT_ARTILLERY)
  let RTT_ANTI_TANK_ARTILLERY = int(RadarTypeTag.RTT_ANTI_TANK_ARTILLERY)
  let RTT_TRANSPORT = int(RadarTypeTag.RTT_TRANSPORT)
  if rtt == RTT_SAM
    let pic = is_ally ? data.allySam : data.enemySam
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_SPAA
    let pic = is_ally ? data.allySpaa : data.enemySpaa
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_IFV
    let pic = is_ally ? data.allyIfv : data.enemyIfv
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_MLRS
    let pic = is_ally ? data.allyMlrs : data.enemyMlrs
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_ARTILLERY || rtt == RTT_ANTI_TANK_ARTILLERY
    let pic = is_ally ? data.allyArtillery : data.enemyArtillery
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_TRANSPORT
    let pic = is_ally ? data.allyTruck : data.enemyTruck
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  // Fallback: check LowRateUnitFlags for units without onRadarAs
  if (flags & uint(LowRateUnitFlag.LRUF_ROLE_SPAA)) != 0u
    let pic = is_ally ? data.allySpaa : data.enemySpaa
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if (flags & uint(LowRateUnitFlag.LRUF_ROLE_TANK_DESTROYER)) != 0u
    let pic = is_ally ? data.allyTankDestroyer : data.enemyTankDestroyer
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  let pic = is_ally ? data.allyTank : data.enemyTank
  if pic != null
    render_picture(ctx, pic, iPos, iSize, color)

def draw_naval_icon(var ctx : GuiContext&; data : CanvasParams&; rtt : int; is_ally : bool; iPos : float2; iSize : float2; color : E3DCOLOR)
  let RTT_SHIP_BOAT = int(RadarTypeTag.RTT_SHIP_BOAT)
  let RTT_SHIP_DESTROYER = int(RadarTypeTag.RTT_SHIP_DESTROYER)
  let RTT_SHIP_LIGHT_CRUISER = int(RadarTypeTag.RTT_SHIP_LIGHT_CRUISER)
  let RTT_SHIP_HEAVY_CRUISER = int(RadarTypeTag.RTT_SHIP_HEAVY_CRUISER)
  let RTT_SHIP_BATTLESHIP = int(RadarTypeTag.RTT_SHIP_BATTLESHIP)
  if rtt == RTT_SHIP_BOAT
    let pic = is_ally ? data.allyBoat : data.enemyBoat
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_SHIP_DESTROYER
    let pic = is_ally ? data.allyDestroyer : data.enemyDestroyer
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_SHIP_LIGHT_CRUISER || rtt == RTT_SHIP_HEAVY_CRUISER
    let pic = is_ally ? data.allyCruiser : data.enemyCruiser
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  if rtt == RTT_SHIP_BATTLESHIP
    let pic = is_ally ? data.allyBattleship : data.enemyBattleship
    if pic != null
      render_picture(ctx, pic, iPos, iSize, color)
      return
  let pic = is_ally ? data.allyShip : data.enemyShip
  if pic != null
    render_picture(ctx, pic, iPos, iSize, color)

// -- Draw units on map ---------------------------------------------------

def draw_units(var ctx : GuiContext&; data : CanvasParams&; hero : Unit?; origin : float2; mapR : float; forward : float2)
  let mToCanvas = mapR / RANGE_M
  let iconHalf = mapR * 0.045
  let heroId = hero.id
  let BOMBER = uint(LowRateUnitFlag.LRUF_ROLE_BOMBER) | uint(LowRateUnitFlag.LRUF_ROLE_DIVE_BOMBER) | uint(LowRateUnitFlag.LRUF_ROLE_ASSAULT)

  get_all_units() <| $(units : array<Unit?> const#)
    for unit in units
      if unit == null || unit.isDelayed
        continue
      if unit.id == heroId
        continue
      if unit.isFarAway || !unit.isAlive
        continue
      let is_ally = unit.army == hero.army
      let dir = unit.pos.xz - hero.pos.xz
      let relX = dot(dir, float2(-forward.y, forward.x))
      let relY = dot(dir, forward)
      let screenPos = origin + float2(-relX, -relY) * mToCanvas
      if length(screenPos - origin) > mapR
        continue
      let color = is_ally ? colGreen : colRed
      let iconSz = iconHalf * 2.0
      let iPos = screenPos - float2(iconHalf)
      let iSize = float2(iconSz)
      if unit.isHelicopter
        let pic = is_ally ? data.allyHelicopter : data.enemyHelicopter
        if pic != null
          render_picture(ctx, pic, iPos, iSize, color)
      elif unit.isFlightModelWrap
        if (unit.lowRateUnitFlags & BOMBER) != 0u
          let pic = is_ally ? data.allyBomber : data.enemyBomber
          if pic != null
            render_picture(ctx, pic, iPos, iSize, color)
        else
          let pic = is_ally ? data.allyFighter : data.enemyFighter
          if pic != null
            render_picture(ctx, pic, iPos, iSize, color)
      else
        let gm = as_gm(unit)
        if gm != null
          let rtt = gm.typeForRadar
          if unit.isShip || unit.isBoat || unit.isSubmarine
            draw_naval_icon(ctx, data, rtt, is_ally, iPos, iSize, color)
          else
            draw_ground_icon(ctx, data, rtt, unit.lowRateUnitFlags, is_ally, iPos, iSize, color)
        else
          ctx |> render_ellipse_aa(screenPos, float2(iconHalf * 0.5), data.lineWidth, color, colTransp)

// -- Compass ring (outer, ticks inward, labels inside — same as radar page)

def draw_compass_ring(var ctx : GuiContext&; data : CanvasParams&; origin : float2; radius : float; compass : float; font_size : int)
  ctx |> render_ellipse_aa(origin, float2(radius), data.lineWidth, colCyan, colTransp)

  let arcFontSize = font_size
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(arcFontSize)
  var fctxArc : StdGuiFontContext
  get_font_context(fctxArc, data.fontId, 0, 0, arcFontSize)

  for i in range(-18, 19)
    let markVal = (int(compass) / 10) * 10 + i * 10
    let azimuth = floori(norm_ang_deg(float(markVal)))
    let is30 = azimuth % 30 == 0
    let is90 = azimuth % 90 == 0
    if !is30
      continue
    let diff = (compass - float(markVal)) * PI / 180.
    let markDir = float2(-sin(diff), -cos(diff))
    let markLen = is90 ? radius * 0.08 : radius * 0.04
    let markPos1 = origin + markDir * radius
    let markPos2 = origin + markDir * (radius - markLen)
    let markCoord <- to_array_move(fixed_array<float2>(markPos1, markPos2))
    ctx |> render_line_aa(markCoord, false, data.lineWidth, float2(0., 0.), colCyan)
    if is90
      var lbl = ""
      if azimuth == 0
        lbl = "N"
      elif azimuth == 90
        lbl = "E"
      elif azimuth == 180
        lbl = "S"
      elif azimuth == 270
        lbl = "W"
      let lblBox = get_str_bbox(lbl, lbl |> length(), fctxArc)
      let lblPos = origin + markDir * (radius - markLen - lblBox.width.y * 0.7)
      ctx |> set_color(colCyan)
      ctx |> goto_xy(lblPos.x - lblBox.width.x * 0.5, lblPos.y + lblBox.width.y * 0.5)
      ctx |> draw_str_scaled(1.0, lbl, lbl |> length())
    elif is30 && !is90
      let numLbl = "{fmt(":02d", azimuth / 10)}"
      let numBox = get_str_bbox(numLbl, numLbl |> length(), fctxArc)
      let numPos = origin + markDir * (radius - markLen - numBox.width.y * 0.7)
      ctx |> set_color(colCyan)
      ctx |> goto_xy(numPos.x - numBox.width.x * 0.5, numPos.y + numBox.width.y * 0.5)
      ctx |> draw_str_scaled(1.0, numLbl, numLbl |> length())

// -- Main draw -----------------------------------------------------------

[export, unused_argument(rstate)]
def draw_radar_hud(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let pos = rdata.pos + float2(data.useArea.x * rdata.size.x, data.useArea.y * rdata.size.y)
  let size = float2(rdata.size.x * (data.useArea.z - data.useArea.x), rdata.size.y * (data.useArea.w - data.useArea.y))

  let frameL = rdata.pos.x
  let frameR = rdata.pos.x + rdata.size.x
  let frameT = pos.y
  let frameB = pos.y + size.y
  ctx |> set_color(colCyan)
  ctx |> render_frame(frameL, frameT, frameR, frameB, data.lineWidth)

  let hero = get_controlled_hero()
  if hero == null || hero.isDelayed
    return

  let compass = norm_ang(2. * PI + atan2(hero.unitTm[0].x, hero.unitTm[0].z)) * 180. / PI
  let forward = fast_normalize(hero.unitTm[0].xz)
  let isCompact = rdata.size.y < fullPageMinHeight

  let fSize = isCompact ? data.radarFontSize - 2 : data.radarFontSize
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(fSize)

  // -- Layout: inner ring + compass ring (outer) --
  let origin = pos + float2(size.x * 0.5, size.y * (isCompact ? 0.50 : 0.54))
  let compassR = min(size.x, size.y) * (isCompact ? 0.46 : 0.42)
  let mapR = compassR * 0.82
  let ring1R = mapR * 0.5

  // Own ship marker: upward triangle
  let triH = compassR * 0.06
  let triW = compassR * 0.035
  let ownTri <- to_array_move(fixed_array<float2>(
    origin + float2(0., -triH),
    origin + float2(triW, triH * 0.3),
    origin + float2(-triW, triH * 0.3),
    origin + float2(0., -triH)))
  ctx |> render_line_aa(ownTri, false, data.lineWidth, float2(0., 0.), colGreen)

  // Inner range ring
  ctx |> render_ellipse_aa(origin, float2(ring1R), data.lineWidth * 0.5, colCyanDim, colTransp)

  // NM label on inner ring
  let labelAngle = -PI * 0.25
  let labelDir = float2(cos(labelAngle), sin(labelAngle))
  ctx |> set_font_ht(data.radarFontSize - 2)
  var fctxRng : StdGuiFontContext
  get_font_context(fctxRng, data.fontId, 0, 0, data.radarFontSize - 2)
  let dStr = "5"
  let dBox = get_str_bbox(dStr, dStr |> length(), fctxRng)
  let lPos = origin + labelDir * ring1R
  ctx |> set_color(colCyan)
  ctx |> goto_xy(lPos.x - dBox.width.x * 0.5, lPos.y + dBox.width.y * 0.5)
  ctx |> draw_str_scaled(1.0, dStr, dStr |> length())
  ctx |> set_font_ht(fSize)

  // Compass ring (outer, full circle)
  draw_compass_ring(ctx, data, origin, compassR, compass, fSize)

  // Unit markers (clipped to compass circle via frame)
  ctx |> set_viewport(origin.x - compassR, origin.y - compassR, origin.x + compassR, origin.y + compassR)
  draw_units(ctx, data, hero, origin, mapR, forward)
  ctx |> restore_viewport()

  // -- OSB labels --
  if !isCompact
    var fctxOsb : StdGuiFontContext
    get_font_context(fctxOsb, data.fontId, 0, 0, data.radarFontSize)
    let lineH = osb_line_height(data.radarFontSize)
    let osbMargin = size.x * 0.01

    let topY = frameT + lineH * 0.9
    let topSlots = fixed_array("态势\n导航", "显示\n水平", "应答>", "复位")
    let topColors = fixed_array(colGreen, colWhite, colWhite, colGreen)
    for si in range(4)
      let slotX = frameL + size.x * (0.08 + float(si) * 0.2)
      draw_osb_slot(ctx, fctxOsb, topSlots[si], slotX, topY, lineH, topColors[si])
    let cntl = cntl_rect(rdata.size.x, data.radarFontSize)
    draw_osb_slot(ctx, fctxOsb, "控制>", frameL + cntl.x, topY, lineH, colGreen)

    let botSlots = fixed_array("", "", "", "", "应用>")
    let botY = frameB - lineH * 0.5
    for si in range(5)
      let slotX = frameL + size.x * (0.08 + float(si) * 0.2)
      draw_osb_slot(ctx, fctxOsb, botSlots[si], slotX, botY, lineH, colGreen)

    draw_osb_slot(ctx, fctxOsb, "全部", frameL + osbMargin, frameT + size.y * 0.17, lineH, colGreen)
    let leftSlots = fixed_array("", "干扰\n4", "融合", "")
    for si in range(4)
      let slotY = frameT + size.y * (0.12 + float(si + 1) * 0.18)
      draw_osb_slot(ctx, fctxOsb, leftSlots[si], frameL + osbMargin, slotY, lineH, colWhite)

    // -- Range value with filled up/down arrows --
    let rangeSlotX = frameL + osbMargin
    let rangeStr = "10.0"
    let rangeBox = get_str_bbox(rangeStr, rangeStr |> length(), fctxOsb)
    let rangeCx = rangeSlotX + rangeBox.width.x * 0.5
    let arrowH = lineH * 0.385
    let arrowW = rangeBox.width.x * 0.3
    let textY = frameT + size.y * 0.30
    ctx |> set_color(colGreen)
    ctx |> goto_xy(rangeSlotX, textY)
    ctx |> draw_str_scaled(1.0, rangeStr, rangeStr |> length())
    let arrowGap = lineH * 0.15
    let upBase = textY - rangeBox.width.y - arrowGap
    let upArrow <- to_array_move(fixed_array<float2>(
      float2(rangeCx, upBase - arrowH),
      float2(rangeCx - arrowW, upBase),
      float2(rangeCx + arrowW, upBase)))
    ctx |> render_poly(upArrow, colGreen)
    let dnTop = textY + arrowGap
    let dnArrow <- to_array_move(fixed_array<float2>(
      float2(rangeCx - arrowW, dnTop),
      float2(rangeCx + arrowW, dnTop),
      float2(rangeCx, dnTop + arrowH)))
    ctx |> render_poly(dnArrow, colGreen)

    let rightSlots = fixed_array("正常\n102", "出发", "标记", "简化>", "分配>")
    let rightColors = fixed_array(colGreen, colWhite, colGreen, colWhite, colGreen)
    for si in range(5)
      let slotY = frameT + size.y * (0.12 + float(si) * 0.18)
      draw_osb_slot(ctx, fctxOsb, rightSlots[si], frameR - osbMargin, slotY, lineH, rightColors[si], true)
