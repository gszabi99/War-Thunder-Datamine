




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea, fitTextArea
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "math" import min
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors


const MAX_LEN = 200

const KB_LALT = 0x38
const KB_RALT = 0xB8
const KB_UP = 0xC8
const KB_DOWN = 0xD0
const historyInc = { [KB_UP] = -1, [KB_DOWN] = 1 }

let fontSmall = fontsState.get("small")
let blockInterval = cssConst("blockInterval")
let buttonH = cssConst("buttonHeight")
let chatIndent = cssConst("chatIndent")
let cssDp = cssConst("dp")
let bubblePad = 2 * blockInterval
let sendHintW = px("25*@scrn_tgt/100.0")
let sendHintPadding = px("15@sf/@pf")

let systemTextPadding = [1, blockInterval]
let bubbleTextPadding = [bubblePad + 1, bubblePad]

let bubbleStyles = {
  my = { image = "#ui/gameuiskin#notification_bubble_down_flip", color = cssColors.outgoingMessageColor }
  incomming = { image = "#ui/gameuiskin#notification_bubble_down", color = cssColors.incommingMessageColor }
}

function mkMessage(msg, key, listInnerW, onAction) {
  let { id, text, leftLink, rightLink } = msg
  let msgType = msg.type
  let bubble = bubbleStyles?[msgType]
  let onClick = leftLink == null && rightLink == null ? null : function(evt) {
    let isLeft = (evt?.button ?? 0) <= 0
    let link = isLeft ? leftLink : rightLink
    if (link != null)
      onAction("link", { msgId = id, link, isLeftClick = isLeft && !showConsoleButtons.get() })
  }
  return {
    key
    hplace = msgType == "my" ? ALIGN_RIGHT : ALIGN_LEFT
    margin = msgType == "system" ? [blockInterval, 0, 0, 0] : [0, msgType == "my" ? blockInterval : 0, 0, 0]
    behavior = onClick == null ? null : Behaviors.Button
    onClick
    children = [
      ...(bubble == null ? [] : commonBg({ image = bubble.image, repeat = "expand", position = "8", bgcolor = bubble.color }))
      fitTextArea(psnIconToEmbed(text), fontSmall, cssColors.commonTextColor, { maxWidth = listInnerW - chatIndent }
          .__update(text.contains(PSN_ICON) ? { embed = mkPsnIconEmbed(fontSmall) } : {}))
        .__update({ padding = bubble == null ? systemTextPadding : bubbleTextPadding })
    ]
  }
}

function mkChatRoom(p) {
  let { messages, roomId, placeholder, canInput, input, sendText, isSendEnabled, sendHint = null, idPrefix, onAction } = p
  let inputId = $"{idPrefix}Input"

  let inputText = Watched("")
  
  local isFocusPending = false
  function focusInput() {
    if (isFocusPending)
      isFocusPending = !set_kb_focus(inputId)
  }
  input.subscribe(function(d) {
    inputText.set(d.text)
    if (!d?.isFocus)
      return
    isFocusPending = true
    gui_scene.resetTimeout(0.01, focusInput)
  })

  let scrollOffsY = Watched(0)
  let listContentH = Watched(0)
  let listAreaSize = Watched([0, 0])
  let listBoxH = Computed(@() min(listAreaSize.get()[1], listContentH.get()))
  function measureListArea(_initial, elem) {
    let width = elem.getWidth()
    let height = elem.getHeight()
    let [prevWidth, prevHeight] = listAreaSize.get()
    if (width != prevWidth || height != prevHeight)
      listAreaSize.set([width, height])
  }
  
  messages.subscribe(function(_) {
    if (scrollOffsY.get() >= listContentH.get() - listBoxH.get())
      scrollOffsY.set(0x7FFFFFFF)
  })
  roomId.subscribe(@(_) scrollOffsY.set(0x7FFFFFFF))

  let mkList = @(innerW, _offset, _viewH) @() {
    watch = messages
    key = $"{idPrefix}_list"
    size = [innerW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) listContentH.set(elem.getHeight())
    
    children = messages.get().map(@(msg) mkMessage(msg, $"{idPrefix}_msg_{msg.id}", innerW, onAction))
  }

  
  let listArea = @() {
    watch = [placeholder, listAreaSize, listBoxH]
    size = FLEX
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = measureListArea
    children = placeholder.get() != ""
        ? textArea(placeholder.get(), fontSmall, cssColors.commonTextColor, const { halign = ALIGN_CENTER })
            .__update(const { vplace = ALIGN_CENTER })
      : listAreaSize.get()[1] <= 0 ? null
      : { vplace = ALIGN_BOTTOM, children = scrollBox({ size = [listAreaSize.get()[0], listBoxH.get()],
          contentHeight = listContentH, scrollOffsY }, mkList) }
  }

  let inputFocus = { isFocused = false }
  function onInputFocus(isFocused) {
    inputFocus.isFocused = isFocused
    onAction("inputFocus", { isFocused })
  }

  let mkChatInput = @() editBox({
    id = inputId
    maxLen = MAX_LEN
    onReturn = @(_) onAction("send", {})
    onCancel = @(_) onAction("close", {})
    onFocus = @() onInputFocus(true)
    onBlur = @() onInputFocus(false)
  }, inputText, function(_id, text) {
    inputText.set(text)
    onAction("input", { text })
  }, [FLEX, buttonH])

  let mkSendButton = @() button({ id = $"{idPrefix}Send", text = sendText, isEnabled = isSendEnabled, margin = 0 },
    @() onAction("send", {}))

  
  let sendHintBox = @() {
    watch = sendHint
    size = 0
    hplace = ALIGN_RIGHT
    children = (sendHint?.get() ?? "") == "" ? null : {
      key = $"{idPrefix}SendHint"
      size = [sendHintW, SIZE_TO_CONTENT]
      hplace = ALIGN_RIGHT
      vplace = ALIGN_BOTTOM
      pos = [0, -blockInterval]
      padding = sendHintPadding
      rendObj = ROBJ_BOX
      fillColor = cssColors.frameHeaderBackgroundColor
      borderColor = cssColors.frameDarkMenuBorderColor
      borderWidth = cssDp
      children = textArea(sendHint.get(), fontSmall, cssColors.commonTextColor)
    }
  }

  
  let altsDown = { [KB_LALT] = false, [KB_RALT] = false }
  function onHistoryKey(evt, isDown) {
    let { devId, btnId } = evt
    if (devId != DEVID_KEYBOARD)
      return
    if (btnId in altsDown)
      altsDown[btnId] = isDown
    else if (isDown && btnId in historyInc && inputFocus.isFocused && (altsDown[KB_LALT] || altsDown[KB_RALT]))
      onAction("history", { inc = historyInc[btnId] })
  }
  
  function resetAlts() {
    altsDown[KB_LALT] = false
    altsDown[KB_RALT] = false
  }
  
  let inputItems = @() {
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    gap = blockInterval
    onAttach = @() gui_scene.resetTimeout(0.01, focusInput)
    children = [mkChatInput(), { children = [mkSendButton(), sendHintBox] }]
  }

  let inputRow = @() {
    watch = canInput
    behavior = Behaviors.ProcessKeyInput
    onKeyPress = @(evt) onHistoryKey(evt, true)
    onKeyRelease = @(evt) onHistoryKey(evt, false)
    onDetach = resetAlts
    size = FLEX_H
    margin = canInput.get() ? [blockInterval, 0, 0, 0] : 0
    children = canInput.get() ? inputItems : null
  }

  return { listArea, inputRow }
}

return mkChatRoom
