



import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/events/eventsManager.nut" import events
from "%scripts/events/eventTeamsInfo.nut" import getAlowedCrafts, getForbiddenCrafts, getRequiredCrafts
from "%scripts/slotbar/slotbarOverride.nut" import isSlotbarOverrided
from "%scripts/teams.nut" import g_team
from "%scripts/options/optionsExtNames.nut" import USEROPT_TIME_LIMIT, USEROPT_LIMITED_FUEL, USEROPT_LIMITED_AMMO, USEROPT_VERSUS_RESPAWN, USEROPT_IS_BOTS_ALLOWED, USEROPT_ALLOW_EMPTY_TEAMS, USEROPT_CLUSTERS
  , USEROPT_DISABLE_AIRFIELDS, USEROPT_SPAWN_AI_TANK_ON_TANK_MAPS, USEROPT_CONTENT_ALLOWED_PRESET
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom, isInSessionLobbyEventRoom, getSessionLobbyGameType, isUserMission, isUrlMissionByRoom
from "%scripts/missions/missionsText.nut" import getMissionTimeText, getWeatherLocName
from "%scripts/matchingRooms/matchingGameModesUtils.nut" import getCustomDifficultyOptions
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getSessionLobbyMissionNameText, getSessionLobbyTimeLimit, getRoomRequiredCrafts, getRoomMGameMode, getRoomTeamsCountries
  , getRoomTeamData
from "%scripts/missions/missionsUtilsModule.nut" import getSessionLobbyMissionName
from "%scripts/options/optionsExt.nut" import get_option
from "guiOptions" import get_cd_preset, set_cd_preset
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/difficultyConsts.nut" import *
from "%scripts/teamsConsts.nut" import Team
from "%appGlobals/missions/respawnCountModes.nut" import RESPAWN_COUNT_MODE

let unitTypes = require("%scripts/unit/unitTypesList.nut")

function mkRow(id, title, value) {
  if (u.isBool(value))
    value = loc("options/{0}".subst(value ? "yes" : "no"))
  return { id, title, value = u.isEmpty(value) ? null : value.tostring() }
}

function mkOptionRow(id, optionId, value) {
  let option = get_option(optionId)
  return mkRow(id, "".concat(option.getTitle(), loc("ui/colon")), option.getValueLocText(value))
}

function getCustomDifficultyTooltipText(custDifficulty) {
  let wasDiff = get_cd_preset(DIFFICULTY_CUSTOM)
  set_cd_preset(custDifficulty)

  local text = ""
  let options = getCustomDifficultyOptions()
  foreach (o in options) {
    let opt = get_option(o[0])
    let valueText = opt.items ?
      loc(opt.items[opt.value]) :
      loc(opt.value ? "options/yes" : "options/no")
    text = "".concat(text, (text != "") ? "\n" : "", loc($"options/{opt.id}"), loc("ui/colon"), colorize("userlogColoredText", valueText))
  }

  set_cd_preset(wasDiff)
  return text
}

function getRuleBrText(rule) {
  return loc("ui/parentheses", { text = events.generateEventRule({ mranks = rule?.mranks }, true) })
}

function getRuleSummaryIcon(rule) {
  if ("class" not in rule || "name" in rule || "type" in rule || "ranks" in rule)
    return null
  let { fontIcon } = unitTypes.getByName(rule["class"], false)
  return fontIcon != "" ? fontIcon : null
}

function appendRulesRow(rows, locId, rules) {
  let rulesText = events.getRulesText(rules, ", ")
  if (rulesText != "")
    rows.append({ icon = null, text = " ".concat(loc(locId), rulesText) })
}

function getTeamVehiclesView(team, teamData) {
  let rows = []
  foreach (rule in getAlowedCrafts(teamData)) {
    let icon = getRuleSummaryIcon(rule)
    rows.append({
      icon
      text = icon != null ? getRuleBrText(rule) : events.generateEventRule(rule, true)
    })
  }
  appendRulesRow(rows, "events/forbidden_crafts", getForbiddenCrafts(teamData))
  appendRulesRow(rows, "events/required_crafts", getRequiredCrafts(teamData))
  if (rows.len() == 0)
    rows.append({ icon = null, text = loc("events/all_units_allowed") })

  return {
    teamId = team.id
    teamName = team.getShortName()
    rows
  }
}

function getVehicles(sessionInfo) {
  let res = []
  foreach (team in [g_team.A, g_team.B]) {
    let teamData = getRoomTeamData(team.code, sessionInfo)
    if (events.isTeamDataPlayable(teamData))
      res.append(getTeamVehiclesView(team, teamData))
  }
  return res
}

function getMapNameRow(sessionInfo) {
  if (isUserMission(sessionInfo))
    return mkRow("session_mapName", "".concat(loc("options/mp_user_mission"), loc("ui/colon")), sessionInfo?.userMissionName)
  let titleText = isUrlMissionByRoom(sessionInfo) ? loc("urlMissions/sessionInfoHeader") : loc("options/mp_mission")
  return mkRow("session_mapName", "".concat(titleText, loc("ui/colon")), getSessionLobbyMissionNameText(sessionInfo))
}

function getDifficultyRow(missionInfo) {
  let diff = missionInfo?.difficulty
  let custDiff = diff == "custom" ? missionInfo?.custDifficulty : null
  return mkRow("session_difficulty", "".concat(loc("multiplayer/difficultyShort"), loc("ui/colon")), loc($"options/{diff}"))
    .__update({ tooltip = custDiff ? getCustomDifficultyTooltipText(custDiff) : "" })
}

function getSessionInfoData(sessionInfo) {
  let gt = getSessionLobbyGameType(sessionInfo)
  let isRace = (gt & GT_RACE) != 0
  let missionInfo = ("mission" in sessionInfo) ? sessionInfo.mission : {}
  let isEventRoom = isInSessionRoom.get() && isInSessionLobbyEventRoom.get()
  let teams = getRoomTeamsCountries(sessionInfo)
  let isEqual = teams.len() == 1 || u.isEqual(teams[0], teams[1])
  let rangeData = events.getPlayersRangeTextData(getRoomMGameMode(sessionInfo))
  let envTexts = []
  if ("weather" in missionInfo)
    envTexts.append(getWeatherLocName(missionInfo.weather))
  if ("environment" in missionInfo)
    envTexts.append(getMissionTimeText(missionInfo.environment))
  let isSlotbarOverride = isSlotbarOverrided(getSessionLobbyMissionName(true, sessionInfo))

  return {
    teamsCountries = [teams[0], isEqual ? null : teams[1]]
    rows = [
      getMapNameRow(sessionInfo)
      mkRow("session_creator", "".concat(loc("multiplayer/game_host"), loc("ui/colon")),
        getPlayerName(sessionInfo?.creator ?? ""))
      getDifficultyRow(missionInfo)
      mkRow("session_hasPassword", "".concat(loc("options/session_password"), loc("ui/colon")),
        isEventRoom ? null : sessionInfo?.hasPassword ?? false)
      mkRow("session_teamLimit", rangeData.label, isEventRoom && rangeData.isValid ? rangeData.value : null)
      mkRow("session_battleRating", loc("events/required_crafts"),
        events.getRulesText(getRoomRequiredCrafts(Team.A, sessionInfo)))
      mkRow("session_environment", "".concat(loc("sm_conditions"), loc("ui/colon")), ", ".join(envTexts, true))
      mkOptionRow("session_timeLimit", USEROPT_TIME_LIMIT, getSessionLobbyTimeLimit(sessionInfo))
      mkOptionRow("session_respawn", USEROPT_VERSUS_RESPAWN,
        missionInfo?.maxRespawns ?? RESPAWN_COUNT_MODE.ONE_FOR_EACH_CREW)
      mkRow("session_takeoff", "".concat(loc("options/optional_takeoff"), loc("ui/colon")),
        missionInfo?.optionalTakeOff ?? false)
      mkOptionRow("limited_fuel", USEROPT_LIMITED_FUEL, missionInfo?.isLimitedFuel)
      mkOptionRow("limited_ammo", USEROPT_LIMITED_AMMO, missionInfo?.isLimitedAmmo)
      mkOptionRow("session_allow_empty_teams", USEROPT_ALLOW_EMPTY_TEAMS, missionInfo?.allowEmptyTeams)
      mkRow("session_jip", "".concat(loc("options/allow_jip"), loc("ui/colon")), sessionInfo?.allowJIP ?? true)
      mkOptionRow("session_cluster", USEROPT_CLUSTERS, sessionInfo?.cluster)
      mkOptionRow("session_allowbots", USEROPT_IS_BOTS_ALLOWED, isRace ? null : missionInfo?.isBotsAllowed)
      mkOptionRow("spawn_ai_tank_on_tank_maps", USEROPT_SPAWN_AI_TANK_ON_TANK_MAPS, missionInfo?.spawnAiTankOnTankMaps)
      mkOptionRow("disable_airfields", USEROPT_DISABLE_AIRFIELDS, missionInfo?.disableAirfields)
      mkRow("session_laps", "".concat(loc("options/race_laps"), loc("ui/colon")), isRace ? missionInfo?.raceLaps : null)
      mkRow("session_winners", "".concat(loc("options/race_winners"), loc("ui/colon")),
        isRace ? missionInfo?.raceWinners : null)
      mkRow("session_can_shoot", "".concat(loc("options/race_can_shoot"), loc("ui/colon")),
        isRace ? !(missionInfo?.raceForceCannotShoot ?? false) : null)
      mkOptionRow("content_allowed_preset", USEROPT_CONTENT_ALLOWED_PRESET, missionInfo?.allowedTagsPreset)
    ]
    slotbarOverride = isSlotbarOverride ? colorize("userlogColoredText", loc("multiplayer/slotbarOverrided")) : ""
    vehicles = isSlotbarOverride ? null : getVehicles(sessionInfo)
  }
}

return freeze({ getSessionInfoData })
