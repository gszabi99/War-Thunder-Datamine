import "%scripts/time.nut" as time
import "%scripts/user/playerContextMenu.nut" as playerContextMenu
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/chat/mpChatModel.nut" import onInternalMessage, getLogForBanhammer, chatSystemMessage
from "%scripts/chat/mpChatState.nut" import getMpChatLog, getCurrentModeId, hasEnableChatMode, setModeId
from "%scripts/penitentiary/penaltyMessages.nut" import getDevoiceMessage
from "%scripts/penitentiary/tribunal.nut" import REPORT_CTX_BATTLE
from "%scripts/chat/chatStates.nut" import isChatEnabled
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/contacts/contactsChecks.nut" import isPlayerNickInContacts
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName
from "%scripts/squads/squadState.nut" import isEqualSquadId
from "%scripts/chat/chatUtils.nut" import filterMessageText, getPlayerTag
from "%scripts/matchingRooms/sessionLobbyMembersInfo.nut" import isPlayerDedicatedSpectator
from "%scripts/user/usersReputation.nut" import hasChatReputationFilter, getReputationBlockMessage
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%globalScripts/chatState.nut" import ReputationType
from "guiMission" import get_player_army_for_hud
from "string" import format
from "replays" import is_replay_playing
from "eventbus" import eventbus_subscribe
from "chat" import chat_on_text_update, CHAT_MODE_ALL
from "mission" import get_mplayer_by_userid
from "scriptRespondent" import registerRespondent
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_natives.nut" import is_menu_state
from "%scripts/dagui_library.nut" import *
from "%appGlobals/missions/missionStateShared.nut" import isModeWithTeams
from "hudState" import is_hud_visible

let { g_chat } = require("%scripts/chat/chat.nut")
let spectatorWatchedHero = require("%scripts/replays/spectatorWatchedHero.nut")
let { g_mp_chat_mode } = require("%scripts/chat/mpChatMode.nut")

const senderColor = "@chatSenderFriendColor"
const senderEnemyColor = "@chatSenderEnemyColor"
const senderMeColor = "@chatSenderMeColor"
const senderMySquadColor = "@chatSenderMySquadColor"
const senderSpectatorColor = "@chatSenderSpectatorColor"
const blockedColor = "@chatTextBlockedColor"
const voiceTeamColor = "@chatTextTeamVoiceColor"
const voiceSquadColor = "@chatTextSquadVoiceColor"
const voiceEnemyColor = "@chatTextEnemyVoiceColor"

let mpChatHandlerState = mkHardPersist("chat.mpChat")("mpChatHandlerState", {
  log_text = ""
})

function isSenderMe(message) {
  return is_replay_playing() ?
    message.sender == spectatorWatchedHero.name :
    message.isMyself
}

function isSenderInMySquad(message) {
  if (is_replay_playing()) {
    if (message?.uid == null)
      return false
    let player = get_mplayer_by_userid(message.uid)
    return isEqualSquadId(spectatorWatchedHero.squadId, player?.squadId)
  }
  return g_squad_manager.isInMySquadById(message.uid)
}

function getSenderColor(message) {
  if (isSenderMe(message))
    return senderMeColor
  if (isPlayerDedicatedSpectator(message.sender))
    return senderSpectatorColor
  if (message.team != get_player_army_for_hud() || !isModeWithTeams())
    return senderEnemyColor
  if (isSenderInMySquad(message))
    return senderMySquadColor
  return senderColor
}

function getMessageColor(message) {
  if (message.isBlocked)
    return blockedColor
  if (message.isAutomatic) {
    if (isSenderInMySquad(message))
      return voiceSquadColor
    if (message.team != get_player_army_for_hud())
      return voiceEnemyColor

    return voiceTeamColor
  }
  return g_mp_chat_mode.getModeById(message.mode).textColor
}


function formatMessageText(message, text) {
  let timeString = time.secondsToString(message.time, false)
  let userColor = getSenderColor(message)
  let msgColor = getMessageColor(message)
  let clanTag = getPlayerTag(message.sender)
  let fullName = getPlayerFullName(
    getPlayerName(message.sender),
    clanTag
  )
  message.userColor = userColor
  message.msgColor = msgColor
  message.clanTag = clanTag
  return format(
    "%s <Color=%s>[%s] <Link=PL_%s>%s:</Link></Color> <Color=%s>%s</Color>",
    timeString,
    userColor,
    g_mp_chat_mode.getModeById(message.mode).getNameText(),
    message.sender,
    fullName,
    msgColor,
    text
  )
}

function getTextFromMessage(message, isReputationFilterEnabled) {
  if (message.sender == "") {
    let timeString = time.secondsToString(message.time, false)
    return $"{timeString} <color=@chatActiveInfoColor>{loc(message.text)}</color>"
  }

  if (message.isAutomatic)
    return formatMessageText(message, message.text)

  if (!message.isMyself && isPlayerNickInContacts(message.sender, EPL_BLOCKLIST))
    return formatMessageText(message, g_chat.makeBlockedMsg(message.text))

  if (!message.isMyself && isReputationFilterEnabled
      && message.userReputation == ReputationType.REP_BAD)
    return getReputationBlockMessage()

  return formatMessageText(message, filterMessageText(message.text, message.isMyself))
}

function getWindowChatFields(isInputAllowed) {
  let curMode = g_mp_chat_mode.getModeById(getCurrentModeId())
  return {
    isInputAllowed
    isInputShown = isInputAllowed && isChatEnabled() && hasEnableChatMode()
    canChangeMode = g_mp_chat_mode.getNextMode(getCurrentModeId()) != null
    modeTooltip = "".concat(loc("chat/to"), loc("ui/colon"), curMode.getDescText())
  }
}

function showPlayerRClickMenu(playerName) {
  playerContextMenu.showMenu(null, null, {
    playerName = playerName
    isMPChat = true
    chatLog = getLogForBanhammer()
    canComplain = true
    reportContext = REPORT_CTX_BATTLE
  })
}

function checkAndPrintDevoiceMsg() {
  local devoiceMsgText = getDevoiceMessage()
  if (devoiceMsgText) {
    devoiceMsgText = $"<color=@chatInfoColor>{devoiceMsgText}</color>"
    onInternalMessage(devoiceMsgText)
  }
}

function makeChatTextFromLog() {
  let logObj = getMpChatLog()
  let formattedLogs = []
  let isReputationFilterEnabled = hasChatReputationFilter()
  foreach (logMsg in logObj) {
    let text = getTextFromMessage(logMsg, isReputationFilterEnabled)
    if (text != "")
      formattedLogs.append(text)
  }
  mpChatHandlerState.log_text = "\n".join(formattedLogs)
}

let switchChatMode = @() setModeId(g_mp_chat_mode.getNextMode(getCurrentModeId()) ?? CHAT_MODE_ALL)

eventbus_subscribe("enable_game_chat_input", function(data) {
  if (data.value && !hasEnableChatMode())
    chatSystemMessage(loc("chat/no_chat"))
})

addListenersWithoutEnv({
  LoadingStateChange = @(_) chat_on_text_update("")
  WatchedHeroSwitched = @(_) makeChatTextFromLog()
  MpChatLogUpdated = @(_) makeChatTextFromLog()
  ContactsBlockStatusUpdated = @(_) makeChatTextFromLog()
  PlayerPenaltyStatusChanged = @(_) checkAndPrintDevoiceMsg()
})

registerRespondent("is_chat_screen_allowed", function is_chat_screen_allowed() {
  return is_hud_visible() && !is_menu_state()
})

return freeze({
  getGameChatLogText = @() mpChatHandlerState.log_text
  getWindowChatFields
  showPlayerRClickMenu
  switchChatMode
})
