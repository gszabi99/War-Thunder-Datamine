require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath
require RadarHud
require strings
require HeroManager
require Unit
require Sensors
require math
require %rGui.utils.radar_common
require %rGui.utils.constants_common

// J-35 radar display: cyan frame/compass, green scan zone, yellow current scan
let colCyan = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let colCyanDim = E3DCOLOR(Color4(float4(0.0, 0.55, 0.7, 1.)))
let colGreen = E3DCOLOR(Color4(float4(0.0, 0.85, 0.0, 1.)))
let colGreenDim = E3DCOLOR(Color4(float4(0.0, 0.5, 0.0, 1.)))
let colGreenBright = E3DCOLOR(Color4(float4(0.3, 1.0, 0.3, 1.)))
let colYellow = E3DCOLOR(Color4(float4(1.0, 0.9, 0.0, 1.)))
let colRed = E3DCOLOR(Color4(float4(1.0, 0.2, 0.2, 1.)))
let colWhite = E3DCOLOR(Color4(float4(1.0, 1.0, 1.0, 1.)))
let transparentColor = E3DCOLOR(Color4(float4(0., 0., 0., 0.)))

let speedMaxInv = 1.0 / 700.0

let RADAR_FONT_SIZE = 20

struct CanvasParams
  fontId : int = -1
  radarFontSize : int = 20
  useArea : float4 = float4(0., 0., 1., 1.)
  lineWidth : float = 1.

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def setup_radar_data(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.radarFontSize = RADAR_FONT_SIZE
  storage.useArea = float4(0.05, 0., 0.95, 1.0)
  storage.lineWidth = props |> getFloat("lineWidth", 1.)

def draw_elevation_scope(var ctx : GuiContext&; data : CanvasParams&; origin : float2; radius : float)
  let altMinFt = -10000.0
  let altMaxFt = 60000.0
  let altSpanFt = altMaxFt - altMinFt
  // Position strictly right of origin, between 1st and 2nd ring
  let scpX = origin.x + radius * 0.65
  let scpH = radius * 0.59
  let scpBot = origin.y + scpH * 0.5
  let scpTop = origin.y - scpH * 0.5
  let tickLen = radius * 0.03
  let majorTickLen = radius * 0.05
  let arrowW = radius * 0.035

  // Vertical backbone line
  let vl <- to_array_move(fixed_array<float2>(float2(scpX, scpTop), float2(scpX, scpBot)))
  ctx |> render_line_aa(vl, false, data.lineWidth, float2(0., 0.), colCyan)

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.radarFontSize - 2)
  var fctxElev : StdGuiFontContext
  get_font_context(fctxElev, data.fontId, 0, 0, data.radarFontSize - 2)
  for i in range(-1, 7)
    let altFt = float(i) * 10000.0
    let yPos = scpBot - ((altFt - altMinFt) / altSpanFt) * scpH
    let tk <- to_array_move(fixed_array<float2>(float2(scpX, yPos), float2(scpX + majorTickLen, yPos)))
    ctx |> render_line_aa(tk, false, data.lineWidth, float2(0., 0.), colCyan)
  // Minor ticks at 5000 ft intervals
  for i in range(-2, 12)
    let altFt = float(i) * 5000.0 + 5000.0
    if altFt >= altMaxFt
      continue
    if roundi(altFt) % 10000 == 0
      continue
    let yPos = scpBot - ((altFt - altMinFt) / altSpanFt) * scpH
    let tk <- to_array_move(fixed_array<float2>(float2(scpX, yPos), float2(scpX + tickLen * 0.6, yPos)))
    ctx |> render_line_aa(tk, false, data.lineWidth * 0.7, float2(0., 0.), colCyanDim)

  // Own aircraft altitude marker (triangle pointing left)
  let hero = get_controlled_hero()
  if hero != null && !hero.isDelayed
    let ownAltFt = hero.pos.y * metrToFeet
    let ownY = scpBot - clamp((ownAltFt - altMinFt) / altSpanFt, 0.0, 1.0) * scpH
    let ownArrow <- to_array_move(fixed_array<float2>(
      float2(scpX + arrowW, ownY - arrowW * 0.5),
      float2(scpX, ownY),
      float2(scpX + arrowW, ownY + arrowW * 0.5)))
    ctx |> render_line_aa(ownArrow, true, data.lineWidth, float2(0., 0.), colCyan)

  // Radar scan zone top/bottom markers on altitude scale
  var scanDistRel = get_radar_hud_cue_visible() ? get_radar_hud_cue_distance() : 1.0
  if get_radar_hud_has_distance_scale()
    Radar`foreach_visible_target() <| $(var target)
      if target.isSelected && target.isSelectedTargetOfInterest && target.distanceRel >= 0.0
        scanDistRel = target.distanceRel
  var scanAltM : float2
  if get_radar_hud_distance_max() > 0.1 && Radar`getScanHeightsAtDistanceRel(scanDistRel, scanAltM.x, scanAltM.y)
    let scanTopAltFt = scanAltM.y * metrToFeet
    let scanBotAltFt = scanAltM.x * metrToFeet
    let scanBandRel = clamp((scanTopAltFt - scanBotAltFt) / altSpanFt, 0.0, 1.0)
    let scanBotRel = clamp((scanBotAltFt - altMinFt) / altSpanFt, 0.0, 1.0 - scanBandRel)
    let scanTopY = scpBot - (scanBotRel + scanBandRel) * scpH
    let scanBotY = scpBot - scanBotRel * scpH
    let bracketW = radius * 0.02
    let scanTopL <- to_array_move(fixed_array<float2>(float2(scpX - bracketW, scanTopY), float2(scpX, scanTopY)))
    ctx |> render_line_aa(scanTopL, false, data.lineWidth, float2(0., 0.), colGreen)
    let scanBotL <- to_array_move(fixed_array<float2>(float2(scpX - bracketW, scanBotY), float2(scpX, scanBotY)))
    ctx |> render_line_aa(scanBotL, false, data.lineWidth, float2(0., 0.), colGreen)
    let scanVert <- to_array_move(fixed_array<float2>(float2(scpX - bracketW, scanTopY), float2(scpX - bracketW, scanBotY)))
    ctx |> render_line_aa(scanVert, false, data.lineWidth * 0.7, float2(0., 0.), colGreen)
    ctx |> set_color(colWhite)
    let scanTopKft = roundi(scanTopAltFt / 1000.0)
    let scanTopLbl = fmt(":d", scanTopKft)
    let scanTopBox = get_str_bbox(scanTopLbl, scanTopLbl |> length(), fctxElev)
    let scanLblMidY = (scanTopY + scanBotY) * 0.5
    let scanLblHalfGap = max(scanBotY - scanTopY, scanTopBox.width.y * 1.1) * 0.5
    ctx |> goto_xy(scpX - bracketW - scanTopBox.width.x - radius * 0.005, scanLblMidY - scanLblHalfGap + scanTopBox.width.y * 0.4)
    ctx |> draw_str_scaled(1.0, scanTopLbl, scanTopLbl |> length())
    let scanBotKft = roundi(scanBotAltFt / 1000.0)
    let scanBotLbl = fmt(":d", scanBotKft)
    let scanBotBox = get_str_bbox(scanBotLbl, scanBotLbl |> length(), fctxElev)
    ctx |> goto_xy(scpX - bracketW - scanBotBox.width.x - radius * 0.005, scanLblMidY + scanLblHalfGap + scanBotBox.width.y * 0.4)
    ctx |> draw_str_scaled(1.0, scanBotLbl, scanBotLbl |> length())

  // Target blips to the right of the line
  Radar`foreach_visible_target() <| $(var target)
    if target.targetType == int(RadarTargetType.TYPE_TARGET)
      let altFt = target.height * metrToFeet
      let yPos = scpBot - clamp((altFt - altMinFt) / altSpanFt, 0.0, 1.0) * scpH
      let blipColor = target.isSelected && target.isSelectedTargetOfInterest ? colYellow : colGreen
      let bh = radius * 0.015
      let bw = radius * 0.02
      ctx |> set_color(blipColor)
      ctx |> render_box(scpX + radius * 0.005, yPos - bh, scpX + radius * 0.005 + bw, yPos + bh)

[export, unused_argument(rstate)]
def draw_radar_hud(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  if !get_radar_hud_mfd_radar_enabled()
    return

  let pos = rdata.pos + float2(data.useArea.x * rdata.size.x, data.useArea.y * rdata.size.y)
  let size = float2(rdata.size.x * (data.useArea.z - data.useArea.x), rdata.size.y * (data.useArea.w - data.useArea.y))

  let frameL = rdata.pos.x
  let frameR = rdata.pos.x + rdata.size.x
  let frameT = pos.y - rdata.size.y * 0.02
  let frameB = pos.y + size.y
  ctx |> set_color(colCyan)
  ctx |> render_frame(frameL, frameT, frameR, frameB, data.lineWidth)

  // Range NM at ~1:30 position on compass with filled triangles above/below
  let distNmVal = get_radar_hud_distance_max() * kmetrToNavMile
  let distNmStr = "{fmt(":d", roundi(distNmVal))}"
  ctx |> set_color(colGreen)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(30)
  var fctxNm : StdGuiFontContext
  get_font_context(fctxNm, data.fontId, 0, 0, 30)
  let nmBox = get_str_bbox(distNmStr, distNmStr |> length(), fctxNm)
  let nmOrigin = pos + float2(size.x * 0.5, size.y * 0.63)
  let nmR = size.y * 0.59 * 1.12
  let nmAngle = -PI * 0.25
  let nmCenter = nmOrigin + float2(cos(nmAngle), sin(nmAngle)) * nmR
  ctx |> goto_xy(nmCenter.x - nmBox.width.x * 0.5, nmCenter.y + nmBox.width.y * 0.4)
  ctx |> draw_str_scaled(1.0, distNmStr, distNmStr |> length())
  // Filled triangle above (size matches digit)
  let triSz = nmBox.width.y * 0.9
  let triGap = nmBox.width.y * 0.3
  let triW = nmBox.width.y * 0.45
  let triTopY = nmCenter.y - nmBox.width.y * 0.6 - triGap
  let triUpArr <- to_array_move(fixed_array<float2>(
    float2(nmCenter.x - triW, triTopY),
    float2(nmCenter.x + triW, triTopY),
    float2(nmCenter.x, triTopY - triSz)))
  ctx |> render_poly(triUpArr, colGreen)
  // Filled triangle below (size matches digit)
  let triBotY = nmCenter.y + nmBox.width.y * 0.6 + triGap
  let triDnArr <- to_array_move(fixed_array<float2>(
    float2(nmCenter.x - triW, triBotY),
    float2(nmCenter.x + triW, triBotY),
    float2(nmCenter.x, triBotY + triSz)))
  ctx |> render_poly(triDnArr, colGreen)

  // Radar sector — nearly full-circle layout per J-35 reference
  let radarMargin = size.x * 0.03
  let radarLeft = frameL + radarMargin
  let radarTop = frameT + radarMargin
  let radarW = (frameR - frameL) - radarMargin * 2.0
  let radarH = (frameB - frameT) - radarMargin * 2.0
  let radarPos = float2(radarLeft, radarTop)
  let radarSize = float2(radarW, radarH)

  let barY = pos.y + size.y * 0.90

  // Compute heading once for both bottom label and compass arc
  var heading = 0.
  let hdgHero = get_controlled_hero()
  if hdgHero != null && !hdgHero.isDelayed
    heading = (norm_ang(2. * PI + atan2(hdgHero.unitTm[0].x, hdgHero.unitTm[0].z))) * 180. / PI

  // Clip all radar drawing to blue frame bounds
  ctx |> set_viewport(frameL, frameT, frameR, frameB)
  draw_sector_radar(ctx, data, radarPos, radarSize, heading, barY)
  // Elevation scope inside frame viewport
  let elevOrigin = pos + float2(size.x * 0.5, size.y * 0.63)
  let elevRadius = size.y * 0.59
  draw_elevation_scope(ctx, data, elevOrigin, elevRadius)
  ctx |> restore_viewport()

  // Target info line below barY (yellow): altitude, speed, aspect, heading
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.radarFontSize + 4)
  var fctxInfo : StdGuiFontContext
  get_font_context(fctxInfo, data.fontId, 0, 0, data.radarFontSize + 4)
  Radar`foreach_visible_target() <| $(var target)
    if target.targetType == int(RadarTargetType.TYPE_TARGET)
      if target.isSelected && target.isSelectedTargetOfInterest
        let tgtAltFt = target.height * metrToFeet
        let tgtAltKft = roundi(tgtAltFt / 1000.0)
        let altStr = "{tgtAltKft}K"
        let tgtSpd = sqrt(target.losSpeed * target.losSpeed + target.losHorSpeed * target.losHorSpeed) * mpsToKnots
        let spdStr = "{roundi(tgtSpd)}"
        let tgtAzRad = get_radar_hud_azimuth_min() + (get_radar_hud_azimuth_max() - get_radar_hud_azimuth_min()) * target.azimuthRel
        let tgtAzDeg = tgtAzRad * 180.0 / PI
        let aspectRad = atan2(target.losHorSpeed, -target.losSpeed)
        let aspectAngle = clamp(roundi(abs(aspectRad) * 180.0 / PI), 0, 180)
        let aspectSide = target.losHorSpeed >= 0.0 ? "L" : "R"
        let aspectStr = "{aspectAngle}{aspectSide}"
        let tgtHeading = roundi(heading + tgtAzDeg + 180.0) % 360
        let hdgStr = "{fmt(":03d", tgtHeading)}"
        let infoStr = "{altStr}  {spdStr}  {aspectStr}  {hdgStr}"
        ctx |> set_color(colYellow)
        let infoBox = get_str_bbox(infoStr, infoStr |> length(), fctxInfo)
        ctx |> goto_xy(pos.x + (size.x - infoBox.width.x) * 0.5, barY + size.y * 0.03)
        ctx |> draw_str_scaled(1.0, infoStr, infoStr |> length())

  // Heading boxed label (green box with heading number)
  ctx |> set_color(colGreen)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.radarFontSize)
  var fctxHdg : StdGuiFontContext
  get_font_context(fctxHdg, data.fontId, 0, 0, data.radarFontSize)
  if hdgHero != null && !hdgHero.isDelayed
    let hdgStr = "{fmt(":03d", roundi(heading) % 360)}"
    let hdgBox = get_str_bbox(hdgStr, hdgStr |> length(), fctxHdg)
    let hdgPad = rdata.size.x * 0.006
    let hdgBx = pos.x + size.x * 0.5 - (hdgBox.width.x + hdgPad * 2.0) * 0.5
    let hdgBy = frameT + rdata.size.y * 0.02
    let hdgBw = hdgBox.width.x + hdgPad * 2.0
    let hdgBh = hdgBox.width.y + hdgPad * 2.0
    let hdgRect <- to_array_move(fixed_array<float2>(float2(hdgBx, hdgBy), float2(hdgBx + hdgBw, hdgBy), float2(hdgBx + hdgBw, hdgBy + hdgBh), float2(hdgBx, hdgBy + hdgBh), float2(hdgBx, hdgBy)))
    ctx |> render_line_aa(hdgRect, false, data.lineWidth, float2(0., 0.), colGreen)
    ctx |> goto_xy(hdgBx + hdgPad, hdgBy + hdgBh - hdgPad * 0.5)
    ctx |> draw_str_scaled(1.0, hdgStr, hdgStr |> length())

  // Chinese labels
  ctx |> set_font_ht(data.radarFontSize - 2)
  ctx |> set_color(colWhite)
  let chinaLblY = frameT + float(data.radarFontSize) * 1.2 + size.y * 0.03
  ctx |> goto_xy(pos.x + size.x * 0.02, chinaLblY)
  ctx |> draw_str_scaled(1.0, "多目标改功", 15)
  ctx |> goto_xy(pos.x + size.x * 0.78, chinaLblY)
  ctx |> draw_str_scaled(1.0, "态势评估", 12)
  let btnY = frameB - float(data.radarFontSize) * 0.8
  let btnStep = size.x * 0.19
  let btnX0 = pos.x + size.x * 0.05
  ctx |> goto_xy(btnX0, btnY)
  ctx |> draw_str_scaled(1.0, "关雷达", 9)
  ctx |> goto_xy(btnX0 + btnStep, btnY)
  ctx |> draw_str_scaled(1.0, "电子战", 9)
  ctx |> goto_xy(btnX0 + btnStep * 2.0, btnY)
  ctx |> draw_str_scaled(1.0, "雷达", 6)
  ctx |> goto_xy(btnX0 + btnStep * 3.0, btnY)
  ctx |> draw_str_scaled(1.0, "光电", 6)
  ctx |> goto_xy(btnX0 + btnStep * 4.0, btnY)
  ctx |> draw_str_scaled(1.0, "数据融合", 12)
  ctx |> set_font_ht(data.radarFontSize)


def draw_targets(var ctx : GuiContext&; data : CanvasParams&; origin : float2; radius : float)
  let vectorLenMax = radius * 0.45
  let sqHalf = radius * 0.02
  let azimuthRange = max(0., get_radar_hud_azimuth_max() - get_radar_hud_azimuth_min())

  Radar`foreach_visible_target() <| $(var target)
    if target.targetType == int(RadarTargetType.TYPE_TARGET)
      var distanceRel = 0.9
      if get_radar_hud_has_distance_scale() && target.distanceRel >= 0.
        distanceRel = target.distanceRel

      var angle = -PI * 0.5
      if get_radar_hud_has_azimuth_scale()
        angle = get_radar_hud_azimuth_min() + azimuthRange * target.azimuthRel - PI * 0.5

      let sina = sin(angle)
      let cosa = cos(angle)
      let tpos = origin + float2(cosa * distanceRel * radius, sina * distanceRel * radius)

      // Target dot (filled circle via small ellipse)
      let isLocked = target.isSelected && target.isSelectedTargetOfInterest
      let tgtColor = isLocked ? colYellow : colWhite
      let dotR = sqHalf * 0.84
      ctx |> render_ellipse_aa(tpos, float2(dotR), dotR, tgtColor, tgtColor)

      // Velocity vector from target
      if target.losSpeed < 30000.0 && (target.losSpeed * target.losSpeed + target.losHorSpeed * target.losHorSpeed) > 1.0
        let losAngle = atan2(target.losHorSpeed, -target.losSpeed)
        let losSpd = sqrt(target.losSpeed * target.losSpeed + target.losHorSpeed * target.losHorSpeed)
        let vecLen = clamp(losSpd * speedMaxInv * vectorLenMax, sqHalf * 2.0, sqHalf * 5.0)
        let vx = -sin(losAngle) * vecLen
        let vy = cos(losAngle) * vecLen
        let spd <- to_array_move(fixed_array<float2>(tpos, tpos + float2(vx, vy)))
        ctx |> render_line_aa(spd, false, data.lineWidth, float2(0, 0), colRed)
      else
        let diff = tpos - origin
        let diffLen = length(diff)
        if diffLen > 0.1
          let dir = diff / diffLen
          let spd <- to_array_move(fixed_array<float2>(tpos, tpos + dir * sqHalf * 3.0))
          ctx |> render_line_aa(spd, false, data.lineWidth, float2(0, 0), colRed)

      // Lock line to origin if selected
      if isLocked
        let lockLine <- to_array_move(fixed_array<float2>(tpos, origin))
        ctx |> render_line_aa(lockLine, false, data.lineWidth, float2(0, 0), colCyan)

        // Designation cue: vertical bars left and right of locked target
        let cueOffX = sqHalf * 2.2
        let cueHalfH = sqHalf * 1.5
        let dcLeft <- to_array_move(fixed_array<float2>(tpos + float2(-cueOffX, -cueHalfH), tpos + float2(-cueOffX, cueHalfH)))
        ctx |> render_line_aa(dcLeft, false, data.lineWidth * 1.5, float2(0., 0.), colWhite)
        let dcRight <- to_array_move(fixed_array<float2>(tpos + float2(cueOffX, -cueHalfH), tpos + float2(cueOffX, cueHalfH)))
        ctx |> render_line_aa(dcRight, false, data.lineWidth * 1.5, float2(0., 0.), colWhite)

def draw_compass_arc(var ctx : GuiContext&; data : CanvasParams&; origin : float2; radius : float; compass : float)
  ctx |> set_color(colCyan)
  // Full compass ring (360 degrees, clipped by viewport)
  ctx |> render_ellipse_aa(origin, float2(radius), data.lineWidth, colCyan, transparentColor)

  let arcFontSize = data.radarFontSize + 12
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
    // Short tick marks inward from ring
    let markLen = is90 ? radius * 0.08 : radius * 0.04
    let markPos1 = origin + markDir * radius
    let markPos2 = origin + markDir * (radius - markLen)
    let markCoord <- to_array_move(fixed_array<float2>(markPos1, markPos2))
    ctx |> render_line_aa(markCoord, false, data.lineWidth, float2(0., 0.), colCyan)
    // Labels inside the ring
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
      ctx |> set_font_ht(data.radarFontSize + 4)
      var fctxNum : StdGuiFontContext
      get_font_context(fctxNum, data.fontId, 0, 0, data.radarFontSize + 4)
      let numBox = get_str_bbox(numLbl, numLbl |> length(), fctxNum)
      let numPos = origin + markDir * (radius - markLen - numBox.width.y * 0.7)
      ctx |> set_color(colCyan)
      ctx |> goto_xy(numPos.x - numBox.width.x * 0.5, numPos.y + numBox.width.y * 0.5)
      ctx |> draw_str_scaled(1.0, numLbl, numLbl |> length())
      ctx |> set_font_ht(arcFontSize)


def draw_sector_radar(var ctx : GuiContext&; data : CanvasParams&; pos : float2; size : float2; compass : float; barY : float)
  let radius = size.y * 0.59
  let radius2 = float2(radius)
  let origin = pos + float2(size.x * 0.5, size.y * 0.63)

  // Own ship marker: upward triangle
  let triH = radius * 0.06
  let triW = radius * 0.035
  let ownTri <- to_array_move(fixed_array<float2>(
    origin + float2(0., -triH),
    origin + float2(triW, triH * 0.3),
    origin + float2(-triW, triH * 0.3),
    origin + float2(0., -triH)))
  ctx |> render_line_aa(ownTri, false, data.lineWidth, float2(0., 0.), colGreen)

  // Scan zone: green dashed lines for azimuth limits
  let strokeGap = radius * 0.07
  let scanAzimuthMin = get_radar_hud_scan_azimuth_min()
  let scanAzimuthMax = get_radar_hud_scan_azimuth_max()
  let azimuthMin = get_radar_hud_azimuth_min()
  let azimuthMax = get_radar_hud_azimuth_max()
  if (azimuthMax - azimuthMin > 0.01)
    // Green dashed limit cone (full azimuth range)
    let limLeftDir = float2(cos(azimuthMin + PI * 0.5), sin(azimuthMin + PI * 0.5))
    let limRightDir = float2(cos(azimuthMax + PI * 0.5), sin(azimuthMax + PI * 0.5))
    let limLen = radius
    let limDashes = 12
    for di in range(limDashes)
      let t0 = float(di) / float(limDashes)
      let t1 = (float(di) + 0.5) / float(limDashes)
      let d0 = strokeGap + (limLen - strokeGap) * t0
      let d1 = strokeGap + (limLen - strokeGap) * t1
      let segL <- to_array_move(fixed_array<float2>(origin - limLeftDir * d0, origin - limLeftDir * d1))
      ctx |> render_line_aa(segL, false, data.lineWidth, float2(0., 0.), colGreenDim)
      let segR <- to_array_move(fixed_array<float2>(origin - limRightDir * d0, origin - limRightDir * d1))
      ctx |> render_line_aa(segR, false, data.lineWidth, float2(0., 0.), colGreenDim)
    // Green dashed arc at outer ring
    let arcSpan = azimuthMax - azimuthMin
    let arcDashes = 20
    let arcDashLen = arcSpan / (float(arcDashes) * 2.0 - 1.0)
    for di in range(arcDashes)
      let a0 = azimuthMin - PI * 0.5 + float(di) * arcDashLen * 2.0
      ctx |> render_sector_aa(origin, radius2, float2(a0, a0 + arcDashLen), data.lineWidth, colGreenDim, transparentColor)
  // Yellow current scan cone (actual scan position)
  if (scanAzimuthMax - scanAzimuthMin > 0.01)
    let scanLeftDir = float2(cos(scanAzimuthMin + PI * 0.5), sin(scanAzimuthMin + PI * 0.5))
    let scanLeft <- to_array_move(fixed_array<float2>(origin - scanLeftDir * strokeGap, origin - scanLeftDir * radius))
    ctx |> render_line_aa(scanLeft, false, data.lineWidth, float2(0., 0.), colYellow)
    let scanRightDir = float2(cos(scanAzimuthMax + PI * 0.5), sin(scanAzimuthMax + PI * 0.5))
    let scanRight <- to_array_move(fixed_array<float2>(origin - scanRightDir * strokeGap, origin - scanRightDir * radius))
    ctx |> render_line_aa(scanRight, false, data.lineWidth, float2(0., 0.), colYellow)
    ctx |> render_sector_aa(origin, radius2, float2(scanAzimuthMin - PI * 0.5, scanAzimuthMax - PI * 0.5), data.lineWidth, colYellow, transparentColor)

  // Range rings: 2 inner + compass ring as outermost
  let distMaxNm = get_radar_hud_distance_max() * kmetrToNavMile
  let ringRadii = fixed_array<float>(radius * 0.5, radius * 1.0)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.radarFontSize - 2)
  var fctxRing : StdGuiFontContext
  get_font_context(fctxRing, data.fontId, 0, 0, data.radarFontSize - 2)
  for ri in range(2)
    let rr = ringRadii[ri]
    ctx |> render_ellipse_aa(origin, float2(rr), data.lineWidth * 0.5, colCyanDim, transparentColor)
    let ringFrac = float(ri + 1) * 0.5
    let ringNm = roundi(distMaxNm * ringFrac)
    let ringLbl = "{ringNm}"
    let ringLblBox = get_str_bbox(ringLbl, ringLbl |> length(), fctxRing)
    let lblAngle = -PI * 0.25
    let lblPos = origin + float2(cos(lblAngle), sin(lblAngle)) * rr
    ctx |> set_color(colCyan)
    ctx |> goto_xy(lblPos.x - ringLblBox.width.x * 0.5, lblPos.y + ringLblBox.width.y * 0.5)
    ctx |> draw_str_scaled(1.0, ringLbl, ringLbl |> length())

  // Targets
  draw_targets(ctx, data, origin, radius)

  // Launch zone clipped at barY (horizontal separator line)
  ctx |> set_viewport(origin.x - size.x, origin.y - size.y, origin.x + size.x, barY)
  draw_launch_zone(ctx, origin, radius)
  ctx |> restore_viewport()

  var hasLockedTarget = false
  Radar`foreach_visible_target() <| $(var cueTarget)
    if !hasLockedTarget && cueTarget.targetType == int(RadarTargetType.TYPE_TARGET) && cueTarget.isSelected && cueTarget.isSelectedTargetOfInterest
      hasLockedTarget = true

  if get_radar_hud_cue_visible() && !hasLockedTarget
    let cueAzHalfRel = get_radar_hud_cue_azimuth_half_width_rel()
    let designWidth = get_radar_hud_target_azimuth_width() * (1.0 - 2.0 * cueAzHalfRel)
    let cueAzRel = get_radar_hud_cue_azimuth()
    let cueAzCenter = cueAzRel * designWidth
    let cueDistRel = get_radar_hud_cue_distance()
    let cueCenterDir = float2(cos(cueAzCenter + PI * 0.5), sin(cueAzCenter + PI * 0.5))
    let cueCenterMid = origin - cueCenterDir * cueDistRel * radius
    let cueOffX = radius * 0.036
    let cueHalfH = radius * 0.024
    let cueLLine <- to_array_move(fixed_array<float2>(float2(cueCenterMid.x - cueOffX, cueCenterMid.y - cueHalfH), float2(cueCenterMid.x - cueOffX, cueCenterMid.y + cueHalfH)))
    ctx |> render_line_aa(cueLLine, false, data.lineWidth, float2(0., 0.), colWhite)
    let cueRLine <- to_array_move(fixed_array<float2>(float2(cueCenterMid.x + cueOffX, cueCenterMid.y - cueHalfH), float2(cueCenterMid.x + cueOffX, cueCenterMid.y + cueHalfH)))
    ctx |> render_line_aa(cueRLine, false, data.lineWidth, float2(0., 0.), colWhite)

  let compassBR = radius * 1.05
  ctx |> set_viewport(origin.x - compassBR, origin.y - compassBR, origin.x + compassBR, barY)
  draw_compass_arc(ctx, data, origin, radius, compass)
  ctx |> restore_viewport()


def draw_launch_zone(var ctx : GuiContext&; origin : float2; radius : float)
  if !get_radar_hud_aam_launch_zone_visible()
    return
  let distMax = get_radar_hud_aam_launch_zone_dist_max()
  if distMax <= 1.
    ctx |> render_ellipse_aa(origin, float2(radius * distMax), 0.1, colGreenBright, transparentColor)
  let dgftDistMin = get_radar_hud_aam_launch_zone_dist_dgft_min()
  if dgftDistMin <= 1.
    let numDashes = 10
    let dashAngle = PI / (float(numDashes) * 2.0 + 1.0)
    for i in range(numDashes + 1)
      let angle = PI + dashAngle * 2.0 * float(i)
      ctx |> render_sector_aa(origin, float2(radius * dgftDistMin), float2(angle, angle + dashAngle), 0.1, colGreenBright, transparentColor)
