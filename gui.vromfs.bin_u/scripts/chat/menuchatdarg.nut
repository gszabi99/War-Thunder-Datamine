from "%scripts/dagui_library.nut" import *
from "dagor.workcycle" import setInterval, clearTimer
from "eventbus" import eventbus_subscribe
from "gameplayBinding" import isInFlight
from "%appGlobals/chat/menuChatScreenState.nut" import isMenuChatOpen
from "%scripts/clientState/clientStates.nut" import isInBattleState
from "%scripts/chat/chatHandler.nut" import menuChatHandler
from "%scripts/chat/openChat.nut" import openMenuChat, closeMenuChat, saveMenuChatRect
from "%scripts/chat/chatLatestThreads.nut" import refreshChatThreads, openChatThreadsChooseLangsMenu



let { g_chat } = require("%scripts/chat/chat.nut")
let { g_chat_categories } = require("%scripts/chat/chatCategories.nut")

function updateBattleChat() {
  let chat = menuChatHandler.get()
  if (isInFlight() && chat?.isDargMode())
    chat.updateBattleChat()
}

function setBattleTimer(open) {
  if (open)
    setInterval(1.0, updateBattleChat)
  else
    clearTimer(updateBattleChat)
}

isMenuChatOpen.subscribe(setBattleTimer)
setBattleTimer(isMenuChatOpen.get())

function withChat(fn) {
  return function(p) {
    let chat = menuChatHandler.get()
    if (isInFlight() && (chat?.isDargMode() ?? false))
      fn(chat, p)
  }
}

let actions = freeze({
  room = withChat(@(chat, p) chat.switchCurRoom(p.roomId))
  roomMenu = withChat(@(chat, p) chat.onDargRoomRClick(p.roomId))
  closeRoom = withChat(@(chat, p) chat.closeRoomById(p.roomId, p?.ask ?? false))
  input = withChat(@(chat, p) chat.setDargInput(p.text))
  send = withChat(@(chat, _) chat.dargSend())
  link = withChat(@(chat, p) chat.onDargLink(p.msgId, p.link, p.isLeftClick, p.roomId))
  thread = withChat(@(chat, p) chat.onDargThread(p.kind, p.roomId, p?.pos))
  threadsRefresh = withChat(function(chat, _) {
    refreshChatThreads()
    chat.publishDargState()
  })
  threadsLangs = withChat(@(_, __) openChatThreadsChooseLangsMenu())
  threadsCategories = withChat(@(_, __) g_chat_categories.openChooseCategoriesMenu())
  createRoom = withChat(@(_, __) g_chat.openRoomCreationWnd())
  user = withChat(@(chat, p) chat.onDargUser(p.nick, p.isLeftClick))
  toggleUsers = withChat(@(chat, _) chat.onShowPlayersList())
  toggleSearch = withChat(@(chat, _) chat.onShowSearchList())
  searchStart = withChat(@(chat, p) chat.startSearch(p.text))
  searchJoin = withChat(@(chat, p) chat.joinDargSearchRoom(p.roomId))
  mainChannels = withChat(@(chat, _) chat.onMainChannels())
  searchClose = withChat(@(chat, _) chat.closeSearch())
  history = withChat(@(chat, p) chat.switchDargLastSendMsg(p.inc))
  close = @(_) closeMenuChat()
  moveResize = withChat(@(_, p) saveMenuChatRect({ pos = p.pos, size = p.size }))
})

eventbus_subscribe("menuChat.open", @(p) openMenuChat(p?.toggle ?? false))
eventbus_subscribe("menuChat.action", @(p) actions?[p.action](p))
eventbus_subscribe("on_sign_out", @(_) closeMenuChat())

isInBattleState.subscribe(@(inBattle) inBattle ? null : closeMenuChat())
