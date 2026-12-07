from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea, mkIconPicture, mkText
import "%rGui/components/subunlockGrid.nut" as subunlockGrid
import "%rGui/components/unlockProgress.nut" as unlockProgress
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let small = fontsState.get("small")
let normal = fontsState.get("normal")
let medium = fontsState.get("medium")
let iconSize = cssConst("profileUnlockIconSize")
let pad = cssConst("tooltipPadding")
let gap = cssConst("blockInterval")
let headPad = px("6@sf/@pf")


function mkUnlockBlock(view, width) {
  let { texts, icon, multiplier, stateIcon, progress } = view
  let stateSize = cssConst("unlockIconSize")
  let inTooltip = view.imageSize != null
  let size = inTooltip ? view.imageSize.split(",").map(@(s) px(s.strip())) : [iconSize, iconSize]
  let blockPad = inTooltip ? 0 : pad
  let textInsets = inTooltip ? 2 * pad : pad
  let contentW = max(0, width - 2 * blockPad - textInsets - (icon == null ? 0 : size[0]))
  function line(s, top = 0, font = small, color = cssColors.commonTextColor) {
    if ((s ?? "") == "")
      return inTooltip && top > 0 ? { size = [0, top] } : null
    return textArea(s, font, color).__update({ margin = [top, 0, 0, 0] })
  }
  return {
    size = [width, SIZE_TO_CONTENT]
    padding = blockPad
    flow = FLOW_VERTICAL
    rendObj = inTooltip ? null : ROBJ_BOX
    fillColor = cssColors.frameDarkBackgroundColor
    borderColor = cssColors.frameDarkBorderColor
    borderWidth = cssConst("dp")
    children = [
      line(view.allowActionText)
      {
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        children = [
          icon == null ? null : {
            size
            children = [
              mkMarkupIcon(icon, size, view.isLocked ? { color = cssColors.gray, picSaturate = 0.0 } : null),
              multiplier == null ? null : {
                hplace = ALIGN_RIGHT
                vplace = ALIGN_BOTTOM
                rendObj = ROBJ_IMAGE
                image = Picture("ui/gameuiskin#window_body_shadow")
                children = mkText($"x{multiplier}", medium, cssColors.userlogColoredText)
              }
            ]
          }
          {
            size = [contentW, SIZE_TO_CONTENT]
            margin = [0, 0, 0, pad]
            flow = FLOW_VERTICAL
            children = [
              line(texts?.award_title_text, 0, normal)
              line(texts.unlock_name, headPad, normal, cssColors.unlockHeaderColor)
              line(texts.desc_text, 2 * cssConst("dp"))
              progress == null ? null : unlockProgress(progress, contentW)
              line(texts?.mainCond, gap)
              line(texts?.multDesc)
              line(texts?.conds, gap)
              line(texts?.obtain_info)
              line(texts?.mult_awards_text)
              line(texts?.award_text)
              stateIcon == null ? null : {
                size = FLEX_H
                margin = [headPad, 0, 0, 0]
                flow = FLOW_HORIZONTAL
                gap = px("8@sf/@pf")
                valign = ALIGN_CENTER
                children = [
                  { size = stateSize, transform = { translate = [-0.2 * stateSize, 0] }, rendObj = ROBJ_IMAGE,
                    image = mkIconPicture(stateIcon, stateSize) }
                  line(texts.state_text)
                ]
              }
            ]
          }
        ]
      }
      view.subunlocks == null ? null : subunlockGrid(view.subunlocks.subunlocks, width,
        view.subunlocks.subunlocks[0].numColumns)
    ]
  }
}

return mkUnlockBlock
