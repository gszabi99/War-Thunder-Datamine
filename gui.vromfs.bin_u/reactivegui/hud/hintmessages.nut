from "%rGui/hud/hudMessageStack.nut" import mkHudMessageStack, mkLineStyle
import "%rGui/hints/hints.nut" as getHintContent
from "%appGlobals/hud/hudMessageStacks.nut" import playerDamage, tankNotifications, shipNotifications
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "%rGui/globals/ui_library.nut" import *

let textFontSize = getFontDefHt("tiny_text_hud")

let textStyle = freeze({
  font = Fonts.tiny_text_hud
  color = 0xFFFFFFFF
  ...hudTextShade
})

let mkNotificationText = @(entry) {
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  text = entry.text
  fontSize = textFontSize
  lineSpacing = 2
  parSpacing = 2
  ...textStyle
}

let damageHintStyle = freeze({
  ...textStyle
  place = "hudMessage"
  rowHeight = shHud(4) * 2 / 3
})

let mkDamageHint = @(entry) getHintContent(entry.text, damageHintStyle)

return freeze({
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    mkHudMessageStack(playerDamage, mkDamageHint, mkLineStyle(playerDamage, null))
    mkHudMessageStack(tankNotifications, mkNotificationText, mkLineStyle(tankNotifications, const [1, 0]))
    mkHudMessageStack(shipNotifications, mkNotificationText, mkLineStyle(shipNotifications, const [1, 0]))
  ]
})
