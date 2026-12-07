require app
require DagorMath
require DagorStdGuiRender
require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require FlightModelWrap
require HeroManager
require math
require strings
require Unit
require Weapon
require Plane
require hud

let colCyan = E3DCOLOR(Color4(float4(0.0, 0.85, 1.0, 1.)))
let colGreen = E3DCOLOR(0xFF00DD00)
let colWhite = E3DCOLOR(0xFFFFFFFF)
let colRed = E3DCOLOR(0xFFFF2020)
let colBgBlack = E3DCOLOR(0xFF000000)

struct CanvasParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5
  planeIcon : Picture?
  aamPic : Picture?
  aim9Pic : Picture?
  bombsPic : Picture?
  kabPic : Picture?
  gbuPic : Picture?
  rocketsPic : Picture?
  ptbPic : Picture?
  sdbPic : Picture?

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def setup(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)
  storage.lineWidth = props |> getFloat("lineWidth", 1.5)
  storage.planeIcon = props |> getPicture("planeIcon")
  storage.aamPic = props |> getPicture("aamPic")
  storage.aim9Pic = props |> getPicture("aim9Pic")
  storage.bombsPic = props |> getPicture("bombsPic")
  storage.kabPic = props |> getPicture("kabPic")
  storage.gbuPic = props |> getPicture("gbuPic")
  storage.rocketsPic = props |> getPicture("rocketsPic")
  storage.ptbPic = props |> getPicture("ptbPic")
  storage.sdbPic = props |> getPicture("sdbPic")

def load_slots(var slots : array<int>&; var curAmmo : array<int>&; var triggers : array<int>&; var guidance : array<int>&; var max_bullets : array<int>&; hero : Unit?) : int
  get_weapon_slots() <| $(var tmp : array<int>#)
    slots := tmp
  get_weapon_slots_curr_ammo() <| $(var tmp : array<int>#)
    curAmmo := tmp
  get_weapon_slots_trigger() <| $(var tmp : array<int>#)
    triggers := tmp
  let numSlots = length(slots)
  if hero != null
    let wc = hero.weap
    if wc != null
      let allWeapons = (*wc).Weapons.getAllWeapons()
      for wi in range(0, allWeapons.length())
        if wi < hero.slotIdByWeaponId.length()
          let slotId = hero.slotIdByWeaponId[wi]
          if slotId > 0
            let w = allWeapons[wi]
            if w != null
              if w.trigger_no == int(WeaponTriggerType.AAM_TRIGGER) || w.trigger_no == int(WeaponTriggerType.AGM_TRIGGER) || w.trigger_no == int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER)
                guidance |> push(int(get_weapon_guidance_type(w)))
              else
                guidance |> push(int(GuidanceType.TYPE_INVALID))
              max_bullets |> push(w.prop.bullets)
  return numSlots

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let hero = get_watched_not_delayed_hero()
  if hero == null
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return
  let wc = hero.weap
  if wc == null
    return

  let pos = rdata.pos
  let size = rdata.size
  let lw = data.lineWidth
  ctx |> set_color(colBgBlack)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  ctx |> set_color(colCyan)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize)

  var fctx : StdGuiFontContext
  get_font_context(fctx, data.fontId, 0, 0, data.fontSize)

  let isCompact = size.y < 350.0

  let iconH = size.y * 1.0
  let iconW = iconH * 0.855
  let iconX = pos.x + (size.x - iconW) * 0.55
  let iconY = pos.y
  let iconCenterX = iconX + iconW * 0.5

  if isCompact
    ctx |> set_viewport(pos.x, pos.y, pos.x + size.x, pos.y + size.y)

  if data.planeIcon != null
    render_picture(ctx, data.planeIcon, float2(iconX, iconY), float2(iconW, iconH), colWhite)

  var slots : array<int>
  var curAmmo : array<int>
  var triggers : array<int>
  var guidance : array<int>
  var maxBullets : array<int>
  let numSlots = load_slots(slots, curAmmo, triggers, guidance, maxBullets, hero)
  let selectedSlot = get_selected_weapon_slot()

  var selTrigger = -1
  var selGType = int(GuidanceType.TYPE_INVALID)
  let maxSlots = min(numSlots, 10)
  for si in range(0, maxSlots)
    if si >= length(triggers)
      break
    if slots[si] == selectedSlot
      selTrigger = triggers[si]
      selGType = si < length(guidance) ? guidance[si] : int(GuidanceType.TYPE_INVALID)
      break

  if !isCompact
    draw_header(ctx, pos, size, data, fctx, fmw, iconCenterX, selTrigger)

  let pylonY = iconY + iconH * 0.52
  let pylonLeft = iconX - iconW * 0.02
  let pylonW = iconW * 1.025
  let wpnIconH = size.y * 0.22
  let wpnIconW = wpnIconH * (isCompact ? 0.185 : 0.21)

  let stationPos = fixed_array(0.12, 0.2, 0.3, 0.38, 0.45, 0.55, 0.62, 0.7, 0.8, 0.88)

  for i in range(0, maxSlots)
    if i >= length(curAmmo) || i >= length(triggers)
      break
    let station = slots[i]
    if station < 0 || curAmmo[i] < 0
      continue
    let stIdx = clamp(station - 1, 0, 9)
    let stationX = pylonLeft + pylonW * stationPos[stIdx]
    let distFromCenter = abs(float(station) - 5.5) / 4.5
    let stationYoff = distFromCenter * iconH * 0.08
    let sP = float2(stationX, pylonY + stationYoff)
    if !isCompact
      ctx |> set_color(colWhite)
      let numStr = "{station}"
      let numBox = get_str_bbox(numStr, numStr |> length(), fctx)
      ctx |> goto_xy(sP.x - numBox.width.x * 0.5, sP.y - wpnIconH * 0.6)
      ctx |> draw_str_scaled(1.0, numStr, numStr |> length())
    let ammo = curAmmo[i]
    let trigger = triggers[i]
    let gType = i < length(guidance) ? guidance[i] : int(GuidanceType.TYPE_INVALID)
    let isSelected = ammo > 0 && selTrigger >= 0 && trigger == selTrigger && gType == selGType
    let wpnBullets = i < length(maxBullets) ? maxBullets[i] : 1
    draw_weapon_at_slot(ctx, sP, data, lw, fctx, trigger, ammo, isSelected, gType, wpnBullets, wpnIconH, wpnIconW)

  if isCompact
    ctx |> restore_viewport()
  else
    draw_countermeasures(ctx, pos, size, data, fctx, hero, iconCenterX)
    draw_door_status(ctx, pos, size, data, lw, fctx, fmw)

// -- Header --
def draw_header(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fctx : StdGuiFontContext; fmw : FlightModelWrap?; icon_center_x : float; sel_trigger : int)
  ctx |> set_color(colGreen)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, "武器", 6)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + float(data.fontSize) * 2.4)
  ctx |> draw_str_scaled(1.0, "导航", 6)

  let isArmed = fmw != null ? !(fmw.isOnGround || fmw.fm.input.currentAlt < fmw.minAltitudeForDropShells) : false
  let safeStr = isArmed ? "解锁" : "保险"
  let safeCol = isArmed ? colGreen : colWhite
  ctx |> set_color(safeCol)
  let safeBox = get_str_bbox(safeStr, safeStr |> length(), fctx)
  ctx |> goto_xy(icon_center_x - safeBox.width.x * 0.5, pos.y + size.y * 0.05 + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, safeStr, safeStr |> length())
  // Right side labels - highlight active mode
  let isAA = sel_trigger == int(WeaponTriggerType.AAM_TRIGGER)
  let isAG = sel_trigger == int(WeaponTriggerType.AGM_TRIGGER) || sel_trigger == int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER)
  let isDrop = sel_trigger == int(WeaponTriggerType.BOMBS_TRIGGER) || sel_trigger == int(WeaponTriggerType.ROCKETS_TRIGGER)
  let lineH = float(data.fontSize) * 1.3
  let rx = pos.x + size.x * 0.88
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(isArmed ? colGreen : colWhite)
  ctx |> goto_xy(rx, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "攻击", 6)
  ctx |> set_color(isAA ? colGreen : colWhite)
  ctx |> goto_xy(rx, pos.y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "空空", 6)
  ctx |> set_color(isAG ? colGreen : colWhite)
  ctx |> goto_xy(rx, pos.y + lineH * 3.5)
  ctx |> draw_str_scaled(1.0, "空地", 6)
  ctx |> set_color(isDrop ? colGreen : colWhite)
  ctx |> goto_xy(rx, pos.y + lineH * 5.0)
  ctx |> draw_str_scaled(1.0, "投放", 6)
  ctx |> set_color(isAA || isAG ? colGreen : colWhite)
  ctx |> goto_xy(rx, pos.y + lineH * 6.5)
  ctx |> draw_str_scaled(1.0, "单发", 6)
  ctx |> set_font_ht(data.fontSize)

// -- Weapon at pylon --
def draw_weapon_at_slot(var ctx : GuiContext&; sPos : float2; data : CanvasParams&; lw : float; fctx : StdGuiFontContext; trigger : int; ammo : int; is_selected : bool; gType : int; max_bullets : int; iconH : float; iconW : float)
  let hasAmmo = ammo > 0
  let col = is_selected ? colGreen : (hasAmmo ? colWhite : colRed)
  let halfH = iconH * 0.5
  let iPos = float2(sPos.x - iconW * 0.5, sPos.y - halfH)
  let iSize = float2(iconW, iconH)
  if trigger == int(WeaponTriggerType.AAM_TRIGGER) || trigger == int(WeaponTriggerType.AGM_TRIGGER)
    let isIr = gType == int(GuidanceType.TYPE_INVALID) || gType == int(GuidanceType.TYPE_OPTICAL)
    if isIr && data.aim9Pic != null
      render_picture(ctx, data.aim9Pic, iPos, iSize, col)
    elif data.aamPic != null
      render_picture(ctx, data.aamPic, iPos, iSize, col)
  elif trigger == int(WeaponTriggerType.BOMBS_TRIGGER)
    if data.bombsPic != null
      render_picture(ctx, data.bombsPic, iPos, iSize, col)
  elif trigger == int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER)
    let isLaser = gType == int(GuidanceType.TYPE_LASER_ILLUMINATION) || gType == int(GuidanceType.TYPE_LASER_BEAM)
    let isGnss = gType == int(GuidanceType.TYPE_GNSS)
    let isOpticalBomb = gType == int(GuidanceType.TYPE_OPTICAL)
    if isLaser && data.gbuPic != null
      render_picture(ctx, data.gbuPic, iPos, iSize, col)
    elif (isGnss && max_bullets > 1 || isOpticalBomb) && data.sdbPic != null
      render_picture(ctx, data.sdbPic, iPos, iSize, col)
    elif data.kabPic != null
      render_picture(ctx, data.kabPic, iPos, iSize, col)
  elif trigger == int(WeaponTriggerType.ROCKETS_TRIGGER)
    if data.rocketsPic != null
      render_picture(ctx, data.rocketsPic, iPos, iSize, col)
  elif trigger == int(WeaponTriggerType.EXTERNAL_FUEL_TANKS_TRIGGER)
    if data.ptbPic != null
      render_picture(ctx, data.ptbPic, iPos, iSize, col)
  elif trigger == int(WeaponTriggerType.TARGETING_POD_TRIGGER)
    ctx |> set_color(colCyan)
    ctx |> render_ellipse_aa(sPos, float2(iconW * 0.4, iconH * 0.3), lw, colCyan, E3DCOLOR(0x00000000))
  else
    ctx |> render_ellipse_aa(sPos, float2(iconW * 0.3), lw, col, E3DCOLOR(0x00000000))
  if hasAmmo && trigger != int(WeaponTriggerType.EXTERNAL_FUEL_TANKS_TRIGGER) && trigger != int(WeaponTriggerType.TARGETING_POD_TRIGGER)
    ctx |> set_color(col)
    let ammoStr = "{ammo}"
    let ammoBox = get_str_bbox(ammoStr, ammoStr |> length(), fctx)
    ctx |> goto_xy(sPos.x - ammoBox.width.x * 0.5, sPos.y + halfH + float(data.fontSize) * 1.1)
    ctx |> draw_str_scaled(1.0, ammoStr, ammoStr |> length())

// -- Countermeasures --
def draw_countermeasures(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fctx : StdGuiFontContext; hero : Unit?; icon_center_x : float)
  if hero == null
    return
  let wc = hero.weap
  if wc == null
    return
  var flareCount = 0
  var chaffCount = 0
  if int((*wc).numCountermeasureGuns) > 0
    *wc->calcNumCountermeasureBullet(flareCount, chaffCount)
  let cy = pos.y + size.y * 0.81
  ctx |> set_color(colGreen)
  let chaffStr = "箔条  {fmt(":02d", chaffCount)}"
  let chaffBox = get_str_bbox(chaffStr, chaffStr |> length(), fctx)
  ctx |> goto_xy(icon_center_x - chaffBox.width.x * 0.5, cy)
  ctx |> draw_str_scaled(1.0, chaffStr, chaffStr |> length())
  let flareStr = "火焰弹  {fmt(":02d", flareCount)}"
  let flareBox = get_str_bbox(flareStr, flareStr |> length(), fctx)
  ctx |> goto_xy(icon_center_x - flareBox.width.x * 0.5, cy + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, flareStr, flareStr |> length())

// -- Bay door status --
def draw_door_status(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; lw : float; fctx : StdGuiFontContext; fmw : FlightModelWrap?)
  let dx = pos.x + size.x * 0.02
  let dy = pos.y + size.y * 0.80
  let lineH = float(data.fontSize) * 1.2
  let bayOpen = fmw != null ? fmw.fm.appliedCT.bayDoorMax > 0.1 : false
  ctx |> set_color(colGreen)
  ctx |> goto_xy(dx, dy)
  ctx |> draw_str_scaled(1.0, "舱门", 6)
  let pad = lw * 2.0
  let labels = fixed_array("打开", "关闭")
  let active = fixed_array(bayOpen, !bayOpen)
  for li in range(0, 2)
    let ly = dy + lineH * float(li + 1)
    let lbl = labels[li]
    let lblBox = get_str_bbox(lbl, lbl |> length(), fctx)
    ctx |> set_color(colGreen)
    ctx |> goto_xy(dx, ly)
    ctx |> draw_str_scaled(1.0, lbl, lbl |> length())
    if active[li]
      ctx |> render_frame(dx - pad, ly - lblBox.width.y - pad, dx + lblBox.width.x + pad, ly + pad, lw)
