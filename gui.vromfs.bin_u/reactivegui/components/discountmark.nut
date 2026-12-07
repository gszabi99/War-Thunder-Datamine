

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/text.nut" import mkText
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("small")
let height = px("1@discountBoxDownHeight")
let pad = px("1@discountBoxPadding")
let arrowH = px("1@discountBoxDownArrowHeight")
let boxPos = freeze([px("-8@sf/@pf"), -px("1@discountBoxUnitTop")])
let textMargin = freeze([pad, pad, arrowH, pad])
let textPos = freeze([0, px("-1@sf/@pf")])

function mkDiscountMark(text, ovr = {}) {
  if (text == null)
    return null
  let width = calc_str_box(text, { font })[0] + 2 * pad
  return {
    size = [width, height]
    pos = boxPos
    hplace = ALIGN_RIGHT
    children = [
      ...commonBg({ image = $"#ui/gameuiskin#discount_box_down_bg.svg:{width}:{height}:K", repeat = "expand",
        bgcolor = cssColors.discountBGColor, position = "21@sf/@pf, 2@sf/@pf, 2@sf/@pf, 6@sf/@pf" })
      mkText(text, font, cssColors.discountTextColor, { pos = textPos, margin = textMargin, fontFx = FFT_SHADOW })
    ]
  }.__update(ovr)
}

return mkDiscountMark
