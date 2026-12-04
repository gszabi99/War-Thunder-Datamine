import "%scripts/time.nut" as time
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/unlocks/unlocksModule.nut" import combineSimilarAwards
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/missions/missionsUtils.nut" import isMissionExtr
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "dagor.workcycle" import setInterval, clearTimer
from "guiMission" import GO_NONE, GO_WAITING_FOR_RESULT
from "mission" import get_game_mode, get_game_type, get_mission_time, get_mplayers_list, GET_MPLAYERS_LIST, get_mplayer_by_id, get_local_mplayer
from "%globalScripts/unlockConsts.nut" import *
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import mpstat_get_sort_func
from "%scripts/dagui_library.nut" import *
from "%globalScripts/playerStateConsts.nut" import *
from "%appGlobals/missions/missionStateShared.nut" import isModeWithTeams
from "%appGlobals/hud/hudLiveStatsState.nut" import liveStatsView, spectatorLiveStatsView
from "%scripts/clientState/clientStates.nut" import isInBattleState

let { g_mplayer_param_type } = require("%scripts/mplayerParamType.nut")
let { g_mission_type } = require("%scripts/missions/missionType.nut")
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { MISSION_OBJECTIVE } = require("%scripts/missions/missionsUtilsModule.nut")

const VIEW_UPDATE_SEC = 0.25
const VIEW_TIMER_ID = "liveStatsView"

enum LIVE_STATS_MODE {
  WATCH
  SPAWN
  FINAL

  TOTAL
}
local spawnStartState = null

function getParamText(param, value, player) {
  let isValid = value != param.defVal || param.isForceUpdate
  return isValid ? param.printFunc(value, player) : ""
}

function getStreakIcons(streaks) {
  let awards = combineSimilarAwards(streaks.map(@(id) { unlockType = UNLOCKABLE_STREAK, unlockId = id }))
  return awards.map(@(a) { layers = LayersIcon.getIconLayers($"streak_{a.unlockId}"), amount = a.amount })
}

let g_hud_live_stats = {
  isSelfTogglable = false
  isInitialized = false
  missionMode = GT_VERSUS
  missionObjectives = MISSION_OBJECTIVE.NONE
  isMissionTeamplay = false
  isMissionRace = false
  isMissionLastManStanding = false
  isAwaitingSpawn = false
  isMissionFinished = false
  missionResult = null
  gameType = 0

  hero = {
    streaks = []
    units   = []
  }

  curViewPlayerId = null
  curViewMode = LIVE_STATS_MODE.WATCH
  curColumnsOrder = []
  isActive = false

  columnsOrder = {
    [GT_VERSUS] = {
      [LIVE_STATS_MODE.SPAWN] = [ "captureZone", "damageZone", "missionAliveTime", "kills", "groundKills", "navalKills",
                                  "humanKills",
                                  "aiKills", "aiGroundKills", "aiNavalKills", "aiTotalKills", "assists", "score" ],
      [LIVE_STATS_MODE.FINAL] = [ "captureZone", "damageZone", "missionAliveTime", "kills", "groundKills", "navalKills",
                                  "humanKills",
                                  "aiKills", "aiGroundKills", "aiNavalKills", "aiTotalKills", "assists", "deaths", "score" ],
      [LIVE_STATS_MODE.WATCH] = [ "name", "score", "captureZone", "damageZone", "missionAliveTime", "kills", "groundKills", "navalKills",
                                  "humanKills",
                                  "aiKills", "aiGroundKills", "aiNavalKills", "aiTotalKills", "assists", "deaths" ],
    },
    [GT_RACE] = {
      [LIVE_STATS_MODE.SPAWN] = [ "rowNo", "raceFinishTime", "raceBestLapTime", "penaltyTime" ],
      [LIVE_STATS_MODE.FINAL] = [ "rowNo", "raceFinishTime", "raceBestLapTime", "penaltyTime", "deaths" ],
      [LIVE_STATS_MODE.WATCH] = [ "rowNo", "name", "raceFinishTime", "raceBestLapTime", "penaltyTime", "deaths" ],
    },
    [GT_FOOTBALL] = {
      [LIVE_STATS_MODE.SPAWN] = [ "footballGoals", "footballAssists", "footballSaves", "footballScore" ],
      [LIVE_STATS_MODE.FINAL] = [ "footballGoals", "footballAssists", "footballSaves", "footballScore" ],
      [LIVE_STATS_MODE.WATCH] = [ "name", "footballGoals", "footballAssists", "footballSaves", "footballScore" ],
    },
  }

  
  function init(is_self_togglable) {
    this.hideView()
    if (!hasFeature("LiveStats"))
      return
    this.isSelfTogglable = is_self_togglable
    this.gameType = get_game_type()
    this.missionMode =
        (this.gameType & GT_RACE) ? GT_RACE
      : (this.gameType & GT_FOOTBALL) ? GT_FOOTBALL
      : GT_VERSUS
    this.isMissionTeamplay = isModeWithTeams(this.gameType)
    this.isMissionRace = !!(this.gameType & GT_RACE)
    this.isMissionFinished = false
    this.missionResult = null
    this.missionObjectives = g_mission_type.getCurrentObjectives()
    this.isMissionLastManStanding = !!(this.gameType & GT_LAST_MAN_STANDING)

    this.show(false)

    this.hero = {
      streaks = []
      units   = []
    }

    if (!this.isInitialized) {
      add_event_listener("StreakArrived", this.onEventStreakArrived, this)
      this.isInitialized = true
    }

    if (this.isSelfTogglable) {
      this.isAwaitingSpawn = true

      g_hud_event_manager.subscribe("MissionResult", this.onMissionResult, this)
      g_hud_event_manager.subscribe("LocalPlayerAlive", function (_data) {
        this.checkPlayerSpawned()
      }, this)
      g_hud_event_manager.subscribe("LocalPlayerDead", function (_data) {
        this.checkPlayerDead()
      }, this)
    }

    this.reinit()
  }

  function reinit() {
    this.checkPlayerSpawned()
    this.checkPlayerDead()
  }

  function getState(playerId = null, diffState = null) {
    let now = get_mission_time()
    let isHero = playerId == null
    let player = isHero ? get_local_mplayer() : get_mplayer_by_id(playerId)

    let state = {
      player    = player ?? {}
      streaks   = isHero ? (clone this.hero.streaks) : []
      timestamp = now
      lifetime  = 0.0
    }

    if (this.isMissionRace && this.missionResult != GO_WAITING_FOR_RESULT)
      state.player["rowNo"] <- this.getPlayerPlaceInTeam(state.player)

    foreach (id in this.curColumnsOrder)
      if (!(id in state.player))
        state.player[id] <- g_mplayer_param_type.getTypeById(id).getVal(state.player)

    if (diffState) {
      let p1 = diffState.player
      let p2 = state.player
      foreach (id in this.curColumnsOrder)
        if (id in p1)
          p2[id] = g_mplayer_param_type.getTypeById(id).diffFunc(p1[id], p2[id])

      if (diffState.streaks.len())
        state.streaks = state.streaks.slice(min(diffState.streaks.len(), state.streaks.len()))

      if (!diffState.lifetime)
        diffState.lifetime = now - diffState.timestamp
      state.lifetime = diffState.lifetime
    }

    return state
  }

  function isVisible() {
    return this.isSelfTogglable && this.isActive
  }

  function show(activate, viewMode = null, playerId = null) {
    activate = activate && hasFeature("LiveStats")
    let isVisibilityToggle = this.isSelfTogglable && this.isActive != activate
    this.isActive = activate

    this.curViewPlayerId = playerId
    this.curViewMode = (viewMode != null && viewMode >= 0 && viewMode < LIVE_STATS_MODE.TOTAL) ?
      viewMode : LIVE_STATS_MODE.WATCH
    this.curColumnsOrder = ((this.columnsOrder?[this.missionMode] ?? {})?[this.curViewMode] ?? [])

    let misObjs = this.missionObjectives
    let gt = this.gameType
    this.curColumnsOrder = this.curColumnsOrder.filter(@(id)
      g_mplayer_param_type.getTypeById(id).isVisible(misObjs, gt, get_game_mode()))

    this.showView()

    if (isVisibilityToggle)
      g_hud_event_manager.onHudEvent("LiveStatsVisibilityToggled", { visible = this.isActive })
  }

  
  function showView() {
    if (!this.isActive)
      return this.hideView()
    clearTimer(VIEW_TIMER_ID)
    this.updateView()
    setInterval(VIEW_UPDATE_SEC, this.updateView.bindenv(this), VIEW_TIMER_ID)
  }

  function hideView() {
    clearTimer(VIEW_TIMER_ID)
    liveStatsView.set(null)
    spectatorLiveStatsView.set(null)
  }

  function updateView() {
    let viewWatched = this.isSelfTogglable ? liveStatsView : spectatorLiveStatsView
    let view = this.getView()
    if (!u.isEqual(view, viewWatched.get()))
      viewWatched.set(view)
  }

  function getTitle(state) {
    if (this.curViewMode == LIVE_STATS_MODE.WATCH || this.missionResult == GO_WAITING_FOR_RESULT)
      return { title = "", place = null }
    if (this.curViewMode == LIVE_STATS_MODE.SPAWN && !this.isMissionLastManStanding) {
      let txtUnitName = getUnitName((state.player?.aircraftName ?? ""))
      let txtLifetime = time.secondsToString(state.lifetime, true)
      return {
        title = "".concat(loc("multiplayer/lifetime"),
          loc("ui/parentheses/space", { text = txtUnitName }), loc("ui/colon"), txtLifetime)
        place = null
      }
    }
    return {
      title = this.isMissionTeamplay ? loc("debriefing/placeInMyTeam")
        : "".concat(loc("mainmenu/btnMyPlace"), loc("ui/colon"))
      place = state.player?.rowNo ?? this.getPlayerPlaceInTeam(state.player)
    }
  }

  function getView() {
    let isCompareStates = this.curViewMode == LIVE_STATS_MODE.SPAWN
    let state = this.getState(this.curViewPlayerId, isCompareStates ? spawnStartState : null)
    let isFinal = this.curViewMode == LIVE_STATS_MODE.FINAL
    let plates = []
    foreach (id in this.curColumnsOrder) {
      let param = g_mplayer_param_type.getTypeById(id)
      let value = state.player?[id] ?? param.defVal
      let text = getParamText(param, value, state.player)
      if (text != "")
        plates.append({
          id
          icon = param.fontIcon == null ? null : loc(param.fontIcon.slice(1))
          label = param.getName(value)
          text
        })
    }
    let units = !isFinal ? null
      : "".concat(loc("mainmenu/btnUnits"), loc("ui/colon"),
          loc("ui/comma").join(this.hero.units.map(@(unitId) getUnitName(unitId)), true))
    return {
      isFinal
      plates
      streaks = getStreakIcons(state.streaks)
      units
    }.__update(this.getTitle(state))
  }

  function getPlayerPlaceInTeam(player) {
    let playerId = (player?.id ?? -1)
    let teamId = this.isMissionTeamplay ? (player?.team ?? GET_MPLAYERS_LIST) : GET_MPLAYERS_LIST
    let players = get_mplayers_list(teamId, true)

    players.sort(mpstat_get_sort_func(this.gameType))

    foreach (idx, p in players)
      if (p?.id == playerId)
        return idx + 1
    return 0
  }

  function checkPlayerSpawned() {
    if (!this.isAwaitingSpawn)
      return
    let player = get_local_mplayer()
    if (player.isDead || player.state != PLAYER_IN_FLIGHT)
      return
    let aircraftName = (player?.aircraftName ?? "")
    if (aircraftName == "" || aircraftName == "dummy_plane")
      return
    this.isAwaitingSpawn = false
    this.onPlayerSpawn()
  }

  function checkPlayerDead() {
    if (this.isAwaitingSpawn)
      return
    if (!this.hero.units.len())
      return
    let player = get_local_mplayer()
    if (player.isTemporary)
      return
    if (!player.isDead)
      return
    this.isAwaitingSpawn = true
    this.onPlayerDeath()
  }

  function onEventStreakArrived(params) {
    this.hero.streaks.append(params?.id)
  }

  function onMissionResult(eventData) {
    if (!this.isSelfTogglable || this.isMissionFinished)
      return
    this.isMissionFinished = true
    this.missionResult = eventData?.resultNum ?? GO_NONE

    if (isMissionExtr())
      return

    this.show(true, LIVE_STATS_MODE.FINAL)
  }

  function onPlayerSpawn() {
    if (!this.isSelfTogglable || this.isMissionFinished)
      return
    spawnStartState = this.getState()
    u.appendOnce(spawnStartState.player?.aircraftName, this.hero.units)
    this.show(false)
  }

  function onPlayerDeath() {
    if (!this.isSelfTogglable || this.isMissionFinished)
      return
    this.show(true, LIVE_STATS_MODE.SPAWN)
  }
}

isInBattleState.subscribe(function(isInBattle) {
  if (!isInBattle)
    g_hud_live_stats.show(false)
})

return {
  g_hud_live_stats
}
