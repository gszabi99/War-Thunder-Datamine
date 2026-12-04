

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
import "%appGlobals/style/cssColors.nut" as cssColors

let dpPx = cssConst("dp")
let arrowSize = [cssConst("popupArrowWidth"), cssConst("popupArrowHeight")]


function colorOver(top, bottom) {
  let keep = 1.0 - ((top >> 24) & 0xFF) / 255.0
  let mix = @(shift) ((((top >> shift) & 0xFF) + ((bottom >> shift) & 0xFF) * keep + 0.5).tointeger() & 0xFF) << shift
  return mix(24) | mix(16) | mix(8) | mix(0)
}

let popupMenuFrame = freeze({
  rendObj = ROBJ_BOX
  fillColor = cssColors.frameBackgroundColor
  
  borderColor = colorOver(cssColors.frameBorderColor, cssColors.frameBackgroundColor)
  borderWidth = dpPx
})


let mkPopupMenuArrow = @(isAbove) {
  size = arrowSize
  hplace = ALIGN_CENTER
  vplace = isAbove ? ALIGN_BOTTOM : ALIGN_TOP
  pos = [0, (isAbove ? 1 : -1) * (arrowSize[1] - dpPx)]
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#popup_menu_arrow.svg:{arrowSize[0]}:{arrowSize[1]}:K")
  transform = isAbove ? null : { rotate = 180 }
}

return freeze({
  popupMenuFrame
  mkPopupMenuArrow
})
