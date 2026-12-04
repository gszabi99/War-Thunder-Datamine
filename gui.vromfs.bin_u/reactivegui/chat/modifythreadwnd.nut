from "%rGui/globals/ui_library.nut" import *
from "daRg" import set_kb_focus
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%appGlobals/chat/modifyThreadState.nut" import modifyThreadScreen
from "eventbus" import eventbus_send
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/textAreaEditBox.nut" as textAreaEditBox
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "chatModifyThread"
const TITLE_KEY = "chat_modify_title"

let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let buttonH = cssConst("buttonHeight")
let buttonMargin = cssConst("buttonMargin")
let dpPx = cssConst("dp")
let cIco = cssConst("cIco")
let sIco = cssConst("sIco")
let editPadding = [px("5@sf/@pf"), px("8@sf/@pf")]
let wndW = px("0.55@scrn_tgt")
let contentW = wndW - 2 * cssConst("framePadding")

function mkWindow(uid) {
  let sendAction = @(action, params = {}) eventbus_send("chatModifyThread.action", { ...params, action, uid })
  let close = @() sendAction("close")

  let { createdBy, titleLimits, categories, timeHeader, title } = modifyThreadScreen.get()
  let fieldOf = @(name) Computed(@() modifyThreadScreen.get()[name])
  let langIcons = fieldOf("langIcons")
  let categoryIdx = fieldOf("categoryIdx")
  let isHidden = fieldOf("isHidden")
  let isPinned = fieldOf("isPinned")
  let newTimeText = fieldOf("newTimeText")
  let timeData = fieldOf("time")
  let isValid = fieldOf("isValid")
  let canHide = Computed(@() !isPinned.get())
  let canPin = Computed(@() !isHidden.get())

  let timeText = Watched(timeData.get().text)
  let titleFocusTimer = $"{WND_KEY}.titleFocus.{uid}"
  local titleFocusPending = false

  function cancelTitleFocus() {
    titleFocusPending = false
    gui_scene.clearTimer(titleFocusTimer)
  }

  function syncTime(data) {
    timeText.set(data.text)
    if (!isHidden.get() && modifyThreadScreen.get().uid == uid) {
      cancelTitleFocus()
      set_kb_focus("chat_modify_time")
    }
  }

  function attach() {
    timeData.subscribe(syncTime)
    if (modifyThreadScreen.get().uid != uid || set_kb_focus(TITLE_KEY))
      return
    titleFocusPending = true
    gui_scene.resetTimeout(0.01, function() {
      if (titleFocusPending && modifyThreadScreen.get().uid == uid)
        set_kb_focus(TITLE_KEY)
      titleFocusPending = false
    }, titleFocusTimer)
  }

  let label = @(text) textArea(text, fontNormal, cssColors.commonTextColor, { margin = [blockInterval, 0, 0, 0] })

  let mkLangIcon = @(icon) {
    size = cIco
    margin = [0, buttonMargin, 0, 0]
    rendObj = ROBJ_IMAGE
    image = mkIconPicture(icon, cIco)
    keepAspect = KEEP_ASPECT_FIT
  }

  let langButton = button({ id = "chat_modify_langs", margin = 0, minWidth = 0,
      content = @(_sf, _isEnabled, _color) @() {
        watch = langIcons
        maxWidth = contentW
        clipChildren = true
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = (langIcons.get() ?? []).map(mkLangIcon)
      } },
    @() sendAction("langs"))

  let langChildren = [mkText($"{loc("profile/language")}{loc("ui/colon")}", fontNormal, cssColors.commonTextColor),
    langButton]
  let langRow = @() {
    watch = langIcons
    size = FLEX_H
    margin = [blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = langIcons.get() == null ? null : langChildren
  }

  let categoriesRow = categories == null ? null : {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      label(loc("chat/categoryHeader"))
      comboBox({ id = "chat_modify_category", options = categories.map(@(c) { text = c.text }) }, categoryIdx,
        @(_, idx) sendAction("category", { idx }), [contentW, buttonH])
    ]
  }

  function onTitleChange(_, text) {
    
    sendAction("title", { text = text.len() > 0 && text[text.len() - 1] == 0 ? text.slice(0, -1) : text })
  }
  let titleBox = textAreaEditBox({ id = TITLE_KEY }, title, onTitleChange, [FLEX, 4 * buttonH])

  let flagsRow = {
    size = FLEX_H
    margin = [blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    gap = blockInterval
    children = [
      mkFormCheckbox({ id = "chat_modify_hidden", text = loc("chat/hideThread"), width = SIZE_TO_CONTENT,
        isEnabled = canHide }, isHidden, @(_, value) sendAction("hidden", { value }))
      mkFormCheckbox({ id = "chat_modify_pinned", text = loc("chat/pinThread"), width = SIZE_TO_CONTENT,
        isEnabled = canPin }, isPinned, @(_, value) sendAction("pinned", { value }))
    ]
  }

  let timeRow = {
    size = FLEX_H
    margin = [blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      mkText(timeHeader, fontNormal, cssColors.commonTextColor)
      @() { watch = newTimeText, children = mkText(newTimeText.get(), fontNormal, cssColors.activeTextColor) }
    ]
  }

  let mkIconButton = @(id, icon, tooltip, onClick) button({ id, size = [buttonH, buttonH], minWidth = buttonH, margin = 0,
    visualStyle = "noBgr", tooltip = @() loc(tooltip),
    content = @(_sf, _isEnabled, color) { size = [sIco, FLEX], children = { size = sIco, vplace = ALIGN_CENTER,
      rendObj = ROBJ_IMAGE, image = mkIconPicture(icon, sIco), color } } },
    onClick)

  function setTimeText(text) {
    timeText.set(text)
    sendAction("timeText", { text })
  }

  let timeEdit = editBox({ id = "chat_modify_time", charMask = "0123456789:- ",
      onCancel = @(_) timeText.get() == "" ? close() : setTimeText("") },
    timeText, @(_, text) setTimeText(text))

  let timeField = @() {
    watch = [isHidden, timeText]
    size = [FLEX, buttonH]
    children = !isHidden.get() ? timeEdit : {
      key = "chat_modify_time_disabled"
      size = FLEX
      padding = editPadding
      rendObj = ROBJ_BOX
      fillColor = cssColors.editboxColor
      borderColor = cssColors.editboxBorderColor
      borderWidth = dpPx
      valign = ALIGN_CENTER
      children = mkText(timeText.get(), fontNormal, cssColors.buttonFontColorDisabled)
    }
  }

  let timeEditRow = {
    size = FLEX_H
    margin = [buttonMargin, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      timeField
      mkIconButton("chat_modify_move", "#ui/gameuiskin#btn_modifications.svg", "chat/moveThreadToPosition/tooltip",
        @() sendAction("moveMenu"))
      mkIconButton("chat_modify_pin", "#ui/gameuiskin#hourglass.svg", "chat/pinThreadForTime/tooltip",
        @() sendAction("pinMenu"))
    ]
  }

  let content = {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      textArea(createdBy, fontNormal, cssColors.commonTextColor)
      langRow
      categoriesRow
      label(titleLimits)
      titleBox
      flagsRow
      timeRow
      timeEditRow
    ]
  }

  let applyButton = button({ id = "chat_modify_apply", text = loc("mainmenu/btnApply"), isEnabled = isValid, hotkey = "J:X" },
    @() sendAction("apply"))

  let body = @() wndNavFrame({
    title = loc("chat/editThread")
    width = wndW
    onClose = close
    closeHotkey = $"^Esc | {JB.B}"
    content
    navMiddle = [applyButton]
  }).__update({
    key = uid
    onAttach = attach
    function onDetach() {
      cancelTitleFocus()
      timeData.unsubscribe(syncTime)
      sendAction("discard")
    }
  })

  return {
    key = WND_KEY
    blockControls = true
    onClick = @() null
    hotkeys = null
    children = body
  }
}

let activeUid = keepref(Computed(@() modifyThreadScreen.get().uid))
function updateWnd(uid) {
  if (uid == null)
    removeModalWindow(WND_KEY)
  else {
    
    set_kb_focus(null)
    addModalWindow(mkWindow(uid))
  }
}
activeUid.subscribe(updateWnd)
updateWnd(activeUid.get())
