require darg
require DagorStdGuiRender
require DagorMath
require FlightModelWrap
require HeroManager
require Unit
require math
require strings
require DagorTime
require app
require Plane
require WTDamageModel
require dm
require %rGui.utils.avionics_common
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common

let colCyan = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let yellow = E3DCOLOR(0xFFFFDD00)
let red = E3DCOLOR(0xFFFF2020)
let bgColor = E3DCOLOR(0xFF0A0A0A)

struct CanvasParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.
  planeIcon : Picture?

[export]
def setup(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)
  storage.lineWidth = props |> getFloat("lineWidth", 1.)
  storage.planeIcon = props |> getPicture("planeIcon")

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(colCyan)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

def menu_rect(page_width, page_height : float) : float4
  return float4(page_width * 0.75 + page_height * 0.1, page_height * 0.1, page_height * 0.8, page_height * 0.8)

[export, unused_argument(display_index)]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  let rect = menu_rect(page_width, page_height)
  if !is_page_hit(click_x - rect.x, click_y - rect.y, rect.z, rect.w)
    return
  var cockpit = get_f35_cockpit()
  if cockpit != null
    set_f35_menu_open(*cockpit, 3, true)

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let hero = get_watched_not_delayed_hero()
  if hero == null
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return

  let pos = rdata.pos
  let size = rdata.size
  let lw = data.lineWidth

  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  draw_dashed_border(ctx, pos, size, lw)

  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)

  let cellH = size.y
  let w = size.x
  draw_left_panel(ctx, pos.x + w * 0.005, pos.y, cellH, data, lw)
  draw_plane_icon(ctx, pos.x + w * 0.33, pos.y, cellH, fmw, data)
  draw_caution_area(ctx, pos.x + w * 0.40, pos.y, cellH, data, fmw, hero)
  draw_record(ctx, pos.x + w * 0.55, pos.y, cellH, data)
  draw_engine_data(ctx, pos.x + w * 0.63, pos.y, cellH, data, fmw)
  draw_menu(ctx, pos.x + w * 0.75, pos.y, cellH, data, lw)
  draw_iff(ctx, pos.x + w * 0.80, pos.y, data)
  draw_tail_data(ctx, pos.x + w * 0.87, pos.y, cellH, data)


def draw_btn(var ctx : GuiContext&; bx : float; midY : float; lw : float; text : string; active : bool; fctx : StdGuiFontContext) : float
  let txtBox = get_str_bbox(text, text |> length(), fctx)
  let pad = lw * 3.0
  let bw = txtBox.width.x + pad * 2.0
  let bh = txtBox.width.y + pad * 2.0
  let by = midY - bh * 0.5
  if active
    ctx |> set_color(green)
    ctx |> render_box(bx, by, bx + bw, by + bh)
    ctx |> set_color(bgColor)
  else
    ctx |> set_color(green)
    ctx |> render_frame(bx, by, bx + bw, by + bh, lw)
  ctx |> goto_xy(bx + pad, midY + txtBox.width.y * 0.4)
  ctx |> draw_str_scaled(1.0, text, text |> length())
  return bw

def draw_left_panel(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&; lw : float)
  let smallFs = data.fontSize - 3
  ctx |> set_font_ht(smallFs)
  let midY = y + h * 0.5
  let gap = h * 0.06
  var fctxBtn : StdGuiFontContext
  get_font_context(fctxBtn, data.fontId, 0, 0, smallFs)
  var bx = x
  ctx |> set_color(green)
  ctx |> goto_xy(bx, midY + float(smallFs) * 0.4)
  ctx |> draw_str_scaled(1.0, "飞行员健康清单提示", 27)
  bx += h * 2.2
  ctx |> render_ellipse_aa(float2(bx, midY), float2(h * 0.06), h * 0.06, green, green)
  bx += h * 0.15
  bx += draw_btn(ctx, bx, midY, lw, "更改", false, fctxBtn) + gap
  ctx |> set_color(green)
  ctx |> goto_xy(bx, midY + float(smallFs) * 0.4)
  ctx |> draw_str_scaled(1.0, "计划1", 9)
  bx += h * 0.45
  ctx |> set_color(green)
  ctx |> goto_xy(bx, midY - float(smallFs) * 0.2)
  ctx |> draw_str_scaled(1.0, "模式", 6)
  ctx |> goto_xy(bx, midY + float(smallFs) * 0.9)
  ctx |> draw_str_scaled(1.0, "G+惯", 9)
  bx += h * 0.45
  bx += draw_btn(ctx, bx, midY, lw, "准备", false, fctxBtn) + gap
  bx += draw_btn(ctx, bx, midY, lw, "译航", false, fctxBtn) + gap
  bx += draw_btn(ctx, bx, midY, lw, "检查", true, fctxBtn) + gap
  bx += draw_btn(ctx, bx, midY, lw, "格斗", false, fctxBtn) + gap
  bx += draw_btn(ctx, bx, midY, lw, "空面", false, fctxBtn) + gap
  ctx |> set_font_ht(data.fontSize)

def draw_plane_icon(var ctx : GuiContext&; x : float; y : float; h : float; fmw : FlightModelWrap?; data : CanvasParams&)
  let iconH = h * 0.92
  let iconW = iconH * 0.855
  let iconX = x
  let iconY = y + h * 0.04
  if data.planeIcon != null
    render_picture(ctx, data.planeIcon, float2(iconX, iconY), float2(iconW, iconH), green)
  let gearDown = fmw != null ? fmw.fm.appliedCT.gear > 0.9 : false
  let gearColor = gearDown ? green : red
  let ox = iconX + iconW * 0.5
  let gw = iconW * 0.043
  let gh = iconH * 0.050
  ctx |> set_color(gearColor)
  ctx |> render_box(ox - gw, iconY + iconH * 0.18 - gh, ox + gw, iconY + iconH * 0.18 + gh)
  ctx |> render_box(ox - iconW * 0.198 - gw, iconY + iconH * 0.56 - gh, ox - iconW * 0.198 + gw, iconY + iconH * 0.56 + gh)
  ctx |> render_box(ox + iconW * 0.198 - gw, iconY + iconH * 0.56 - gh, ox + iconW * 0.198 + gw, iconY + iconH * 0.56 + gh)

def draw_caution_area(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&; fmw : FlightModelWrap?; hero : Unit?)
  let lineH = float(data.fontSize) * 1.1
  let smallFs = data.fontSize - 2
  ctx |> set_font_ht(smallFs)
  var fctxS : StdGuiFontContext
  get_font_context(fctxS, data.fontId, 0, 0, smallFs)

  var msgTexts : array<string>
  var msgTypes : array<int>
  var hasWarning = false

  let vis = hero.visual
  if vis != null
    var engineFail = false
    var oilFail = false
    var oilLeak = false
    var fuelFail = false
    var fuelLeak = false
    var radarFail = false
    let engineParts = fixed_array("engine1_dm", "engine2_dm", "engine3_dm", "engine4_dm")
    for ep in engineParts
      let pid = get_dm_part_id_by_dm_name(ep)
      if pid >= 0 && *vis |> dm_get_rel_hp(pid) < 0.1
        engineFail = true
    let oilParts = fixed_array("oil1_dm", "oil2_dm", "oil3_dm", "oil4_dm")
    for op in oilParts
      let pid = get_dm_part_id_by_dm_name(op)
      if pid >= 0
        let ohp = *vis |> dm_get_rel_hp(pid)
        if ohp < 0.1
          oilFail = true
        elif ohp < 0.5
          oilLeak = true
    if fmw.fm.leakingFuelTanksNum > 0
      fuelLeak = true
    let fuelParts = fixed_array("tank1_dm", "tank2_dm", "tank3_dm", "tank4_dm", "tank5_dm", "tank6_dm", "tank7_dm", "tank8_dm")
    for fp in fuelParts
      let pid = get_dm_part_id_by_dm_name(fp)
      if pid >= 0 && *vis |> dm_get_rel_hp(pid) < 0.1
        fuelFail = true
    let radarPid = get_dm_part_id_by_dm_name("radar_dm")
    if radarPid >= 0 && *vis |> dm_get_rel_hp(radarPid) < 0.1
      radarFail = true
    if engineFail
      msgTexts |> push("发动机故障")
      msgTypes |> push(2)
    if oilFail
      msgTexts |> push("油液故障")
      msgTypes |> push(2)
    elif oilLeak
      msgTexts |> push("油液泄漏")
      msgTypes |> push(2)
    if fuelFail
      msgTexts |> push("燃油故障")
      msgTypes |> push(2)
    elif fuelLeak
      msgTexts |> push("燃油泄漏")
      msgTypes |> push(2)
    if radarFail
      msgTexts |> push("雷达故障")
      msgTypes |> push(2)

  if fmw != null && fmw.fm.appliedCT.gear < 0.1 && fmw.isOnGround
    msgTexts |> push("起落架故障")
    msgTypes |> push(2)

  let canopyOpen = fmw != null && fmw.cockpitOpenState > 0.1
  if canopyOpen
    msgTexts |> push("舱盖解锁")
    msgTypes |> push(1)
    hasWarning = true

  if fmw != null && fmw.fm.appliedCT.airBrake > 0.1
    msgTexts |> push("减速板开")
    msgTypes |> push(0)

  if fmw != null && fmw.isOnGround && hero != null && hero.speed < 1.0
    msgTexts |> push("停车制动")
    msgTypes |> push(0)

  let now = get_local_time()
  let blinkOn = (now.z % 2) == 0
  let maxLines = 4
  let numLines = min(length(msgTexts), maxLines)

  var failCount = 0
  var maxTextW = 0.0
  for i in range(numLines)
    if msgTypes[i] == 2
      failCount++
    let tw = get_str_bbox(msgTexts[i], msgTexts[i] |> length(), fctxS)
    maxTextW = max(maxTextW, tw.width.x)
  let blockW = maxTextW + h * 0.12

  let firstRowY = y + lineH * 0.3
  if failCount > 0 && blinkOn
    let blockH = lineH * float(failCount)
    ctx |> set_color(red)
    ctx |> render_box(x, firstRowY, x + blockW, firstRowY + blockH)

  for i in range(numLines)
    let rowY = y + lineH * (float(i) + 0.3)
    let mType = msgTypes[i]
    let mText = msgTexts[i]
    if mType == 2
      ctx |> set_color(bgColor)
      ctx |> goto_xy(x + h * 0.05, rowY + lineH * 0.8)
      ctx |> draw_str_scaled(1.0, mText, mText |> length())
    elif mType == 1
      ctx |> set_color(yellow)
      ctx |> render_box(x, rowY, x + blockW, rowY + lineH)
      ctx |> set_color(bgColor)
      ctx |> goto_xy(x + h * 0.05, rowY + lineH * 0.8)
      ctx |> draw_str_scaled(1.0, mText, mText |> length())
    else
      ctx |> set_color(green)
      ctx |> goto_xy(x, rowY + lineH * 0.8)
      ctx |> draw_str_scaled(1.0, mText, mText |> length())

  if failCount > 0 || hasWarning
    let cautionW = h * 1.62
    let alertLines = failCount > 0 ? failCount : 1
    let blockTop = firstRowY
    let blockBot = firstRowY + lineH * float(alertLines)
    let cautionH = blockBot - blockTop
    let cautionX = x + blockW
    let cautionY = blockTop
    let cautionCol = failCount > 0 ? (blinkOn ? red : bgColor) : yellow
    ctx |> set_color(cautionCol)
    ctx |> render_box(cautionX, cautionY, cautionX + cautionW, cautionY + cautionH)
    ctx |> set_color(bgColor)
    ctx |> set_font_ht(data.fontSize + 2)
    var fctxC : StdGuiFontContext
    get_font_context(fctxC, data.fontId, 0, 0, data.fontSize + 2)
    let cautionStr = "警告"
    let cautionBox = get_str_bbox(cautionStr, cautionStr |> length(), fctxC)
    ctx |> goto_xy(cautionX + (cautionW - cautionBox.width.x) * 0.5, cautionY + (cautionH + cautionBox.width.y) * 0.5)
    ctx |> draw_str_scaled(1.0, cautionStr, cautionStr |> length())
    ctx |> set_font_ht(smallFs)

  ctx |> set_font_ht(data.fontSize)




def draw_record(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.1
  var fctxR : StdGuiFontContext
  get_font_context(fctxR, data.fontId, 0, 0, data.fontSize)
  let recBox = get_str_bbox("录制", 6, fctxR)
  ctx |> set_color(colCyan)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "录制", "录制" |> length())

  let sqSize = h * 0.15
  let sqX = x + recBox.width.x + h * 0.05
  ctx |> set_color(red)
  ctx |> render_box(sqX, y + lineH - recBox.width.y, sqX + sqSize, y + lineH - recBox.width.y + sqSize)

  let now = get_local_time()
  let timeStr = "{fmt(":02d", now.x)}:{fmt(":02d", now.y)}:{fmt(":02d", now.z)}"
  ctx |> set_color(green)
  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, timeStr, timeStr |> length())



def draw_menu(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&; lw : float)
  let menuW = h * 0.8
  let menuH = h * 0.8
  let mx = x + h * 0.1
  let my = y + h * 0.1
  ctx |> set_color(white)
  for li in range(0, 5)
    let t = float(li) * 0.25
    let hLine <- to_array_move(fixed_array<float2>(float2(mx, my + menuH * t), float2(mx + menuW, my + menuH * t)))
    ctx |> render_line_aa(hLine, false, lw * 0.5, float2(0., 0.), white)
    let vLine <- to_array_move(fixed_array<float2>(float2(mx + menuW * t, my), float2(mx + menuW * t, my + menuH)))
    ctx |> render_line_aa(vLine, false, lw * 0.5, float2(0., 0.), white)
  ctx |> set_color(green)
  ctx |> set_font_ht(data.fontSize)
  var fctxM : StdGuiFontContext
  get_font_context(fctxM, data.fontId, 0, 0, data.fontSize)
  let menuStr = "菜单"
  let menuBox = get_str_bbox(menuStr, menuStr |> length(), fctxM)
  ctx |> goto_xy(mx + (menuW - menuBox.width.x) * 0.5, my + (menuH + menuBox.width.y) * 0.5)
  ctx |> draw_str_scaled(1.0, menuStr, menuStr |> length())

def draw_iff(var ctx : GuiContext&; x : float; y : float; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.1
  ctx |> set_color(white)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "IFF", 3)
  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "7000", 4)


def draw_engine_gauge(var ctx : GuiContext&; cx : float; cy : float; r : float; lw : float; value : float; lbl_text : string; data : CanvasParams&)
  let maxVal = 1.1
  let arcSpan = PI * 1.65
  let arcStart = -PI * 0.75
  let normalEnd = arcStart + (1.0 / maxVal) * arcSpan
  let arcEnd = arcStart + arcSpan
  ctx |> render_sector_aa(float2(cx, cy), float2(r), float2(arcStart, normalEnd), lw, green, E3DCOLOR(0x00000000))
  ctx |> render_sector_aa(float2(cx, cy), float2(r), float2(normalEnd, arcEnd), lw, red, E3DCOLOR(0x00000000))
  let clamped = clamp(value, 0.0, maxVal)
  let angle = arcStart + (clamped / maxVal) * arcSpan
  let needleCol = value > 1.0 ? red : green
  let needleTip = float2(cx + cos(angle) * r * 0.85, cy + sin(angle) * r * 0.85)
  let nl <- to_array_move(fixed_array<float2>(float2(cx, cy), needleTip))
  ctx |> render_line_aa(nl, false, lw * 1.5, float2(0., 0.), needleCol)
  ctx |> set_font_ht(data.fontSize - 4)
  let pctStr = "{roundi(value * 100.0)}"
  ctx |> set_color(value > 1.0 ? red : green)
  var fctxG : StdGuiFontContext
  get_font_context(fctxG, data.fontId, 0, 0, data.fontSize - 4)
  let pctBox = get_str_bbox(pctStr, pctStr |> length(), fctxG)
  ctx |> goto_xy(cx - pctBox.width.x * 0.5, cy + r * 0.85)
  ctx |> draw_str_scaled(1.0, pctStr, pctStr |> length())
  ctx |> set_color(white)
  let lblBox = get_str_bbox(lbl_text, lbl_text |> length(), fctxG)
  ctx |> goto_xy(cx - lblBox.width.x * 0.5, cy - r * 1.15)
  ctx |> draw_str_scaled(1.0, lbl_text, lbl_text |> length())

def draw_engine_data(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&; fmw : FlightModelWrap?)
  let lw = data.lineWidth
  let thr1 = clamp(fmw.fm.appliedCT.getPower(0), 0.0, 1.1)
  let thr2 = clamp(fmw.fm.appliedCT.getPower(1), 0.0, 1.1)
  let r = h * 0.32
  let g1cx = x + r + h * 0.05
  let g2cx = g1cx + r * 2.5
  let gcy = y + h * 0.50
  draw_engine_gauge(ctx, g1cx, gcy, r, lw, thr1, "L", data)
  draw_engine_gauge(ctx, g2cx, gcy, r, lw, thr2, "R", data)
  let lineH = float(data.fontSize - 3) * 1.1
  ctx |> set_font_ht(data.fontSize - 3)
  let infoX = g2cx + r * 1.5
  ctx |> set_color(white)
  ctx |> goto_xy(infoX, y + lineH)
  ctx |> draw_str_scaled(1.0, "推力", 6)
  ctx |> set_color(green)
  let thrStr = "{roundi((thr1 + thr2) * 0.5 * 100.0)}%"
  ctx |> goto_xy(infoX, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, thrStr, thrStr |> length())
  ctx |> set_color(white)
  ctx |> goto_xy(infoX, y + lineH * 3.5)
  ctx |> draw_str_scaled(1.0, "油量", 6)
  let fuelState = get_fuel_state(fmw.fm.M) <| $(_idx : int; _cur, _mx : float)
    pass
  ctx |> set_color(green)
  let fuelStr = "{roundi(fuelState.current)}"
  ctx |> goto_xy(infoX, y + lineH * 4.5)
  ctx |> draw_str_scaled(1.0, fuelStr, fuelStr |> length())
  ctx |> set_font_ht(data.fontSize)

def draw_tail_data(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&)
  let lineH = float(data.fontSize - 3) * 1.1
  ctx |> set_font_ht(data.fontSize - 3)
  ctx |> set_color(green)

  let now = get_local_time()
  let timeStr = "{fmt(":02d", now.x)}:{fmt(":02d", now.y)}:{fmt(":02d", now.z)}"
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "时间", "时间" |> length())
  ctx |> goto_xy(x + h * 1.2, y + lineH)
  ctx |> draw_str_scaled(1.0, timeStr, timeStr |> length())

  ctx |> goto_xy(x, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "地形回避", "地形回避" |> length())
  ctx |> goto_xy(x + h * 1.5, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "风", "风" |> length())

  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "最低高度 0000", "最低高度 0000" |> length())
  ctx |> goto_xy(x + h * 1.5, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "285*/ 2", "285*/ 2" |> length())

  ctx |> set_font_ht(data.fontSize)
