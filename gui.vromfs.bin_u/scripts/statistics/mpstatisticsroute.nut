from "dagor.workcycle" import setInterval, clearTimer
from "eventbus" import eventbus_subscribe
from "math" import fabs
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler, is_gui_handler_instance
from "%scripts/statistics/mpStatistics.nut" import MPStatistics, showMpStatWishlistMenu
import "%scripts/statistics/mpStatScreenModel.nut" as mpStatScreenModel
import "%scripts/statistics/mpStatisticsModel.nut" as mpStatisticsModel
from "%scripts/battle/battleHolderRoutes.nut" import registerBattleHolderRoute
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/unlocks/personalTasks.nut" import openPersonalTasks
from "%scripts/statistics/mpStatisticsUtil.nut" import getCurMpTitle, colsWithWishlistContextMenu, get_time_to_kick_show_alert,
  getMpKickCountdown
from "%scripts/dargScreenBridge.nut" import isDargModalOverShell
from "%scripts/wndLib/battleMsgBox.nut" import openBattleMsgBox
from "%scripts/popups/popups.nut" import registerDargPopupAnchor, unregisterDargPopupAnchor, updateDargPopups
from "%scripts/statistics/squadIcon.nut" import updateListLabelsSquad
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%appGlobals/mpStatistics/mpStatScreenState.nut" import mpStatScreen, setMpStatField, resetMpStatScreen
from "%scripts/replays/replayMetadata.nut" import updateReplayMatchingPlayersInfoFromMplayerList
from "%scripts/user/playerContextMenu.nut" import showSessionPlayerRClickMenu
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "guiMission" import MISSION_STATUS_SUCCESS, quit_to_debriefing, interrupt_multiplayer,
  quit_mission_after_complete, get_mission_status
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv, broadcastEvent
from "scriptRespondent" import registerRespondent
from "%scripts/clientState/hudScreenStateEcs.nut" import setHudScreenState
from "%scripts/dagui_natives.nut" import get_multiplayer_time_left
from "%scripts/dagui_library.nut" import *
from "gameplayBinding" import closeIngameGui, inFlightMenu, setMuteSoundInFlightMenu
from "dagor.time" import get_time_msec

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const ROUTE = "mpStatistics"
const STATS_TIMER = "mpStatisticsHolderUpdate"

let navActions = freeze({
  btn_user_options = @(h) h.onRowMenu(mpStatScreen.get().selected, null)
  btn_personal_tasks = @(h) openPersonalTasks(h.holder)
  btn_activateorder = @(h) h.onActivateOrder()
  btn_back = @(h) h.holder.onRouteBack()
})

function updateTimeToKickAlert(dt) {
  let timeToKickValue = getMpKickCountdown()
  let isKickAlert = timeToKickValue > 0 && get_time_to_kick_show_alert() >= timeToKickValue && !this.isSpectate
  if (isKickAlert != mpStatScreen.get().isKickAlert)
    setMpStatField("isKickAlert", isKickAlert)
  let curTime = get_time_msec()
  if (isKickAlert && ((curTime - 1000 * dt) / 1000).tointeger() != (curTime / 1000).tointeger())
    this.guiScene.playSound("kick_alert")
}

function updateStatsScreen(dt) {
  let timeLeft = get_multiplayer_time_left()
  if (fabs(this.wasTimeLeft - timeLeft) >= 1 || this.wasTimeLeft * timeLeft < 0) {
    this.setGameEndStat(timeLeft)
    this.wasTimeLeft = timeLeft
  }
  this.updateTimeToKick(dt)
  this.updateTables(dt)
  this.updateOrder(dt)
}

function forceUpdate() {
  this.updateCooldown = -1
  this.onUpdate(0.0)
}

function quitToDebriefing() {
  if (get_mission_status() == MISSION_STATUS_SUCCESS) {
    quit_mission_after_complete()
    return
  }
  openBattleMsgBox({ uid = "question_quit_mission", text = loc("flightmenu/questionQuitMission"), defaultYes = true },
    function() {
      quit_to_debriefing()
      interrupt_multiplayer(true)
      inFlightMenu(false)
    })
}

local holderStats = null
local popupAnchor = null

function getStatsHolder() {
  let handler = handlersManager.getActiveBaseHandler()
  return is_gui_handler_instance(handler, "BattleBase") ? handler : null
}

let getActiveHolderStats = @() battleHolderRoute.get() == ROUTE && holderStats?.holder == getStatsHolder()
  ? holderStats : null

let isMpStatScreenActive = @() hasFullLoginState.get()
  && getActiveHolderStats() != null

let updateInMpStatScreen = @(_) setHudScreenState("in_mp_stat_screen", isMpStatScreenActive())

addListenersWithoutEnv({
  SwitchedBaseHandler = updateInMpStatScreen
  GuiSceneCleared = updateInMpStatScreen
  ActiveHandlersChanged = updateInMpStatScreen
})

function enterHolderStats(holder, params) {
  clearTimer(STATS_TIMER)
  let stats = {
    ...mpStatisticsModel
    ...mpStatScreenModel
    holder
    guiScene = holder.guiScene
    back = params?.back
    isFromGame = params?.isFromGame ?? false
    gameMode = 0
    gameType = 0
    isOnline = false
    isTeamplay = false
    isTeamsRandom = true
    isTeamsWithCountryFlags = false
    isSpectate = false
    showAircrafts = true
    isWideScreenStatTbl = true
    isResultMPStatScreen = params?.isResultMPStatScreen ?? false
    isValid = @() getActiveHolderStats() == this
    missionObjectives = MPStatistics.missionObjectives
    needPlayersTbl = true
    numMaxPlayers = MPStatistics.numMaxPlayers
    numberOfWinningPlaces = -1
    checkRaceDataOnStart = true
    updateCooldown = 3
    orderTimer = 0.0
    wasTimeLeft = -1
    tableCfgs = null
    tblSave1 = null
    tblSave2 = null

    getLocalTeam = MPStatistics.getLocalTeam
    getTeamSide = MPStatistics.getTeamSide
    getMplayersList = MPStatistics.getMplayersList
    getOverrideCountryIconByTeam = MPStatistics.getOverrideCountryIconByTeam
    getChatLog = MPStatistics.getChatLog
    updateRaceData = MPStatistics.updateRaceData
    setGameEndStat = MPStatistics.setGameEndStat
    updateTimeToKick = MPStatistics.updateTimeToKick
    updateTimeToKickTimer = MPStatistics.updateTimeToKickTimer
    updateTimeToKickAlert
    onOrderTimerUpdate = MPStatistics.onOrderTimerUpdate
    onActivateOrder = MPStatistics.onActivateOrder
    onUserCard = MPStatistics.onUserCard
    forceUpdate
    onUpdate = updateStatsScreen
    refreshPlayerInfo = @() updateListLabelsSquad()
    refreshStats = @() this.updateStats()
    function onRowMenu(selected, columnId) {
      if (selected == null)
        return
      this.onSelectRow(selected)
      let player = this.getSelectedPlayer()
      if (columnId != null && columnId in colsWithWishlistContextMenu)
        showMpStatWishlistMenu(player, holder)
      else
        showSessionPlayerRClickMenu(holder, player, { chatLog = this.getChatLog() })
    }
  }
  holderStats = stats
  setMuteSoundInFlightMenu(false)
  inFlightMenu(true)
  stats.initStatsMissionParams()
  stats.createTableCfgs()
  updateReplayMatchingPlayersInfoFromMplayerList()
  resetMpStatScreen()
  setMpStatField("title", getCurMpTitle())
  stats.setSceneMissionEnviroment()
  updateGamercards()
  stats.forceUpdate()
  setMpStatField("isResultScreen", stats.isResultMPStatScreen)
  if (stats.isResultMPStatScreen) {
    stats.updateMissionResultText()
    g_hud_event_manager.subscribe("MissionResult", stats.updateMissionResultText, stats)
  }
  stats.selectLocalPlayer()
  popupAnchor = popupAnchor ?? registerDargPopupAnchor()
  updateInMpStatScreen(null)
  local lastTime = get_time_msec()
  setInterval(0.1, function() {
    let now = get_time_msec()
    let dt = (now - lastTime) / 1000.0
    lastTime = now
    if (getActiveHolderStats() == stats)
      stats.onUpdate(dt)
  }, STATS_TIMER)
}

function exitHolderStats(holder) {
  if (holderStats?.holder != holder)
    return
  clearTimer(STATS_TIMER)
  holderStats = null
  if (popupAnchor != null)
    unregisterDargPopupAnchor(popupAnchor)
  popupAnchor = null
  updateDargPopups()
  resetMpStatScreen()
  updateInMpStatScreen(null)
}

function backFromHolderStats(holder) {
  let stats = getActiveHolderStats()
  if (stats == null || isDargModalOverShell() || !holder.isSceneActiveNoModals())
    return
  if (stats.isResultMPStatScreen) {
    quitToDebriefing()
    return
  }
  let back = stats.back
  let route = back?.params.holderRoute ?? "hud"
  if (route != "flightMenu")
    inFlightMenu(false)
  if (stats.isFromGame) {
    closeIngameGui()
    return
  }
  if (back == null || back?.handlerName == "BattleBase") {
    holder.setRoute(route, back?.params ?? {})
    if (route == "hud" && back != null)
      handlersManager.setLastBaseHandlerStartParams(back)
    return
  }
  holder.goForward(@() handlersManager.callStartFunc(back))
}

function openHolderStats(params) {
  let holder = getStatsHolder()
  let active = getActiveHolderStats()
  let isFromGame = params?.isFromGame ?? false
  let back = isFromGame ? null
    : active != null ? active.back
    : handlersManager.getLastBaseHandlerStartParams()
  let routeParams = { ...params, back, holderRoute = ROUTE }
  if (holder == null) {
    handlersManager.loadHandler(get_gui_handler("BattleBase"), routeParams)
    return
  }
  let sameRoute = battleHolderRoute.get() == ROUTE
  holder.setRoute(ROUTE, routeParams)
  if (sameRoute)
    handlersManager.setLastBaseHandlerStartParams({ handlerName = "BattleBase", params = routeParams })
}

registerBattleHolderRoute(ROUTE, {
  controlsMask = MPStatistics.wndControlsAllowMask
  getShouldBlur = @(_holder) needUseHangarDof()
  reuseOnNativeHudStart = true
  closeDaguiModals = true
  open = openHolderStats
  onEnter = enterHolderStats
  onExit = exitHolderStats
  onHide = exitHolderStats
  closeBattleDargModals = @() broadcastEvent("CloseBattleDargModals")
  goBack = backFromHolderStats
})

let gatedActions = {
  select = @(h, p) h.onSelectRow(p.selected)
  function userCard(h, p) {
    h.onSelectRow(p.selected)
    h.onUserCard(null)
  }
  rowMenu = @(h, p) h.onRowMenu(p.selected, p.columnId)
  nav = @(h, p) navActions?[p.id](h)
}
let stateActions = {
  layout = function(h, p) {
    let numRows = h.isTeamplay && h.getLocalTeam() > 0 ? p.numRows : p.numRowsNoInfo
    if (h.numMaxPlayers == numRows)
      return
    h.numMaxPlayers = numRows
    h.forceUpdate()
    h.selectLocalPlayer()
  }
}

eventbus_subscribe("mpStatScreen.action", function(p) {
  let stats = getActiveHolderStats()
  if (stats == null)
    return
  stateActions?[p.action](stats, p)
  if (stats.holder.isSceneActiveNoModals() && !isDargModalOverShell())
    gatedActions?[p.action](stats, p)
})


registerRespondent("is_mpstatscreen_active", isMpStatScreenActive)
