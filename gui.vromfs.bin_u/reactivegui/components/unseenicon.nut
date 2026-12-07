
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
import "%rGui/style/fontsState.nut" as fontsState

let iconH = cssConst("newWidgetIconHeight")
let halfH = roundPx(iconH / 2.0)
let dpPx = cssConst("dp")
let sfPx3 = px("3@sf/@pf")
let fontSmall = fontsState.get("small")
let badgePadding = freeze([3 * dpPx + sfPx3, 6 * dpPx + sfPx3, 3 * dpPx, halfH + sfPx3])

function mkUnseenIcon(count, ovr = {}) {
  if (count <= 0)
    return null
  let mark = mkIconPicture("#ui/gameuiskin#new_icon.svg", iconH)
  let badgeBg = mkIconPicture("#ui/gameuiskin#new_icon_bg.svg", iconH)
  return {
    size = [SIZE_TO_CONTENT, iconH]
    minWidth = iconH
    padding = [0, 0, 0, halfH]
    children = [
      {
        size = [SIZE_TO_CONTENT, iconH]
        padding = badgePadding
        rendObj = ROBJ_9RECT
        image = badgeBg
        texOffs = 5
        screenOffs = 5
        valign = ALIGN_CENTER
        children = mkText($"{count}", fontSmall, 0xFF000000)
      }
      { size = iconH, pos = [-halfH, 0], rendObj = ROBJ_IMAGE, image = mark }
    ]
  }.__update(ovr)
}

return freeze({ mkUnseenIcon })
