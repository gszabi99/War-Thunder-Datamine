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

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let green = E3DCOLOR(0xFF00DD00)
let white = E3DCOLOR(0xFFFFFFFF)
let cyan = E3DCOLOR(0xFF00C8FF)
let red = E3DCOLOR(0xFFFF2020)
let bgColor = E3DCOLOR(0xFF000000)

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

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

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
  ctx |> set_color(bgColor)
  ctx |> render_box(pos.x, pos.y, pos.x + size.x, pos.y + size.y)
  draw_dashed_border(ctx, pos, size, lw)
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
    render_picture(ctx, data.planeIcon, float2(iconX, iconY), float2(iconW, iconH), white)

  if !isCompact
    draw_header(ctx, pos, size, data, fctx, fmw, iconCenterX)

  var slots : array<int>
  var curAmmo : array<int>
  var triggers : array<int>
  var guidance : array<int>
  var maxBullets : array<int>
  let numSlots = load_slots(slots, curAmmo, triggers, guidance, maxBullets, hero)
  let selectedSlot = get_selected_weapon_slot()

  if !isCompact
    draw_gun(ctx, pos, size, data, lw, fctx, hero)

  let pylonY = iconY + iconH * 0.52
  let pylonLeft = iconX - iconW * 0.02
  let pylonW = iconW * 1.025
  let wpnIconH = size.y * 0.22
  let wpnIconW = wpnIconH * (isCompact ? 0.185 : 0.21)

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

  let stationPos = fixed_array(0.0, 0.2, 0.3, 0.38, 0.45, 0.55, 0.62, 0.7, 0.8, 1.0)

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
      ctx |> set_color(white)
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


def draw_header(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; fctx : StdGuiFontContext; fmw : FlightModelWrap?; icon_center_x : float)
  ctx |> set_color(green)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, "SMS", 3)
  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + float(data.fontSize) * 2.4)
  ctx |> draw_str_scaled(1.0, "NAV", 3)

  let isArmed = fmw != null ? !(fmw.isOnGround || fmw.fm.input.currentAlt < fmw.minAltitudeForDropShells) : false
  let safeStr = isArmed ? "ARM" : "SAFE"
  let safeCol = isArmed ? green : white
  ctx |> set_color(safeCol)
  let safeBox = get_str_bbox(safeStr, safeStr |> length(), fctx)
  ctx |> goto_xy(icon_center_x - safeBox.width.x * 0.5, pos.y + size.y * 0.05 + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, safeStr, safeStr |> length())


def draw_gun(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; lw : float; fctx : StdGuiFontContext; hero : Unit?)
  if hero == null
    return
  let wc = hero.weap
  if wc == null
    return
  let gunAmmo = (*wc).Weapons.countBullets(int(WeaponTriggerType.CANNONS_TRIGGER)) + (*wc).Weapons.countBullets(int(WeaponTriggerType.MACHINE_GUNS_TRIGGER)) + (*wc).Weapons.countBullets(int(WeaponTriggerType.ADDITIONAL_GUNS_TRIGGER))
  let gx = pos.x + size.x * 0.85
  let gy = pos.y + size.y * 0.08

  ctx |> set_color(gunAmmo > 0 ? green : red)
  let gunStr = "GUN {gunAmmo}"
  let gunBox = get_str_bbox(gunStr, gunStr |> length(), fctx)
  ctx |> goto_xy(gx, gy + float(data.fontSize))
  ctx |> draw_str_scaled(1.0, gunStr, gunStr |> length())
  ctx |> render_frame(gx - lw * 2.0, gy, gx + gunBox.width.x + lw * 2.0, gy + float(data.fontSize) * 1.5, lw * 0.5)


def draw_weapon_at_slot(var ctx : GuiContext&; sPos : float2; data : CanvasParams&; lw : float; fctx : StdGuiFontContext; trigger : int; ammo : int; is_selected : bool; gType : int; max_bullets : int; iconH : float; iconW : float)
  let hasAmmo = ammo > 0
  let col = is_selected ? green : (hasAmmo ? white : red)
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
    ctx |> set_color(cyan)
    ctx |> render_ellipse_aa(sPos, float2(iconW * 0.4, iconH * 0.3), lw, cyan, E3DCOLOR(0x00000000))
  else
    ctx |> render_ellipse_aa(sPos, float2(iconW * 0.3), lw, col, E3DCOLOR(0x00000000))


  if hasAmmo && trigger != int(WeaponTriggerType.EXTERNAL_FUEL_TANKS_TRIGGER) && trigger != int(WeaponTriggerType.TARGETING_POD_TRIGGER)
    ctx |> set_color(col)
    let ammoStr = "{ammo}"
    let ammoBox = get_str_bbox(ammoStr, ammoStr |> length(), fctx)
    ctx |> goto_xy(sPos.x - ammoBox.width.x * 0.5, sPos.y + halfH + float(data.fontSize) * 1.1)
    ctx |> draw_str_scaled(1.0, ammoStr, ammoStr |> length())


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

  ctx |> set_color(green)
  let chaffStr = "CHAFF  {fmt(":02d", chaffCount)}"
  let chaffBox = get_str_bbox(chaffStr, chaffStr |> length(), fctx)
  ctx |> goto_xy(icon_center_x - chaffBox.width.x * 0.5, cy)
  ctx |> draw_str_scaled(1.0, chaffStr, chaffStr |> length())
  let flareStr = "FLARE  {fmt(":02d", flareCount)}"
  let flareBox = get_str_bbox(flareStr, flareStr |> length(), fctx)
  ctx |> goto_xy(icon_center_x - flareBox.width.x * 0.5, cy + float(data.fontSize) * 1.2)
  ctx |> draw_str_scaled(1.0, flareStr, flareStr |> length())


[unused_argument(fmw)]
def draw_door_status(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; lw : float; fctx : StdGuiFontContext; fmw : FlightModelWrap?)
  let dx = pos.x + size.x * 0.02
  let dy = pos.y + size.y * 0.80
  let lineH = float(data.fontSize) * 1.2

  let bayOpen = false //< TODO: restore fmw.fm.appliedCT.bayDoorMax > 0.1 when bayDoorMax is available in exe

  ctx |> set_color(green)
  ctx |> goto_xy(dx, dy)
  ctx |> draw_str_scaled(1.0, "DOORS", 5)

  let pad = lw * 2.0
  let labels = fixed_array("OPEN", "CLOSED")
  let active = fixed_array(bayOpen, !bayOpen)
  for li in range(0, 2)
    let ly = dy + lineH * float(li + 1)
    let lbl = labels[li]
    let lblBox = get_str_bbox(lbl, lbl |> length(), fctx)
    ctx |> set_color(green)
    ctx |> goto_xy(dx, ly)
    ctx |> draw_str_scaled(1.0, lbl, lbl |> length())
    if active[li]
      ctx |> render_frame(dx - pad, ly - lblBox.width.y - pad, dx + lblBox.width.x + pad, ly + pad, lw)
