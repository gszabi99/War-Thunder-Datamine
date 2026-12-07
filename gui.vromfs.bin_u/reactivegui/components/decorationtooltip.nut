



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import fitTextArea, mkIconPicture
from "%rGui/components/prizesList.nut" import mkPrizesList
import "%rGui/components/unlockProgress.nut" as unlockProgress
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let gap = cssConst("blockInterval")
let maxWidth = cssConst("decorationInfoMaxWidth")
let couponImageH = cssConst("itemIconBlockHeight")
let stateSize = cssConst("unlockIconSize")

let stateIconSize = cssConst("cIco")
let small = fontsState.get("small")
let normal = fontsState.get("normal")

let line = @(text, top, font, color = cssColors.commonTextColor) (text ?? "") == "" ? null
  : fitTextArea(text, font, color, { maxWidth }).__update({ margin = [top, 0, 0, 0] })

function mkConditions(conditions) {
  let { mainCond, multDesc, conds, obtainInfo, progress, stateIcon } = conditions
  return {
    margin = [2 * gap, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      stateIcon == "" ? null : { size = stateSize, margin = [0, gap, 0, 0], vplace = ALIGN_CENTER,
        children = { size = stateIconSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
          keepAspect = KEEP_ASPECT_FIT, image = mkIconPicture(stateIcon, stateIconSize) } }
      {
        vplace = ALIGN_CENTER
        flow = FLOW_VERTICAL
        children = [
          progress == null ? null : unlockProgress(progress)
          line(mainCond, gap, small)
          line(multDesc, 0, small)
          line(conds, gap, small)
          line(obtainInfo, gap, small)
        ]
      }
    ]
  }
}

function mkDecorationTooltip(view) {
  let { imageBox, header, desc, disclaimer, price, conditions } = view
  let minWidth = imageBox == null ? 0 : px(imageBox.textMinWidth)
  let texts = {
    minWidth
    margin = [imageBox?.textTop == null ? 0 : px(imageBox.textTop) + gap, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      line(header, 2 * gap, normal, cssColors.unlockHeaderColor)
      line(desc, gap, small)
      line(price, gap, normal)
      conditions == null ? null : mkConditions(conditions)
      view?.prizes == null ? null : mkPrizesList(view.prizes, null)
      line(disclaimer, 2 * gap, small, cssColors.minorTextColor)
    ]
  }
  if (imageBox == null)
    return { padding = gap, children = texts }
  let [w, h] = imageBox.size?.map(@(e) px(e)) ?? [calc_comp_size(texts)[0], couponImageH]
  return {
    padding = gap
    children = [
      { size = [w, h], pos = [0, -gap], hplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
        image = mkIconPicture(imageBox.image, w, h) }
      texts
    ]
  }
}

return mkDecorationTooltip
