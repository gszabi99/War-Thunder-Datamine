import "%rGui/style/colors.nut" as colors
import "%rGui/hudChatState.nut" as state
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/globals/extWatched.nut" as extWatched
import "%rGui/components/hudLog.nut" as hudLog
import "%rGui/hints/hints.nut" as hints
from "chat" import chat_on_text_update, toggle_ingame_chat
from "%rGui/chat/chatParts.nut" import modeColor, getModeNameText, chatForm, mkChatLog, sendChatForm, messageComponent
from "%rGui/globals/ui_library.nut" import *

let textInput =  require("%rGui/components/textInput.nut")



let mpChatHint = extWatched("mpChatHint", "")

function restoreControl() {
  toggle_ingame_chat(false)
}

function onReturn() {
  sendChatForm()
  restoreControl()
}

function chatInput() {
  let options = {
    key = "chatInput"
    font = fontsState.get("small")
    margin = 0
    padding = [fpx(8), fpx(8), 0, fpx(8)]
    size = FLEX
    valign = ALIGN_BOTTOM
    borderRadius = 0
    valignText = ALIGN_CENTER
    textmargin = [fpx(5),  fpx(8)]
    imeOpenJoyBtn = $"{JB.A}"
    hotkeys = [
      [ $"{JB.B}", restoreControl ],
    ]
    colors = {
      backGroundColor = colors.hud.hudLogBgColor
      textColor = modeColor(state.modeId.get())
    }

    onReturn
    onEscape = restoreControl
    onChange = @(new_val) chat_on_text_update(new_val)
    function onImeFinish(applied) {
      if (applied)
        onReturn()
    }
  }
  return textInput.hud(chatForm, options)
}

let shadow = {
  fontFx = FFT_SHADOW
  fontFxColor = 0xFF000000
  fontFxFactor = 20
  fontFxOffsX = hdpx(1)
  fontFxOffsY = hdpx(1)
}

let getHintText = @() {
  watch = mpChatHint
  children = hints(
    mpChatHint.get() ?? "",
    { font = fontsState.get("small")
      place = "chatHint"
    }.__update(shadow))
}


let chatHint = @() {
  rendObj = ROBJ_9RECT
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  padding = const [hdpx(4), hdpx(8)]
  gap = { size = FLEX }
  color = colors.hud.hudLogBgColor
  children = [
    getHintText
    @() {
      rendObj = ROBJ_TEXT
      watch = state.modeId
      text = getModeNameText(state.modeId.get())
      color = modeColor(state.modeId.get())
      font = fontsState.get("normal")
    }.__update(shadow)
  ]
}


let inputField = @() {
  size = FLEX_H
  flow = FLOW_VERTICAL
  watch = state.modeId
  children = chatInput()
}


let logBox = hudLog({
  logComponent = mkChatLog()
  messageComponent = messageComponent
})

let onInputToggle = function (enable) {
  if (enable)
    capture_kb_focus(chatForm)
  else
    capture_kb_focus(null)
}

let bottomPanel = @() {
  size = FLEX_H
  flow = FLOW_VERTICAL

  children = [
    inputField
    chatHint
  ]

  onAttach = function() {
    state.inputChatVisible.set(true)
    state.canWriteToChat.subscribe(onInputToggle)
    onInputToggle(true)
   }
   onDetach = function() {
     state.inputChatVisible.set(false)
     state.canWriteToChat.unsubscribe(onInputToggle)
     capture_kb_focus(null)
   }
}


return function () {
  let children = [ logBox ]
  if (state.canWriteToChat.get())
    children.append(bottomPanel)

  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    gap = fpx(8)
    watch = state.canWriteToChat

    children = children
  }
}
