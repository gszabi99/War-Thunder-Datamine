from "%appGlobals/hud/hudMessageStacks.nut" import missionResult
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/globals/ui_library.nut" import *

let dpPx = cssConst("dp")
let boxHeight = scrn_tgt(0.0666)
let boxPos = freeze([0, shHud(40) - boxHeight / 2])
let textFontSize = getFontDefHt("big_text_hud")
const MOVE_IN_SCALE = 4.5

const fadeIn = [{ prop = AnimProp.opacity, from = 0, to = 1, duration = 0.3, easing = InCubic, play = true }]
let moveIn = freeze([
  { prop = AnimProp.scale, from = [MOVE_IN_SCALE, MOVE_IN_SCALE], to = [1, 1], duration = 0.125, easing = InQuad, play = true }
  { prop = AnimProp.translate, from = [0, -shHud(10)], to = [0, 0], duration = 0.125, easing = InQuad, play = true }
])
const fadeOut = [{ prop = AnimProp.opacity, from = 1, to = 0, duration = 0.3, easing = OutCubic, playFadeOut = true }]

let mkResultText = @(result) {
  key = result
  size = FLEX
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  text = result.text
  font = Fonts.big_text_hud
  fontSize = textFontSize
  color = 0xFFFFFFFF
  fontFx = FFT_SHADOW
  fontFxColor = 0xA0000000
  fontFxFactor = min(64, 24 * dpPx)
  fontFxOffsX = dpPx
  fontFxOffsY = dpPx
  transform = true
  animations = result.isMoveIn ? moveIn : fadeIn
}


let mkResult = @(result) result == null ? null : {
  key = "missionResult"
  size = [FLEX, boxHeight]
  pos = boxPos
  animations = fadeOut
  children = mkResultText(result)
}

let missionResultHud = @() {
  watch = missionResult
  size = FLEX
  children = mkResult(missionResult.get())
}

return freeze({ missionResultHud, mkResultText, resultBoxHeight = boxHeight })
