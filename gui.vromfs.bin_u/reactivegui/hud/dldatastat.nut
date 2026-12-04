

import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
from "%appGlobals/hud/hudRootWarningsState.nut" import hudDlDataStat
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst

let fontTiny = fontsState.get("tiny")
let systemMsgIndent = cssConst("systemMsgIndent")
let dlDataStatAnims = freeze([
  { prop = AnimProp.opacity, from = 0, to = 1, duration = 0.1, easing = InQuad, play = true }
  { prop = AnimProp.opacity, from = 1, to = 0, duration = 0.3, easing = InQuad, playFadeOut = true }
])

return @() {
  watch = hudDlDataStat
  children = hudDlDataStat.get() == null ? null : {
    key = "dlDataStat"
    
    pos = [hudDlDataStat.get().indentMul * systemMsgIndent, 1]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text = hudDlDataStat.get().text
    font = fontTiny
    color = cssColors.commonTextColor
    colorTable = cssColorTable
    animations = dlDataStatAnims
  }
}
