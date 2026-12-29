






from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon, colorOf
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/text.nut" import textArea, fitTextArea, mkIconPicture
from "%rGui/components/prizesList.nut" import mkPrizesList, tooltipPrizeSizes
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let blockInterval = cssConst("blockInterval")
let itemSize = cssConst("itemWidth")
let iconSize = itemSize - 2 * cssConst("itemPadding")
let helpSize = cssConst("sIco")
let tableTop = px("0.01@scrn_tgt")
let aboveTableGap = px("0.005*@scrn_tgt")
let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let tipSize = freeze([cssConst("itemInfoWidth"), SIZE_TO_CONTENT])
let underTitleGap = freeze({ size = [FLEX, blockInterval] })
let iconBlockW = cssConst("itemIconBlockWidth")
let iconBlockH = cssConst("itemIconBlockHeight")

let iconBoxSizes = freeze({ plain = [iconSize, iconSize], double = [iconBlockW, iconBlockH],
  wide = [iconBlockW, iconSize], doubleWide = [tipSize[0], iconBlockH] })
let underListTop = px("12@sf/@pf")

let underDivTop = blockInterval + underListTop
let boughtIconStyle = freeze({ opacity = 0.85, picSaturate = 0.0 })

let mkText = @(text, font, color, ovr = {}) text == "" ? null : textArea(text, font, color, ovr)

function getIconSize(view) {
  let { isDoubleIcon = false, isWideIcon = false } = view
  return isDoubleIcon && isWideIcon ? iconBoxSizes.doubleWide
    : isWideIcon ? iconBoxSizes.wide
    : isDoubleIcon ? iconBoxSizes.double
    : iconBoxSizes.plain
}

function tooltipTitle(title, font) {
  let header = fitTextArea(title, font, cssColors.activeTextColor, { maxWidth = tipSize[0], halign = ALIGN_CENTER })
  header.pos <- [roundPx((tipSize[0] - calc_comp_size(header)[0]) * 0.5), 0]
  return header
}

function mkTypeHelp(typeHelp, sf, image) {
  if (typeHelp == "")
    return null
  return {
    key = "item_type_help"
    size = helpSize
    margin = [0, 0, 0, cssConst("dp") * 5]
    vplace = ALIGN_CENTER
    rendObj = ROBJ_IMAGE
    image
    behavior = Behaviors.Button
    onElemState = withHint(sf, "item_type_help", @() typeHelp)
    onDetach = tooltipDetach(sf, "item_type_help")
  }
}


function mkChanceLegend(chances, font, top) {
  if (chances.len() == 0)
    return null
  let [icoSize] = tooltipPrizeSizes.chanceIcoSize
  return {
    size = FLEX_H
    margin = [top, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      {
        size = FLEX_H
        rendObj = ROBJ_SOLID
        color = cssColors.separatorBlockColor
        padding = blockInterval
        children = textArea(loc("item/chance"), font, cssColors.commonTextColor, const { halign = ALIGN_CENTER })
      }
      {
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        halign = ALIGN_CENTER
        children = chances.map(@(chance) {
          size = const [pw(33), SIZE_TO_CONTENT]
          children = {
            hplace = ALIGN_CENTER
            margin = [blockInterval, 0, 0, 0]
            flow = FLOW_HORIZONTAL
            gap = 2 * blockInterval
            valign = ALIGN_CENTER
            children = [
              fitTextArea(chance.chanceName, font, cssColors.commonTextColor)
              { size = icoSize, rendObj = ROBJ_IMAGE, image = mkIconPicture(chance.chanceIcon, icoSize),
                color = cssColors.gray }
            ]
          }
        })
      }
    ]
  }
}


function wagerTable(rows, headerGap, font) {
  if (rows == null)
    return null
  let markSize = cssConst("unlockIconSize")
  let tablePad = cssConst("tablePad")
  let mark = {
    size = 0
    hplace = ALIGN_LEFT
    children = {
      size = markSize
      pos = [0.25 * markSize, -0.3 * markSize]
      rendObj = ROBJ_IMAGE
      image = Picture("ui/gameuiskin#favorite")
    }
  }
  return { size = FLEX_H, margin = [headerGap, tableTop, 0, 0], flow = FLOW_VERTICAL, children = rows.map(function(row) {
    let color = row?.color == null ? cssColors.commonTextColor : colorOf(row.color)
    let cells = [row.winCount, row.rewardText]
    if (row?.secondaryRewardText != null)
      cells.append(row.secondaryRewardText)
    return { size = FLEX_H, flow = FLOW_HORIZONTAL, children = cells.map(@(s, idx) {
      size = FLEX_H, padding = [0, tablePad], halign = ALIGN_CENTER,
      children = [textArea(s, font, color, const { halign = ALIGN_CENTER }), idx == 0 && row?.showCheckedIcon ? mark : null]
    }) }
  }) }
}

function mkItemDesc(view, size, font, helpSf, helpPicture = null) {
  let { title, underTitle, typeHelp, text, aboveTable, underTable, icon, isTextUnderDiv = false,
    isPrizeUnitBought = false, prizes = [], chanceLegend = [], wagerRows = null } = view
  let iconBoxSize = getIconSize(view)
  let descText = mkText(text, font, cssColors.commonTextColor)
  let tableHeading = wagerRows != null && aboveTable.endswith("\n") ? aboveTable.slice(0, -1) : aboveTable
  let headerGap = tableHeading != "" ? aboveTableGap : 0
  return {
    size
    flow = FLOW_VERTICAL
    children = [
      helpSf == null ? tooltipTitle(title, font) : {
        hplace = ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        children = [fitTextArea(title, font, cssColors.activeTextColor, const { halign = ALIGN_CENTER }),
          mkTypeHelp(typeHelp, helpSf, helpPicture)]
      }
      underTitle == "" ? underTitleGap : {
        size = FLEX_H
        padding = [0, 0, blockInterval, 0]
        children = mkText(underTitle, font, cssColors.activeTextColor, const { halign = ALIGN_CENTER })
      }
      {
        size = iconBoxSize
        hplace = ALIGN_CENTER
        margin = [0, 0, blockInterval, 0]
        clipChildren = true
        children = mkMarkupIcon(icon, iconBoxSize, isPrizeUnitBought ? boughtIconStyle : null, [[itemSize, itemSize]])
      }
      isTextUnderDiv ? null : descText
      ...prizes.map(@(list, idx) mkPrizesList(list, null, { keyPrefix = $"card_prize_{idx}", sizes = tooltipPrizeSizes }))
      isTextUnderDiv && descText != null
        ? { size = FLEX_H, margin = [prizes.len() > 0 ? underListTop : underDivTop, 0, 0, 0], children = descText }
        : null
      aboveTable == "" && underTable == "" && wagerRows == null && chanceLegend.len() == 0 ? null : {
        size = FLEX_H
        margin = [tableTop, 0, 0, 0]
        flow = FLOW_VERTICAL
        gap = wagerRows != null ? 0 : headerGap
        children = [mkText(tableHeading, font, cssColors.commonTextColor),
          wagerTable(wagerRows, headerGap, font),
          
          mkChanceLegend(chanceLegend, font, aboveTable == "" ? aboveTableGap : 0),
          mkText(underTable, font, cssColors.commonTextColor)]
      }
    ]
  }
}


function mkItemDescPanel(descW) {
  let helpSf = Watched(0)
  let helpPicture = mkIconPicture("ui/gameuiskin#btn_help.svg", helpSize)
  return @() descW.get() == null ? { watch = descW }
    : mkItemDesc(descW.get(), FLEX_H, fontNormal, helpSf, helpPicture).__update({ watch = descW })
}

return freeze({ mkItemDescPanel, mkItemTooltip = @(view) mkItemDesc(view, tipSize, fontSmall, null) })
