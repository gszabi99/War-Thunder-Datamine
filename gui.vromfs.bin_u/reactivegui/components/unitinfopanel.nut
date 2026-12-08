











from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst, roundPx
import "%rGui/components/rewardSources.nut" as mkRewardSources
from "%rGui/components/text.nut" import textArea, pictureName, mkIconPicture, mulAlpha
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/unitSlot.nut" import mkUnitSlot
from "%rGui/components/tooltip.nut" import withHoverTooltip
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColorTable.nut" as cssColorTable

const LINE_SPACING = 2
const SCROLL_PAUSE_SEC = 2.0
const MODAL_DASHES = " _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _"
const HANGAR_DASHES = "  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  .  ."
const SPEC_ICON = "#ui/gameuiskin#spec_icon2.svg"
const VIEW_BTN_BG = 0xCC03070C
const NO_ROWS = {}
const NO_ITEMS = []
const TIMER_TEXTS = [["unit_rent_time", "rentTime"], ["special_offer_time", "specialOfferTime"],
  ["aircraft-remainingTimeBuyInfo", "promoText"]]


const ROWS = [
  { id = "aircraft-turnTurretTime-tr", locId = "crewSkillParameter/turnTurretSpeed/title", kind = "lines",
    lines = [["crewSkillParameter/turnTurretSpeed/short", "turnTurretTime"],
      ["crewSkillParameter/turnTurretSpeedPitch/short", "turnTurretTimePitch"]] }
  { id = "aircraft-angleVerticalGuidance-tr", locId = "shop/angleVerticalGuidance", value = "angleVerticalGuidance" }
  { id = "aircraft-shotFreq-tr", locId = "shop/shotFreq", value = "shotFreq" }
  { id = "aircraft-reloadTime-tr", locId = "shop/reloadTime", value = "reloadTime" }
  { id = "aircraft-massPerSec-tr", locId = "shop/massPerSec", value = "massPerSec", isBottom = true }
  { id = "unit_info_separator", kind = "separator" }
  { id = "aircraft-protection-tr", locId = "info/protection", hasColon = true, kind = "items", block = "protection",
    isVertical = true,
    btn = { icon = "#ui/gameuiskin#btn_dm_viewer_armor.svg", locId = "mainmenu/listbox_dm_viewer_armor" } }
  { id = "aircraft-systems-tr", locId = "info/systems", hasColon = true, kind = "items", block = "systems",
    btn = { icon = "#ui/gameuiskin#btn_dm_viewer_xray.svg", locId = "mainmenu/listbox_dm_viewer_xray" } }
  { id = "ship-antiTorpedoProtection-tr", titleOf = "antiTorpedoProtection", value = "antiTorpedoProtection",
    isHidden = true }
  { id = "aircraft-ammo-tr", kind = "ammo" }
  { id = "unit_armor_separator", kind = "separator" }
  { id = "aircraft-engine-tr", locId = "armor_class/engine", kind = "items", block = "engine", isVertical = true }
  { id = "total-crew-tr", locId = "crew/totalCrew", value = "totalCrew", isHidden = true }
  { id = "aircraft-mass-tr", locId = "shop/tank_mass", value = "mass" }
  { id = "aircraft-horsePowers-tr", locId = "shop/horsePowers", value = "horsePowers", isLink = true }
  { id = "aircraft-maxSpeed-tr", locId = "shop/max_speed", value = "maxSpeed", isLink = true, hasMods = true }
  { id = "aircraft-maxSpeedBoth-tr", locIds = ["info/max_speed", "info/max_speed_both", "ui/colon"],
    value = "maxSpeedBoth", kind = "speedBoth" }
  { id = "aircraft-maxDepth-tr", locId = "shop/max_depth", value = "maxDepth" }
  { id = "aircraft-speedAlt-tr", locId = "shop/max_speed_alt", value = "speedAlt" }
  { id = "aircraft-altitude-tr", locId = "shop/max_altitude", value = "altitude", isLink = true }
  { id = "aircraft-turnTime-tr", locId = "shop/turn_time", value = "turnTime", isLink = true, hasMods = true }
  { id = "aircraft-climbSpeed-tr", locId = "shop/max_climbSpeed", value = "climbSpeed", isLink = true, hasMods = true }
  { id = "aircraft-rcs-tr", locId = "shop/rcs", value = "rcs", isLink = true, hasMods = true }
  { id = "aircraft-airfieldLen-tr", locId = "shop/airfieldLen", value = "airfieldLen" }
  { id = "aircraft-wingLoading-tr", locId = "shop/wing_loading", value = "wingLoading", isLink = true }
  { id = "aircraft-powerToWeightRatio-tr", locId = "shop/power_to_weight_ratio", value = "powerToWeightRatio" }
  { id = "aircraft-thrustToWeightRatio-tr", locId = "shop/thrust_to_weight_ratio", value = "thrustToWeightRatio" }
  { id = "aircraft-wingPlaneStrengthVne-tr", locId = "airLimits/wing_plane_strength_vne", value = "wingPlaneStrengthVne",
    isHidden = true, isTextarea = true }
  { id = "aircraft-wingPlaneStrengthMne-tr", locId = "airLimits/wing_plane_strength_mne", value = "wingPlaneStrengthMne",
    isHidden = true, isTextarea = true }
  { id = "aircraft-gearDestructionIndSpeed-tr", locId = "airLimits/gear_destruction_ind_speed",
    value = "gearDestructionIndSpeed", isHidden = true, isTextarea = true }
  { id = "aircraft-flapsDestructionIndSpeed-tr", locId = "airLimits/flaps_destruction_ind_speed",
    value = "flapsDestructionIndSpeed", isHidden = true, isTextarea = true }
  { id = "aircraft-visibilityFactor-tr", titleOf = "visibilityFactor", value = "visibilityFactor" }
  { id = "ship-displacement-tr", titleOf = "displacement", value = "displacement", isHidden = true }
  { id = "unit-bullet_caliber-tr", locId = "unit/bulletCaliber", hasColon = true, human = "unit-bullet_caliber",
    isHidden = true }
  { id = "unit-bullet_speed-tr", locId = "unit/bulletSpeed", hasColon = true, human = "unit-bullet_speed", isHidden = true }
  { id = "unit-bullet_mass-tr", locId = "unit/bulletMass", hasColon = true, human = "unit-bullet_mass", isHidden = true }
  { id = "unit-bullet_energy-tr", locId = "unit/bulletEnergy", hasColon = true, human = "unit-bullet_energy",
    isHidden = true }
  { id = "unit-weapon_shotFreq-tr", locId = "unit/weaponShotFreq", hasColon = true, human = "unit-weapon_shotFreq",
    isHidden = true }
  { id = "unit-weapon_firingMode-tr", locId = "weapon_menu/fire_mods/title", hasColon = true,
    human = "unit-weapon_firingMode", isHidden = true }
  { id = "unit-weapon_ammoHolders-tr", locId = "unit/weaponAmmoHolders", hasColon = true,
    human = "unit-weapon_ammoHolders", isHidden = true }
  { id = "unit-weapon_reloadTime-tr", locId = "shop/reloadTime", human = "unit-weapon_reloadTime", isHidden = true }
  { id = "unit-weapon_weight-tr", locId = "unit/weaponWeight", hasColon = true, human = "unit-weapon_weight",
    isHidden = true }
  { id = "unit-weapon_recoil-tr", locId = "unit/weaponRecoil", hasColon = true, human = "unit-weapon_recoil",
    isHidden = true }
  { id = "separator0", kind = "separator" }
  { id = "unit-weapon_mods-tr", locId = "modification/headerForWeapon", kind = "icons", icons = "modsIcons",
    isHidden = true, hasMarginBelow = true }
  { id = "unit-squad_armor-tr", locId = "modification/category/protection", kind = "icons", icons = "armorIcons",
    isHidden = true, hasMarginBelow = true }
  { id = "unit-squad_features-tr", locId = "unit/squadFeaturesHeader", kind = "icons", icons = "squadIcons",
    isHidden = true }
  { id = "aircraft-lockedCrew", locId = "mainmenu/crewLockLeftTable", kind = "timer", timer = "lockedCrewTime",
    isRed = true }
  { id = "aircraft-chance_to_met_tr", locId = "shop/chance_to_met", value = "chance_to_met" }
  { id = "aircraft-require_rp_tr", locId = "shop/required_rp", value = "require_rp", isHidden = true }
  { id = "aircraft-prevUnit_bonus_tr", keyOf = "prevUnit", value = "prevUnit_bonus", isHidden = true, isBottom = true }
  { id = "aircraft-price-tr", locId = "ugm/price", value = "price", isHidden = true }
  { id = "aircraft-train_cost-tr", locId = "shop/crew_train_cost", value = "train_cost", isHidden = true }
  { id = "separator1", kind = "separator" }
  { id = "aircraft-spare-tr", locId = "multiAward/type/spare", value = "spare", isHidden = true }
  { id = "aircraft-repair_cost-tr", locId = "shop/repair_cost", kind = "timer", timer = "repairCost" }
  { id = "aircraft-free_repairs-tr", locId = "shop/free_repairs", value = "free_repairs", isHidden = true }
  { id = "aircraft-repair_cost_per_min-tr", locId = "shop/repair_cost_per_min", value = "repair_cost_per_min",
    isHidden = true }
  { id = "aircraft-max_repair_cost-tr", locId = "shop/avg_repair_cost", kind = "repair" }
  { id = "aircraft-full_repair_time_crew-tr", locId = "shop/full_repair_time_crew", titleOf = "full_repair_time_crew",
    value = "full_repair_time_crew", isHidden = true, isBottom = true }
  { id = "aircraft-condition-tr", locId = "shop/condition", kind = "timer", timer = "condition" }
  { id = "separator2", kind = "separator" }
  { id = "aircraft-surviveRating-tr", locId = "shop/surviveRating", value = "surviveRating", isHidden = true }
  { id = "aircraft-winsRating-tr", locId = "shop/winsRating", value = "winsRating", isHidden = true }
  { id = "aircraft-usageRating-tr", locId = "shop/usageRating", value = "usageRating", isHidden = true }
  { id = "aircraft-research-efficiency-tr", locId = "shop/most_effective_research_tr", value = "research-efficiency",
    isBottom = true }
  { id = "aircraft-reward_rp-tr", keyOf = "reward_rp-label", reward = "rp", kind = "reward", isBottom = true }
  { id = "aircraft-reward_wp-tr", keyOf = "reward_wp-label", reward = "wp", kind = "reward", isBottom = true }
  { id = "aircraft-reward_wp_timed-tr", keyOf = "reward_wp_timed-label", reward = "wp_timed", kind = "reward",
    isBottom = true }
]

let { commonTextColor, activeTextColor, fadedTextColor, titleTextColor, modalInfoLinkColor,
  fadedImageColor, cardProgressBGColor, cardProgressFGColor, cardProgressChangeColor, cardProgressChangeSquadronColor,
  cardProgressDisabledBGColor, cardProgressDisabledFGColor, menuButtonTextColor, lockedDecal, redMenuButtonColor,
  userlogColoredText, goodTextColor } = cssColors

let fontSmall = fontsState.get("small")
let fontTiny = fontsState.get("tiny")
let fontNormal = fontsState.get("normal")
let blocksGap = cssConst("modalInfoBlocksInterval")
let gapBelow = freeze([0, 0, blocksGap, 0])
let gapAbove = freeze([blocksGap, 0, 0, 0])
let sIco = cssConst("sIco")
let cIco = cssConst("cIco")
let countryIconSize = freeze([cIco, px("0.66@cIco")])
let infoGap = freeze([0, 0, 0, px("0.02@sf")])
let scrollSpeed = px("20*@scrn_tgt/100.0")
let textareaPad = freeze([1, 0, 1, px("3*@scrn_tgt/100.0")])
let wrapCenter = freeze({ halign = ALIGN_CENTER })
let waitSize = px("16@sf/@pf")
let waitMargin = freeze([0, 0, 0, px("3@sf/@pf")])
let refBarSize = freeze([px("0.48@airInfoPanelWidth - 2@blockInterval"), cssConst("referenceProgressHeight")])
let markerSize = freeze([cssConst("referenceMarkerWidth"), px("0.02@sf")])
let expBoxH = px("3@sf/100.0")
let expBarH = cssConst("progressHeight")
let imageH = min(sh(40), px("294*@sf/@pf"))
let imageMaxW = px("540*@sf/@pf")
let flagMaxSize = freeze([max(sh(18), px("90@sf/@pf")), max(sh(10), px("50@sf/@pf"))])
let dashMargin = freeze([0, px("4@sf/@pf"), px("2@sf/@pf"), px("4@sf/@pf")])
let countColW = cssConst("weaponsCountColWidth")
let blockInterval = cssConst("blockInterval")
let dpPx = cssConst("dp")
let priceGap = freeze([0, 0, 0, px("0.01@scrn_tgt")])
let trGapBelow = freeze([0, 0, blockInterval, 0])
let iconsTrMargin = freeze([0, 0, px("0.01@sf"), 0])
let framePad = cssConst("imgFramePad")
let frameMargin = freeze([0, framePad, framePad, 0])
let btnH = px("26@sf/@pf")
let btnTextPad = cssConst("buttonTextPadding")
let btnPad = freeze([0, btnTextPad])

let btnIconPos = freeze([roundPx(0.5 * (btnH - sIco) - btnTextPad), 0])
let btnTextMargin = freeze([0, 0, 0, blockInterval])
let viewRowH = cssConst("buttonHeight")
let viewTextPos = freeze([0, roundPx((viewRowH - calc_str_box("A", { font = fontTiny })[1] - 2) / 2.0)])
let viewBtnPos = freeze([0, roundPx((viewRowH - btnH) / 2.0)])

let waitAnim = freeze([{ prop = AnimProp.rotate, from = 0, to = 360, duration = 3.0, loop = true, play = true }])

function mkForm(keyWidthName, rowMinH, dashColor, dashText, linkColor) {
  return freeze({
    keyW = cssConst(keyWidthName)
    keyHolderW = px($"1@{keyWidthName} + 1@modalInfoValueMargin - 4@sf/@pf")
    rowMinH
    linkColor
    dashedLine = { size = FLEX_H, margin = dashMargin, clipChildren = true,
      children = { rendObj = ROBJ_TEXT, font = fontTiny, color = dashColor, text = dashText } }
  })
}

let modalForm = mkForm("modalInfoKeyWidth", 0, fadedImageColor, MODAL_DASHES, modalInfoLinkColor)

let hangarForm = mkForm("airInfoKeyWidth", px("13 + 1@blockInterval + 1@referenceProgressHeight"), 0xFFA3A3A3,
  HANGAR_DASHES, commonTextColor)


function mkTxt(text, color = commonTextColor, ovr = null) {
  let desc = { rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, preformatted = FMT_NO_WRAP | FMT_KEEP_SPACES,
    lineSpacing = LINE_SPACING, parSpacing = LINE_SPACING, font = fontSmall, color, colorTable = cssColorTable, text }
  return { padding = const [1, 0], children = ovr == null ? desc : desc.__update(ovr) }
}

function mkScrollerAnim(excess) {
  let moveSec = excess / scrollSpeed.tofloat()
  let cycle = 2 * SCROLL_PAUSE_SEC + moveSec
  let [pauseEnd, moveEnd] = [SCROLL_PAUSE_SEC / cycle, (SCROLL_PAUSE_SEC + moveSec) / cycle]
  return [{ prop = AnimProp.translate, from = [0, 0], to = [-excess, 0], duration = cycle, play = true, loop = true,
    easing = @(t) t <= pauseEnd ? 0.0 : t >= moveEnd ? 1.0 : (t - pauseEnd) / (moveEnd - pauseEnd) }]
}


function mkScrolled(desc, maxW, key) {
  let [w, h] = calc_comp_size(desc)
  let excess = w - maxW
  if (excess <= 0)
    return desc
  return { size = [maxW, h], clipChildren = true,
    children = desc.__merge({ key, transform = true, animations = mkScrollerAnim(excess) }) }
}

let mkIcon = @(image, size) { size, rendObj = ROBJ_IMAGE,
  image = type(size) == "array" ? mkIconPicture(image, size[0], size[1]) : mkIconPicture(image, size) }

let mkTopValue = @(topValue) topValue == null ? null : {
  flow = FLOW_HORIZONTAL
  children = [mkTxt(" ("), mkIcon(SPEC_ICON, sIco), mkTxt(topValue), mkTxt(")")]
}

let mkWaitIcon = @(key) {
  key
  size = waitSize
  margin = waitMargin
  vplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#throbber.svg:{waitSize}:{waitSize}:K")
  transform = const { pivot = 0.5 }
  animations = waitAnim
}

function mkReferenceProgress(progress, hasMarker) {
  let { vMin, vMax, cur, refer } = progress
  if (vMin == vMax)
    return null
  let range = (vMax - vMin).tofloat()
  let markerX = min((refer - vMin) / range, 1) * refBarSize[0] - 0.5 * markerSize[0]
  
  return {
    size = 0
    vplace = ALIGN_BOTTOM
    children = {
      size = refBarSize
      
      pos = [0, 1 - refBarSize[1]]
      rendObj = ROBJ_SOLID
      color = cardProgressBGColor
      children = [
        { size = [pw(100 * clamp((cur - vMin) / range, 0, 1)), FLEX], rendObj = ROBJ_SOLID, color = cardProgressFGColor }
        !hasMarker ? null : {
          size = markerSize
          pos = [roundPx(markerX), 0]
          vplace = ALIGN_CENTER
          rendObj = ROBJ_IMAGE
          image = Picture($"ui/gameuiskin#slider_thumb.svg:{markerSize[0]}:{markerSize[1]}:K")
        }
      ]
    }
  }
}

let weaponmodText = @(viewRow) (viewRow?.weaponmod ?? "") == "" ? null : mkTxt(viewRow.weaponmod)

let mkHostHover = @(key, tooltipId, onTooltip) tooltipId == "" || onTooltip == null ? null
  : @(on) onTooltip(on ? { tooltipId, rect = gui_scene.getCompAABBbyKey(key) } : null)


function withTooltip(desc, key, tooltipId, form) {
  let id = tooltipId == "" ? null : tooltipId
  desc.__update({ key, tooltipId = id })
  if (id != null && form.mkTooltipInput != null)
    return desc.__update(form.mkTooltipInput(key, id))
  let onHover = mkHostHover(key, tooltipId, form.onTooltip)
  return onHover == null ? desc : desc.__update({ behavior = Behaviors.Button, skipDirPadNav = true, onHover })
}


function mkLinkItem(text, item, form, maxW, key) {
  let { tooltipId = "", isNotLink = false } = item
  let desc = mkTxt(text, isNotLink ? commonTextColor : form.linkColor)
  return withTooltip(maxW == null ? desc : mkScrolled(desc, maxW, $"{key}_text"), key, tooltipId, form)
}

let flowItems = @(items, width) wrap(items, { width, hGap = 0 })


function mkIconFrame(icon, key, bg, form) {
  let { image, imgSize = "1@cIco", unlocked = true, tooltipId = "" } = icon
  let imgW = px(imgSize)
  return withTooltip({
    size = imgW + 2 * framePad
    margin = frameMargin
    children = (clone bg).append(mkIcon(image, imgW).__update({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
      color = unlocked ? 0xFFFFFFFF : lockedDecal }))
  }, key, tooltipId, form)
}


let mkViewButton = @(btn) {
  size = [SIZE_TO_CONTENT, viewRowH]
  flow = FLOW_HORIZONTAL
  gap = blockInterval
  children = [
    mkTxt(loc("info/goToViewing"), fadedTextColor, { font = fontTiny }).__update({ pos = viewTextPos })
    {
      size = [SIZE_TO_CONTENT, btnH]
      pos = viewBtnPos
      padding = btnPad
      rendObj = ROBJ_BOX
      fillColor = VIEW_BTN_BG
      borderColor = cssColors.buttonBorderColor
      borderWidth = dpPx
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        mkIcon(btn.icon, sIco).__update({ pos = btnIconPos })
        mkTxt(loc(btn.locId), menuButtonTextColor, { font = fontTiny }).__update({ margin = btnTextMargin })
      ]
    }
  ]
}

function mkValue(row, view, key, form, valueW) {
  let { kind = null, value = null, hasMods = false, isTextarea = false, human = null, isVertical = false } = row
  let rows = view?.rows ?? NO_ROWS
  if (human != null)
    return [mkTxt(view?.human?.values?[human] ?? "")]
  if (kind == "items") {
    let items = (view?[row.block]?.items ?? NO_ITEMS)
      .map(@(item, i) mkLinkItem(item.itemName, item, form, valueW, $"{key}_{i}"))
    return [isVertical ? { flow = FLOW_VERTICAL, children = items } : flowItems(items, valueW)]
  }
  if (kind == "icons") {
    let bg = commonBg({ image = "#ui/gameuiskin#window_body", repeat = "expand", position = "6" })
    return [flowItems((view?.human?[row.icons] ?? NO_ITEMS)
      .map(@(icon, i) mkIconFrame(icon, $"{key}_{i}", bg, form)), valueW)]
  }
  if (kind == "lines")
    return [{ flow = FLOW_VERTICAL, children = row.lines.map(@(line) {
      flow = FLOW_HORIZONTAL
      children = [mkTxt(loc(line[0])), mkTxt(rows?[line[1]].value ?? ""), mkTopValue(rows?[line[1]].topValue)]
    }) }]
  if (kind == "speedBoth") {
    let fwd = rows?.maxSpeedForward
    let rev = rows?.maxSpeedReverse
    return [mkTxt(fwd?.value ?? ""), weaponmodText(fwd), mkTxt(loc("ui/slash")), mkTxt(rev?.value ?? ""),
      weaponmodText(rev)]
  }
  if (kind == "repair")
    return [mkTxt(view.repair.costText)]
  if (kind == "reward")
    return mkRewardSources(view?.rewardSources?[row.reward], mkTxt)
  let viewRow = rows?[value]
  let progress = viewRow?.progress
  let hasProgress = hasMods && progress != null && ($"aircraft-progress-{value}" not in (view?.hiddenIds ?? NO_ROWS))
  let text = isTextarea
    ? mkTxt(viewRow?.value ?? "", commonTextColor, { font = fontNormal }).__update({ padding = textareaPad })
    : mkTxt(viewRow?.value ?? "")
  return [
    hasProgress
      ? text.__update({ children = [text.children, mkReferenceProgress(progress, view?.showReferenceMarker ?? false)] })
      : text
    hasMods ? weaponmodText(viewRow) : null
    hasMods && (viewRow?.isWaiting ?? false) ? mkWaitIcon($"{key}_wait") : null
    mkTopValue(viewRow?.topValue)
  ]
}

function mkKey(row, view, form, key) {
  let { locId = null, locIds = null, titleOf = null, keyOf = null, isLink = false, hasColon = false } = row
  let color = isLink ? form.linkColor : commonTextColor
  if (locIds != null)
    return mkScrolled({ flow = FLOW_HORIZONTAL,
      children = locIds.map(@(id, i) mkTxt(loc(id), i == 0 ? form.linkColor : commonTextColor)) }, form.keyW, key)
  let rows = view?.rows ?? NO_ROWS
  let text = keyOf != null ? (rows?[keyOf].value ?? "")
    : titleOf != null ? (rows?[titleOf].title ?? (locId == null ? "" : loc(locId)))
    : hasColon ? "".concat(loc(locId), loc("ui/colon"))
    : loc(locId)
  return mkScrolled(mkTxt(text, color), form.keyW, key)
}

function mkTr(form, key, keyHolder, value, ovr = null) {
  let tr = {
    key
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    children = [
      { size = [form.keyHolderW, SIZE_TO_CONTENT], minHeight = form.rowMinH, flow = FLOW_HORIZONTAL }.__update(keyHolder)
      value == null ? null
        : { size = FLEX_H, minHeight = form.rowMinH, flow = FLOW_HORIZONTAL, clipChildren = true }.__update(value)
    ]
  }
  return ovr == null ? tr : tr.__update(ovr)
}

function mkRow(row, view, form, key, valueW) {
  let { kind = null, btn = null, isBottom = false, hasMarginBelow = false } = row
  let keyId = $"{key}_key"
  let keyDesc = mkKey(row, view, form, keyId)
  let tooltipId = view?.statTooltipIds?[row?.value] ?? ""
  let keyLine = [form.mkTooltipInput == null ? keyDesc
    : withTooltip(keyDesc, keyId, tooltipId, form), form.dashedLine]
  let hasBtn = btn != null && (view?.canOpenUnitWindows ?? false) && !form.isHangar
  let keyHolder = btn == null ? { vplace = kind == "icons" ? ALIGN_CENTER : null, children = keyLine }
    : { flow = FLOW_VERTICAL, children = [{ size = FLEX_H, flow = FLOW_HORIZONTAL, children = keyLine },
        hasBtn ? mkViewButton(btn).__update({ key = $"{key}_btn" }) : null] }
  return mkTr(form, key, keyHolder,
    { vplace = isBottom ? ALIGN_BOTTOM : null, children = mkValue(row, view, key, form, valueW) },
    btn != null ? { margin = trGapBelow } : hasMarginBelow ? { margin = iconsTrMargin } : null)
}


function mkAmmo(items, form, key, valueW) {
  return {
    key
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = items.map(function(byCaliber) {
      let { caliber, caliberText, bullets } = byCaliber
      let trKey = $"{key}_{caliber}"
      let keyText = "".concat(loc("xray/filter/ammo"), loc("ui/space"), caliberText, loc("ui/colon"))
      let values = []
      foreach (i, bullet in bullets) {
        values.append(mkLinkItem(bullet.locName, bullet, form, null, $"{trKey}_{i}"))
        if (!(bullet?.isLastItem ?? false))
          values.append(mkTxt(", "))
      }
      return mkTr(form, trKey, { children = [mkScrolled(mkTxt(keyText), form.keyW, $"{trKey}_key"), form.dashedLine] },
        { children = flowItems(values, valueW) })
    })
  }
}


function mkWeapons(weapons, form, key) {
  return {
    key
    size = FLEX_H
    flow = FLOW_VERTICAL
    margin = gapBelow
    children = (weapons ?? NO_ITEMS).map(function(weapon, i) {
      let { count = 1, hiddenCount = false, weaponNameLoc, ammo = 0 } = weapon
      let trKey = $"{key}_{i}"
      let hasAmmo = type(ammo) == "string" && ammo != ""
      let name = mkScrolled({ flow = FLOW_HORIZONTAL, children = [
        hiddenCount ? null : { size = [countColW, SIZE_TO_CONTENT], children = mkTxt($"{count}x") }
        mkLinkItem(weaponNameLoc, weapon, form, null, $"{trKey}_name")
      ] }, form.keyW, $"{trKey}_scroll")
      return mkTr(form, trKey, { children = [name, hasAmmo ? form.dashedLine : null] },
        hasAmmo ? { children = mkTxt(ammo) } : null)
    })
  }
}

function mkResearch(research, key) {
  let { total, isResearching, isSquadron, labelText, barCur, barNew } = research
  if (total == 0)
    return { key, size = [FLEX, expBoxH], margin = gapBelow }
  let isPaused = !isResearching
  let mkBar = @(value, color) { size = [pw(100 * clamp(value.tofloat() / total, 0, 1)), FLEX],
    rendObj = ROBJ_SOLID, color }
  return {
    key
    size = [FLEX, expBoxH]
    margin = gapBelow
    children = [
      mkTxt(labelText).__update({ hplace = ALIGN_CENTER })
      {
        size = [FLEX, expBarH]
        vplace = ALIGN_BOTTOM
        rendObj = ROBJ_SOLID
        color = isPaused ? cardProgressDisabledBGColor : cardProgressBGColor
        children = [
          mkBar(barNew, isPaused ? cardProgressDisabledFGColor
            : isSquadron ? cardProgressChangeSquadronColor
            : cardProgressChangeColor)
          mkBar(barCur, isPaused ? cardProgressDisabledFGColor : cardProgressFGColor)
        ]
      }
    ]
  }
}

function mkCountryLine(view, key) {
  let { countryIcon = null, ageText = "", br = null } = view
  return {
    key
    hplace = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    children = [
      countryIcon == null ? null : mkIcon(countryIcon, countryIconSize).__update({ vplace = ALIGN_CENTER,
        keepAspect = true })
      { flow = FLOW_HORIZONTAL, margin = infoGap,
        children = [mkTxt("".concat(loc("shop/age"), loc("ui/colon"))), mkTxt(ageText, activeTextColor)] }
      !(br?.isShown ?? false) ? null : {
        flow = FLOW_HORIZONTAL
        margin = infoGap
        children = [
          mkTxt($"{loc("shop/battle_rating")}{loc("ui/colon")}")
          mkTxt(br.text, activeTextColor)
          br.byTypesText == "" ? null : mkTxt(br.byTypesText)
        ]
      }
    ]
  }
}


function mkImageNest(image, flagImage, key, cut) {
  let nestH = imageH - clamp(cut, 0, imageH / 2)
  let nestW = min(roundPx(540.0 * nestH / 294), imageMaxW)
  return {
    key
    size = [nestW, nestH]
    hplace = ALIGN_CENTER
    children = image == null ? null : [
      flagImage == null ? null : { size = [min(flagMaxSize[0], nestW / 2), min(flagMaxSize[1], nestH / 2)],
        rendObj = ROBJ_IMAGE, image = Picture(pictureName(flagImage)) }
      { size = [nestW, nestW / 2], vplace = ALIGN_BOTTOM, rendObj = ROBJ_IMAGE, image = Picture(pictureName(image)) }
    ]
  }
}


function mkTimerRow(row, timersW, form, key) {
  let { locId, timer, isRed = false } = row
  let color = isRed ? redMenuButtonColor : commonTextColor
  let keyHolder = { children = [mkScrolled(mkTxt(loc(locId), color), form.keyW, $"{key}_key"), form.dashedLine] }
  return function() {
    let value = timersW.get()?[timer]
    let text = type(value) == "table" ? (value.isShown ? value.text : null) : value
    return { watch = timersW, size = FLEX_H,
      children = text == null ? null : mkTr(form, key, keyHolder, { children = mkTxt(text, color) }) }
  }
}

let promoHint = withHoverTooltip("aircraft-remainingTimeBuyInfo", @() { content = loc("mainmenu/promoteUnit") })

let mkTimerTexts = @(timersW, keyOf) @() {
  watch = timersW
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = TIMER_TEXTS.map(function(t) {
    let [id, field] = t
    let text = timersW.get()?[field]
    let isPromo = field == "promoText"
    return text == null ? null : { key = keyOf(id), size = FLEX_H, margin = gapBelow,
      behavior = isPromo ? Behaviors.Button : null, skipDirPadNav = true, onHover = isPromo ? promoHint : null,
      onDetach = isPromo ? @() promoHint(false) : null, children = textArea(text, fontSmall, commonTextColor, wrapCenter) }
  })
}


function mkPriceDiscount(priceDiscount, key) {
  let fullCost = mkTxt(priceDiscount.fullCostText, mulAlpha(activeTextColor, 153))
  fullCost.children = [fullCost.children,
    { size = [FLEX, dpPx], vplace = ALIGN_CENTER, rendObj = ROBJ_SOLID, color = commonTextColor }]
  return { key, hplace = ALIGN_CENTER, margin = gapBelow, flow = FLOW_HORIZONTAL, children = [
    mkTxt($"{loc("events/air_can_buy")} (", userlogColoredText), fullCost,
    mkTxt(priceDiscount.costText, goodTextColor).__update({ margin = priceGap }), mkTxt(")", userlogColoredText)] }
}

function mkPrevUnitSlot(slotView, key, form) {
  let tooltipId = slotView?.tooltipId ?? ""
  let slot = { key, hplace = ALIGN_CENTER, margin = gapBelow,
    children = mkUnitSlot(slotView, { onHover = mkHostHover(key, tooltipId, form.onTooltip) }) }
  return form.mkTooltipInput == null ? slot : withTooltip(slot, key, tooltipId, form)
}


let mkSupportPlane = @(plane, form, key) mkTr(form, key,
  { children = [mkLinkItem(plane.itemName, plane, form, form.keyW, $"{key}_link"), form.dashedLine] },
  { children = mkTxt($"{plane.planesCount}{loc("measureUnits/pcs")}") })

function mkSecondaryWeaponRow(secondaryWeapon, key, form) {
  let { weaponryItem, tiersCount, slotScale } = secondaryWeapon
  let tierSize = cssConst("modalInfoTierIconSize") * slotScale
  return {
    key
    hplace = ALIGN_CENTER
    margin = gapBelow
    size = [tiersCount * tierSize, tierSize]
    flow = FLOW_HORIZONTAL
    children = weaponryItem.tiersView.map(function(tier, i) {
      let { img, isActive, tierTooltipId = null } = tier
      return withTooltip({
        size = tierSize
        children = [
          { size = FLEX, margin = dpPx, rendObj = ROBJ_SOLID, color = isActive ? cssColors.frameHeaderColor : 0xCC1B2027 }
          img == "" ? null : mkIcon(img, tierSize.tointeger()).__update({ size = tierSize })
        ]
      }, $"{key}_{i}", tierTooltipId ?? "", form)
    })
  }
}

function mkUnitInfoPanel(view, width, params = null) {
  let keyPrefix = params?.keyPrefix ?? "unitInfo"
  let { timersW = null, onTooltip = null, isHangarForm = false, imageCut = 0, statsScroll = null,
    mkTooltipInput = null, isUnitPickerForm = false } = params ?? {}
  let form = { ...(isHangarForm ? hangarForm : modalForm), onTooltip, mkTooltipInput, isHangar = isHangarForm }
  let { name = "", typeText = "", research = null, image = null, flagImage = null, isShortest = false,
    showReferenceText = false, hasTopValue = false, priceDiscount = null, prevUnitSlotView = null, supportPlane = null } = view
  let rowsShown = view?.rowsShown ?? NO_ROWS
  let rows = view?.rows ?? NO_ROWS
  let hiddenIds = view?.hiddenIds ?? NO_ROWS
  let keyOf = @(id) $"{keyPrefix}_{id}"
  let isShown = @(id, isHidden) id not in hiddenIds && (rowsShown?[id] ?? !isHidden)
  let rowText = @(id) rows?[id].value ?? ""

  let addInfo = rowText("addInfo")
  let middle = {
    size = FLEX_H
    margin = gapAbove
    flow = FLOW_VERTICAL
    children = [
      research == null ? null : mkResearch(research, keyOf("player_country_exp"))
      timersW == null ? null : mkTimerTexts(timersW, keyOf)
      !isShown("aircraft_price", true) ? null
        : priceDiscount == null ? { key = keyOf("aircraft_price"), size = FLEX_H, margin = gapBelow }
        : mkPriceDiscount(priceDiscount, keyOf("aircraft_price"))
      !isShown("aircraft-addInfo", true) || addInfo == "" ? null
        : textArea(addInfo, fontSmall, commonTextColor, wrapCenter)
            .__update({ key = keyOf("aircraft-addInfo"), margin = gapBelow })
      !isShown("aircraft-cant_buy_info", true) ? null
        : textArea(rowText("cant_buy_info"), fontSmall, commonTextColor, wrapCenter)
            .__update({ key = keyOf("aircraft-cant_buy_info"), margin = gapBelow })
      prevUnitSlotView == null ? null : mkPrevUnitSlot(prevUnitSlotView, keyOf("prev_unit_nest"), form)
    ]
  }
  function appendStats(target, bodyW) {
    let valueW = bodyW - form.keyHolderW
    foreach (row in ROWS) {
      let { id, kind = null, isHidden = false } = row
      if (!isShown(id, isHidden) || (kind == "repair" && view?.repair == null) || (kind == "timer" && timersW == null))
        continue
      target.append(kind == "separator" ? { key = keyOf(id), size = [FLEX, blocksGap] }
        : kind == "ammo" ? mkAmmo(view.ammo.items, form, keyOf(id), valueW)
        : kind == "timer" ? mkTimerRow(row, timersW, form, keyOf(id))
        : mkRow(row, view, form, keyOf(id), valueW))
    }
  }

  let children = [
    isUnitPickerForm ? mkTxt(loc("hint/mouseClick"), commonTextColor, { font = fontTiny })
      .__update({ hplace = ALIGN_CENTER, margin = trGapBelow }) : null
    { size = FLEX_H, halign = ALIGN_CENTER, clipChildren = true,
      children = mkScrolled(mkTxt(name, titleTextColor), width, keyOf("aircraft-name_scroll")) }
    "aircraft-type" in hiddenIds || typeText == "" ? null
      : mkTxt(typeText, commonTextColor, wrapCenter).__update({ key = keyOf("aircraft-type"), hplace = ALIGN_CENTER })
    isShortest || "aircraft-country_and_level-tr" in hiddenIds ? null
      : mkCountryLine(view, keyOf("aircraft-country_and_level-tr"))
    "aircraft-image-nest" in hiddenIds ? null : mkImageNest(image, isShortest ? null : flagImage, keyOf("aircraft-image-nest"),
      imageCut)
    middle
    
    isShown("weaponsInfo", false) ? mkWeapons(view?.weaponsInfo?.weapons, form, keyOf("weaponsInfo")) : null
    isShown("additionalWeaponsInfo", false)
      ? mkWeapons(view?.additionalWeaponsInfo?.weapons, form, keyOf("additionalWeaponsInfo")) : null
    supportPlane == null ? null : mkSupportPlane(supportPlane, form, keyOf("supportPlaneInfo"))
    mkTooltipInput == null || view?.secondaryWeapon == null ? null
      : mkSecondaryWeaponRow(view.secondaryWeapon, keyOf("secondaryWeapon"), form)
  ]
  let statsStart = children.len()
  local statsEnd = statsStart
  if (!isShortest) {
    appendStats(children, width)
    statsEnd = children.len()
    if (showReferenceText)
      children.append(textArea(loc("shop/reference_footnote"), fontSmall, commonTextColor)
        .__update({ key = keyOf("references_text") }))
    if (isShown("timed_award_hint_text", true))
      children.append(textArea(rowText("timedAwardHint"), fontSmall, commonTextColor)
        .__update({ key = keyOf("timed_award_hint_text") }))
    if (isShown("current_game_mode_footnote_text", true))
      children.append(textArea(rowText("currentGameModeFootnote"), fontSmall, fadedTextColor, wrapCenter)
        .__update({ key = keyOf("current_game_mode_footnote_text"), margin = gapAbove }))
    if (hasTopValue && "topValueHint" not in hiddenIds)
      children.append({
        key = keyOf("topValueHint")
        hplace = isUnitPickerForm ? ALIGN_LEFT : ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        children = [mkIcon(SPEC_ICON, sIco), mkTxt(loc("crewSkillParameter/topSkillValue"), fadedTextColor)]
      })
  }
  let panel = {
    size = [width, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children
  }
  if (statsScroll == null || statsStart == statsEnd || calc_comp_size(panel)[1] <= statsScroll.maxH)
    return panel

  
  let top = children.slice(0, statsStart)
  let footnotes = children.slice(statsEnd)
  let fixedH = calc_comp_size(panel.__merge({ children = [...top, { size = [width, 0] }, ...footnotes] }))[1]
  let scrollH = statsScroll.maxH - fixedH
  if (scrollH <= 0)
    return panel
  let contentHeight = Watched(calc_comp_size({ size = [width, SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
    children = children.slice(statsStart, statsEnd) })[1])
  let scroll = scrollBox({ size = [width, scrollH], contentHeight, scrollOffsY = statsScroll.offset },
    function(innerW, _offset, _h) {
      let statsRows = []
      appendStats(statsRows, innerW)
      return { size = [innerW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = statsRows, behavior = Behaviors.RecalcHandler,
        onRecalcLayout = @(_initial, elem) contentHeight.set(elem.getHeight()) }
    })
  return panel.__update({ children = top.append(scroll).extend(footnotes) })
}

return freeze({
  mkUnitInfoPanel
})
