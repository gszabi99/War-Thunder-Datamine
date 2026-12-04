import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/dagui/units.nut" import px, roundPx
from "%rGui/components/commonBg.nut" import commonBg, toColor
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/tooltip.nut" import hideTooltip
from "%rGui/globals/ui_library.nut" import *



const PATTERN_TILE = 32
const IMG_POS = [3, 5]
const WHITE = 0xFFFFFFFF
const ELITE_ICON = "ui/gameuiskin#item_icon_elite_slot"
let unitSlotSize = [px("1@slot_button_fullWidth"), px("1@slot_height")]
let topLineH = px("1@slotTopLineHeight")
let borderW = px("1@slotBorderSize")
let shadeH = px("1@slotBottomShadeHeight")

let patternPos = [-2 * borderW, -2 * borderW]
let groupTagH = px("1@slotGroupTagHeight")
let sfPxCache = {}

function sfPx(n) {
  if (n not in sfPxCache)
    sfPxCache[n] <- px($"{n}@sf/@pf")
  return sfPxCache[n]
}
let textOffs = px("3*@sf/@pf_outdated")
let nameRight = px("6*@sf/@pf_outdated")
let nameMaxPad = px("11*@sf/@pf_outdated")
let bottomRight = px("4*@sf/@pf_outdated")
let bottomOffs = px("7*@sf/@pf_outdated")
let classIconSize = px("0.015*@sf")
let lineMargin = px("0.003@sf")
let priceMargin = px("0.008@sf")

let textOverflow = px("3*@sf/@pf_outdated")
let classIconMargin = [0, 0, 0, px("0.006@sf - 3*@sf/@pf_outdated")]
let progressH = px("1@progressHeightSlot")
let infoH = px("1@slotExtraInfoHeight")
let topInfoPos = [0, -infoH + px("-3@sf/@pf")]
let crewInfoInset = px("4@sf/@pf")
let cIco = px("1@cIco")
let sIco = px("1@sIco")
let tIco = px("1@tIco")
let crewContentPos = @(height) [0, roundPx(0.5 * (infoH - height))]
let crewIconPos = crewContentPos(tIco)
let crewIconMargin = [0, sfPx(1), 0, crewIconPos[1]]
let crewSpecPos = crewContentPos(sIco)
let dIco = px("1@dIco")
let diceSize = px("1@weaponStatusIconSize")
let blockInterval = px("1@blockInterval")
let newIconSize = px("50@sf/@pf")
let rentSize = px("1@rentIconSize")
let rentIconSize = px("20@sf/@pf\\2*2")
let rentPos = [px("0.006@scrn_tgt"), px("0.008@scrn_tgt")]
let iconsPos = [px("0.002@scrn_tgt"), -px("0.005@scrn_tgt")]
let dpPx = px("1@dp")
let glowFx = freeze({ fontFx = FFT_GLOW, fontFxColor = 0xFF000000, fontFxFactor = 24 })
let blurFx = freeze({ fontFx = FFT_GLOW, fontFxColor = 0xAA000000, fontFxFactor = 24 })

let getStatus = @(view) view?.groupStatus ?? view?.shopStatus

function getPlateColorsPrefix(view) {
  let status = getStatus(view)
  let rarity = view?.unitRarity
  if (view?.isBroken)
    return "slotBroken"
  if (status == "locked" || status == "disabled" || status == "empty")
    return status == "locked" ? "slotLocked" : status == "disabled" ? "slotDisabled" : "slotEmpty"
  if (status == "owned" || status == "mounted")
    return rarity == "premium" ? "slotOwnedPremium" : rarity == "squadron" ? "slotOwnedSquadron" : "slotOwned"
  if (status == "canBuy" || status == "canResearch")
    return rarity == "squadron" ? "slotSquadronWaiting"
      : rarity == "premium" && status == "canBuy" ? "slotPremium"
      : "slotWaiting"
  return rarity == "squadron" ? "slotSquadron" : "slot"
}

function getEliteColor(view) {
  let status = getStatus(view)
  let rarity = view?.unitRarity
  return status == "locked" || view?.isBroken ? toColor("#AB651919")
    : status == "disabled" ? toColor("#AB35352b")
    : rarity == "squadron" ? toColor("#5d7144")
    : rarity != "premium" ? toColor("#AB364C5B")
    : status == "canBuy" ? toColor("#4D2F17")
    : toColor("#AB5B3416")
}

let mkIcon = @(image, size, ovr = {}) {
  size = size
  rendObj = ROBJ_IMAGE
  image = Picture($"{pictureName(image)}:{type(size) == "array" ? size[0] : size}:{type(size) == "array" ? size[1] : size}:K")
}.__update(ovr)

function mkPlate(view, w, h) {
  let colors = getPlateColorsPrefix(view)
  let isGroup = view.kind == "group"
  let bgColor = cssColors[$"{colors}BgColor"]
  let borderColor = cssColors[$"{colors}BorderColor"]
  let topColor = cssColors[$"{colors}TopLineColor"]
  let mult = dpPx
  let groupBgTop = topLineH - borderW - groupTagH
  return {
    size = [w, h]
    children = [
      !isGroup
        ? {
            size = FLEX
            margin = [topLineH - borderW, 0, shadeH, 0]
            rendObj = ROBJ_SOLID
            color = bgColor
            children = { size = FLEX, rendObj = ROBJ_FRAME, color = borderColor, borderWidth = borderW }
          }
        : {
            size = [w, h - groupBgTop - shadeH]
            pos = [0, groupBgTop]
            children = [].extend(
              commonBg({ image = $"#ui/gameuiskin#item_group_bg.svg:{45 * mult}:{10 * mult}:K", repeat = "expand",
                position = $"{42 * mult}, {7 * mult}, {2 * mult}, {2 * mult}", bgcolor = bgColor }),
              commonBg({ image = $"#ui/gameuiskin#item_group_frame.svg:{5 * mult}:{10 * mult}:K", repeat = "expand",
                position = $"{2 * mult}, {7 * mult}, {2 * mult}, {2 * mult}", bgcolor = borderColor }))
          }
      view.kind == "empty" ? null : {
        size = FLEX
        margin = [topLineH, borderW, shadeH + borderW, borderW]
        clipChildren = true
        children = {
          size = [w, h]
          pos = isGroup ? null : patternPos
          children = commonBg({ image = "#ui/gameuiskin#pattern_bright_texture", repeat = "repeat", tile = PATTERN_TILE,
            size = [w, h] })
        }
      }
      isGroup
        ? {
            size = [FLEX, topLineH + groupTagH]
            pos = [0, -groupTagH]
            children = commonBg({ image = $"#ui/gameuiskin#item_group_line.svg:{45 * mult}:{6 * mult}:K", repeat = "expand",
              position = $"{42 * mult}, 0, {2 * mult}, 0", bgcolor = topColor })
          }
        : { size = [FLEX, topLineH], rendObj = ROBJ_SOLID, color = topColor }
      { size = [FLEX, shadeH], vplace = ALIGN_BOTTOM, rendObj = ROBJ_SOLID, color = cssColors.slotShadeColor }
    ]
  }
}

function mkAirImage(view, h) {
  let imgH = h - 8
  let size = [roundPx(2.7 * imgH), imgH]
  let status = getStatus(view)
  let color = status == "locked" ? cssColors.shopUnitLocked
    : status == "disabled" ? cssColors.shopItemDisabled
    : WHITE
  let image = view?.shopAirImg ?? ""
  return {
    size
    pos = IMG_POS
    children = [
      view?.isPkgDev ? { size = FLEX, rendObj = ROBJ_IMAGE, color, image = Picture("ui/gameuiskin#unit_under_construction") } : null
      image == "" ? null : {
        size = FLEX
        rendObj = ROBJ_IMAGE
        keepAspect = KEEP_ASPECT_FIT
        imageHalign = ALIGN_LEFT
        image = Picture(pictureName(image))
        color
      }
    ]
  }
}

function mkEliteIcon(view, w, h) {
  let iconH = h - topLineH - shadeH - borderW
  return { size = iconH, pos = [w - iconH - borderW, topLineH], rendObj = ROBJ_IMAGE, image = Picture(ELITE_ICON), color = getEliteColor(view) }
}

function mkInService(view, h) {
  let height = (view?.isMounted ? 0.85 * cIco : 0.45 * cIco).tointeger()
  return {
    size = [cIco, height]
    pos = [sfPx(8), h - 2 * dpPx]
    clipChildren = true
    children = [
      { size = FLEX, rendObj = ROBJ_BOX, fillColor = cssColors.shopInServiceImgBgColor,
        borderColor = cssColors.shopInServiceImgBorderColor, borderWidth = [0, dpPx, dpPx, dpPx] }
      mkIcon("ui/gameuiskin#slot_crew.svg", cIco / 2, { hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM, pos = [0, sfPx(-6)],
        color = view?.isMounted ? toColor("#FFf9db78") : toColor("#48565C") })
    ]
  }
}

function mkDiscount(text) {
  if (text == null)
    return null
  let font = fontsState.get("small")
  let height = px("1@discountBoxDownHeight")
  let width = calc_str_box(text, { font })[0] + 2 * px("1@discountBoxPadding")
  return {
    size = [width, height]
    pos = [0, -px("1@discountBoxUnitTop") + sfPx(-1)]
    hplace = ALIGN_RIGHT
    children = [
      ...commonBg({ image = $"#ui/gameuiskin#discount_box_down_bg.svg:{width}:{height}:K", repeat = "expand", bgcolor = cssColors.discountBGColor,
        position = "21@sf/@pf, 2@sf/@pf, 2@sf/@pf, 6@sf/@pf" })
      {
        rendObj = ROBJ_TEXT
        pos = [0, sfPx(-1)]
        margin = [px("1@discountBoxPadding"), px("1@discountBoxPadding"), px("1@discountBoxDownArrowHeight"), px("1@discountBoxPadding")]
        text
        font
        color = cssColors.discountTextColor
      }
    ]
  }
}

function mkTopline(view, w, h, isActive) {
  let font = fontsState.get("small")
  let text = view?.shopItemText ?? ""
  let hasTag = text.indexof("<color") != null
  let textHeight = calc_str_box("A", { font })[1]
  let color = view?.isItemDisabled ? cssColors.fadedTextColor
    : view?.translucentText ? cssColors.translucentTextColor
    : cssColors.activeTextColor
  return {
    pos = [1 - nameRight, h / 4 + textOffs - textHeight / 2 + (h > unitSlotSize[1] ? 1 : 0)]
    hplace = ALIGN_RIGHT
    maxWidth = w - nameMaxPad
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      !view?.isRandomUnit ? null
        : mkIcon("ui/gameuiskin#dice_outline_white.svg", diceSize, { margin = [0, blockInterval, 0, 0], color = cssColors.activeTextColor })
      {
        
        rendObj = hasTag ? ROBJ_TEXTAREA : ROBJ_TEXT
        behavior = hasTag ? Behaviors.TextArea : isActive ? Behaviors.Marquee : null
        maxWidth = w - nameMaxPad
        text
        font
        color
        colorTable = cssColors
      }
    ]
  }
}

function mkProgress(view) {
  let rows = view?.airResearchProgressView.airResearchProgress ?? []
  let isSquadron = view?.unitRarity == "squadron"
  return rows.filter(@(r) r?.airResearchProgressDisplay ?? true).map(function(r) {
    let isPaused = r?.airResearchProgressIsPaused ?? false
    let type_ = r?.airResearchProgressType ?? ""
    let fg = isPaused ? cssColors.cardProgressDisabledFGColor
      : type_ == "new" ? (isSquadron ? cssColors.cardProgressChangeSquadronColor : cssColors.cardProgressChangeColor)
      : cssColors.cardProgressFGColor
    let bg = isPaused ? cssColors.cardProgressDisabledBGColor : type_ == "old" ? 0 : cssColors.cardProgressBGColor
    let value = (r?.airResearchProgressValue ?? 0).tofloat() / 1000
    return {
      size = [FLEX, progressH]
      vplace = ALIGN_BOTTOM
      rendObj = ROBJ_SOLID
      color = bg
      children = { size = [pw(100 * clamp(value, 0, 1)), FLEX], rendObj = ROBJ_SOLID, color = fg }
    }
  })
}

function mkProgressBlock(view) {
  let text = view?.progressText ?? ""
  let bars = mkProgress(view)
  if (text == "" && bars.len() == 0)
    return { size = FLEX_H }
  let status = view?.progressStatus ?? ""
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      text == "" ? null : {
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        hplace = ALIGN_RIGHT
        pos = [textOverflow + lineMargin + sfPx(-1), px("7@sf/@pf")]
        text
        font = fontsState.get("small")
        color = status == "researched" ? cssColors.goodTextColor
          : status == "research" ? cssColors.cardProgressBonusColor
          : cssColors.activeTextColor
        colorTable = cssColors
      }.__update(blurFx)
      { size = [FLEX, progressH], pos = [0, sfPx(-3)], children = bars }
    ]
  }
}

function mkBottomline(view, w) {
  let isLong = view?.isLongPriceText ?? false
  let font = fontsState.get(isLong ? "tiny" : "small")
  let price = view?.priceText ?? ""
  let bottomText = view?.bottomLineText ?? ""
  let isSlotbarClassIcon = view.kind == "single" && view?.isSlotbarItem && bottomText == ""
  return {
    size = [w - nameMaxPad, SIZE_TO_CONTENT]
    minHeight = px("15*@sf/@pf_outdated")
    pos = [-bottomRight, -bottomOffs]
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      view.kind == "fake" ? null : mkProgressBlock(view)
      price == "" ? { size = [lineMargin + priceMargin - textOverflow, 0] } : {
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        margin = [0, priceMargin - textOverflow, 0, lineMargin]
        text = price
        font
        color = cssColors.activeTextColor
        colorTable = cssColors
      }.__update(blurFx)
      {
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        margin = [0, bottomText != "" ? textOverflow / 2 : 0, 0, lineMargin]
        pos = [0, bottomText != "" ? sfPx(-1) : 0]
        text = bottomText != "" ? bottomText : view?.unitRankText
        font = bottomText != "" ? fontsState.get("small") : font
        color = view?.isItemLocked ? cssColors.redMenuButtonColor
          : view?.translucentText ? cssColors.translucentTextColor
          : cssColors.activeTextColor
        colorTable = cssColors
      }
      view.kind == "fake" ? null : {
        size = classIconSize
        margin = classIconMargin
        vplace = ALIGN_CENTER
        pos = isSlotbarClassIcon ? const [1, 1] : const [1, -1]
        halign = ALIGN_CENTER
        valign = ALIGN_CENTER
        children = {
          pos = isSlotbarClassIcon ? const [1, 0] : null
          rendObj = ROBJ_TEXT
          text = view?.unitClassIcon ?? ""
          font = fontsState.get("small")
          color = toColor(cssColors?[$"{view?.shopItemType ?? view?.unitRole}Color"] ?? cssColors.activeTextColor)
        }.__update(glowFx)
      }
    ]
  }
}

function mkItemIcons(data) {
  if (data == null)
    return null
  let { specIconBlock = false, specTypeIcon = null, showWarningIcon = false, hasRepairIcon = false, weaponsStatus = null } = data
  let hasWeapons = weaponsStatus != null && weaponsStatus != "ready"
  if (!specIconBlock && !hasRepairIcon && !hasWeapons)
    return null
  return {
    size = [SIZE_TO_CONTENT, dIco]
    pos = iconsPos
    vplace = ALIGN_BOTTOM
    flow = FLOW_HORIZONTAL
    valign = ALIGN_BOTTOM
    children = [
      specTypeIcon == null ? null : mkIcon(specTypeIcon, dIco)
      showWarningIcon ? mkIcon("ui/gameuiskin#new_icon.svg", dIco) : null
      hasRepairIcon ? mkIcon("ui/gameuiskin#slot_repair.svg", cIco, { color = cssColors.weaponWarning }) : null
      !hasWeapons ? null : mkIcon("ui/gameuiskin#btn_weapons.svg", cIco,
        { color = weaponsStatus == "zero" ? cssColors.weaponWarning : cssColors.weaponLightWarning })
    ]
  }
}

function mkRentIcon(data) {
  if (!(data?.hasRentIcon ?? false))
    return null
  let image = Picture($"ui/gameuiskin#circular_progress_1.svg:{rentSize}:{rentSize}:K")
  return {
    size = rentSize
    pos = rentPos
    rendObj = ROBJ_IMAGE
    image
    color = 0xFF000000
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = [
      !data?.hasRentProgress ? null : {
        size = rentSize
        rendObj = ROBJ_PROGRESS_CIRCULAR
        image
        fgColor = cssColors.goodTextColor
        bgColor = 0
        fValue = 1.0 - data.rentProgress / 360.0
      }
      mkIcon("ui/gameuiskin#item_icon_rent.svg", rentIconSize)
    ]
  }
}

let sepGap = -sfPx(-6)
let separator = freeze({ size = [sfPx(1), FLEX], margin = [(sepGap + 1) / 2, 0, sepGap / 2, 0], rendObj = ROBJ_SOLID, color = cssColors.extraInfoBlockBorderColor })

let mkInfoText = @(text, width) {
  size = [width == "fw" || width == null ? FLEX : width, SIZE_TO_CONTENT]
  vplace = ALIGN_CENTER
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  text
  font = fontsState.get("small")
  color = cssColors.commonTextColor
  colorTable = cssColors
}

function mkHintText(text) {
  return {
    size = FLEX_H
    margin = [0, 0, sfPx(3), 0]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text
    font = fontsState.get("small")
    color = cssColors.commonTextColor
    colorTable = cssColors
  }
}


let historicalHintIndent = 7 * calc_str_box(" ", { font = fontsState.get("small") })[0]

let mkHistoricalRespawnsHint = @(top) {
  size = FLEX_H
  margin = [0, 0, sfPx(3), 0]
  children = [
    mkIcon(top?.unitClassIco ?? "ui/gameuiskin#transparent.svg", [cIco, sIco],
      { keepAspect = KEEP_ASPECT_FIT, color = cssColors.commonTextColor })
    mkHintText(top.additionalHistoricalRespawnsHintText).__update({ margin = null, pos = [sfPx(2), 0],
      vplace = ALIGN_CENTER, indent = historicalHintIndent })
  ]
}

let mkRandomUnitHint = @() {
  size = FLEX_H
  margin = [0, 0, blockInterval, 0]
  flow = FLOW_HORIZONTAL
  gap = blockInterval
  children = [
    mkIcon("ui/gameuiskin#dice_outline_white.svg", diceSize,
      { keepAspect = KEEP_ASPECT_FIT, color = cssColors.commonTextColor, margin = [sfPx(3), 0, 0, 0] })
    mkHintText(loc("respawn/randomUnitHint")).__update({ margin = null })
  ]
}

function mkMissionHint(top, w) {
  let rows = []
  if (top?.hasPriceText)
    rows.append(mkHintText(top.priceHintText))
  if (top?.hasAdditionalHistoricalRespawns)
    rows.append(mkHistoricalRespawnsHint(top))
  if (top?.hasAdditionalRespawns)
    rows.append(mkHintText(top.additionalRespawnsHintText))
  if (top?.hasSpareInfo)
    rows.append(mkHintText(top.spareHintText))
  if (top?.hasDice) {
    rows.append(mkRandomUnitHint())
    if (top?.hasRandomUnitsList) {
      rows.append(mkHintText(loc("respawn/randomUnitsList")))
      foreach (u in top?.randomUnits ?? [])
        rows.append(mkHintText(u.name))
    }
  }
  return {
    size = [2 * w, SIZE_TO_CONTENT]
    pos = [-w / 2, infoH]
    zOrder = Layers.Tooltip
    padding = [4 * blockInterval, blockInterval, blockInterval, blockInterval]
    flow = FLOW_VERTICAL
    rendObj = ROBJ_BOX
    fillColor = cssColors.actionsListBgColor
    borderColor = cssColors.extraInfoBlockBorderColor
    borderWidth = sfPx(1)
    children = rows
  }
}

function mkTopBlock(view, w) {
  let top = view?.extraInfoTop
  if (!top?.hasExtraInfoBlockTop)
    return null
  let parts = []
  let add = function(isShown, mkPart, needSeparator) {
    if (needSeparator)
      parts.append(separator)
    if (isShown)
      parts.append(mkPart())
  }
  add(top?.hasPriceText, @() mkInfoText(top?.priceText, top?.priceWidth), false)
  add(top?.hasAdditionalHistoricalRespawns, @() {
    size = [(top?.addHistoricalRespawnsWidth ?? "fw") == "fw" ? FLEX : top.addHistoricalRespawnsWidth, FLEX]
    flow = FLOW_HORIZONTAL
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = [
      mkIcon(top?.unitClassIco ?? "ui/gameuiskin#transparent.svg", [cIco, sIco], { keepAspect = KEEP_ASPECT_FIT, margin = [0, sfPx(2), 0, 0],
        color = toColor(cssColors?[(top?.unitClassIcoColor ?? "@commonTextColor").slice(1)] ?? cssColors.commonTextColor) })
      mkInfoText(top?.additionalHistoricalRespawns, SIZE_TO_CONTENT)
    ]
  }, top?.hasPriceSeparator)
  add(top?.hasAdditionalRespawns, @() mkInfoText(top?.additionalRespawns, top?.addRespawnsWidth), top?.hasAdditionalRespawnsSeparator)
  add(top?.hasSpareInfo, @() mkInfoText(top?.spareCount, "fw"), top?.hasSpareSeparator)
  add(top?.hasDice, @() { size = FLEX, padding = sfPx(3), halign = ALIGN_CENTER,
    children = mkIcon("ui/gameuiskin#dice_outline_white.svg", infoH - 2 * sfPx(3), { keepAspect = KEEP_ASPECT_FIT }) }, top?.hasDiceSeparator)
  if (!top?.hasExtraInfo)
    parts.append({ size = FLEX_H, vplace = ALIGN_CENTER, halign = ALIGN_CENTER,
      children = { rendObj = ROBJ_TEXT, text = loc("ui/minus"), font = fontsState.get("small"), color = cssColors.commonTextColor } })
  return watchElemState(@(sf) {
    size = [w, infoH]
    pos = topInfoPos
    rendObj = ROBJ_BOX
    fillColor = cssColors.extraInfoBlockBgColor
    borderColor = cssColors.extraInfoBlockBorderColor
    borderWidth = borderW
    behavior = Behaviors.Button
    children = [
      { size = FLEX, flow = FLOW_HORIZONTAL, children = parts },
      (sf & S_HOVER) != 0 && top?.hasExtraInfo && view?.showAdditionExtraInfo ? mkMissionHint(top, w) : null
    ]
  })
}

let mkHoverGlow = @(w, h) mkIcon("ui/gameuiskin#gradient_focus.svg", [w, h + sfPx(-1)], { color = cssColors.slotbarItemHoverColor })

let mkBottomGlowLine = @(w, y) mkIcon("ui/gameuiskin#gradient_double_line.svg", [w, px("1@slotbarBottomLineHeight")],
  { vplace = ALIGN_BOTTOM, pos = [0, y], color = cssColors.slotbarItemHoverColor })

function mkBottomBlock(view, w, h, onCrewClick, crewKey, onCrewHover) {
  let bottom = view?.extraInfoBottom
  if (!bottom?.hasExtraInfoBlock)
    return null
  let isEmptySlot = bottom?.isEmptySlot == "yes"
  let specIcon = bottom?.crewSpecIcon ?? ""
  let font = fontsState.get("small")
  let opacity = view?.crewInfoTranslucent == "yes" ? 0.5 : 1.0
  let content = []
  if (!isEmptySlot) {
    let crewNum = bottom?.crewNum ?? ""
    content.append({
      size = FLEX_V
      pos = [crewInfoInset, 0]
      opacity
      flow = FLOW_HORIZONTAL
      children = [
        mkIcon("ui/gameuiskin#slot_crew.svg", tIco,
          { margin = crewIconMargin, pos = crewIconPos, vplace = ALIGN_TOP, color = cssColors.commonTextColor })
        { rendObj = ROBJ_TEXT, text = crewNum, font, color = cssColors.commonTextColor, vplace = ALIGN_TOP,
          pos = crewContentPos(calc_str_box(crewNum, { font })[1]) }
      ]
    })
  }
  if (bottom?.hasCrewIdTextInfo || isEmptySlot)
    content.append({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_TEXT,
      text = bottom?.crewNumWithTitle ?? "", font, color = cssColors.commonTextColor })
  if (bottom?.hasCrewInfo) {
    let crewLevel = bottom?.crewLevel ?? ""
    let [levelW, levelH] = calc_str_box(crewLevel, { font })
    content.append({
      size = FLEX_V
      pos = [-crewInfoInset, 0]
      opacity
      hplace = ALIGN_RIGHT
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        bottom?.hasCrewUnseenIcon == "yes" ? mkIcon("ui/gameuiskin#new_icon.svg", sIco, { margin = [0, sfPx(2), 0, 0] }) : null
        { rendObj = ROBJ_TEXT, text = crewLevel, font, color = cssColors.commonTextColor,
          size = [levelW.tointeger(), SIZE_TO_CONTENT], pos = crewContentPos(levelH), vplace = ALIGN_TOP }
        specIcon == "" ? null : mkIcon(specIcon, sIco,
          { margin = [0, 0, 0, crewInfoInset - textOverflow], pos = crewSpecPos, vplace = ALIGN_TOP })
      ]
    })
  }
  return watchElemState(@(sf) {
    size = [w, infoH]
    key = crewKey
    pos = [0, h + sfPx(1)]
    behavior = Behaviors.Button
    onClick = onCrewClick
    onHover = onCrewHover
    
    onDetach = onCrewHover == null ? null : @() hideTooltip(crewKey)
    rendObj = ROBJ_BOX
    fillColor = cssColors.extraInfoBlockBgColor
    borderColor = cssColors.extraInfoBlockBorderColor
    borderWidth = borderW
    children = [].extend(content, (sf & S_HOVER) == 0 ? [] : [mkHoverGlow(w, infoH), mkBottomGlowLine(w, 0)])
  })
}

function mkEmptyContent(view, w, h) {
  let image = view?.crewImage
  let font = fontsState.get("small")
  if (image != null)
    return [
      {
        pos = [-blockInterval, -shadeH]
        vplace = ALIGN_BOTTOM
        size = [(2.074 * h).tointeger(), (1.037 * h).tointeger()]
        rendObj = ROBJ_IMAGE
        keepAspect = KEEP_ASPECT_FIT
        imageHalign = ALIGN_LEFT
        image = Picture(pictureName(image))
        color = view?.isCrewRecruit ? toColor("#808080") : WHITE
      }
      {
        pos = [sfPx(2) - px("0.008@sf"), h / 4 + textOffs - calc_str_box("A", { font })[1] / 2]
        hplace = ALIGN_RIGHT
        rendObj = ROBJ_TEXT
        text = view?.shopItemTextValue ?? ""
        font
        color = cssColors.activeTextColor
      }
      {
        pos = [-bottomRight, -bottomOffs]
        hplace = ALIGN_RIGHT
        vplace = ALIGN_BOTTOM
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        text = view?.shopItemPriceText ?? ""
        font
        color = cssColors.activeTextColor
        colorTable = cssColors
      }
    ]
  return [{
    size = [w, SIZE_TO_CONTENT]
    vplace = ALIGN_CENTER
    pos = [textOverflow / 2, 0]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    text = view?.shopItemTextValue ?? ""
    font = fontsState.get("normal")
    color = cssColors.activeTextColor
    colorTable = cssColors
  }]
}

function mkSlotContent(view, w, h, sf, props) {
  let { isSelected = false, onCrewClick = null, crewKey = null, onCrewHover = null } = props
  let isHovered = (sf & S_HOVER) != 0
  let isEmpty = view.kind == "empty"
  let itemData = view?.itemButtonsData
  return [
    mkBottomBlock(view, w, h, onCrewClick, crewKey, onCrewHover)
    mkTopBlock(view, w)
    view?.showInService ? mkInService(view, h) : null
    mkPlate(view, w, h)
    isHovered ? mkHoverGlow(w, h) : null
    ...(isEmpty ? mkEmptyContent(view, w, h) : [
      mkAirImage(view, h)
      view?.isElite ? mkEliteIcon(view, w, h) : null
      view?.isRecentlyReleased ? mkIcon("ui/gameuiskin#item_new.svg", newIconSize, { pos = [-dpPx, view.kind == "group" ? -5 * dpPx : -dpPx] }) : null
    ])
    view?.isSlotbarItem && isHovered && !isSelected ? mkBottomGlowLine(w, sfPx(-2)) : null
    isSelected ? { size = FLEX, rendObj = ROBJ_9RECT, image = Picture($"ui/gameuiskin#frame_selected_slot.svg:{w}:{h}:K"), color = WHITE,
      texOffs = 4, screenOffs = 4 * dpPx } : null
    view?.hasTalismanIcon ? mkIcon("ui/gameuiskin#item_type_talisman.svg", sIco, { hplace = ALIGN_CENTER, pos = [0, -px("6*@sf/@pf_outdated")],
      color = view?.talismanIncomplete ? toColor("#808080") : WHITE }) : null
    isEmpty ? null : mkDiscount(view?.discountText)
    isEmpty ? null : mkTopline(view, w, h, isHovered || isSelected)
    isEmpty ? null : mkBottomline(view, w)
    mkItemIcons(itemData)
    mkRentIcon(itemData)
    view.kind != "group" ? null : mkIcon("ui/gameuiskin#group_button.svg", [px("1@groupUnfoldMarkWidth"), px("1@groupUnfoldMarkHeight")],
      { hplace = ALIGN_CENTER, pos = [0, h + sfPx(-9)], color = getStatus(view) == "locked" ? cssColors.shopItemLocked
          : ["canResearch", "researched", "canBuy"].contains(getStatus(view)) ? cssColors.shopItemWaiting
          : WHITE })
    view?.hasLockedIcon ? mkIcon("ui/gameuiskin#locked_no_borders.svg", [sIco, cIco], { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER }) : null
  ]
}



function mkUnitSlot(view, props = {}) {
  let { key = null, size = unitSlotSize, onClick = null, onDoubleClick = null, onRightClick = null, onHover = null } = props
  let [w, h] = size
  let onElemStateProp = props?.onElemState
  let onDetachProp = props?.onDetach
  let isButton = (onClick ?? onRightClick ?? onDoubleClick ?? onHover ?? onElemStateProp) != null
  let sharedFlags = props?.stateFlags
  let stateFlags = sharedFlags ?? Watched(0)
  return @() {
    watch = stateFlags
    onDetach = sharedFlags == null ? onDetachProp : function() {
      stateFlags.set(0)
      onDetachProp?()
    }
    key
    size
    function onElemState(sf) {
      stateFlags.set(sf)
      onElemStateProp?(sf)
    }
    behavior = isButton ? Behaviors.Button : null
    onClick = isButton ? @(evt) evt.button == 1 ? onRightClick?(evt) : evt.button <= 0 ? onClick?(evt) : null : null
    onDoubleClick
    onHover
    xmbNode = props?.xmbNode
    children = mkSlotContent(view, w, h, stateFlags.get(), props)
  }
}

return freeze({
  mkUnitSlot
  unitSlotSize
  getPlateColorsPrefix
})
