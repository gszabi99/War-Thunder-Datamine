from "%scripts/chat/chatStates.nut" import isChatEnabled, checkChatEnableWithPlayer
from "%scripts/user/nameMapping.nut" import getRealName
from "%scripts/user/profileStates.nut" import userName
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/chat/mpChatState.nut" import getMpChatLog, addMessageToLog, onChatClear, getCurrentModeId, setCurrentModeId
from "%scripts/contacts/contactsChecks.nut" import isPlayerNickInContacts
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName
from "%scripts/user/usersReputation.nut" import getUserReputation, updateUserReputationData
from "%scripts/matchingRooms/sessionLobbyMembersInfo.nut" import isPlayerDedicatedSpectator
from "%scripts/chat/chatUtils.nut" import filterMessageText
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, add_event_listener
from "%globalScripts/chatState.nut" import ReputationType
from "eventbus" import eventbus_send
from "chat" import set_chat_handler, CHAT_MODE_ALL, CHAT_MODE_PRIVATE, chat_set_mode
from "%sqstd/string.nut" import cutPrefix
from "mission" import get_mission_time, get_mplayer_by_name
from "chard" import get_charserver_time_sec
from "console" import register_command
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/mpTeamConsts.nut" import *

let { g_mp_chat_mode } = require("%scripts/chat/mpChatMode.nut")


let chatLogFormatForBanhammer = {
  category = ""
  title = ""
  ownerUid = ""
  ownerNick = ""
  roomName = ""
  location = ""
  clanInfo = ""
  chatLog = null
}

function getLogForBanhammer() {
  let logObj = getMpChatLog().map(@(message) {
    from = message.sender
    userColor = message.userColor != "" ? get_main_gui_scene().getConstantValue(cutPrefix(message.userColor, "@")) : ""
    fromUid = message.uid
    clanTag = message.clanTag
    msgs = [message.text]
    msgColor = message.msgColor != "" ? get_main_gui_scene().getConstantValue(cutPrefix(message.msgColor, "@")) : ""
    mode = message.mode
    sTime = message.sTime
    time = message.time
  })
  return chatLogFormatForBanhammer.__merge({ chatLog = logObj })
}

function removeForbiddenCharacters(msg) {
  return msg.replace("\\n", " ")
}

function clearMpChatLog() {
  onChatClear()
  broadcastEvent("MpChatLogUpdated")
}



let mkHudMessage = @(message) message.__merge({
  fullName = message.sender == "" ? ""
    : getPlayerFullName(getPlayerName(message.sender), message.clanTag)
  isSquadMember = g_squad_manager.isInMySquadById(message.uid)
  isSenderSpectator = isPlayerDedicatedSpectator(message.sender)
  filteredText = message.isAutomatic ? message.text
    : message.isBlocked && !message.isMyself ? loc("chat/blocked_message")
    : (filterMessageText(message.text, message.isMyself) ?? message.text)
})

let resendHudLog = @(_) eventbus_send("mpChatReplace", { messages = getMpChatLog()
  .map(@(message) mkHudMessage(message.__merge({ isBlocked = isPlayerNickInContacts(message.sender, EPL_BLOCKLIST) }))) })
add_event_listener("ContactsBlockStatusUpdated", resendHudLog)

add_event_listener("ContactsGroupUpdate", resendHudLog)

function onIncomingMessageImpl(sender, msg, mode, automatic, complaints) {
  let player = get_mplayer_by_name(sender)
  let isMyself = sender == userName.get() || getRealName(sender) == userName.get()
  let userId = player?.userId.tointeger()

  if (userId && !isMyself)
    updateUserReputationData(userId, complaints)

  let message = {
    userColor = ""
    msgColor = ""
    clanTag = ""
    uid = userId
    sender = sender
    text = msg
    isMyself
    isBlocked = isPlayerNickInContacts(sender, EPL_BLOCKLIST)
    isAutomatic = automatic
    mode = mode
    time = get_mission_time()
    sTime = get_charserver_time_sec()
    team = player?.team ?? MP_TEAM_NEUTRAL
    userReputation = (isMyself || userId == null)
      ? ReputationType.REP_GOOD
      : getUserReputation(userId)
  }

  addMessageToLog(message)
  broadcastEvent("MpChatLogUpdated")
  eventbus_send("mpChatPushMessage", mkHudMessage(message))
}

function onIncomingMessage(sender, msg, _enemy, mode, automatic, complaints = "0 0 0 0") {
  if (automatic) {
    onIncomingMessageImpl(sender, msg, mode, automatic, complaints)
    return
  }
  if (!isChatEnabled() || mode == CHAT_MODE_PRIVATE)
    return

  checkChatEnableWithPlayer(sender, function(canChat) {
    if (!canChat)
      return

    onIncomingMessageImpl(sender, removeForbiddenCharacters(msg), mode, automatic, complaints)
  })
}

function onInternalMessage(str) {
    onIncomingMessage("", str, false, CHAT_MODE_ALL, true)
}

function onModeChanged(modeId, _playerName) {
  let currentModeId = getCurrentModeId()
  if (currentModeId == modeId)
    return

  if (!g_mp_chat_mode.getModeById(modeId).isEnabled()) {
    let isEnabledCurMod = currentModeId != null
      && g_mp_chat_mode.getModeById(currentModeId).isEnabled()
    let enabledModId = isEnabledCurMod ? currentModeId
      : g_mp_chat_mode.getNextMode(currentModeId)
    if (enabledModId != null)
      chat_set_mode(enabledModId, "")
    return
  }

  setCurrentModeId(modeId)
  eventbus_send("hudChatModeIdUpdate", { modeId })
  broadcastEvent("MpChatModeChanged", { modeId })
}

function onInputChanged(str) {
  eventbus_send("mpChatInputChanged", { str })
}

function onModeSwitched() {
  let newModeId = g_mp_chat_mode.getNextMode(getCurrentModeId())
  if (newModeId == null)
    return

  chat_set_mode(newModeId, "")
}

let mpChatModel = {
  onIncomingMessage
  onInternalMessage
  clearLog = clearMpChatLog
  onChatClear
  onModeChanged
  onInputChanged
  onModeSwitched
}

register_command(
  function(count) {
    for (local i = 0; i < count; i++) {
      onIncomingMessage("Kawakaze_Aki", "Attention to the map!<color=#FF96966E> [b5]</color>", null, 0, false)
      onIncomingMessage("F16C1978@live", "ok ill go taxi in", null, 1, false)
      onIncomingMessage("Iridescenzza", "and based material", null, 2, false)
    }
  }
"mpChatModel.onIncomingMessage")

set_chat_handler(mpChatModel)
return freeze({
  getLogForBanhammer
  clearMpChatLog
  onIncomingMessage
  onInternalMessage
  chatSystemMessage = @(text) onIncomingMessage("", text, false, 0, true)
})
