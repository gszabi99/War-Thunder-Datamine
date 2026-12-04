from "%rGui/globals/ui_library.nut" import *
from "daRg" import EditableText, set_kb_focus
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText, textArea
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%appGlobals/chat/createRoomState.nut" import createRoomScreen
from "eventbus" import eventbus_send
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "chatCreateRoom"
const PASSWORD_MAX_LEN = 16

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let dpPx = cssConst("dp")
let buttonHeight = cssConst("buttonHeight")
let editPadding = [px("5@sf/@pf"), px("8@sf/@pf")]
let wndSize = [px("0.62@scrn_tgt"), px("0.35@scrn_tgt")]
let contentW = wndSize[0] - 2 * cssConst("framePadding")
let wndPos = [(sw(100) - wndSize[0]) / 2,
  objPx("1@centeredWndTopPosUnderLogo", { pw = sw(100), ph = sh(100), w = wndSize[0], h = wndSize[1] })]

function mkWindow(uid) {
  let sendAction = @(action, params = {}) eventbus_send("chatCreateRoom.action", { ...params, action, uid })
  let close = @() sendAction("close")

  let { tabs, categories, nameLimits, titleLimits, nameMaxLen } = createRoomScreen.get()
  let curTabIdx = Computed(@() createRoomScreen.get().curTabIdx)
  let isRoom = Computed(@() tabs?[curTabIdx.get()]?.isRoom ?? false)
  let isValid = Computed(@() createRoomScreen.get().isValid)
  let categoryIdx = Computed(@() createRoomScreen.get().categoryIdx)
  let nameCorrection = Computed(@() createRoomScreen.get().nameCorrection)

  let nameText = Watched("")
  let syncName = @(data) nameText.set(data.text)
  let passwordText = Watched("")
  let isInvitationsOnly = Watched(false)
  let titleText = EditableText("")
  let create = @() sendAction("create", isRoom.get()
    ? { password = passwordText.get(), invitationsOnly = isInvitationsOnly.get() }
    : {})

  let label = @(text) textArea(text, fontNormal, cssColors.commonTextColor, { margin = [blockInterval, 0, 0, 0] })

  let roomTab = {
    key = "chat_create_room_page"
    size = FLEX
    flow = FLOW_VERTICAL
    children = [
      label(nameLimits)
      editBox({ id = "chat_create_name", maxLen = nameMaxLen,
        tooltip = @() loc("chat/roomName"), onCancel = @(_) close(),
        onReturn = @(_) set_kb_focus("chat_create_password") }, nameText, function(_, text) {
          nameText.set(text)
          sendAction("name", { text })
        })
      label(loc("chat/roomPassword"))
      editBox({ id = "chat_create_password", maxLen = PASSWORD_MAX_LEN, onCancel = @(_) close(),
        onReturn = @(_) create() }, passwordText, @(_, text) passwordText.set(text))
      mkFormCheckbox({ id = "chat_create_invitation", text = loc("chat/invitationsOnly") }, isInvitationsOnly,
        @(_, value) isInvitationsOnly.set(value))
      { size = FLEX }
      mkText(loc("chat/createRoom/info"), fontSmall, cssColors.warningTextColor, { hplace = ALIGN_CENTER })
    ]
  }

  let titleBox = {
    size = FLEX
    rendObj = ROBJ_BOX
    fillColor = cssColors.editboxColor
    borderColor = cssColors.editboxBorderColor
    borderWidth = dpPx
    padding = editPadding
    children = {
      key = "chat_create_title"
      size = FLEX
      rendObj = ROBJ_TEXTAREA
      behavior = [Behaviors.TextAreaEdit, Behaviors.WheelScroll]
      editableText = titleText
      font = fontSmall
      color = cssColors.commonTextColor
      onChange = @(etext) sendAction("title", { text = etext.text })
    }
  }

  let categoriesRow = categories == null ? null : {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      label(loc("chat/categoryHeader"))
      comboBox({ id = "chat_create_category", options = categories.map(@(c) { text = c.text }) }, categoryIdx,
        @(_, idx) sendAction("category", { idx }), [contentW, buttonHeight])
    ]
  }

  let threadTab = {
    key = "chat_create_thread_page"
    size = FLEX
    flow = FLOW_VERTICAL
    children = [categoriesRow, label(titleLimits), titleBox]
  }

  let tabContent = @() {
    watch = isRoom
    size = FLEX
    children = isRoom.get() ? roomTab : threadTab
  }

  let createButton = button({ id = "btn_create_room", text = loc("chat/create"), isEnabled = isValid, hotkey = "J:X",
    tooltip = @() loc("chat/noRoomCreating") }, create)

  let caption = mkText(loc("chat/roomCreating"), fontsState.get("medium"), cssColors.activeTextColor,
    { vplace = ALIGN_CENTER })
  let header = {
    size = FLEX
    valign = ALIGN_CENTER
    children = tabs.len() > 1
      ? headerTabs({ tabs = tabs.map(@(t) { id = $"chat_create_{t.id}", tabName = t.name }), font = fontNormal },
          curTabIdx, @(idx) sendAction("tab", { idx }))
      : caption
  }

  let body = @() wndNavFrame({
    width = wndSize[0]
    height = wndSize[1]
    pos = wndPos
    headerLeft = header
    onClose = close
    onBackdropClick = close
    closeHotkey = $"^Esc | {JB.B}"
    content = tabContent
    navMiddle = [createButton]
  })

  return {
    key = WND_KEY
    blockControls = true
    onClick = close
    hotkeys = null
    children = body
    function onAttach() {
      syncName(nameCorrection.get())
      nameCorrection.subscribe(syncName)
    }
    function onDetach() {
      nameCorrection.unsubscribe(syncName)
      sendAction("discard")
    }
  }
}

let activeUid = keepref(Computed(@() createRoomScreen.get().uid))
function updateWnd(uid) {
  if (uid == null)
    removeModalWindow(WND_KEY)
  else
    addModalWindow(mkWindow(uid))
}
activeUid.subscribe(updateWnd)
updateWnd(activeUid.get())
