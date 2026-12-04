from "%rGui/hud/hudMessageStack.nut" import mkHudMessageStack, mkLineStyle
from "%appGlobals/hud/hudMessageStacks.nut" import deathReasons
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade
from "%rGui/globals/ui_library.nut" import *

let textFontSize = getFontDefHt("medium_text_hud")

let mkReasonText = @(entry) {
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  text = entry.text
  font = Fonts.medium_text_hud
  fontSize = textFontSize
  color = 0xFFFFFFFF
  ...hudHeaderShade
}

return freeze({
  size = [shHud(100), SIZE_TO_CONTENT]
  hplace = ALIGN_CENTER
  children = mkHudMessageStack(deathReasons, mkReasonText, mkLineStyle(deathReasons, const [1, 0]))
})
