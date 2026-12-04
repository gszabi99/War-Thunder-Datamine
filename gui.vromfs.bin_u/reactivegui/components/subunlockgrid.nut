from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import mkIconPicture, textArea
from "%rGui/dagui/units.nut" import cssConst, roundPx
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let gap = cssConst("blockInterval")
let iconSize = roundPx(0.6 * cssConst("unlockIconSize"))
let font = fontsState.get("small")

return function(items, width, columns, wrapCell = null) {
  let rows = []
  foreach (i, item in items) {
    if (i % columns == 0)
      rows.append([])
    let cell = {
      size = [width / columns - 1, SIZE_TO_CONTENT]
      padding = [gap, gap, 0, 0]
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        { size = iconSize, rendObj = item.isUnlocked ? ROBJ_IMAGE : null,
          image = item.isUnlocked ? mkIconPicture("#ui/gameuiskin#favorite", iconSize) : null }
        textArea(item.title, font, item.isUnlocked ? cssColors.commonTextColor : cssColors.fadedTextColor)
          .__update({ margin = [0, 0, 0, gap] })
      ]
    }
    rows.top().append(wrapCell == null ? cell : wrapCell(i, item, cell))
  }
  return { size = [width, SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
    children = rows.map(@(children) { flow = FLOW_HORIZONTAL, children }) }
}
