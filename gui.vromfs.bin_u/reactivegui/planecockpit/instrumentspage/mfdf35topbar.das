require darg
require DagorStdGuiRender
require DagorMath
require DagorDataBlock
require FlightModelWrap
require HeroManager
require Unit
require Weapon
require math
require strings
require DagorTime
require app
require hud
require Plane
require WTDamageModel
require dm
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let yellow = E3DCOLOR(0xFFFFDD00)
let red = E3DCOLOR(0xFFFF2020)
let cyan = E3DCOLOR(0xFF00C8FF)
let bgColor = E3DCOLOR(0xFF0A0A0A)

def draw_text(var ctx : GuiContext&; px : float; py : float; col : E3DCOLOR; text : string)
  ctx |> set_color(col)
  ctx |> goto_xy(px, py)
  ctx |> draw_str_scaled(1.0, text, text |> length())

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
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

def menu_rect(page_width, page_height : float) : float4
  return float4(page_width * 0.74 + page_height * 0.1, page_height * 0.1, page_height * 0.8, page_height * 0.8)

def swap_f35_halves(var cockpit : FlightModelCockpit&)
  var restoreOrder : array<tuple<group : int; regions : int>>
  for _layer in range(2)
    for group in range(4)
      let index = get_f35_display_index(cockpit, "big_{group + 1}")
      let regions = cockpit |> getMfdDisplayExpandedRegionCount(index)
      if regions > 0
        restoreOrder |> push((group = group, regions = regions), 0)
        resize_f35_placement(cockpit, group, 1)

  var menuOpen : bool[4]
  var swapped = false
  using() <| $(var layout : DataBlock)
    for group in range(4)
      let dest = group ^ 2
      menuOpen[dest] = is_f35_menu_open(cockpit, group)
      add_layout_placement(layout, "big_{dest + 1}", cockpit |> getMfdPageName("big_{group + 1}"))
      for offset in range(2)
        let page = cockpit |> getMfdPageName("aux_{group * 2 + offset + 1}")
        add_layout_placement(layout, "aux_{dest * 2 + offset + 1}", page)
    swapped = cockpit |> updateMfdLayout(layout)

  for page in restoreOrder
    resize_f35_placement(cockpit, swapped ? (page.group ^ 2) : page.group, page.regions)

  if swapped
    for group in range(4)
      set_f35_aux_hidden(cockpit, group, menuOpen[group])
  update_f35_menu_visibility(cockpit)

def swap_rect(page_width, page_height : float) : float4
  let width = page_height * 1.3
  return float4((page_width - width) * 0.5, 0.0, width, page_height)

[export, unused_argument(display_index)]
def get_top_bar_button_bound(page_width, page_height : float; display_index, button_index, component : int) : float
  let rect = button_index == 0 ? swap_rect(page_width, page_height) : menu_rect(page_width, page_height)
  return rect[component]

[export, unused_argument(display_index)]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  var cockpit = get_f35_cockpit()
  if cockpit == null
    return

  let swapRect = swap_rect(page_width, page_height)
  if is_page_hit(click_x - swapRect.x, click_y - swapRect.y, swapRect.z, swapRect.w)
    swap_f35_halves(*cockpit)
    return

  let rect = menu_rect(page_width, page_height)
  if is_page_hit(click_x - rect.x, click_y - rect.y, rect.z, rect.w)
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
  draw_rgb(ctx, pos.x + w * 0.005, pos.y, cellH)
  draw_throttle_gauge(ctx, pos.x + w * 0.02, pos.y, cellH, lw, fmw)
  draw_fuel_data(ctx, pos.x + w * 0.07, pos.y, data, fmw)
  draw_weapon_counts(ctx, pos.x + w * 0.12, pos.y, data, hero)
  draw_plane_icon(ctx, pos.x + w * 0.19, pos.y, cellH, fmw, data)
  draw_caution_area(ctx, pos.x + w * 0.25, pos.y, cellH, data, fmw, hero)
  draw_ap_at(ctx, pos.x + w * 0.44, pos.y, cellH)
  draw_sw_ap(ctx, pos.x + w * 0.5 - cellH * 0.55, pos.y, cellH, data, lw)
  draw_radio(ctx, pos.x + w * 0.55, pos.y, data)
  draw_record(ctx, pos.x + w * 0.66, pos.y, cellH, data)
  draw_menu(ctx, pos, size, data, lw)
  draw_iff(ctx, pos.x + w * 0.80, pos.y, data)
  draw_man(ctx, pos.x + w * 0.83, pos.y, data)
  draw_tail_data(ctx, pos.x + w * 0.87, pos.y, cellH, data)


def draw_rgb(var ctx : GuiContext&; x : float; y : float; h : float)
  ctx |> set_color(red)
  ctx |> goto_xy(x, y + h * 0.3)
  ctx |> draw_str_scaled(1.0, "R", 1)
  ctx |> set_color(green)
  ctx |> goto_xy(x, y + h * 0.6)
  ctx |> draw_str_scaled(1.0, "G", 1)
  ctx |> set_color(cyan)
  ctx |> goto_xy(x, y + h * 0.9)
  ctx |> draw_str_scaled(1.0, "B", 1)


def draw_throttle_gauge(var ctx : GuiContext&; x : float; y : float; h : float; lw : float; fmw : FlightModelWrap?)
  let r = h * 0.35
  let cx = x + r + h * 0.1
  let cy = y + h * 0.5
  let thr = clamp(fmw.fm.appliedCT.getPower(0), 0.0, 1.0)
  let angle = -PI * 0.75 + thr * PI * 1.5

  ctx |> render_sector_aa(float2(cx, cy), float2(r), float2(-PI * 0.75, PI * 0.75), lw, green, E3DCOLOR(0x00000000))

  let needleTip = float2(cx + cos(angle) * r * 0.85, cy + sin(angle) * r * 0.85)
  let nl <- to_array_move(fixed_array<float2>(float2(cx, cy), needleTip))
  ctx |> render_line_aa(nl, false, lw * 1.5, float2(0., 0.), green)

  ctx |> set_color(green)
  let pctStr = "{roundi(thr * 100.0)}"
  ctx |> goto_xy(cx - r * 0.95, y + h * 0.95)
  ctx |> draw_str_scaled(1.0, pctStr, pctStr |> length())


def draw_fuel_data(var ctx : GuiContext&; x : float; y : float; data : CanvasParams&; _fmw : FlightModelWrap?)
  let lineH = float(data.fontSize) * 1.1
  ctx |> set_font_ht(data.fontSize - 2)
  // TODO: G/T/I/E fuel readout requires get_fuel_state(fm.M) which needs mutable FuelModel access
  ctx |> set_color(white)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "G --.-", "G --.-" |> length())
  ctx |> set_color(green)
  ctx |> goto_xy(x, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "T --.-", "T --.-" |> length())
  ctx |> goto_xy(x, y + lineH * 3.2)
  ctx |> draw_str_scaled(1.0, "I --.-", "I --.-" |> length())
  ctx |> goto_xy(x, y + lineH * 4.4)
  ctx |> draw_str_scaled(1.0, "E  0.0", "E  0.0" |> length())
  ctx |> set_font_ht(data.fontSize)


def draw_weapon_counts(var ctx : GuiContext&; x : float; y : float; data : CanvasParams&; hero : Unit?)
  let wc = hero.weap
  if wc == null
    return

  let gunCount = (*wc).Weapons.countBullets(int(WeaponTriggerType.CANNONS_TRIGGER)) + (*wc).Weapons.countBullets(int(WeaponTriggerType.MACHINE_GUNS_TRIGGER)) + (*wc).Weapons.countBullets(int(WeaponTriggerType.ADDITIONAL_GUNS_TRIGGER))
  let bombCount = (*wc).Weapons.countBullets(int(WeaponTriggerType.BOMBS_TRIGGER)) + (*wc).Weapons.countBullets(int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER))
  var mrmCount = 0
  var srmCount = 0
  let aamWeapons = (*wc).Weapons.getWeaponsByTrigType(int(WeaponTriggerType.AAM_TRIGGER))
  for wi in range(0, aamWeapons.length())
    let w = aamWeapons[wi]
    if w == null
      continue
    let gType = get_weapon_guidance_type(w)
    let isIr = gType == GuidanceType.TYPE_INVALID || gType == GuidanceType.TYPE_OPTICAL
    if isIr
      srmCount += w.countBullets
    else
      mrmCount += w.countBullets

  let lineH = float(data.fontSize) * 1.1
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(green)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "{mrmCount} MRM", "{mrmCount} MRM" |> length())
  ctx |> goto_xy(x, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "{srmCount} SRM", "{srmCount} SRM" |> length())
  ctx |> set_color(white)
  ctx |> goto_xy(x, y + lineH * 3.0)
  let gunStr = "{fmt(":03d", gunCount)} GUN"
  ctx |> draw_str_scaled(1.0, gunStr, gunStr |> length())
  ctx |> set_color(cyan)
  ctx |> goto_xy(x, y + lineH * 4.0)
  let bombStr = "{bombCount} BOMB-C"
  ctx |> draw_str_scaled(1.0, bombStr, bombStr |> length())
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
  let gw = iconW * 0.054
  let gh = iconH * 0.063
  ctx |> set_color(gearColor)
  ctx |> render_box(ox - gw, iconY + iconH * 0.18 - gh, ox + gw, iconY + iconH * 0.18 + gh)
  ctx |> render_box(ox - iconW * 0.198 - gw, iconY + iconH * 0.53 - gh, ox - iconW * 0.198 + gw, iconY + iconH * 0.53 + gh)
  ctx |> render_box(ox + iconW * 0.198 - gw, iconY + iconH * 0.53 - gh, ox + iconW * 0.198 + gw, iconY + iconH * 0.53 + gh)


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
      msgTexts |> push("ENGINE FAILURE")
      msgTypes |> push(2)
    if oilFail
      msgTexts |> push("OIL FAILURE")
      msgTypes |> push(2)
    elif oilLeak
      msgTexts |> push("OIL LEAK")
      msgTypes |> push(2)
    if fuelFail
      msgTexts |> push("FUEL FAILURE")
      msgTypes |> push(2)
    elif fuelLeak
      msgTexts |> push("FUEL LEAK")
      msgTypes |> push(2)
    if radarFail
      msgTexts |> push("RADAR FAILURE")
      msgTypes |> push(2)

  if fmw != null && fmw.fm.appliedCT.gear < 0.1 && fmw.isOnGround
    msgTexts |> push("GEAR FAILURE")
    msgTypes |> push(2)

  let canopyOpen = fmw != null && fmw.cockpitOpenState > 0.1
  if canopyOpen
    msgTexts |> push("CANOPY UNLOCKED")
    msgTypes |> push(1)
    hasWarning = true

  if fmw != null && fmw.fm.appliedCT.airBrake > 0.1
    msgTexts |> push("AIRBRAKE EXTENDED")
    msgTypes |> push(0)

  if fmw != null && fmw.isOnGround && hero != null && hero.speed < 1.0
    msgTexts |> push("PARKING BRAKE")
    msgTypes |> push(0)

  let now = get_local_time()
  let blinkOn = (now.z % 2) == 0
  let maxLines = 4
  let numLines = min(length(msgTexts), maxLines)

  var failCount = 0
  for i in range(numLines)
    if msgTypes[i] == 2
      failCount++

  let firstRowY = y + lineH * 0.3
  if failCount > 0 && blinkOn
    let blockH = lineH * float(failCount)
    ctx |> set_color(red)
    ctx |> render_box(x, firstRowY, x + h * 3.15, firstRowY + blockH)

  for i in range(numLines)
    let rowY = y + lineH * (float(i) + 0.3)
    let mType = msgTypes[i]
    let mText = msgTexts[i]
    if mType == 2
      ctx |> set_color(bgColor)
      ctx |> goto_xy(x + h * 0.05, rowY + lineH * 0.8)
      ctx |> draw_str_scaled(1.0, mText, mText |> length())
    elif mType == 1
      let strBox = get_str_bbox(mText, mText |> length(), fctxS)
      ctx |> set_color(yellow)
      ctx |> render_box(x, rowY, x + strBox.width.x + h * 0.1, rowY + lineH)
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
    let cautionX = x + h * 1.4
    let cautionY = blockTop
    let cautionCol = failCount > 0 ? (blinkOn ? red : bgColor) : yellow
    ctx |> set_color(cautionCol)
    ctx |> render_box(cautionX, cautionY, cautionX + cautionW, cautionY + cautionH)
    ctx |> set_color(bgColor)
    ctx |> set_font_ht(data.fontSize + 2)
    var fctxC : StdGuiFontContext
    get_font_context(fctxC, data.fontId, 0, 0, data.fontSize + 2)
    let cautionStr = "CAUTION"
    let cautionBox = get_str_bbox(cautionStr, cautionStr |> length(), fctxC)
    ctx |> goto_xy(cautionX + (cautionW - cautionBox.width.x) * 0.5, cautionY + (cautionH + cautionBox.width.y) * 0.5)
    ctx |> draw_str_scaled(1.0, cautionStr, cautionStr |> length())
    ctx |> set_font_ht(smallFs)

  ctx |> set_font_ht(data.fontSize)


def draw_ap_at(var ctx : GuiContext&; x : float; y : float; h : float)
  ctx |> set_color(white)
  ctx |> goto_xy(x, y + h * 0.35)
  ctx |> draw_str_scaled(1.0, "AP", 2)
  ctx |> goto_xy(x, y + h * 0.75)
  ctx |> draw_str_scaled(1.0, "AT", 2)


def draw_sw_ap(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&; lw : float)
  let cx = x + h * 0.55
  let cy = y + h * 0.5
  let triH = h * 0.38
  let triW = h * 0.38
  let gap = h * 0.2

  ctx |> set_color(cyan)
  ctx |> set_font_ht(data.fontSize)
  var fctxSw : StdGuiFontContext
  get_font_context(fctxSw, data.fontId, 0, 0, data.fontSize)
  let swBox = get_str_bbox("SW", 2, fctxSw)
  let apBox = get_str_bbox("AP", 2, fctxSw)
  let textHalfH = swBox.width.y * 0.55

  let sides = fixed_array(-1.0, 1.0)
  for side in sides
    let innerX = cx + side * gap
    let outerX = cx + side * (gap + triW)
    let seg1 <- to_array_move(fixed_array<float2>(float2(outerX, cy), float2(innerX, cy - triH)))
    ctx |> render_line_aa(seg1, false, lw * 1.5, float2(0., 0.), cyan)
    let seg2 <- to_array_move(fixed_array<float2>(float2(innerX, cy - triH), float2(innerX, cy - textHalfH)))
    ctx |> render_line_aa(seg2, false, lw * 1.5, float2(0., 0.), cyan)
    let seg3 <- to_array_move(fixed_array<float2>(float2(innerX, cy + textHalfH), float2(innerX, cy + triH)))
    ctx |> render_line_aa(seg3, false, lw * 1.5, float2(0., 0.), cyan)
    let seg4 <- to_array_move(fixed_array<float2>(float2(innerX, cy + triH), float2(outerX, cy)))
    ctx |> render_line_aa(seg4, false, lw * 1.5, float2(0., 0.), cyan)

  ctx |> goto_xy(cx - gap - swBox.width.x + h * 0.125, cy + swBox.width.y * 0.5)
  ctx |> draw_str_scaled(1.0, "SW", 2)
  ctx |> goto_xy(cx + gap - h * 0.125, cy + apBox.width.y * 0.5)
  ctx |> draw_str_scaled(1.0, "AP", 2)
  ctx |> set_font_ht(data.fontSize)


def draw_radio(var ctx : GuiContext&; x : float; y : float; data : CanvasParams&)
  let lineH = float(data.fontSize - 2) * 1.1
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(green)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "A V 124.850 com", "A V 124.850 com" |> length())
  ctx |> goto_xy(x, y + lineH * 2.85)
  ctx |> draw_str_scaled(1.0, "B V 124.850 com", "B V 124.850 com" |> length())
  ctx |> goto_xy(x, y + lineH * 4.7)
  ctx |> draw_str_scaled(1.0, "C V 124.850 com", "C V 124.850 com" |> length())
  ctx |> set_font_ht(data.fontSize)


def draw_record(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.1
  var fctxR : StdGuiFontContext
  get_font_context(fctxR, data.fontId, 0, 0, data.fontSize)
  let recBox = get_str_bbox("RECORD", 6, fctxR)
  ctx |> set_color(cyan)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "RECORD", "RECORD" |> length())

  let sqSize = h * 0.15
  let sqX = x + recBox.width.x + h * 0.05
  ctx |> set_color(red)
  ctx |> render_box(sqX, y + lineH - recBox.width.y, sqX + sqSize, y + lineH - recBox.width.y + sqSize)

  let now = get_local_time()
  let timeStr = "{fmt(":02d", now.x)}:{fmt(":02d", now.y)}:{fmt(":02d", now.z)}"
  ctx |> set_color(green)
  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, timeStr, timeStr |> length())


def draw_menu(var ctx : GuiContext&; pos, size : float2; data : CanvasParams&; lw : float)
  let rect = menu_rect(size.x, size.y)
  let menuW = rect.z
  let menuH = rect.w
  let mx = pos.x + rect.x
  let my = pos.y + rect.y

  ctx |> set_color(white)
  for li in range(0, 5)
    let t = float(li) * 0.25
    let hLine <- to_array_move(fixed_array<float2>(float2(mx, my + menuH * t), float2(mx + menuW, my + menuH * t)))
    ctx |> render_line_aa(hLine, false, lw * 0.5, float2(0., 0.), white)
    let vLine <- to_array_move(fixed_array<float2>(float2(mx + menuW * t, my), float2(mx + menuW * t, my + menuH)))
    ctx |> render_line_aa(vLine, false, lw * 0.5, float2(0., 0.), white)

  ctx |> set_color(cyan)
  ctx |> set_font_ht(data.fontSize)
  var fctxM : StdGuiFontContext
  get_font_context(fctxM, data.fontId, 0, 0, data.fontSize)
  let menuStr = "MENU"
  let menuBox = get_str_bbox(menuStr, menuStr |> length(), fctxM)
  ctx |> goto_xy(mx + (menuW - menuBox.width.x) * 0.5, my + (menuH + menuBox.width.y) * 0.5)
  ctx |> draw_str_scaled(1.0, menuStr, menuStr |> length())
  ctx |> set_font_ht(data.fontSize)


def draw_iff(var ctx : GuiContext&; x : float; y : float; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.1
  ctx |> set_color(white)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "IFF", 3)
  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "7000", 4)


def draw_man(var ctx : GuiContext&; x : float; y : float; data : CanvasParams&)
  let lineH = float(data.fontSize) * 1.1
  ctx |> set_color(white)
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "MAN", 3)
  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "00", 2)


def draw_tail_data(var ctx : GuiContext&; x : float; y : float; h : float; data : CanvasParams&)
  let lineH = float(data.fontSize - 3) * 1.1
  ctx |> set_font_ht(data.fontSize - 3)
  ctx |> set_color(green)

  let now = get_local_time()
  let timeStr = "{fmt(":02d", now.x)}:{fmt(":02d", now.y)}:{fmt(":02d", now.z)}"
  ctx |> goto_xy(x, y + lineH)
  ctx |> draw_str_scaled(1.0, "TIMECLI", "TIMECLI" |> length())
  ctx |> goto_xy(x + h * 1.2, y + lineH)
  ctx |> draw_str_scaled(1.0, timeStr, timeStr |> length())

  ctx |> goto_xy(x, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "GCAS AUTO", "GCAS AUTO" |> length())
  ctx |> goto_xy(x + h * 1.5, y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "WIND", "WIND" |> length())

  ctx |> goto_xy(x, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "ALOW 0000", "ALOW 0000" |> length())
  ctx |> goto_xy(x + h * 1.5, y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "285*/ 2", "285*/ 2" |> length())

  ctx |> set_font_ht(data.fontSize)
