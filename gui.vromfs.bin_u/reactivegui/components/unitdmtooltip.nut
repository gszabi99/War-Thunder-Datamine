from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea, fitTextArea, mkIconPicture
import "%rGui/hints/hints.nut" as getHintContent
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const SPEC_ICON = "#ui/gameuiskin#spec_icon2.svg"

let cardWidth = cssConst("modalInfoWindowWidth")
let movieWidth = cssConst("tooltipAnimationWidth")
let movieHeight = cssConst("tooltipAnimationHeight")
let blockGap = cssConst("blockInterval")
let topValueIconSize = cssConst("sIco")
let detailIconSize = cssConst("dIco")
let shortDescGap = px("5@sf/@pf")
let detailsGap = px("8@sf/@pf")

let mkText = @(s, color = cssColors.commonTextColor) textArea(s, fontsState.get("small"), color)
let mkIcon = @(name, size) { size, rendObj = ROBJ_IMAGE, image = mkIconPicture(name, size), vplace = ALIGN_CENTER }
let mkTopIcon = @() mkIcon(SPEC_ICON, topValueIconSize)

function mkDetail(row) {
  if (type(row) != "table")
    return mkText(row)
  let color = (row?.isDevParam ?? false) ? cssColors.gold : cssColors.commonTextColor
  if (row?.topValue == null)
    return mkText(row.value, color)
  let inlineText = @(text) fitTextArea(text, fontsState.get("small"), color)
  return { flow = FLOW_HORIZONTAL, children = [inlineText($"{row.value} ("), mkTopIcon(), inlineText($"{row.topValue})")] }
}

function mkUnitDmTooltip(view) {
  let { title, shortDesc, desc, animation, extDesc, extIcon, extShortcut } = view
  return {
    size = [animation == null ? cardWidth : max(cardWidth, movieWidth), SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [
      mkText(title, cssColors.activeTextColor)
      shortDesc == "" ? null : { size = FLEX_H, margin = [shortDescGap, 0, 0, 0], children = mkText(shortDesc) }
      desc.len() == 0 ? null : { size = FLEX_H, margin = [detailsGap, 0, 0, 0], flow = FLOW_VERTICAL,
        children = desc.map(mkDetail) }
      animation == null ? null : {
        size = [movieWidth, movieHeight]
        rendObj = ROBJ_MOVIE
        behavior = Behaviors.Movie
        loop = true
        movie = animation
      }
      extDesc == "" ? null : {
        size = FLEX_H
        margin = [blockGap, 0, 0, 0]
        flow = FLOW_VERTICAL
        gap = blockGap
        children = [
          mkText(loc("xray_ext_hint/title"), cssColors.activeTextColor)
          mkText(extDesc)
          extIcon == "" ? null : mkIcon(extIcon, detailIconSize)
          extShortcut == "" ? null : getHintContent(extShortcut, {
            place = "loadingHintSmall", wrapWidth = cardWidth, font = fontsState.get("small"), halign = ALIGN_LEFT })
        ]
      }
      desc.findindex(@(row) row?.topValue != null) == null ? null : {
        flow = FLOW_HORIZONTAL
        children = [mkTopIcon(), mkText(loc("crewSkillParameter/topSkillValue"), cssColors.fadedTextColor)]
      }
    ]
  }
}

return mkUnitDmTooltip
