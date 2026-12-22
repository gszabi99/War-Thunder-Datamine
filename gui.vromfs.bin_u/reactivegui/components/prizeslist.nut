
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/components/toolbarButton.nut" as toolbarButton
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import textArea, fitTextArea, pictureName, mkIconPicture
from "%rGui/components/avatar.nut" import mkAvatarImage
from "%rGui/components/unitSlot.nut" import mkUnitSlot
from "%rGui/dagui/layersIconMarkup.nut" import colorOf

const WHITE = 0xFFFFFFFF
const SKIN_PREFIX = "ui/gameuiskin#"

let fontNormal = fontsState.get("normal")
let fontTiny = fontsState.get("tiny")
let fontMedium = fontsState.get("medium")
let fontSmall = fontsState.get("small")
let itemPadding = cssConst("itemPadding")
let dIco = cssConst("dIco")
let cIco = cssConst("cIco")
let tableIco = cssConst("tableIcoSize")
let titleCommentY = px("-4@sf/@pf")
let commentY = px("2@sf/@pf")
let iconMargin = freeze({ margin = [0, itemPadding, 0, 0] })
let avatarTitleMargin = freeze({ margin = [0, 0, 0, itemPadding] })
let headerMargin = freeze({ margin = [0, 0, itemPadding, 0] })
let blockInterval = cssConst("blockInterval")
let headerTags = freeze({ b = { font = fontMedium } })
let titleTags = freeze({ b = { font = fontSmall } })

let trophiesTitleMargin = @(left) { margin = [blockInterval / 2, 0, blockInterval - blockInterval / 2, left] }
let highlightedLine = freeze({ rendObj = ROBJ_SOLID, color = cssColors.evenTrColor })
let mkUnitIconPlace = @(size) freeze({ size, halign = ALIGN_CENTER, valign = ALIGN_CENTER })
let dIcoSize = freeze([dIco, dIco])
let defaultSizes = freeze({ titleFont = fontNormal, headerFont = fontMedium, icoSize = dIcoSize,
  countryIcoSize = [dIco, px("0.66@dIco")], tableIcoSizes = [tableIco, tableIco],
  tableCountrySize = [tableIco, px("0.66@tableIcoSize")], unitIconPlace = mkUnitIconPlace(dIcoSize) })

let smallAscent = get_font_metrics(fontSmall).ascent
let smallIco = 2 * smallAscent
let smallIcoSize = freeze([smallIco, smallIco])
let smallChanceIco = roundPx(1.2 * smallAscent)
let tooltipPrizeSizes = freeze({ titleFont = fontSmall, headerFont = fontSmall, icoSize = smallIcoSize,
  countryIcoSize = smallIcoSize, tableIcoSizes = smallIcoSize, tableCountrySize = [smallIco, roundPx(0.66 * smallIco)],
  unitIconPlace = mkUnitIconPlace(smallIcoSize), chanceIcoSize = [smallChanceIco, smallChanceIco],
  chancePlace = freeze({ size = roundPx(1.5 * smallAscent), margin = [0, roundPx(0.5 * smallAscent)],
    halign = ALIGN_CENTER, valign = ALIGN_CENTER }) })

let roleColor = @(role) $"{role}Color" in cssColors ? cssColor($"{role}Color") : WHITE
let hasTooltip = @(tooltipId) (tooltipId ?? "") != ""

let mkImg = @(image, size, color, ovr = {}) image == "" ? null : {
  size
  rendObj = ROBJ_IMAGE
  keepAspect = KEEP_ASPECT_FIT
  image = mkIconPicture(image, size[0], size[1])
  color
}.__update(ovr)

function mkHover(key, tooltipId, onTooltip) {
  local isShown = false
  function onHover(on) {
    isShown = on
    if (on)
      onTooltip(tooltipId, gui_scene.getCompAABBbyKey(key))
    else
      onTooltip(null, null)
  }
  return { onHover, onDetach = @() isShown ? onHover(false) : null }
}

let mkTooltipArea = @(key, tooltipId, onTooltip) onTooltip == null || !hasTooltip(tooltipId) ? {}
  : { key, behavior = Behaviors.Button, skipDirPadNav = true, eventPassThrough = true }
      .__update(mkHover(key, tooltipId, onTooltip))

function mkTitleBlock(row, isLocked, sizes) {
  let { icon, iconColor, classIco, shopItemType, icon2, isIcon2Country, avatar, title, listOfTrophies = false } = row
  let { icoSize, countryIcoSize, titleFont } = sizes
  let lockedColor = isLocked ? cssColors.itemLockedColor : null
  return [
    mkImg(icon, icoSize, iconColor != null ? colorOf(iconColor) : (lockedColor ?? WHITE), iconMargin)
    mkImg(classIco, icoSize, lockedColor ?? roleColor(shopItemType), iconMargin)
    mkImg(icon2, isIcon2Country ? countryIcoSize : icoSize, lockedColor ?? WHITE, iconMargin)
    avatar == null ? null : mkAvatarImage(avatar, cIco)
    textArea(title, titleFont, cssColors.commonTextColor, { tagsTable = titleTags }).__update(listOfTrophies
      ? trophiesTitleMargin(avatar == null ? 0 : itemPadding) : avatar == null ? {} : avatarTitleMargin)
  ]
}

function mkUnitBlock(row, key, onTooltip, sizes) {
  let { classIco, shopItemType, countryIco, unitSlot } = row
  let { unitIconPlace, tableIcoSizes, tableCountrySize } = sizes
  let { onHover = null, onDetach = null } = onTooltip != null && hasTooltip(unitSlot?.tooltipId)
    ? mkHover(key, unitSlot.tooltipId, onTooltip) : {}
  return [
    {
      flow = FLOW_VERTICAL
      children = [
        classIco == "" ? null : unitIconPlace.__merge({ children = mkImg(classIco, tableIcoSizes, roleColor(shopItemType)) })
        countryIco == "" ? null : unitIconPlace.__merge({ children = mkImg(countryIco, tableCountrySize, WHITE) })
      ]
    }
    {
      size = FLEX_H
      margin = avatarTitleMargin.margin
      onDetach
      children = mkUnitSlot(unitSlot, { key, onHover })
    }
  ]
}

function mkButton(button, key, onButtonClick) {
  let { image, tooltip } = button
  let name = pictureName(image)
  let icon = name.startswith(SKIN_PREFIX) && name.endswith(".svg") ? name.slice(SKIN_PREFIX.len(), -4) : name
  return toolbarButton({ id = key, icon, tooltip = tooltip == "" ? null : @() tooltip }, @() onButtonClick?(button))
}

function mkComment(row, isLocked) {
  let { commentText, title, icon, icon2, avatar, classIco } = row
  if (commentText == "")
    return null
  let isTitle = title != ""
  let padLeft = isTitle
    ? itemPadding + (icon != "" ? dIco : 0) + (icon2 != "" ? dIco : 0) + (avatar != null ? cIco : 0)
    : itemPadding + (classIco != "" ? dIco : 0)
  return {
    size = FLEX_H
    padding = [0, 0, 0, padLeft]
    children = textArea(commentText, fontTiny, isLocked ? cssColors.itemLockedColor : cssColors.commonTextColor)
  }
}

function mkRow(row, key, isLocked, mkTooltip, onButtonClick, sizes) {
  let { isHighlightedLine = false, trophyChance = "", chanceIcon = "" } = row
  let unitKey = $"{key}_unit"
  let nest = {
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      ...(row.title != "" ? mkTitleBlock(row, isLocked, sizes) : [])
      ...(row.unitSlot != null ? mkUnitBlock(row, unitKey, mkTooltip?(unitKey), sizes) : [])
      trophyChance == "" ? null : fitTextArea(trophyChance, sizes.titleFont, cssColors.commonTextColor)
      chanceIcon == "" ? null
        : sizes.chancePlace.__merge({ children = mkImg(chanceIcon, sizes.chanceIcoSize, cssColors.gray) })
      ...row.buttons.map(@(button, idx) mkButton(button, $"{key}_btn_{idx}", onButtonClick))
    ]
  }.__update(mkTooltipArea(key, row.tooltipId, mkTooltip?(key)))
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    
    gap = row.title != "" ? titleCommentY : commentY
    children = [nest, mkComment(row, isLocked)]
  }.__update(isHighlightedLine ? highlightedLine : {})
}

function mkPrizesList(view, mkTooltip, props = {}) {
  let { keyPrefix = "prize", onButtonClick = null, sizes = defaultSizes } = props
  let { header = "", isLocked = false, rows = [] } = view
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      header == "" ? null : textArea(header, sizes.headerFont, cssColors.commonTextColor, { tagsTable = headerTags }).__update(headerMargin)
      ...rows.map(@(row, idx) mkRow(row, $"{keyPrefix}_{idx}", isLocked, mkTooltip, onButtonClick, sizes))
    ]
  }
}

return freeze({
  mkPrizesList
  mkTooltipArea
  tooltipPrizeSizes
})
