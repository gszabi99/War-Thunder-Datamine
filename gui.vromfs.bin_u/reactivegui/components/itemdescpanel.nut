




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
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

let underDivTop = blockInterval + px("12@sf/@pf")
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

function mkItemDesc(view, size, font, helpSf, helpPicture = null) {
  let { title, underTitle, typeHelp, text, aboveTable, underTable, icon, isTextUnderDiv = false,
    isPrizeUnitBought = false, prizes = [] } = view
  let iconBoxSize = getIconSize(view)
  let descText = mkText(text, font, cssColors.commonTextColor)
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
      isTextUnderDiv && descText != null ? { size = FLEX_H, margin = [underDivTop, 0, 0, 0], children = descText } : null
      aboveTable == "" && underTable == "" && view?.rows == null ? null : {
        size = FLEX_H
        margin = [tableTop, 0, 0, 0]
        flow = FLOW_VERTICAL
        gap = aboveTable != "" ? aboveTableGap : 0
        children = [mkText(aboveTable, font, cssColors.commonTextColor),
          ...(view?.rows ?? []).map(@(row) mkText(row, font, cssColors.commonTextColor)),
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
