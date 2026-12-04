import "%scripts/penitentiary/localDevoice.nut" as localDevoice
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%appGlobals/hud/wheelMenuState.nut" import voiceMenuView, setWheelMenuView, closeCurWheelmenu
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/clientState/clientStates.nut" import isInBattleState
from "eventbus" import eventbus_subscribe
from "%sqstd/platform.nut" import isSony
from "%scripts/chat/mpChatModel.nut" import chatSystemMessage
from "%scripts/contacts/contactsChecks.nut" import isPlayerNickInContacts
from "%scripts/controls/controlsCompatibility.nut" import joystickGetCurSettings, getShortcuts
from "%scripts/controls/controlsVisual.nut" import getShortcutText
from "%scripts/matchingRooms/sessionLobbyMembersInfo.nut" import isPlayerDedicatedSpectator
from "unit" import get_player_unit_name
from "string" import format
from "mission" import get_game_mode, get_game_type
from "scriptRespondent" import registerRespondent
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_natives.nut" import set_option_favorite_voice_message, add_voice_message, on_voice_message_button,
  get_option_favorite_voice_message, switch_voice_message_list_in_squad
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/hangarMiscConsts.nut" import *
from "%scripts/utils_sa.nut" import is_multiplayer
from "%appGlobals/missions/missionStateShared.nut" import isModeWithTeams

let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

const HIDDEN_CATEGORY_NAME = "hidden"
const LIMIT_SHOW_VOICE_MESSAGE_PETALS = 8
let voiceMessageNames = [
  { category = "attack", name = "voice_message_attack_A", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_attack", iconBlinkTime = 6, iconTarget = "zone_A" },
  { category = "attack", name = "voice_message_attack_B", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_attack", iconBlinkTime = 6, iconTarget = "zone_B" },
  { category = "attack", name = "voice_message_attack_C", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_attack", iconBlinkTime = 6, iconTarget = "zone_C" },
  { category = "attack", name = "voice_message_attack_D", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_attack", iconBlinkTime = 6, iconTarget = "zone_D" },
  { category = "attack", name = "voice_message_attack_enemy_base", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_attack", iconBlinkTime = 6, iconTarget = "enemy_base" },
  { category = "attack", name = "voice_message_attack_enemy_troops", blinkTime = 0, haveTarget = false, showPlace = false },
  { category = "attack", name = "voice_message_attack_target", blinkTime = 10, haveTarget = true, showPlace = true, icon = "icon_attack", iconBlinkTime = 6, iconTarget = "target" },

  { category = "defend", name = "voice_message_defend_A", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_shield", iconBlinkTime = 6, iconTarget = "zone_A" },
  { category = "defend", name = "voice_message_defend_B", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_shield", iconBlinkTime = 6, iconTarget = "zone_B" },
  { category = "defend", name = "voice_message_defend_C", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_shield", iconBlinkTime = 6, iconTarget = "zone_C" },
  { category = "defend", name = "voice_message_defend_D", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_shield", iconBlinkTime = 6, iconTarget = "zone_D" },
  { category = "defend", name = "voice_message_cover_base", blinkTime = 0, haveTarget = false, showPlace = false, icon = "icon_shield", iconBlinkTime = 6, iconTarget = "base" },

  { category = "answer", name = "voice_message_yes", blinkTime = 0, haveTarget = false, showPlace = false },
  { category = "answer", name = "voice_message_no", blinkTime = 0, haveTarget = false, showPlace = false },
  { category = "answer", name = "voice_message_sorry", blinkTime = 2, haveTarget = false, showPlace = false },
  { category = "answer", name = "voice_message_thank_you", blinkTime = 2, haveTarget = false, showPlace = false },

  { category = "report", name = "voice_message_follow_me", blinkTime = 6, haveTarget = false, showPlace = true, icon = "icon_attention", iconBlinkTime = 6, iconTarget = "sender" },
  { category = "report", name = "voice_message_cover_me", blinkTime = 6, haveTarget = false, showPlace = true, icon = "icon_shield", iconBlinkTime = 6, iconTarget = "sender" },
  { category = "report", name = "voice_message_landing", blinkTime = 6, haveTarget = false, showPlace = true , forAircraft = true },
  { category = "report", name = "voice_message_return_to_base", blinkTime = 0, haveTarget = false, showPlace = false , forAircraft = true },
  { category = "report", name = "voice_message_reloading", blinkTime = 0, haveTarget = false, showPlace = false, useReloadTime = true },
  { category = "report", name = "voice_message_well_done", blinkTime = 0, haveTarget = false, showPlace = false },
  { category = "report", name = "voice_message_attacking_target", blinkTime = 10, haveTarget = true, showPlace = true, icon = "icon_attacking", iconBlinkTime = 6, iconTarget = "target" },
  { category = "report", name = "voice_message_repairing", blinkTime = 0, haveTarget = false, showPlace = false, useRepairTime = true },

  { category = "request", name = "voice_message_request_target", blinkTime = 6, haveTarget = false, showPlace = true, forAircraft = true },
  { category = "request", name = "voice_message_request_air_support", blinkTime = 6, haveTarget = false, forTank = true,
    forHuman = true, showPlace = true, useTargetIfExist=true, icon = "icon_attacking", iconBlinkTime = 6},
  { category = "request", name = "voice_message_request_uav", blinkTime = 6, haveTarget = false, showPlace = true },
  { category = "request", name = "voice_message_help_me", blinkTime = 10, haveTarget = false, showPlace = true,
    forHuman = true, forTank = true },

  { category = "targeting", name = "voice_message_air", blinkTime = 6, haveTarget = false, showPlace = false, showDirection = true , coneAngle = 30, targetTeam = "enemy"},

  { category = HIDDEN_CATEGORY_NAME, name = "voice_message_attention_to_point", blinkTime = 5, haveTarget = false, showPlace = true,
                                    icon = "icon_attention_to_point", iconBlinkTime = 8, iconTarget = "sender", attentionToPoint = true },
  { category = HIDDEN_CATEGORY_NAME, name = "voice_message_designate_target_from_uav", blinkTime = 5, haveTarget = false, showPlace = true, isUavDesignation = true },

  { category = HIDDEN_CATEGORY_NAME, name = "voice_message_teamkill_sorry", blinkTime = 2, haveTarget = false, showPlace = false },
  { category = HIDDEN_CATEGORY_NAME, name = "voice_message_teamkill_forgive", blinkTime = 2, haveTarget = true, showPlace = false },
]

function initVoiceMessageList() {
  for (local i = 0; i < voiceMessageNames.len(); i++) {
    let line = voiceMessageNames[i];
    add_voice_message(line);
  }
}
initVoiceMessageList()

let getCategoryLoc = @(category) loc($"voice_message_category/{category}")

function getFavoriteVoiceMessagesVariants() {
  let result = ["#options/none"];
  local categoryName = "";
  local categoryIndex = 0;
  local indexInCategory = 0;
  foreach (_idx, record in voiceMessageNames) {
    if (record.category == HIDDEN_CATEGORY_NAME)
      continue;
    if (categoryName != record.category) {
      categoryName = record.category;
      categoryIndex++;
      indexInCategory = 0;
    }
    indexInCategory++;

    result.append("".concat(categoryIndex, "-", indexInCategory, ": ",
      format(loc($"{record.name}_0"), loc("voice_message_target_placeholder"))));
  }
  return result;
}

function getVoiceMessageListLine(index, is_category, name, targetName) {
  let scText = []
  if (!isSony) {
    let shortcutNames = [];
    let key = $"ID_VOICE_MESSAGE_{index + 1}" 
    shortcutNames.append(key);

    let shortcuts = getShortcuts(shortcutNames)

    for (local sc = 0; sc < shortcuts.len(); sc++)
      if (shortcuts[sc].len())
        scText.append(getShortcutText({ shortcuts = shortcuts, shortcutId = 0, strip_tags = true, colored = false }))
  }

  return {
    shortcutText = "; ".join(scText, true)
    name = is_category ? getCategoryLoc(name) : format(loc($"{name}_0"), targetName)
  }
}

function getCantUseVoiceMessagesReason(isForSquad) {
  if (!is_multiplayer())
    return loc("ui/unavailable")
  if (!isModeWithTeams(get_game_type()))
    return loc("chat/no_team")
  if (isForSquad && get_game_mode() == GM_SKIRMISH)
    return loc("squad/no_squads_in_custom_battles")
  if (isForSquad && !g_squad_manager.isInSquad())
    return loc("squad/not_a_member")
  return ""
}

function getFastVoiceMessages() {
  let res = []
  for (local i = 0; i < NUM_FAST_VOICE_MESSAGES; i++) {
    let messageIndex = get_option_favorite_voice_message(i)
    let shortcutId = $"ID_FAST_VOICE_MESSAGE_{i + 1}"
    if (messageIndex >= 0 && g_shortcut_type.getShortcutTypeByShortcutId(shortcutId).isAssigned(shortcutId))
      res.append({ shortcutId,
        name = format(loc($"{voiceMessageNames[messageIndex].name}_0"), loc("voice_message_target_placeholder")) })
  }
  return res
}

function guiStartVoicemenu(menu, squad, category) {
  if (isPlayerDedicatedSpectator())
    return false

  closeCurWheelmenu()
  let { useMouseForVoiceMessage, useJoystickMouseForVoiceMessage } = joystickGetCurSettings()
  let isMouseEnabled = useMouseForVoiceMessage || useJoystickMouseForVoiceMessage
  setWheelMenuView(voiceMenuView, {
    sectionId = $"{squad}/{category}"
    title = "".concat(loc(squad ? "hotkeys/ID_SHOW_VOICE_MESSAGE_LIST_SQUAD" : "hotkeys/ID_SHOW_VOICE_MESSAGE_LIST"),
      loc("ui/colon"), category == "" ? "" : getCategoryLoc(category))
    isSquad = squad
    items = menu.map(@(item) item.len() == 0 ? null : { name = item.name, shortcutText = item.shortcutText })
    fastMessages = getFastVoiceMessages()
    canSwitchChannel = (isMouseEnabled || showConsoleButtons.get()) && g_squad_manager.isInSquad(true)
    isMouseEnabled
    isMouseForSelect = useMouseForVoiceMessage
    isShaded = true
  })
  return true
}

let closeCurVoicemenu = @() voiceMenuView.get() == null ? null : setWheelMenuView(voiceMenuView, null)
let quitVoiceMenu = @() voiceMenuView.get() == null ? null : on_voice_message_button(-1)

function showVoiceMessageList(show, category, squad, targetName) {
  if (!show) {
    closeCurVoicemenu()
    return false
  }

  let reason = getCantUseVoiceMessagesReason(squad)
  if (reason != "") {
    chatSystemMessage(reason)
    return false
  }

  let categories = []
  let menu = []
  let heroIsTank = getAircraftByName(get_player_unit_name())?.isTank() ?? false
  let heroIsHuman = getAircraftByName(get_player_unit_name())?.isHuman() ?? false
  local shortcutTable = {}

  foreach (record in voiceMessageNames) {
    if (category == "") { 
      if (isInArray(record.category, categories)
          || record.category == HIDDEN_CATEGORY_NAME)
        continue;

      shortcutTable = getVoiceMessageListLine(menu.len(), true, record.category, targetName);
      shortcutTable.type <- "group"

      categories.append(record.category);
    }
    else {
      if (record.category != category)
        continue;

      let hasUnitTypeCondition = record?.forAircraft != null
        || record?.forTank != null || record?.forHuman != null

      let isTrueUnitType = !hasUnitTypeCondition || (record?.forAircraft && !(heroIsTank || heroIsHuman))
        || (record?.forTank && heroIsTank) || (record?.forHuman && heroIsHuman)

      if (isTrueUnitType && (!(record?.haveTarget ?? false) || targetName != "")) {
        shortcutTable = getVoiceMessageListLine(menu.len(), false, record.name, targetName)
        shortcutTable.type <- "shortcut"
      } else
        shortcutTable = {}
    }
    menu.append(shortcutTable)
  }

  
  if (category == "") { 
    for (local i = 0; i < NUM_FAVORITE_VOICE_MESSAGES; i++) {
      if (menu.len() == (LIMIT_SHOW_VOICE_MESSAGE_PETALS))
        break

      let messageIndex = get_option_favorite_voice_message(i)
      let record = voiceMessageNames?[messageIndex]
      if (!record)
        continue

      if (
          ((record?.haveTarget ?? false) && targetName == "")
          || ((record?.forAircraft ?? false) && (heroIsTank || heroIsHuman))
          || ((record?.forTank ?? false) && !heroIsTank)
          || ((record?.forHuman ?? false) && !heroIsHuman)
         ) {
        menu.append({})
        continue
      }
      shortcutTable = getVoiceMessageListLine(menu.len(), false, record.name, targetName);
      shortcutTable.type <- "favorite"
      menu.append(shortcutTable)
    }
  }

  if (!menu.len())
    return false

  return guiStartVoicemenu(menu, squad, category)
}

registerRespondent("showVoiceMessageListNative", showVoiceMessageList)
eventbus_subscribe("voiceMenuApply", @(evt) voiceMenuView.get() == null ? null : on_voice_message_button(evt.index))
eventbus_subscribe("voiceMenuSwitchChannel", @(_) switch_voice_message_list_in_squad())
addListenersWithoutEnv({
  HudEventManagerReset = @(_) g_hud_event_manager.subscribe("LocalPlayerDead", @(_) quitVoiceMenu())
  HudTypeSwitched = @(_) quitVoiceMenu()
})
isInBattleState.subscribe(@(v) v ? null : closeCurVoicemenu())

let removeFavoriteVoiceMessage = @(index) set_option_favorite_voice_message(index, -1)

function resetFastVoiceMessages() {
  for (local i = 0; i < NUM_FAST_VOICE_MESSAGES; i++)
    removeFavoriteVoiceMessage(i)
}

function isVoiceMessagesMuted(name) {
  return localDevoice.isMuted(name, localDevoice.DEVOICE_RADIO)
    || isPlayerNickInContacts(name, EPL_BLOCKLIST)
}

registerRespondent("isVoiceMessagesMutedNative", isVoiceMessagesMuted)

return freeze({
  getFavoriteVoiceMessagesVariants = getFavoriteVoiceMessagesVariants
  getCantUseVoiceMessagesReason = getCantUseVoiceMessagesReason
  resetFastVoiceMessages = resetFastVoiceMessages
  closeCurVoicemenu
  quitVoiceMenu
})