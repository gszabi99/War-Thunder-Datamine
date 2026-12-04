import "%rGui/style/cssColor.nut" as cssColor
from "%appGlobals/hud/topCenterState.nut" import rewardMessage, REWARD_SHOW_SEC
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/globals/ui_library.nut" import *

let glowColors = freeze({
  hit = cssColor("hitRewardTextGlowColor")
  critical_hit = cssColor("criticalHitRewardTextGlowColor")
  scout = cssColor("criticalHitRewardTextGlowColor")
  kill = cssColor("killRewardTextGlowColor")
  penalty = cssColor("penaltyTextGlowColor")
})
let defaultGlowColor = cssColor("defaultRewardTextGlowColor")
let textColor = cssColor("rewardTextColor")
let penaltyTextColor = cssColor("penaltyTextColor")

let valueStyle = freeze({
  rendObj = ROBJ_TEXT
  font = Fonts.tiny_text_hud
  color = cssColor("rewardValueColor")
  ...hudTextShade
})

let dpPx = cssConst("dp")
let glowFactor = min(64, 48 * dpPx)
let valueHeight = calc_comp_size({ text = "0", ...valueStyle })[1]

let valueTransform = freeze({ translate = [0, valueHeight / 2 + shHud(1)] })

let fadeOut = freeze([{ prop = AnimProp.opacity, from = 1, to = 0, duration = REWARD_SHOW_SEC, easing = InQuad, play = true }])
const seriesBlink = [{ prop = AnimProp.scale, from = [1, 1], to = [1.25, 1.25], duration = 0.15, easing = BlinkSin, play = true }]

function mkReward(reward) {
  let { id, text, viewClass, total, isSeries } = reward
  return {
    key = id
    size = FLEX_H
    halign = ALIGN_CENTER
    animations = fadeOut
    children = [
      {
        rendObj = ROBJ_TEXT
        text
        font = Fonts.medium_text_hud
        color = viewClass == "penalty" ? penaltyTextColor : textColor
        fontFx = FFT_BLUR
        fontFxColor = glowColors?[viewClass] ?? defaultGlowColor
        fontFxFactor = glowFactor
        fontFxOffsX = dpPx
        padding = const [1, 0]
      }
      {
        text = total
        vplace = ALIGN_BOTTOM
        transform = valueTransform
        animations = isSeries ? seriesBlink : null
        ...valueStyle
      }
    ]
  }
}

return @() {
  watch = rewardMessage
  size = FLEX_H
  children = rewardMessage.get() == null ? null : mkReward(rewardMessage.get())
}
