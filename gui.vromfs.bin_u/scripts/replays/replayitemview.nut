from "%scripts/dagui_library.nut" import *
import "%scripts/time.nut" as time
import "%scripts/replays/replayMetadata.nut" as replayMetadata
import "regexp2" as regexp2
from "%scripts/missions/missionsText.nut" import getMissionName, getMissionTimeText, getWeatherLocName
from "%appGlobals/replays/replayName.nut" import autosaveReplayPrefix
from "%sqstd/string.nut" import startsWith, endsWith
from "%globalScripts/gameTypeConsts.nut" import GT_RACE
from "%scripts/teamsConsts.nut" import Team
from "app" import is_dev_version
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import isMemberInMySquadById
from "%scripts/mplayerParamType.nut" import g_mplayer_param_type


let { g_mission_type } = require("%scripts/missions/missionType.nut")

const STATS_COLUMNS_PVP = ["team", "name", "missionAliveTime", "score", "kills", "groundKills", "navalKills",
  "awardDamage", "aiKills", "humanKills", "aiGroundKills", "aiNavalKills", "aiTotalKills", "assists", "captureZone",
  "damageZone", "damageZoneNuke", "deaths"]
const STATS_COLUMNS_RACE = ["team", "rowNo", "name", "raceFinishTime", "raceLap", "raceLastCheckpoint",
  "raceBestLapTime", "deaths"]
const REPLAY_PARAMS = ["timePlayed", "author"]

let isCorruptedReplay = @(replay) (replay?.corrupted ?? false)
  || (replay?.isVersionMismatch ?? false)


let defaultReplayNameMask = regexp2(@"2\d\d\d\.[0-3]\d\.[0-3]\d [0-2]\d\.[0-5]\d\.[0-5]\d*")

function getReplayRowView(replay, id) {
  let { name } = replay
  let isCorrupted = isCorruptedReplay(replay)
  let isAutosave = startsWith(name, autosaveReplayPrefix)
  let icon = isCorrupted ? "#ui/gameuiskin#icon_primary_fail.svg"
    : isAutosave ? "#ui/gameuiskin#slot_modifications.svg"
    : ""
  let startTime = replay?.startTime ?? -1
  let hasDate = isCorrupted || isAutosave || defaultReplayNameMask.match(name) || startTime < 0
  let dimText = hasDate ? null : loc("ui/parentheses/space", { text = time.buildDateTimeStr(startTime) })
  return { id, icon, text = name, dimText, itemType = "", isCollapsable = false, isCollapsed = false }
}

function getCellText(id, player, idx) {
  if (id == "team")
    return ""
  if (id == "rowNo")
    return (idx + 1).tostring()
  if (id == "name")
    return player.isBot ? player.name : getPlayerFullName(getPlayerName(player.name), player.clanTag)
  return g_mplayer_param_type.getTypeById(id).printFunc(player?[id] ?? "", player)
}

let getRowMark = @(player) player?.isLocal ? "main"
  : player?.spectator ? "spectator"
  : player?.isInHeroSquad || isMemberInMySquadById(player?.userId.tointeger()) ? "squad"
  : ""

function getSessionResults(replayPath, replayInfo) {
  let res = { addDescr = "", tables = [] }
  let replayComments = replayInfo?.comments
  if (!replayComments)
    return res

  foreach (name in REPLAY_PARAMS) {
    local value = replayComments?[name]
    if (!value)
      continue
    if (name == "timePlayed")
      value = time.secondsToString(value)
    res.addDescr = "".concat(res.addDescr, loc($"options/{name}"), loc("ui/colon"), value, "\n")
  }

  let playersTables = {}
  let names = []
  let tableTeams = { teamA = "blue", teamB = "red" }
  foreach (mplayer in replayMetadata.buildReplayMpTable(replayPath)) {
    let teamName = mplayer.team == Team.A ? "teamA"
      : mplayer.team == Team.B ? "teamB"
      : ""
    if (teamName not in playersTables) {
      playersTables[teamName] <- []
      names.append(teamName)
    }
    if (mplayer.isLocal && teamName != "") {
      tableTeams[teamName] = "blue"
      tableTeams[teamName == "teamA" ? "teamB" : "teamA"] = "red"
    }
    playersTables[teamName].append(mplayer)
  }

  let gameType = replayInfo?.gameType ?? 0
  let gameMode = replayInfo?.gameMode ?? 0
  let missionObjectivesMask = g_mission_type.getTypeByMissionName(replayInfo?.missionName ?? "").getObjectives(
    { isWorldWar = (replayInfo?.isWorldWar ?? false) })

  let columns = []
  foreach (id in (gameType & GT_RACE) != 0 ? STATS_COLUMNS_RACE : STATS_COLUMNS_PVP) {
    let paramType = g_mplayer_param_type.getTypeById(id)
    if (!paramType.isVisible(missionObjectivesMask, gameType, gameMode))
      continue
    let tooltip = paramType.getName()
    let { fontIcon } = paramType
    columns.append({ id, tooltip, icon = fontIcon ? loc(fontIcon.slice(1)) : "" })
  }

  if (names.len() == 2 && tableTeams?[names[1]] == "blue")
    names.reverse()

  let ids = columns.map(@(c) c.id)
  
  res.tables = names.map(function(name, idx) {
    if (name == "teamA" || name == "teamB")
      columns[0] = columns[0].__merge({ icon = "",
        image = idx == 0 ? "#ui/gameuiskin#mp_logo_allies.svg" : "#ui/gameuiskin#mp_logo_axis.svg",
        tooltip = loc(idx == 0 ? "multiplayer/teamA" : "multiplayer/teamB") })
    return { key = $"replay_table_{name}", side = tableTeams?[name], columns = clone columns,
      rows = playersTables[name].map(@(p, n) { mark = getRowMark(p), cells = ids.map(@(id) getCellText(id, p, n)) }) }
  })
  return res
}

function getReplayDescView(replay, replayInfo) {
  let corrupted = replayInfo?.corrupted ?? false
  let isVersionMismatch = replayInfo?.isVersionMismatch ?? false
  local text = ""
  if (corrupted) {
    text = loc(isVersionMismatch ? "replays/versionMismatch" : "replays/corrupted")
    if (is_dev_version() && ("error" in replay))
      text = "".concat(text, colorize("warningTextColor", $"\nDEBUG: {replay.error}"), "\n\n")
    if (!is_dev_version() || !isVersionMismatch)
      return { header = replay.name, text, tables = [] }
  }

  let startTime = replayInfo?.startTime ?? -1
  if (startTime >= 0)
    text = "".concat(text, loc("options/mission_start_time"), loc("ui/colon"), time.buildDateTimeStr(startTime), "\n")

  local header = ""
  if (replayInfo.multiplayerGame)
    header = loc("mainmenu/btnMultiplayer")
  if (replayInfo.missionName.len() > 0) {
    if (replayInfo.multiplayerGame)
      header = "".concat(header, loc("ui/colon"))
    header = "".concat(header, getMissionName(replayInfo.missionName, replayInfo))
  }
  text = "".concat(text, loc("options/time"), loc("ui/colon"), getMissionTimeText(replayInfo.environment), "\n",
    loc("options/weather"), loc("ui/colon"), getWeatherLocName(replayInfo.weather), "\n",
    loc("options/difficulty"), loc("ui/colon"), loc($"difficulty{replayInfo.difficulty}"), "\n")

  if (startsWith(replay.name, autosaveReplayPrefix))
    text = "".concat(text, loc("msg/autosaveReplayDescription"), "\n")
  let { addDescr, tables } = hasFeature("extendedReplayInfo") ? getSessionResults(replay.path, replayInfo)
    : { addDescr = "", tables = [] }
  text = "".concat(text, addDescr)
  if ("sessionId" in replayInfo)
    text = "".concat(text, loc("options/session"), loc("ui/colon"), replayInfo.sessionId, "\n")

  let fps = replay.text
  if (fps.len())
    text = "".concat(text, fps, endsWith(fps, "\n") ? "" : "\n")
  return { header, text, tables }
}

return freeze({ isCorruptedReplay, getReplayRowView, getReplayDescView })
