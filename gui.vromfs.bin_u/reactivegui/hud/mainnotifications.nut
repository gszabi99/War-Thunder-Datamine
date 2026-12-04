import "%rGui/style/teamColors.nut" as teamColors
from "%rGui/hud/hudMessageStack.nut" import mkHudMessageStack, mkLineStyle
from "%appGlobals/hud/hudMessageStacks.nut" import mainNotifications
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/globals/ui_library.nut" import *

let textFontSize = getFontDefHt("big_text_hud")
let textMaxWidth = cssConst("rw") - scrn_tgt(0.5)

const blinkAnims = [{ prop = AnimProp.opacity, from = 1, to = 0.5, duration = 1.5, easing = DoubleBlink, play = true }]

let mkObjectiveText = @(entry) @() {
  watch = teamColors
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  maxWidth = textMaxWidth
  halign = ALIGN_CENTER
  text = entry.text
  font = Fonts.big_text_hud
  fontSize = textFontSize
  color = 0xFFFFFFFF
  colorTable = teamColors.get()
  ...hudHeaderShade
  animations = blinkAnims
}

let stack = mkHudMessageStack(mainNotifications, mkObjectiveText, {
  ...mkLineStyle(mainNotifications, const [1, 0])
  size = SIZE_TO_CONTENT
  halign = ALIGN_CENTER
  isNewestFirst = true
})

return @() {
  watch = mainNotifications.entries
  hplace = ALIGN_CENTER
  children = mainNotifications.entries.get().len() == 0 ? null : { 
    rendObj = ROBJ_IMAGE
    image = Picture("ui/gameuiskin#subtitles_backgr_middle")
    padding = shHud(1)
    children = stack
  }
}
