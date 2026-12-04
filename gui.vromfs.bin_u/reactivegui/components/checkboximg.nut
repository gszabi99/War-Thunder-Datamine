


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
import "%rGui/style/cssColor.nut" as cssColor

let boxSize = cssConst("checkboxImgSize")
let dpPx = cssConst("dp")
let markSize = boxSize + (0.33 * boxSize + 0.5).tointeger()
let framePos = freeze([-dpPx, -dpPx])
let markPos = freeze([0, boxSize - markSize])
const bgColor = cssColor("checkboxBgColor")
const uncheckedHoverColor = cssColor("checkboxCheckHoveredUncheckedColor")

let mkCheckBoxImgPic = @() Picture($"ui/gameuiskin#check.svg:{boxSize}:{boxSize}:K")

function checkBoxImg(isChecked, isHovered, checkPic, ovr = null) {
  let markColor = isChecked ? cssColor(isHovered ? "checkboxCheckHoveredColor" : "checkboxCheckColor")
    : isHovered ? uncheckedHoverColor
    : 0
  return {
    size = boxSize
    rendObj = ROBJ_SOLID
    color = bgColor
    children = [
      { size = boxSize + 2 * dpPx, pos = framePos, rendObj = ROBJ_FRAME, borderWidth = dpPx,
        color = cssColor(isHovered ? "checkboxHoveredBorderColor" : "checkboxBorderColor") }
      markColor == 0 ? null
        : { size = markSize, pos = markPos, rendObj = ROBJ_IMAGE, image = checkPic, keepAspect = KEEP_ASPECT_FIT, color = markColor }
    ]
  }.__update(ovr ?? {})
}

return freeze({ checkBoxImg, mkCheckBoxImgPic })
