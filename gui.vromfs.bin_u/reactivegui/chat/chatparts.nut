import "%rGui/style/colors.nut" as colors
import "%rGui/penitentiary/penalty.nut" as penalty
import "%rGui/hudChatState.nut" as state
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/components/scrollableData.nut" as scrollableData
import "%rGui/style/teamColors.nut" as teamColors
import "string" as string
from "%globalScripts/chatState.nut" import ReputationType
from "%rGui/options/options.nut" import isChatReputationFilterEnabled
from "%appGlobals/missions/missionStateShared.nut" import isModeWithTeams
from "%sqstd/time.nut" import secondsToTimeSimpleString
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "chat" import chat_on_send, CHAT_MODE_ALL, CHAT_MODE_TEAM, CHAT_MODE_SQUAD, CHAT_MODE_PRIVATE
from "%rGui/globals/ui_library.nut" import *

let hudState = require("%rGui/hudState.nut")



let font = fontsState.get("small")
let blockedByRulesText = loc("chat/blokedByChatRules")

let chatModeConfig = {
  [CHAT_MODE_ALL] = {
    name = "all"
    colorId = "chatTextAllColor"
  },
  [CHAT_MODE_TEAM] = {
    name = "team"
    colorId = "chatTextTeamColor"
  },
  [CHAT_MODE_SQUAD] = {
    name = "squad"
    colorId = "chatTextSquadColor"
  },
  [CHAT_MODE_PRIVATE] = {
    name = "private"
  }
}

function modeColor(mode) {
  let colorId = chatModeConfig?[mode].colorId
  return colorId == null ? colors.white
    : colors.hud?[colorId] ?? teamColors.get()[colorId]
}

function getModeNameText(mode) {
  let name = chatModeConfig?[mode].name
  return name == null ? "" : loc($"chat/{name}")
}

function sendChatMessage() {
  if (!penalty.isDevoiced())
    chat_on_send()
  else
    state.pushSystemMessage(penalty.getDevoiceDescriptionText())
}

let chatForm = Watched("")
state.input.subscribe(@(new_val) chatForm.update(new_val))


let mkChatLog = @() scrollableData.make(state.hudLog)

function sendChatForm() {
  sendChatMessage()
  chatForm.set("")
}

let getMessageColor = function(message) {
  if (message.isBlocked)
    return colors.menu.chatTextBlockedColor
  if (message.isAutomatic) {
    if (message?.isSquadMember ?? false)
      return teamColors.get().squadColor
    else if (message.team != hudState.playerArmyForHud.get())
      return teamColors.get().teamRedColor
    else
      return teamColors.get().teamBlueColor
  }
  return modeColor(message.mode)
}

let getSenderColor = function (message) {
  if (message.isMyself)
    return teamColors.get().hudColorHero
  else if (message?.isSenderSpectator ?? false)
    return colors.hud.spectatorColor
  else if (message.team != hudState.playerArmyForHud.get() || !isModeWithTeams())
    return teamColors.get().teamRedColor
  else if (message?.isSquadMember ?? false)
    return teamColors.get().squadColor
  return teamColors.get().teamBlueColor
}

function messageComponent(message) {
 let modeName = getModeNameText(message.mode)
 let embed = mkPsnIconEmbed(font)
 return function() {
  local text = ""
  if (message.sender == "") { 
    text = string.format(
      "%s <color=%d>%s</color>",
      secondsToTimeSimpleString(message.time),
      colors.hud.chatActiveInfoColor,
      loc(message.text)
    )
  }
  else {
    local resText = ""
    if (message.isAutomatic)
      resText = message.text
    else if (message.userReputation == ReputationType.REP_BAD && isChatReputationFilterEnabled.get()
        && !message.isBlocked && !(message?.isRevealed ?? false))
      resText = blockedByRulesText
    else
      resText = message?.filteredText ?? message.text

    text = string.format("%s <Color=%d>[%s] %s:</Color> <Color=%d>%s</Color>",
      secondsToTimeSimpleString(message.time),
      getSenderColor(message),
      modeName,
      psnIconToEmbed(message.fullName),
      getMessageColor(message),
      resText
    )
  }
  return {
    watch = [teamColors, hudState.playerArmyForHud, isChatReputationFilterEnabled]
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    lineSpacing = hdpx(2)
    hangingIndent = hdpx(8)
    text = text
    embed
    font
    color = colors.hud.chatTextAllColor
    key = message
    colorTable = teamColors.get()
  }
 }
}

function battleLogEntry(log_entry) {
  let text = psnIconToEmbed(log_entry.message)
  let embed = mkPsnIconEmbed(font)
  return @() {
    watch = teamColors
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text
    embed
    font
    key = log_entry
    colorTable = teamColors.get()
  }
}

return freeze({
  battleLogEntry
  modeColor
  getModeNameText
  chatForm
  mkChatLog
  sendChatForm
  messageComponent
})
