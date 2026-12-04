import "%scripts/time.nut" as time
from "%scripts/dagui_library.nut" import *
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import defer
from "gameplayBinding" import isInFlight
from "%scripts/chat/chatStorage.nut" import getThreadInfo
from "%scripts/chat/chatLatestThreads.nut" import getChatThreadsList, canChooseThreadsLang
from "%scripts/chat/modifyThreadWnd.nut" import mkPinTimeMenu, mkMoveTimeMenu, getThreadLangOptions,
  getThreadTimeHeader, getNewTimeText
from "%scripts/langUtils/language.nut" import getLangInfoByChatId
from "%scripts/wndLib/rightClickMenu.nut" import openRightClickMenu
from "%scripts/wndLib/multiSelectMenu.nut" import openMultiSelectMenu
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%appGlobals/chat/modifyThreadState.nut" import modifyThreadScreen, setModifyThreadField, resetModifyThreadScreen

from "%appGlobals/chat/menuChatScreenState.nut" import menuChatScreen
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { g_chat } = require("%scripts/chat/chat.nut")
let { g_chat_categories } = require("%scripts/chat/chatCategories.nut")

local form = null
let sequence = persist("chatModifyThreadSequence", @() { uid = 0 })
resetModifyThreadScreen()

let isNoModals = @() handlersManager.getActiveBaseHandler()?.isSceneActiveNoModals() ?? true
let getLangIcons = @(langs) langs.map(@(chatId) getLangInfoByChatId(chatId)?.icon).filter(@(icon) icon != null)

function close() {
  if (form == null)
    return
  let closePicker = form.closePicker
  form = null
  closePicker?()
  resetModifyThreadScreen()
}

function getActiveForm(uid) {
  if (form == null || form.uid != uid)
    return null
  let thread = form.thread
  if (!isInFlight() || (form.ownedByChat && !menuChatScreen.get().isOpen)
      || getThreadInfo(thread.roomId) != thread || !thread.canEdit()) {
    close()
    return null
  }
  return isNoModals() ? form : null
}

function openModifyThread(roomId) {
  if (!isNoModals() || form != null)
    return
  let thread = getThreadInfo(roomId)
  if (thread == null || !thread.canEdit())
    return
  let categories = !g_chat_categories.isEnabled() ? null
    : g_chat_categories.listSorted.map(@(c) { id = c.id, text = g_chat_categories.getCategoryNameText(c.id) })
  sequence.uid++
  form = {
    uid = sequence.uid
    ownedByChat = menuChatScreen.get().isOpen
    thread
    title = thread.title
    isHidden = thread.isHidden
    isPinned = thread.isPinned
    curTime = -1
    curLangs = thread.langs
    categories
    categoryIdx = categories?.findindex(@(c) c.id == thread.category) ?? 0
    closePicker = null
  }
  modifyThreadScreen.set({
    uid = form.uid
    createdBy = resolveColorTags(loc("chat/threadCreatedBy",
      { player = colorize("userlogColoredText", thread.getOwnerText(false)) }))
    titleLimits = loc("chat/threadTitle/limits", { min = g_chat.getThreadTitleLenMin(), max = g_chat.getThreadTitleLenMax() })
    title = thread.title
    langIcons = canChooseThreadsLang() ? getLangIcons(form.curLangs) : null
    categories
    categoryIdx = form.categoryIdx
    isHidden = form.isHidden
    isPinned = form.isPinned
    timeHeader = getThreadTimeHeader(thread)
    newTimeText = ""
    time = { text = "", version = 0 }
    isValid = g_chat.checkThreadTitleLen(form.title)
  })
}

function apply(draft) {
  let { uid, thread, title, isHidden, isPinned, categories, categoryIdx, curTime, curLangs } = draft
  let values = { title, isHidden, isPinned, langs = curLangs, category = categories?[categoryIdx].id ?? thread.category }
  if (curTime > 0)
    values.timeStamp <- curTime
  if (g_chat.modifyThread(thread, values) && form?.uid == uid)
    close()
}

function chooseLangs(draft) {
  if (!canChooseThreadsLang())
    return
  let { uid } = draft
  draft.closePicker?()
  draft.closePicker = openMultiSelectMenu({
    list = getThreadLangOptions(draft.curLangs)
    function onFinalApplyCb(langs) {
      let current = getActiveForm(uid)
      if (current == null || !canChooseThreadsLang())
        return
      current.curLangs = langs.len() > 0 ? langs : current.thread.langs
      setModifyThreadField("langIcons", getLangIcons(current.curLangs))
    }
  })
}

function openTimeMenu(draft, mkMenu) {
  let { uid } = draft
  draft.closePicker?()
  draft.closePicker = openRightClickMenu(mkMenu(function(timestamp) {
    let current = getActiveForm(uid)
    if (current == null)
      return
    let text = time.buildTabularDateTimeStr(timestamp, true)
    current.curTime = time.getTimestampFromStringLocal(text, current.thread.timeStamp)
    modifyThreadScreen.set({
      ...modifyThreadScreen.get()
      newTimeText = getNewTimeText(current.curTime)
      time = { text, version = modifyThreadScreen.get().time.version + 1 }
    })
  }), null)
}

let actions = freeze({
  function title(draft, p) {
    if (draft.title == p.text)
      return
    draft.title = p.text
    setModifyThreadField("isValid", g_chat.checkThreadTitleLen(draft.title))
  }
  function hidden(draft, p) {
    if (draft.isPinned)
      return
    draft.isHidden = p.value
    setModifyThreadField("isHidden", p.value)
  }
  function pinned(draft, p) {
    if (draft.isHidden)
      return
    draft.isPinned = p.value
    setModifyThreadField("isPinned", p.value)
  }
  function timeText(draft, p) {
    if (draft.isHidden)
      return
    draft.curTime = p.text != "" ? time.getTimestampFromStringLocal(p.text, draft.thread.timeStamp) : -1
    setModifyThreadField("newTimeText", getNewTimeText(draft.curTime))
  }
  pinMenu = @(draft, _) openTimeMenu(draft, mkPinTimeMenu)
  moveMenu = @(draft, _) getChatThreadsList().len() == 0 ? null
    : openTimeMenu(draft, @(setTime) mkMoveTimeMenu(draft.thread, setTime))
  langs = @(draft, _) chooseLangs(draft)
  function category(draft, p) {
    draft.categoryIdx = p.idx
    setModifyThreadField("categoryIdx", p.idx)
  }
  apply = @(draft, _) apply(draft)
  close = @(_, __) close()
})

eventbus_subscribe("chatModifyThread.action", function(p) {
  let uid = p?.uid
  if (uid == null || uid != form?.uid)
    return
  if (p.action == "discard")
    close()
  else {
    let draft = getActiveForm(uid)
    if (draft != null)
      actions?[p.action](draft, p)
  }
})
eventbus_subscribe("on_sign_out", @(_) close())

menuChatScreen.subscribe(function(chat) {
  if (chat.isOpen || !(form?.ownedByChat ?? false))
    return
  let uid = form.uid
  defer(@() form?.uid == uid ? close() : null)
})

addListenersWithoutEnv({
  OpenDargModifyThread = @(p) openModifyThread(p.roomId)
  SwitchedBaseHandler = @(_) close()
})
