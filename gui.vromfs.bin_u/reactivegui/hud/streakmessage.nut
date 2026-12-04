import "%rGui/style/cssColor.nut" as cssColor
from "%appGlobals/hud/topCenterState.nut" import streakView, isStreakSlotOpen
from "%rGui/style/screenState.nut" import rw
from "%rGui/components/layeredIcon.nut" import mkLayeredIcon
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade, hudTextShade
from "%rGui/globals/ui_library.nut" import *

let iconSize = shHud(6)
let textGap = -shHud(0.4)

let headerStyle = freeze({
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  font = Fonts.medium_text_hud
  color = cssColor("streakTextColor")
  ...hudHeaderShade
})

let scoreStyle = freeze({
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  font = Fonts.tiny_text_hud
  color = 0xFFFFFFFF
  ...hudTextShade
})

let mkLine = @(text, style) {
  size = FLEX_H
  padding = const [1, 0]
  children = { text, ...style }
}

let lastStreakHeight = Watched(0)
let onRecalcLayout = @(_initial, elem) lastStreakHeight.set(elem.getHeight().tointeger())

function mkStreak(view) {
  let { id, header, score, iconLayers, fadeFrom, fadeSec } = view
  return {
    key = id
    size = FLEX_H
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    gap = textGap
    behavior = Behaviors.RecalcHandler
    onRecalcLayout
    animations = [{ prop = AnimProp.opacity, from = fadeFrom, to = 0, duration = fadeSec, easing = InCubic, play = true }]
    children = [
      mkLayeredIcon(iconLayers, iconSize)
      {
        size = FLEX_H
        flow = FLOW_VERTICAL
        children = [mkLine(header, headerStyle), mkLine(score, scoreStyle)]
      }
    ]
  }
}

return @() {
  watch = [streakView, isStreakSlotOpen, rw, lastStreakHeight]
  size = [0.45 * rw.get(), SIZE_TO_CONTENT]
  minHeight = isStreakSlotOpen.get() ? lastStreakHeight.get() : 0
  hplace = ALIGN_CENTER
  children = streakView.get() == null ? null : mkStreak(streakView.get())
}
