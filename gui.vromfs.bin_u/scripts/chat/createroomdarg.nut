from "%scripts/dagui_library.nut" import *
from "dagor.workcycle" import defer
from "eventbus" import eventbus_subscribe
from "gameplayBinding" import isInFlight
from "%scripts/penitentiary/penaltyMessages.nut" import getDevoiceMessage
from "%scripts/chat/createRoomWnd.nut" import createRoomTabs, canCreateChatRoom, joinNewChatRoom, getRoomLimitsTexts
from "%appGlobals/chat/createRoomState.nut" import createRoomScreen, setCreateRoomField, resetCreateRoomScreen
from "%appGlobals/chat/menuChatScreenState.nut" import menuChatScreen
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { g_chat } = require("%scripts/chat/chat.nut")
let { g_chat_categories } = require("%scripts/chat/chatCategories.nut")
let { g_chat_room_type } = require("%scripts/chat/chatRoomType.nut")

local form = null
let sequence = persist("chatCreateRoomSequence", @() { uid = 0 })
resetCreateRoomScreen()

let curRoomType = @() form.tabs[form.tabIdx].roomType
let isNoModals = @() handlersManager.getActiveBaseHandler()?.isSceneActiveNoModals() ?? true

let canSubmit = @() !getDevoiceMessage("activeTextColor") && canCreateChatRoom(curRoomType(), form.name, form.title)

let updateValid = @() setCreateRoomField("isValid", canSubmit())

function close() {
  if (form == null)
    return
  form = null
  resetCreateRoomScreen()
}

function openCreateRoom() {
  if (!isInFlight() || !isNoModals() || form != null || getDevoiceMessage("activeTextColor"))
    return
  let tabs = createRoomTabs.filter(@(t) t.roomType.canCreateRoom())
  if (tabs.len() == 0)
    return
  let categories = !g_chat_categories.isEnabled() ? null
    : g_chat_categories.listSorted.map(@(c) { id = c.id, text = g_chat_categories.getCategoryNameText(c.id) })
  let defCategory = g_chat_categories.getChatDefaultCategoryName()
  sequence.uid++
  form = {
    uid = sequence.uid
    ownedByChat = menuChatScreen.get().isOpen
    tabs
    tabIdx = 0
    name = ""
    title = ""
    categories
    categoryIdx = categories?.findindex(@(c) c.id == defCategory) ?? 0
  }
  createRoomScreen.set({
    ...getRoomLimitsTexts()
    uid = form.uid
    tabs = tabs.map(@(t) { id = t.tabBlockName, name = loc(t.locId), isRoom = t.roomType == g_chat_room_type.DEFAULT_ROOM })
    curTabIdx = form.tabIdx
    categories
    categoryIdx = form.categoryIdx
    nameCorrection = { text = "", version = 0 }
    nameMaxLen = g_chat.MAX_ALLOWED_CHARACTERS_IN_ROOM_NAME
    isValid = canSubmit()
  })
}

function setName(text) {
  form.name = g_chat.validateRoomName(text)
  if (form.name != text)
    setCreateRoomField("nameCorrection", { text = form.name, version = createRoomScreen.get().nameCorrection.version + 1 })
  updateValid()
}

function create(p) {
  if (!canSubmit())
    return updateValid()

  let { uid, title, categories, categoryIdx, name } = form
  if (curRoomType() == g_chat_room_type.THREAD)
    g_chat.createThread(title, categories?[categoryIdx].id ?? g_chat_categories.getChatDefaultCategoryName())
  else
    joinNewChatRoom(name, p?.password ?? "", p?.invitationsOnly ?? false)
  if (form?.uid == uid)
    close()
}

let actions = freeze({
  function tab(p) {
    if (type(p.idx) != "integer" || p.idx < 0 || p.idx >= form.tabs.len())
      return
    form.tabIdx = p.idx
    setCreateRoomField("curTabIdx", p.idx)
    updateValid()
  }
  name = @(p) setName(p.text)
  function title(p) {
    form.title = p.text
    updateValid()
  }
  function category(p) {
    if (type(p.idx) != "integer" || p.idx < 0 || p.idx >= (form.categories?.len() ?? 0))
      return
    form.categoryIdx = p.idx
    setCreateRoomField("categoryIdx", p.idx)
  }
  create
  close = @(_) close()
})

eventbus_subscribe("chatCreateRoom.action", function(p) {
  if (form == null || p?.uid != form.uid)
    return
  if (p.action == "discard" || !isInFlight() || (form.ownedByChat && !menuChatScreen.get().isOpen))
    close()
  else if ((p.action != "create" && p.action != "close") || isNoModals())
    actions?[p.action](p)
})
eventbus_subscribe("on_sign_out", @(_) close())

menuChatScreen.subscribe(function(chat) {
  if (chat.isOpen || !(form?.ownedByChat ?? false))
    return
  let uid = form.uid
  defer(@() form?.uid == uid ? close() : null)
})

addListenersWithoutEnv({
  OpenDargCreateRoom = @(_) openCreateRoom()
  SwitchedBaseHandler = @(_) close()
})
