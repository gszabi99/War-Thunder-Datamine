from "%scripts/chat/chatStorage.nut" import getMaxRoomMsgAmount
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "chat" import CHAT_MODE_TEAM, chat_set_mode
from "eventbus" import eventbus_send
from "%scripts/dagui_library.nut" import *

let { g_mp_chat_mode } = require("%scripts/chat/mpChatMode.nut")

let mpChatState = mkHardPersist("chat.mpChatState")("mpChatState", {
  log = [],
  currentModeId = CHAT_MODE_TEAM,
  maxLogSize = 20
})

local hasEnableChatMode = false
local modeInited = false

let setModeId = @(mpChatModeId) chat_set_mode(mpChatModeId, "")

function validateCurModeImpl() {
  if (!modeInited) {
    modeInited = true
    hasEnableChatMode = false
    
    if (g_mp_chat_mode.SQUAD.isEnabled()) {
      hasEnableChatMode = true
      setModeId(g_mp_chat_mode.SQUAD.id)
      return
    }
  }

  if (g_mp_chat_mode.getModeById(mpChatState.currentModeId).isEnabled()) {
    hasEnableChatMode = true
    return
  }

  foreach (mode in g_mp_chat_mode.types)
    if (mode.isEnabled()) {
      hasEnableChatMode = true
      setModeId(mode.id)
      return
    }
}

function validateCurMode() {
  validateCurModeImpl()
  eventbus_send("setHasEnableChatMode", { hasEnableChatMode })
}

function initMpChatStates() {
  mpChatState.maxLogSize = getMaxRoomMsgAmount()
  validateCurMode()
}

function getMpChatLog() {
  return mpChatState.log
}

function setMpChatLog(l) {
  mpChatState.log = l
}

function addMessageToLog(message) {
  if (mpChatState.log.len() > mpChatState.maxLogSize) {
    mpChatState.log.remove(0)
  }
  mpChatState.log.append(message)
}

function onChatClear() {
  mpChatState.log.clear()
  eventbus_send("mpChatClear", {})
}

addListenersWithoutEnv({
  LoadingStateChange = @(_) modeInited = false
})

return freeze({
  initMpChatStates
  getMpChatLog
  setMpChatLog
  addMessageToLog
  onChatClear
  getCurrentModeId = @() mpChatState.currentModeId
  setCurrentModeId = @(modeId) mpChatState.currentModeId = modeId
  hasEnableChatMode = @() hasEnableChatMode
  setModeId
})
