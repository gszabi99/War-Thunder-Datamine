


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/text.nut" import fitTextArea, pictureName
from "%rGui/components/prizesList.nut" import mkTooltipArea
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let iconSize = cssConst("dIco")
let lineH = calc_str_box(" ", { font })[1]
let titleGap = cssConst("itemPadding")
let blockInterval = cssConst("blockInterval")
let mkShortText = @(text) fitTextArea(text, font, cssColors.commonTextColor)

function mkItemNameLine(view, key, onTooltip = null) {
  let { title = null, icon = null, count = null, tooltipId = null, hasPadding = false } = view
  let line = {
    size = FLEX_H
    padding = hasPadding ? [blockInterval, 0] : null
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      
      icon == null ? null : { size = [iconSize, lineH], children = { size = iconSize, vplace = ALIGN_CENTER,
        rendObj = ROBJ_IMAGE, image = Picture(pictureName(icon)), keepAspect = KEEP_ASPECT_FIT } }
      title == null ? null : mkShortText(title).__update({ margin = [0, 0, 0, titleGap] })
      count == null ? null : mkShortText(count)
    ]
  }
  return onTooltip == null ? line : line.__update(mkTooltipArea(key, tooltipId, onTooltip))
}

return freeze({
  mkItemNameLine
})
