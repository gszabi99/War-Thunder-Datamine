from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "%rGui/dagui/layersIconMarkup.nut" import colorOf
from "%rGui/components/text.nut" import mkIconPicture
from "%appGlobals/style/cssColors.nut" import minorTextColor

let iconSize = cssConst("sIco")
let sourceSize = freeze([iconSize, iconSize])
let iconBoxW = px("0.75@sIco")
let currencySize = freeze(array(2, cssConst("tIco")))
let currencyBoxW = px("0.75@tIco")

let iconBox = @(image, size, width, pos = null) { size = [width, size[1]], vplace = ALIGN_CENTER,
  children = { size, pos, hplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = mkIconPicture(image, size[0], size[1]) } }

function currencyIcon(image, sizeText) {
  let size = sizeText == null ? currencySize : sizeText.split(",").map(@(s) px(s.strip()))
  return iconBox(image, size, sizeText == null ? currencyBoxW : size[0])
}

function mkRewardSources(view, mkText, iconPos = const [0, 0]) {
  if (view == null)
    return []
  let { multiplier = null, sources = [] } = view
  let children = multiplier == null ? []
    : [mkText(multiplier), mkText(loc("ui/multiply"), minorTextColor), mkText("(")]
  foreach (source in sources) {
    let { text = "", textColor = "@commonTextColor", hasPlus = false, icon = null, iconWidth = null,
      currencyImg = null, currencyImgSize = null, isLastBlock = false } = source
    children.append({
      flow = FLOW_HORIZONTAL
      children = [
        hasPlus ? mkText("+", minorTextColor) : null
        icon == null ? null : iconBox(icon, sourceSize, iconWidth == null ? iconBoxW : px(iconWidth), iconPos)
        mkText(text, colorOf(textColor))
        currencyImg == null ? null : currencyIcon(currencyImg, currencyImgSize)
        multiplier != null && isLastBlock ? mkText(")") : null
      ]
    })
  }
  return children
}

return mkRewardSources
