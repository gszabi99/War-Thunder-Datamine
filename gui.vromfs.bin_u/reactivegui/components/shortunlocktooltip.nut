from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import fitTextArea, mkIconPicture
from "%rGui/dagui/units.nut" import cssConst, px
import "%rGui/components/subunlockGrid.nut" as subunlockGrid
import "%rGui/components/unlockProgress.nut" as unlockProgress
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let maxWidth = px("0.6@sf")
let gap = cssConst("blockInterval")
let detailSpacing = cssConst("dp")
let iconSize = cssConst("unlockIconSize")
let small = fontsState.get("small")
let normal = fontsState.get("normal")
let line = @(text, top = 0, font = small, color = cssColors.commonTextColor) text == "" ? null
  : fitTextArea(text, font, color, { maxWidth }).__update({ margin = [top, 0, 0, 0] })

return function(view) {
  let { texts, progress, isComplete, subunlocks } = view
  return {
    flow = FLOW_VERTICAL
    padding = [0, 0, 0, gap]
    children = [
      line(texts.header, 0, normal, cssColors.unlockHeaderColor)
      line(texts.chapter)
      line(texts.desc_text, 2 * detailSpacing)
      {
        flow = FLOW_HORIZONTAL
        gap
        children = [
          !isComplete ? null : { size = iconSize, rendObj = ROBJ_IMAGE,
            image = mkIconPicture("#ui/gameuiskin#favorite", iconSize) }
          {
            flow = FLOW_VERTICAL
            children = [
              progress == null ? null : unlockProgress(progress)
              line(texts.mainCond, gap)
              line(texts.multDesc)
              line(texts.conds, gap)
            ]
          }
        ]
      }
      line(texts.reward, 7 * detailSpacing)
      subunlocks == null ? null : subunlockGrid(subunlocks.subunlocks, maxWidth, subunlocks.subunlocks[0].numColumns)
        .__update({ margin = [gap, 0, 0, 0] })
    ]
  }
}
