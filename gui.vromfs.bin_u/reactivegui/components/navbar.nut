

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
import "%appGlobals/style/cssColors.nut" as cssColors

let dpPx = cssConst("dp")
let btnMargin = cssConst("buttonMargin")
let navBarTopPadding = cssConst("navBarTopPadding")

let separator = freeze({ size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color = cssColors.frameSeparatorColor })

let navRow = @(children, hplace) { hplace, vplace = ALIGN_CENTER, valign = ALIGN_CENTER, flow = FLOW_HORIZONTAL,
  gap = btnMargin, children }

let mkNavBar = @(p) {
  size = [FLEX, p.height]
  padding = [navBarTopPadding, 0, 0, 0]
  children = [
    p.hasSeparator ? separator : null
    navRow(p?.navLeft ?? [], ALIGN_LEFT)
    navRow(p?.navMiddle ?? [], ALIGN_CENTER)
    navRow(p?.navRight ?? [], ALIGN_RIGHT)
  ]
}

return mkNavBar
