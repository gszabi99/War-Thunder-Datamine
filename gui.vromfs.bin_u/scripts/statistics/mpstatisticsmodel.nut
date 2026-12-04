import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/statistics/squadIcon.nut" import isShowSquad
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom, getSessionLobbyPublicParam
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomEvent
from "%scripts/events/eventInfo.nut" import getEventEconomicName
from "%scripts/countries/countriesCustomization.nut" import getUseOperatorFlagsInBattle, getCountryFlagSubstitute, getCountryOverride
from "%scripts/unit/unitInfo.nut" import getUnitCountry
from "%scripts/dagui_library.nut" import getAircraftByName
from "%scripts/teamsConsts.nut" import Team
from "%scripts/dagui_natives.nut" import mpstat_get_sort_func
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%appGlobals/missions/missionStateShared.nut" import isModeWithTeams
from "%globalScripts/gameTypeConsts.nut" import GT_COOPERATIVE, GT_FOOTBALL, GT_RACE, GT_MP_SCORE, GT_MP_TICKETS
from "%globalScripts/gameModeNativeConsts.nut" import GM_DOMINATION
from "dagor.localize" import loc
from "math" import max
from "string" import format
from "replays" import is_replay_playing
from "mission" import get_game_mode, get_game_type
from "guiMission" import get_mission_difficulty_int

let { g_mplayer_param_type } = require("%scripts/mplayerParamType.nut")
let { g_mission_type } = require("%scripts/missions/missionType.nut")

let defaultRowHeaders = ["squad", "name", "unitIcon", "aircraft", "missionAliveTime", "score", "kills", "groundKills", "navalKills",
  "humanKills", "aiKills", "aiGroundKills", "aiNavalKills", "aiTotalKills", "awardDamage", "assists", "captureZone", "damageZone",
  "damageZoneNuke", "deaths"]
let raceRowHeaders = ["rowNo", "name", "unitIcon", "aircraft", "raceFinishTime", "raceLap", "raceLastCheckpoint",
  "raceLastCheckpointTime", "deaths"]
let footballRowHeaders = ["name", "footballScore", "footballGoals", "footballSaves", "footballAssists"]

function initStatsMissionParams() {
  this.gameMode = get_game_mode()
  this.gameType = get_game_type()
  this.isOnline = hasFullLoginState.get()

  this.isTeamplay = isModeWithTeams(this.gameType)
  this.isTeamsRandom = !this.isTeamplay || this.gameMode == GM_DOMINATION
  if (isInSessionRoom.get() || is_replay_playing())
    this.isTeamsWithCountryFlags = this.isTeamplay &&
      (get_mission_difficulty_int() > 0 || !getSessionLobbyPublicParam("symmetricTeams", true))
  this.missionObjectives = g_mission_type.getCurrentObjectives()
}

function getKillsTblColumnIds(showUnits) {
  if (this.gameType & GT_COOPERATIVE)
    return showUnits ? [ "unitIcon", "name" ] : [ "name" ]

  let { missionObjectives, gameType, gameMode } = this
  let sourceHeaders = gameType & GT_FOOTBALL ? footballRowHeaders
    : gameType & GT_RACE ? raceRowHeaders
    : defaultRowHeaders
  let ids = sourceHeaders.filter(@(id) g_mplayer_param_type.getTypeById(id).isVisible(missionObjectives, gameType, gameMode))
  if (!showUnits)
    u.removeFrom(ids, "aircraft")
  if (!isShowSquad())
    u.removeFrom(ids, "squad")
  return ids
}

function getKillsTblColumns(ids) {
  let columns = {}
  foreach (id in ids)
    columns[id] <- g_mplayer_param_type.getTypeById(id).getMarkupData()

  let nameCol = columns?.name
  if (nameCol == null)
    return columns
  if (this.gameType & GT_COOPERATIVE)
    nameCol.width <- "fw"
  else if (this.isWideScreenStatTbl && ("widthInWideScreen" in nameCol))
    nameCol.width <- nameCol.widthInWideScreen
  return columns
}

function sortTable(table) {
  table.sort(mpstat_get_sort_func(this.gameType))
}

function getKillsTblPlayers(isSecondTbl, team, customTbl = null) {
  let tbl = customTbl?.playersTbl?[max(team - 1, -1)]
  if (tbl)
    return { tbl, minRow = !this.isTeamplay && isSecondTbl ? this.numMaxPlayers : 0 }
  if (this.isTeamplay)
    return { tbl = this.getMplayersList(team), minRow = 0 }

  let commonTbl = this.getMplayersList()
  this.sortTable(commonTbl)
  if (commonTbl.len() == 0)
    return { tbl = null, minRow = 0 }

  let minRow = isSecondTbl ? this.numMaxPlayers : 0
  let lastRow = isSecondTbl ? commonTbl.len() - 1 : this.numMaxPlayers - 1
  let res = []
  for (local i = minRow; i <= lastRow; i++) {
    if (i not in commonTbl)
      break
    let block = commonTbl[i]
    block.place <- (i + 1).tostring()
    res.append(block)
  }
  return { tbl = res, minRow }
}

function getRoomEventEconomicName() {
  let debriefRoomEvent = this?.debriefingResult.roomEvent
  if (debriefRoomEvent)
    return getEventEconomicName(debriefRoomEvent)
  let roomEvent = getRoomEvent()
  return roomEvent ? getEventEconomicName(roomEvent) : null
}

function isShowEnemyAirs() {
  return this.showAircrafts && get_mission_difficulty_int() == 0
}

function getTeamScoreText(teamTbl) {
  let scoreType = this.gameType & (GT_MP_SCORE | GT_MP_TICKETS)
  if (scoreType == GT_MP_SCORE)
    return format("%s%s%d", loc("multiplayer/score"), loc("ui/colon"), teamTbl.score)
  if (scoreType == GT_MP_TICKETS)
    return format("%s%s%d, %s%s%d", loc("multiplayer/tickets"), loc("ui/colon"), teamTbl.tickets,
      loc("multiplayer/airfields"), loc("ui/colon"), teamTbl.score)
  return null
}

function getCountriesByTeam(team) {
  let countries = []
  let players = this.getMplayersList(team)
  let useOperatorFlagsInBattle = getUseOperatorFlagsInBattle()
  foreach (player in players) {
    if (player.isDead)
      continue
    let unitName = (player?.ownedUnitName ?? "") != "" ?  player.ownedUnitName : player?.aircraftName
    let unit = getAircraftByName(unitName)
    if (unit == null)
      continue

    let country = useOperatorFlagsInBattle ? unit.getOperatorCountry() : getCountryOverride(getUnitCountry(unit))
    u.appendOnce(getCountryFlagSubstitute(country), countries, true)
  }
  return countries
}

function getTeamFlags(slot, playerTeam) {
  let team = slot == 0 ? playerTeam
    : playerTeam == Team.A ? Team.B
    : Team.A
  let overrideCountry = this.getOverrideCountryIconByTeam(team)
  let isAlliesIco = this.isTeamsRandom ? slot == 0 : team == Team.A
  return {
    teamIco = this.isTeamsWithCountryFlags ? null
      : isAlliesIco ? "allies"
      : "axis"
    countries = this.isTeamsWithCountryFlags && !overrideCountry ? getCountriesByTeam.call(this, team) : []
    overrideCountry
  }
}

function updateTables(dt) {
  this.updateCooldown -= dt
  if (this.updateCooldown <= 0) {
    this.refreshStats()
    this.updateCooldown = 3
  }
}

return freeze({
  initStatsMissionParams
  getKillsTblColumnIds
  getKillsTblColumns
  sortTable
  getKillsTblPlayers
  getRoomEventEconomicName
  isShowEnemyAirs
  getTeamScoreText
  getTeamFlags
  updateTables
})
