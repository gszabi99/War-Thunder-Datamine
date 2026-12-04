from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, roundPx
import "%appGlobals/style/cssColors.nut" as cssColors

let width = px("300@sf/@pf")
let height = px("0.5@progressHeight")
let marginTop = px("0.01@sf")

return function(value, maxWidth = width) {
  let w = min(width, maxWidth)
  return {
    size = [w, height]
    margin = [marginTop, 0, 0, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.cardProgressBGColor
    children = { size = [roundPx(w * clamp(value / 1000.0, 0.0, 1.0)), FLEX],
      rendObj = ROBJ_SOLID, color = cssColors.cardProgressFGColor }
  }
}
