import "%rGui/hints/hints.nut" as hints
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/teamColors.nut" as teamColors
from "%appGlobals/hud/wheelMenuState.nut" import voiceMenuView
from "%rGui/components/wheelMenu.nut" import mkWheelMenu
from "%rGui/components/textButton.nut" import commonTextButton
from "eventbus" import eventbus_send
from "%rGui/globals/ui_library.nut" import *

let chatColor = Computed(@() teamColors.get()[voiceMenuView.get()?.isSquad ? "chatTextSquadColor" : "chatTextTeamColor"])
let canSwitchChannel = Computed(@() voiceMenuView.get()?.canSwitchChannel ?? false)
let fastMessages = Computed(@() voiceMenuView.get()?.fastMessages ?? [])

let fadedColor = cssColor("fadedTextColor")
let textStyle = {
  rendObj = ROBJ_TEXT
  font = Fonts.small_text_hud
}

let switchChannelBtnBody = commonTextButton(loc("voicechat/switchChannel"),
  @() eventbus_send("voiceMenuSwitchChannel", {}), { hotkeys = [["^J:Y"]] })

let switchChannelBtn = @() {
  watch = canSwitchChannel
  vplace = ALIGN_BOTTOM
  children = canSwitchChannel.get() ? switchChannelBtnBody : null
}

let fastMessagesTitle = textStyle.__merge({ text = loc("controls/assignedfastVoiceMessagesList") })
let fastMessagesEmpty = textStyle.__merge({ text = loc("controls/assignedfastVoiceMessagesList/empty"), color = fadedColor })

let mkFastMessage = @(msg) {
  flow = FLOW_HORIZONTAL
  gap = hdpx(10)
  valign = ALIGN_CENTER
  children = [
    textStyle.__merge({ text = msg.name, color = chatColor.get() })
    hints("".concat("{{", msg.shortcutId, "}}"))
  ]
}

let fastMessagesList = @() {
  watch = [fastMessages, chatColor]
  vplace = ALIGN_CENTER
  pos = const [hdpx(20), 0]
  flow = FLOW_VERTICAL
  gap = hdpx(4)
  children = [fastMessagesTitle, fastMessages.get().len() == 0 ? fastMessagesEmpty : null]
    .extend(fastMessages.get().map(mkFastMessage))
}

let wheel = mkWheelMenu(voiceMenuView,
  @(index) eventbus_send("voiceMenuApply", { index }),
  @() eventbus_send("voiceMenuApply", { index = -1 }),
  chatColor, switchChannelBtn)

let voiceMenuComp = @() {
  watch = wheel.isOpen
  size = FLEX
  children = wheel.isOpen.get() ? [wheel.comp, fastMessagesList] : null
}

return freeze({ voiceMenuComp })
