import "%scripts/customization/contentPreset.nut" as contentPreset
import "DataBlock" as DataBlock
from "%scripts/missions/missionsStates.nut" import currentCampaignId, currentCampaignMission, set_mission_for_takeoff, set_mission_settings, get_mission_settings, is_user_mission, isCustomMissionFlight
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/weaponry/weaponryDescription.nut" import getWeaponNameText
from "%scripts/matchingRooms/matchingGameModesUtils.nut" import isGameModeCoop
from "%scripts/missions/missionsText.nut" import loc_current_mission_desc, getWeatherLocName, locCurrentMissionName, getMissionTimeText
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/onlineInfo/clustersManagement.nut" import getClustersList
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom, getSessionLobbyMaxMembersCount
from "%scripts/options/optionsExt.nut" import get_option, set_option, registerOption, getOptionsRows
from "%scripts/dargScreenBridge.nut" import mkRowView, mkOptionItem
from "%appGlobals/options/briefingScreenState.nut" import briefingScreen, briefingItems, getBriefingItem,
  setBriefingItem, resetBriefingScreen, restartBriefingId
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv, broadcastEvent
from "eventbus" import eventbus_subscribe
from "%scripts/weaponry/unitForWeapons.nut" import unitNameForWeapons
from "%scripts/missions/missionsUtils.nut" import isMissionForUnitType, isSkirmishWithKillStreaks
from "%scripts/options/options.nut" import getOptionsMode
from "%scripts/missions/missionsUtilsModule.nut" import getUrlOrFileMissionMetaInfo
from "%appGlobals/ranks_common_shared.nut" import getMaxEconomicRank
from "%sqstd/datablock.nut" import fillBlock
from "%scripts/clientState/saveProfile.nut" import saveProfile
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "string" import format
from "dagor.random" import rnd
from "guiOptions" import setGuiOptionsMode, set_gui_option
from "mission" import is_benchmark_game_mode, get_game_mode, get_game_type
from "guiMission" import get_meta_mission_info_by_gm_and_name, select_mission, select_mission_full, quit_to_debriefing
from "dynamicMission" import dynamicSetTakeoffMode
from "blkGetters" import get_current_mission_info
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import add_last_played, map_to_location
from "%globalScripts/unitTypeConsts.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/options/optionsExtNames.nut" import *
from "%scripts/gameModes/gameModeConsts.nut" import MAX_PLAYERS_VERSUS

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

function getMissionTypesFromMetaMissionInfo(metaInfo) {
  let types = [];
  let missionTypes = metaInfo.getBlockByName("missionType")
  if (missionTypes) {
    foreach (key, val in missionTypes)
      if (val)
        types.append(key)
  }
  return types
}

function getBriefingOptions(gm, gt, missionBlk) {
  let optionItems = []
  if (is_benchmark_game_mode() || isCustomMissionFlight.get())
    return optionItems

  if (getMissionTypesFromMetaMissionInfo(missionBlk).len())
    optionItems.append([USEROPT_MISSION_NAME_POSTFIX, "spinner"])

  if (gm != GM_DYNAMIC && missionBlk.getBool("openDiffLevels", true))
    optionItems.append([USEROPT_DIFFICULTY, "spinner"])

  if (gm == GM_TRAINING)
    return optionItems;

  if (!missionBlk.paramExists("environment") || (gm == GM_TEAMBATTLE) || (gm == GM_DOMINATION) || (gm == GM_SKIRMISH))
    optionItems.append([USEROPT_TIME, "spinner"])
  if (!missionBlk.paramExists("weather") || (gm == GM_TEAMBATTLE) || (gm == GM_DOMINATION) || (gm == GM_SKIRMISH))
    optionItems.append([USEROPT_CLIME, "spinner"])

  if (!missionBlk.paramExists("isLimitedFuel"))
    optionItems.append([USEROPT_LIMITED_FUEL, "spinner"])

  if (!missionBlk.paramExists("isLimitedAmmo"))
    optionItems.append([USEROPT_LIMITED_AMMO, "spinner"])

  if (missionBlk.getBool("optionalTakeOff", false))
    optionItems.append([USEROPT_OPTIONAL_TAKEOFF, "spinner"])

  if (missionBlk.paramExists("disableAirfields"))
    optionItems.append([USEROPT_DISABLE_AIRFIELDS, "spinner"])

  if (missionBlk?.isCustomVisualFilterAllowed != false && gm == GM_SKIRMISH
      && (hasFeature("EnableLiveSkins") || hasFeature("EnableLiveDecals"))
      && contentPreset.getContentPresets().len() > 0)
    optionItems.append([USEROPT_CONTENT_ALLOWED_PRESET, "combobox"])

  if (gm == GM_DYNAMIC) {
    if (missionBlk.paramExists("takeoff_mode")) {
        set_mission_for_takeoff(missionBlk?.name)
        optionItems.append([USEROPT_TAKEOFF_MODE, "spinner"])
    }


  }

  if (gt & GT_RACE) {
    optionItems.append([USEROPT_RACE_LAPS, "spinner"])
    optionItems.append([USEROPT_RACE_WINNERS, "spinner"])
    optionItems.append([USEROPT_RACE_CAN_SHOOT, "spinner"])
  }

  if (gt & GT_VERSUS) {
    if (!missionBlk.paramExists("timeLimit") || gm == GM_SKIRMISH)
      optionItems.append([USEROPT_TIME_LIMIT, "spinner"])


    if (missionBlk?.forceNoRespawnsByMission != true) 
      optionItems.append([USEROPT_VERSUS_RESPAWN, "spinner"])

    if (missionBlk.paramExists("killLimit") && !(gt & GT_RACE))
      optionItems.append([USEROPT_KILL_LIMIT, "spinner"])
  }

  if (gm == GM_TOURNAMENT) {
    missionBlk.setBool("gt_mp_solo", false)
    missionBlk.setBool("allowJIP", false)
    missionBlk.setBool("isPrivate", false)
    missionBlk.setBool("isBotsAllowed", false)
    missionBlk.setInt("minPlayers", 0)
    missionBlk.setInt("maxPlayers", 0)
  }
  else if (gm == GM_DOMINATION || gm == GM_SKIRMISH) {
    if (gm == GM_SKIRMISH) {
      optionItems.append([USEROPT_MISSION_COUNTRIES_TYPE, "spinner"])
      optionItems.append([USEROPT_BIT_COUNTRIES_TEAM_A, "multiselect"])
      optionItems.append([USEROPT_BIT_COUNTRIES_TEAM_B, "multiselect"])

      if (isSkirmishWithKillStreaks(missionBlk))
        optionItems.append([USEROPT_USE_KILLSTREAKS, "spinner"])

      optionItems.append([USEROPT_BIT_UNIT_TYPES, "multiselect"])
      optionItems.append([USEROPT_BR_MIN, "spinner"])
      optionItems.append([USEROPT_BR_MAX, "spinner"])
    }

    let canUseBots = !(gt & GT_RACE)
    let isBotsAllowed = missionBlk?.isBotsAllowed
    if (canUseBots && isBotsAllowed == null) {
      optionItems.append([USEROPT_IS_BOTS_ALLOWED, "spinner"])
    }
    if (canUseBots && isBotsAllowed != false
        && isMissionForUnitType(missionBlk, ES_UNIT_TYPE_TANK)) {
      optionItems.append([USEROPT_USE_TANK_BOTS, "spinner"])
      optionItems.append([USEROPT_SPAWN_AI_TANK_ON_TANK_MAPS, "spinner"])
    }
    if (canUseBots && isBotsAllowed != false && hasFeature("ShipBotsOption") &&
      isMissionForUnitType(missionBlk, ES_UNIT_TYPE_SHIP))
      optionItems.append([USEROPT_USE_SHIP_BOTS, "spinner"])

    optionItems.append([USEROPT_KEEP_DEAD, "spinner"])

    if (!isInSessionRoom.get())
      optionItems.append([USEROPT_MAX_PLAYERS, "spinner"])

    if (gm == GM_SKIRMISH) {
      if (gt & GT_RACE)
        missionBlk.setBool("allowJIP", false)
      else
        optionItems.append([USEROPT_ALLOW_JIP, "spinner"])
    }

    optionItems.append([USEROPT_ALLOW_EMPTY_TEAMS, "spinner"])
  }

  if (gm == GM_SKIRMISH || (g_squad_manager.isInSquad() && isGameModeCoop(gm)))
    optionItems.append([USEROPT_CLUSTERS, "spinner"])

  if ((gt & GT_SP_USE_SKIN) && !(gt & GT_VERSUS)) {
    let aircraft = missionBlk.getStr("player_class", "")
    unitNameForWeapons.set(aircraft)
    optionItems.append([USEROPT_SKIN, "spinner"])
  }

  if (gm == GM_SKIRMISH && hasFeature("LiveBroadcast"))
    optionItems.append([USEROPT_DEDICATED_REPLAY, "spinner"])

  if (gm == GM_SKIRMISH)
   optionItems.append([USEROPT_ALLOW_WEB_UI, "spinner"])

  if (gm == GM_SKIRMISH)
   optionItems.append([USEROPT_HAS_TEAM_DESIGNATION, "spinner"])

  if (gm == GM_SKIRMISH)
    optionItems.append([USEROPT_SESSION_PASSWORD, "editbox"])

  return optionItems
}

function get_mission_desc_text(missionBlk) {
  local descrAdd = ""

  let sm_location = missionBlk.getStr("locationName",
                            map_to_location(missionBlk.getStr("level", "")))
  if (sm_location != "")
    descrAdd = "".concat(descrAdd, loc("options/location"), loc("ui/colon"), loc($"location/{sm_location}"))

  let sm_time = missionBlk.getStr("time", missionBlk.getStr("environment", ""))
  if (sm_time != "")
    descrAdd = "".concat(descrAdd, (descrAdd != "" ? "; " : ""), getMissionTimeText(sm_time))

  let sm_weather = missionBlk.getStr("weather", "")
  if (sm_weather != "")
    descrAdd = "".concat(descrAdd, (descrAdd != "" ? "; " : ""), getWeatherLocName(sm_weather))

  let aircraft = missionBlk.getStr("player_class", "")
  if (aircraft != "") {
    let sm_aircraft = "".concat(loc("options/aircraft"), loc("ui/colon"), getUnitName(aircraft), "; ",
      getWeaponNameText(aircraft, null, missionBlk.getStr("player_weapons", ""), ", "))

    descrAdd = $"{descrAdd}\n{sm_aircraft}"
  }

  if (missionBlk.getStr("recommendedPlayers", "") != "")
    descrAdd = "".concat(
      descrAdd,
      "\n",
      format(loc("players_recommended"), missionBlk.getStr("recommendedPlayers", "1-4")),
      "\n"
    )

  return descrAdd
}

function applyMissionOptions(optionsHandler, misBlk, readControl = null) {
  if (!optionsHandler.isValid())
    return
  let getControlValue = readControl ?? @(id) optionsHandler.getObj(id)?.getValue()

  let gm = get_game_mode()
  let gt = get_game_type()
  local value = ""

  if (!misBlk) {
    misBlk = DataBlock()
    get_current_mission_info(misBlk)
  }

  if (gm == GM_DYNAMIC) {
    let cms = get_mission_settings()
    let mfull = cms.dynlist[cms.currentMissionIdx]
    set_mission_settings("missionFull", mfull)
    misBlk.setFrom(mfull.mission_settings.mission);
    misBlk.setInt("currentMissionIdx", cms.currentMissionIdx);
    misBlk.setInt("takeoffMode", cms.takeoffMode);
  }

  misBlk.setInt("_gameMode", gm)

  if (!("loc_name" in misBlk))
    misBlk.setStr("loc_name", "")

  set_gui_option(USEROPT_NUM_ATTEMPTS, -1)

  if (gm == GM_DYNAMIC) {
    misBlk.setStr("difficulty", get_option(USEROPT_DIFFICULTY).values[get_mission_settings().diff])
  }
  else if (getControlValue("difficulty") != null) {
    set_mission_settings("diff", getControlValue("difficulty"))
    misBlk.setStr("difficulty", get_option(USEROPT_DIFFICULTY).values[get_mission_settings().diff])
  }
  else
    set_mission_settings("diff", 0)

  value = optionsHandler.getOptValue(USEROPT_LIMITED_FUEL, false)
  if (value != null) {
    set_mission_settings("isLimitedFuel", value)
    misBlk.setBool("isLimitedFuel", get_mission_settings().isLimitedFuel)
  }

  value = optionsHandler.getOptValue(USEROPT_LIMITED_AMMO, false)
  if (value != null) {
    set_mission_settings("isLimitedAmmo", value)
    misBlk.setBool("isLimitedAmmo", get_mission_settings().isLimitedAmmo)
  }

  value = optionsHandler.getOptValue(USEROPT_OPTIONAL_TAKEOFF, false)
  if (value != null)
    misBlk.setBool("takeOffOnStart", value && misBlk.getBool("isOptionalTakeOff", false))

  value = optionsHandler.getOptValue(USEROPT_DISABLE_AIRFIELDS, false)
  if (value != null)
    misBlk.setBool("disableAirfields", value)

  value = optionsHandler.getOptValue(USEROPT_SPAWN_AI_TANK_ON_TANK_MAPS, false)
  if (value != null)
    misBlk.setBool("spawnAiTankOnTankMaps", value)

  value = optionsHandler.getOptValue(USEROPT_SKIN, false)
  if (value != null && (gt & GT_DYNAMIC)) {
    let ar = get_mission_settings().missionFull.units.getAllByName("armada");
    for (local i = 0; i < ar.len(); i++) {
      if (ar[i].name.indexof("#player.") != null)
        ar[i].props.skin = value;
    }
  }

  set_mission_settings("coop", get_mission_settings().coop && g_squad_manager.isNotAloneOnline())
  misBlk.setBool("gt_cooperative", get_mission_settings().coop)
  misBlk.setBool("gt_versus", (gt & GT_VERSUS))

  if (get_mission_settings().coop) {
    set_mission_settings("players", 4)
    misBlk.setInt("_players", 4)
    misBlk.setInt("maxPlayers", 4)
    misBlk.setBool("gt_use_lb", gm == GM_EVENT)
    misBlk.setBool("gt_use_replay", true)
    misBlk.setBool("gt_use_stats", true)
    misBlk.setBool("gt_sp_restart", false)
    misBlk.setBool("isBotsAllowed", true)
    misBlk.setBool("autoBalance", false)
  }
  if (gt & GT_VERSUS) {
    misBlk.setBool("gt_use_lb", true)
    misBlk.setBool("gt_use_replay", true)
    misBlk.setBool("gt_use_stats", true)
    misBlk.setBool("gt_sp_restart", false)
  }

  value = optionsHandler.getOptValue(USEROPT_TIME_LIMIT, false)
  if (value != null)
    misBlk.setInt("timeLimit", value)

  value = optionsHandler.getOptValue(USEROPT_KILL_LIMIT, false)
  if (value != null)
    misBlk.setInt("killLimit", value)

  value = optionsHandler.getOptValue(USEROPT_ROUNDS, false)
  if (value != null) {
    misBlk.setInt("rounds", value)
    set_mission_settings("rounds", value)
  }

  value = optionsHandler.getOptValue(USEROPT_VERSUS_RESPAWN, false)
  if (value != null) {
    misBlk.setInt("maxRespawns", value)
    set_mission_settings("maxRespawns", value)
  }

  if (gm == GM_SKIRMISH) {
    value = optionsHandler.getOptValue(USEROPT_ALLOW_JIP, false)
    if (value != null) {
      misBlk.setBool("allowJIP", value)
      set_mission_settings("allowJIP", value)
    }

    if (isSkirmishWithKillStreaks(misBlk)) {
      value = optionsHandler.getOptValue(USEROPT_USE_KILLSTREAKS, false)
      misBlk.setBool("useKillStreaks", value)
    }
  }
  misBlk.allowEmptyTeams = optionsHandler.getOptValue(USEROPT_ALLOW_EMPTY_TEAMS, false)

  local isBotsAllowed = optionsHandler.getOptValue(USEROPT_IS_BOTS_ALLOWED, false)
  if (value == null)
    if (misBlk.paramExists("isBotsAllowed"))
      isBotsAllowed = misBlk.isBotsAllowed
    else
      isBotsAllowed = (gm == GM_DOMINATION || gm == GM_SKIRMISH)
                      && !(gt & GT_RACE)
                      && optionsHandler.getOptValue(USEROPT_IS_BOTS_ALLOWED)

  misBlk.setBool("isBotsAllowed", isBotsAllowed)
  set_mission_settings("isBotsAllowed", isBotsAllowed)

  if (isBotsAllowed)
    misBlk.useTankBots = optionsHandler.getOptValue(USEROPT_USE_TANK_BOTS, false)

  if (isBotsAllowed)
    misBlk.useShipBots = optionsHandler.getOptValue(USEROPT_USE_SHIP_BOTS, false)

  misBlk.keepDead = optionsHandler.getOptValue(USEROPT_KEEP_DEAD, true)

  if (gm == GM_SKIRMISH) {
    value = hasFeature("LiveBroadcast") ? optionsHandler.getOptValue(USEROPT_DEDICATED_REPLAY) : false
    misBlk.setBool("dedicatedReplay", value)
    set_mission_settings("dedicatedReplay", value)
  }

  if (gm == GM_SKIRMISH) {
    misBlk.setInt("allowWebUi", optionsHandler.getOptValue(USEROPT_ALLOW_WEB_UI, -1))
    set_mission_settings("allowWebUi", optionsHandler.getOptValue(USEROPT_ALLOW_WEB_UI, -1))
  }

  if (gm == GM_SKIRMISH) {
    misBlk.setBool("hasTeamDesignation", optionsHandler.getOptValue(USEROPT_HAS_TEAM_DESIGNATION, false))
    set_mission_settings("hasTeamDesignation", optionsHandler.getOptValue(USEROPT_HAS_TEAM_DESIGNATION, false))
  }

  if (!("url" in misBlk))
    misBlk.setStr("url", "") 

  set_mission_settings("missionURL", misBlk.url)
  set_mission_settings("sessionPassword", get_option(USEROPT_SESSION_PASSWORD).value)

  if (misBlk.paramExists("autoBalance")) {
    set_mission_settings("autoBalance", misBlk.getBool("autoBalance", true))
  }

  value = optionsHandler.getOptValue(USEROPT_MIN_PLAYERS, false)
  if (value != null)
    misBlk.setInt("minPlayers", value)

  value = optionsHandler.getOptValue(USEROPT_MAX_PLAYERS, false)
  if (value != null) {
    misBlk.setInt("maxPlayers", value)
    set_mission_settings("players", value)
    misBlk.setInt("_players", value)
  }
  else if (gt & GT_VERSUS) {
    if (isInSessionRoom.get()) {
      misBlk.setInt("maxPlayers", getSessionLobbyMaxMembersCount())
      set_mission_settings("players", getSessionLobbyMaxMembersCount())
    }
    else {
      set_mission_settings("players", MAX_PLAYERS_VERSUS)
      misBlk.setInt("_players", MAX_PLAYERS_VERSUS)
    }
  }

  value = optionsHandler.getOptValue(USEROPT_CLUSTERS, false)
  if (value != null)
    set_mission_settings("cluster", value == "auto"
      ? getClustersList().filter(@(info) info.isDefault)[0].name
      : value)
  value = optionsHandler.getOptValue(USEROPT_FRIENDS_ONLY, false)
  if (value != null) {
    misBlk.setBool("isPrivate", value)
    set_mission_settings("friendOnly", value)
    misBlk.setBool("allowJIP", !value)
    set_mission_settings("allowJIP", !value)
  }
  else if (gm == GM_DYNAMIC) {
    misBlk.setBool("isPrivate", get_mission_settings().friendOnly)
    misBlk.setBool("allowJIP", ! get_mission_settings().friendOnly)
    misBlk.setBool("isBotsAllowed", true)
    misBlk.setBool("autoBalance", false)
  }
  else if ((gm == GM_SINGLE_MISSION) && (getControlValue("coop_mode") != null)) {
    misBlk.setBool("isPrivate", get_mission_settings().friendOnly)
    misBlk.setBool("allowJIP", ! get_mission_settings().friendOnly)
  }
  else if ((gm != GM_DYNAMIC) && !isInSessionRoom.get())
    set_mission_settings("friendOnly", false)

  value = optionsHandler.getOptValue(USEROPT_TIME, false)
  if (value != null)
    misBlk.setStr("environment", value)

  value = optionsHandler.getOptValue(USEROPT_CLIME, false)
  if (value != null)
    misBlk.setStr("weather", value)

  value = optionsHandler.getOptValue(USEROPT_MISSION_COUNTRIES_TYPE, false)
  if (value != null)
    set_mission_settings("countriesType", value)

  foreach (opt in [USEROPT_BIT_COUNTRIES_TEAM_A, USEROPT_BIT_COUNTRIES_TEAM_B]) {
    let option = get_option(opt)
    let mask = getControlValue(option.id)
    if (mask != null)
      set_mission_settings($"{option.sideTag}_bitmask", mask)
  }

  value = optionsHandler.getOptValue(USEROPT_BIT_UNIT_TYPES, false)
  let option = get_option(USEROPT_BIT_UNIT_TYPES)
  if (value != null && value != option.availableUnitTypesMask)
    set_mission_settings("userAllowedUnitTypesMask", value)

  let mrankMin = optionsHandler.getOptValue(USEROPT_BR_MIN, 0)
  let mrankMax = optionsHandler.getOptValue(USEROPT_BR_MAX, 0)
  fillBlock("ranks", misBlk, { min = mrankMin, max = mrankMax })
  if (mrankMin > 0 || mrankMax < getMaxEconomicRank()) {
    set_mission_settings("mrankMin", mrankMin)
    set_mission_settings("mrankMax", mrankMax)
  }

  value = optionsHandler.getOptValue(USEROPT_CONTENT_ALLOWED_PRESET, false)
  if (value != null)
    misBlk.setStr("allowedTagsPreset", value)

  if (gt & GT_RACE) {
    misBlk.raceLaps = optionsHandler.getOptValue(USEROPT_RACE_LAPS)
    misBlk.raceWinners = optionsHandler.getOptValue(USEROPT_RACE_WINNERS)
    misBlk.raceForceCannotShoot = !optionsHandler.getOptValue(USEROPT_RACE_CAN_SHOOT)
  }

  misBlk.setInt("_gameMode", gm)
  if (isInSessionRoom.get()) {
    misBlk.setBool("isPrivate", get_mission_settings().friendOnly)
    misBlk.setBool("allowJIP", get_mission_settings().allowJIP)
  }

  if (gm == GM_DYNAMIC || gm == GM_BUILDER)
    if (misBlk.getStr("restoreType", "attempts") == "tactical control")
      misBlk.setStr("restoreType", "attempts");

  set_mission_settings("time", misBlk.getStr("environment", ""))
  set_mission_settings("weather", misBlk.getStr("weather", ""))
  set_mission_settings("isLimitedFuel", misBlk.getBool("isLimitedFuel", false))
  set_mission_settings("isLimitedAmmo", misBlk.getBool("isLimitedAmmo", false))
  set_mission_settings("takeoffMode", optionsHandler.getOptValue(USEROPT_TAKEOFF_MODE, true))

  set_mission_settings("mission", misBlk)

  if (gm == GM_DYNAMIC) {
    set_mission_settings("missionFull", get_mission_settings().dynlist[get_mission_settings().currentMissionIdx])

    let mode = get_mission_settings().takeoffMode;
    dynamicSetTakeoffMode(get_mission_settings().missionFull, mode, mode)
  }

  if (gm == GM_SKIRMISH || gm == GM_CAMPAIGN || gm == GM_SINGLE_MISSION)
    if (misBlk?.name && misBlk?.chapter)
      add_last_played(misBlk.chapter, misBlk.name, gm, false)
    else if (misBlk?.url)
      add_last_played("url", misBlk.url, gm, false)

  if (gm == GM_DYNAMIC)
    select_mission_full(misBlk, get_mission_settings().missionFull);
  else
    select_mission(misBlk, false)
}

function initRestartBriefing() {
  resetBriefingScreen()
  let gm = get_game_mode()
  setGuiOptionsMode(getOptionsMode(gm))

  let missionName = currentCampaignMission.get()
  if (currentCampaignId.get() == null || missionName == null)
    return null

  let baseMissionBlk = get_meta_mission_info_by_gm_and_name(gm, missionName)
  if (baseMissionBlk == null)
    return null

  let missionBlk = DataBlock()
  missionBlk.setFrom(baseMissionBlk)

  if (gm != GM_SINGLE_MISSION || !missionBlk.getBool("gt_cooperative", false) || is_user_mission(missionBlk))
    set_mission_settings("coop", false)

  missionBlk.setBool("gt_cooperative", get_mission_settings().coop)
  missionBlk.setInt("_gameMode", gm)
  if (gm == GM_DYNAMIC && missionBlk.getStr("restoreType", "attempts") == "tactical control")
    missionBlk.setStr("restoreType", "attempts")

  missionBlk.setBool("isLimitedFuel", get_mission_settings().isLimitedFuel)
  missionBlk.setBool("isLimitedAmmo", get_mission_settings().isLimitedAmmo)

  select_mission(missionBlk, false);

  let gt = get_game_type(); 

  log(format("[BRIEFING] mode %d, type %d, mission %s", gm, gt, missionName))

  local desc = loc_current_mission_desc()
  let aircraft = missionBlk.getStr("player_class", "")
  unitNameForWeapons.set(aircraft)

  set_mission_settings("name", missionName)
  set_mission_settings("postfix", null)
  set_mission_settings("aircraft", aircraft)
  set_mission_settings("weapon", missionBlk.getStr("player_weapons", ""))
  set_mission_settings("players", 4)

  let descrAdd = get_mission_desc_text(missionBlk)
  if (descrAdd != "")
    desc = "".concat(desc, (desc.len() ? "\n\n" : ""), descrAdd)

  let rows = getOptionsRows(getBriefingOptions(gm, gt, missionBlk))
  let items = {}
  foreach (option in rows)
    items[option.id] <- mkOptionItem(option)
  briefingItems.set(items)
  briefingScreen.set({ title = locCurrentMissionName(), desc, rows = rows.map(mkRowView) })
  return { missionBlk, rows }
}

const RESTART_EVENT = "gui_start_briefing_restart"
let flightMenuStartParams = freeze({ handlerName = "BattleBase", params = { holderRoute = "flightMenu" } })
local restartBriefing = null
local lastRestartBriefingId = 0

function closeRestartBriefing(_ = null) {
  let active = restartBriefing
  if (active == null)
    return
  restartBriefing = null
  restartBriefingId.set(null)
  if (handlersManager.getActiveBaseHandler() == active.owner
      && handlersManager.getLastBaseHandlerStartParams()?.eventbusName == RESTART_EVENT)
    handlersManager.setLastBaseHandlerStartParams(active.back)
}

let getBriefingValue = @(id) getBriefingItem(id)?.value
function getBriefingOptionValue(optType, useDefault = true) {
  let option = get_option(optType)
  let selected = getBriefingValue(option.id)
  if (selected == null && !useDefault)
    return null
  let value = selected ?? option.value
  return option.controlType == optionControlType.LIST ? option.values[value] : value
}

function openRestartBriefing(owner, onApply) {
  if (restartBriefing != null)
    return
  broadcastEvent("CloseBattleDargModals")
  let savedStart = handlersManager.getLastBaseHandlerStartParams()
  let back = savedStart?.params.holderRoute == "flightMenu" ? savedStart : flightMenuStartParams
  restartBriefing = {
    owner
    back
    onApply
    mission = initRestartBriefing()
    getOptValue = getBriefingOptionValue
    isValid = @() restartBriefing == this && this.owner == handlersManager.getActiveBaseHandler()
  }
  if (restartBriefing.mission == null)
    setBriefingItem("btn_select", "shown", false)
  handlersManager.setLastBaseHandlerStartParams({ eventbusName = RESTART_EVENT })
  restartBriefingId.set(++lastRestartBriefingId)
}

addListenersWithoutEnv({
  CloseBattleDargModals = closeRestartBriefing
  GuiSceneCleared = closeRestartBriefing
})

eventbus_subscribe("restartBriefing.action", function(p) {
  let active = restartBriefing
  if (active == null || restartBriefingId.get() != p?.restartId
      || !active.isValid() || !active.owner.isSceneActiveNoModals())
    return
  if (p.action == "back")
    closeRestartBriefing()
  else if (p.action == "quit") {
    closeRestartBriefing()
    quit_to_debriefing()
  }
  else if (p.action == "changeValue" && getBriefingItem(p.id) != null)
    setBriefingItem(p.id, "value", p.value)
  else if (p.action == "apply" && active.mission != null) {
    applyMissionOptions(active, active.mission.missionBlk, getBriefingValue)
    foreach (option in active.mission.rows)
      set_option(option.type, getBriefingValue(option.id), option)
    saveProfile()
    active.onApply(active)
  }
})

function fillUseroptNamePostfix(_optionId, descr, _context) {
  descr.id = "mission_name_postfix"
  descr.items = []
  descr.values = []
  local index = 0
  let currentCampMission = currentCampaignMission.get()
  if (currentCampMission != null) {
    let metaInfo = getUrlOrFileMissionMetaInfo(currentCampMission)
    let values = getMissionTypesFromMetaMissionInfo(metaInfo)
    for (index = 0; index < values.len(); index++) {
      descr.items.append($"#options/{values[index]}")
      descr.values.append(values[index])
    }
  }
  descr.items.append("#options/random")
  descr.values.append("")
}

function setUseroptUseroptNamePostfix(value, descr, optionId) {
  let currentCampMission = currentCampaignMission.get()
  if (currentCampMission != null) {
    let metaInfo = getUrlOrFileMissionMetaInfo(currentCampMission)
    let values = getMissionTypesFromMetaMissionInfo(metaInfo)
    if (values.len() > 0) {
      let optValue = descr.values[value]
      if (optValue.len())
        set_mission_settings("postfix", optValue)
      else
        set_mission_settings("postfix", values[rnd() % values.len()])
      set_gui_option(optionId, optValue)
    }
  }
}

registerOption(USEROPT_MISSION_NAME_POSTFIX, fillUseroptNamePostfix, setUseroptUseroptNamePostfix)

return freeze({
  openRestartBriefing
  getBriefingOptions
  applyMissionOptions
})
