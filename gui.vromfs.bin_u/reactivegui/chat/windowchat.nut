


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%appGlobals/chat/windowChatState.nut" import CHAT_TAB, BATTLE_TAB, windowChat
from "%rGui/components/text.nut" import mkText
from "%rGui/chat/chatParts.nut" import getModeNameText, chatForm, mkChatLog, sendChatForm, messageComponent, battleLogEntry
from "eventbus" import eventbus_send, eventbus_subscribe
from "chat" import chat_on_text_update
from "%rGui/hudChatState.nut" import modeId, hudLog
import "%rGui/battleLogState.nut" as battleLogState
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/components/scrollableData.nut" as scrollableData
import "%rGui/components/scrollbar.nut" as scrollbar
import "%appGlobals/style/cssColors.nut" as cssColors

let blockInterval = cssConst("blockInterval")
let buttonH = cssConst("buttonHeight")
let promptW = px("15*@scrn_tgt/100.0")
let logPad = px("0.5*@scrn_tgt/100.0")
let inputRowSize = [FLEX, buttonH]

let sendAction = @(action, params = {}) eventbus_send("windowChat.action", { ...params, action })

let tabW = Computed(@() windowChat.get().tab)
let isOnRequestW = Computed(@() windowChat.get().isInputOnRequest)
let isInputOpen = Watched(false)
let canInputW = Computed(@() windowChat.get().isInputShown && tabW.get() == CHAT_TAB)
let isInputShownW = Computed(@() canInputW.get() && (!isOnRequestW.get() || isInputOpen.get()))
let focusInput = @() set_kb_focus("windowChatInput")
function openInput() {
  if (!canInputW.get())
    return
  isInputOpen.set(true)
  sendAction("inputOpen", { isOpen = true })
  gui_scene.resetTimeout(0.05, focusInput)
}
function stopInput() {
  gui_scene.clearTimer(focusInput)
  isInputOpen.set(false)
  sendAction("inputOpen", { isOpen = false })
}
function closeInput() {
  set_kb_focus(null)
  stopInput()
}
canInputW.subscribe(@(can) !can && isInputOpen.get() ? closeInput() : null)

eventbus_subscribe("windowChat.closeInput", @(_) closeInput())
let canChangeModeW = Computed(@() windowChat.get().canChangeMode)
let modeTextW = Computed(@() getModeNameText(modeId.get()))

let tabFont = fontsState.get("small")
let tabPad = px("0.02@scrn_tgt")
let tabLineH = 2 * cssConst("dp")

let tabTextOvr = freeze({ vplace = ALIGN_CENTER, margin = [0, tabPad] })

let mkTab = @(key, name, idx) watchElemState(@(sf) {
  watch = tabW
  key
  size = [SIZE_TO_CONTENT, buttonH]
  rendObj = ROBJ_SOLID
  color = tabW.get() == idx ? cssColors.listboxSelOptionColor : 0
  behavior = Behaviors.Button
  onClick = @() sendAction("tab", { tab = idx })
  children = [
    mkText(name, tabFont, tabW.get() == idx || (sf & S_HOVER) != 0
      ? cssColors.headerOptionSelectedTextColor : cssColors.commonTextColor, tabTextOvr)
    tabW.get() != idx && (sf & S_HOVER) == 0 ? null : {
      size = [FLEX, tabLineH]
      vplace = ALIGN_BOTTOM
      rendObj = ROBJ_SOLID
      color = tabW.get() == idx ? cssColors.headerOptionSelectedColor : cssColors.headerOptionHoverColor
    }
  ]
})

let mkChatTabs = @(color) {
  key = "windowChatTabs"
  size = FLEX_H
  rendObj = ROBJ_SOLID
  color
  flow = FLOW_HORIZONTAL
  children = [mkTab("mpchat", loc("mainmenu/chat"), CHAT_TAB), mkTab("battlelog", loc("options/_Bttl"), BATTLE_TAB)]
}

function onSenderClick(name, mouseBtn) {
  if (!windowChat.get().isInputAllowed)
    return
  if (mouseBtn == 1) {
    sendAction("playerMenu", { name })
    return
  }
  if (isOnRequestW.get())
    return
  chatForm.set($"{chatForm.get()}{name} ")
  chat_on_text_update(chatForm.get())
  focusInput()
}


function onRowClick(message, mouseBtn) {
  if (mouseBtn != 0 || !message.isBlocked || message.isMyself)
    return onSenderClick(message.sender, mouseBtn)
  message.isBlocked = false
  message.isRevealed <- true
  message.filteredText = message.text
  hudLog.trigger()
}


let mkMessageRow = @(message) message.sender == "" ? messageComponent(message) : {
  size = FLEX_H
  behavior = Behaviors.Button
  eventPassThrough = true
  onClick = @(evt) onRowClick(message, evt?.button ?? 0)
  children = messageComponent(message)
}

let mkLogBox = @(key, logData, mkRow) {
  key
  size = FLEX
  onAttach = @() logData.scrollHandler.scrollToY(1e10)
  children = scrollbar.makeSideScroll(logData.data(@() { size = FLEX_H, padding = logPad, gap = hdpx(2) }, mkRow),
    { scrollHandler = logData.scrollHandler })
}


function onReturn(_id) {
  
  if (isOnRequestW.get())
    closeInput()
  else
    set_kb_focus(null)
  if (chatForm.get() == "") {
    sendAction("emptyEntered")
    return
  }
  sendChatForm()
}

let modeButton = {
  hotkeys = [["^Tab", @() canChangeModeW.get() ? sendAction("mode") : null]]
  children = button({ id = "windowChatMode", text = modeTextW, size = [promptW, buttonH], margin = 0,
    isEnabled = canChangeModeW, tooltip = @() windowChat.get().modeTooltip, centerText = true }, @() sendAction("mode"))
}

let chatInput = editBox({
  id = "windowChatInput"
  maxLen = 250
  onReturn
  
  onCancel = @(_id) set_kb_focus(null)
}, chatForm, function(_id, text) {
  chatForm.set(text)
  chat_on_text_update(text)
}, [FLEX, buttonH])

let sendButton = button({ id = "windowChatSend", text = loc("chat/send"), size = [promptW, buttonH], margin = 0,
  centerText = true },
  
  @() chatForm.get() == "" ? null : onReturn(null))

let inputRow = @() {
  watch = isInputShownW
  size = isInputShownW.get() ? inputRowSize : null
  margin = [blockInterval, 0, 0, 0]
  flow = FLOW_HORIZONTAL
  gap = blockInterval
  children = !isInputShownW.get() ? null : [modeButton, chatInput, sendButton]
}

let openHotkeys = [["^Enter | NumEnter", openInput]]

function mkWindowChat(logColor = cssColors.frameBackgroundColor, tabsColor = cssColors.frameBackgroundColor) {
  let chatTabs = mkChatTabs(tabsColor)
  let chatLogBox = mkLogBox("windowChatLog", mkChatLog(), mkMessageRow)
  let battleLogBox = mkLogBox("windowBattleLog", scrollableData.make(battleLogState), battleLogEntry)
  let logBox = @() {
    watch = tabW
    size = FLEX
    rendObj = ROBJ_SOLID
    color = logColor
    children = tabW.get() == CHAT_TAB ? chatLogBox : battleLogBox
  }
  return @() {
    watch = [isOnRequestW, isInputOpen]
    size = FLEX
    flow = FLOW_VERTICAL
    hotkeys = isOnRequestW.get() && !isInputOpen.get() ? openHotkeys : null
    onDetach = stopInput
    children = [chatTabs, logBox, inputRow]
  }
}

return mkWindowChat
