import "%scripts/queue/queueTypeBit.nut" as QUEUE_TYPE_BIT
import "DataBlock" as DataBlock
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/events/eventsManager.nut" import events
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/events/eventRewardsWnd.nut" import EventRewardsWnd
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/events/eSport.nut" import getTourParams, getTourCommonViewParams, isTourStateChanged, getTourActiveTicket, getEventByDay, getEventMission
  , isRewardsAvailable, getMatchingEventId, fetchLbData
from "%scripts/user/psnFeatures.nut" import suggestAndAllowPsnPremiumFeatures
from "%scripts/slotbar/slotbarOverride.nut" import resetSlotbarOverrided, updateOverrideSlotbar
from "%scripts/events/eventInfo.nut" import needShowOverrideSlotbar, isLeaderboardsAvailable, getEventEconomicName
from "%scripts/unit/unitInfoRoles.nut" import getUnitRole
from "%scripts/breadcrumb.nut" import setModalBreadcrumbGoBackParams, getBackSceneName
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/missions/missionsText.nut" import getCombineLocNameMission
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/tasker.nut" import addTask
from "%scripts/myStats.nut" import getMissionsComplete
from "%scripts/unit/unitInfoTexts.nut" import getUnitClassIco
from "%scripts/queue/queueInfo/qiViewUtils.nut" import getQueueInfo
from "%scripts/queue/queueManager.nut" import leaveQueue
from "%scripts/events/eventJoinProcess.nut" import EventJoinProcess
from "%scripts/leaderboard/leaderboard.nut" import gui_modal_event_leaderboards
from "%scripts/queue/queueState.nut" import isQueueActive, findQueue, isEventQueue
from "%scripts/squads/squadUtils.nut" import canJoinFlightMsgBox
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/events/eSportTournamentState.nut" import setESportTournamentField, resetESportTournamentScreen
from "%appGlobals/timeLoc.nut" import secondsToString
from "packed" import is_view
from "guiMission" import get_meta_mission_info_by_name
from "%sqstd/string.nut" import trim
from "%scripts/dagui_natives.nut" import char_send_blk
from "dagor.workcycle" import setInterval, clearTimer
from "%scripts/dagui_library.nut" import *
from "types" import Table

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

function getActiveTicketTxt(event) {
  if (!event)
    return ""

  let ticket = events.getEventActiveTicket(event)
  if (!ticket)
    return ""

  let tournamentData = event?.economicName
    ? ticket.getTicketTournamentData(event.economicName) : null

  return tournamentData
    ? loc("ui/parentheses/space", { text = $"{tournamentData.battleCount}/{ticket.battleLimit}" })
    : ""
}

local ESportTournament = class (BaseGuiHandlerWT) {
  wndType              = handlerType.MODAL
  sceneBlkName         = "%gui/events/eSportTournamentDargShell.blk"
  slotbarActions       = []
  queueToShow          = null
  tourStatesList       = {}
  
  tournament           = null
  curEvent             = null
  curTourParams        = null

  
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "eSportTournament" }]

  function initScreen() {
    resetESportTournamentScreen()
    setModalBreadcrumbGoBackParams(this)
    setESportTournamentField("backSceneName", getBackSceneName())
    setInterval(1.0, this.onTimer.bindenv(this), this)
    this.updateQueueInterface()
    this.updateContentView()
    this.updateTime()

    let showOverrideSlotbar = needShowOverrideSlotbar(this.curEvent)
    if (showOverrideSlotbar)
      updateOverrideSlotbar(getEventMission(this.curEvent), this.curEvent)
    else
      resetSlotbarOverrided()
    this.createSlotbar({
      eventId = this.curEvent.name
      needPresetsPanel = !showOverrideSlotbar
      afterSlotbarSelect = this.updateApplyButton
      afterFullUpdate = this.updateApplyButton
      showAlwaysFullSlotbar = true
      needCheckUnitUnlock = showOverrideSlotbar
      showTopPanel = false
    })
  }

  isInEventQueue = @() this.queueToShow != null

  function updateCurTournament() {
    let previousDay = this.curTourParams?.dayNum
    this.curTourParams = getTourParams(this.tournament)
    if (this.curTourParams.dayNum != previousDay)
      setESportTournamentField("top", null)
    this.curEvent = getEventByDay(this.tournament.id, this.curTourParams.dayNum, this.curTourParams.isTraining)
  }

  function updateQueueInterface() {
    if (!this.queueToShow || !isQueueActive(this.queueToShow))
      this.queueToShow = this.getCurEventQueue()
    let slotbar = this.getSlotbar()
    if (slotbar)
      slotbar.shade(this.isInEventQueue())
  }

  function getCurEventQueue() {
    local q = findQueue({}, QUEUE_TYPE_BIT.EVENT)
    return (q && isQueueActive(q)) ? q : null
  }

  function onEventQueueChangeState(p) {
    if (!isEventQueue(p?.queue))
      return

    this.updateQueueInterface()
    this.updateApplyButton()
  }

  function getDaysView() {
    let days = []
    local curDayIdx = -1
    for (local i = 0; i < this.tournament.tickets.len(); i++) {
      let event = getEventByDay(this.tournament.id, i)
      let countries = event?.mission_decl.editSlotbar.filter(@(v) v instanceof Table || is_view(v))
      if (countries == null)
        continue

      if (this.curTourParams.dayNum == i)
        curDayIdx = days.len()
      let units = []
      let flags = []
      foreach (country, list in countries) {
        flags.append({ icon = getCountryIcon($"{trim(country)}_round") })
        foreach (name, _v in list)
          units.append({ name = getUnitName(getAircraftByName(name)), classIcon = getUnitClassIco(name),
            role = getUnitRole(name) })
      }
      days.append({ title = loc("tournaments/enumerated_day", { num = i + 1 }), flags, units })
    }
    return { days, curDayIdx }
  }

  function getDescText() {
    let rangeData = events.getPlayersRangeTextData(this.curEvent)
    let missArr = [$"{loc("mainmenu/missions")}{loc("ui/colon")}"]
    foreach (miss, _v in (this.curEvent.mission_decl?.missions_list ?? {}))
      missArr.append("".concat("<color=@activeTextColor>",
        getCombineLocNameMission(get_meta_mission_info_by_name(miss)), "</color>"))
    let descTxtArr = [
      events.getEventActiveTicketText(this.curEvent, "activeTextColor"),
      rangeData.isValid ? $"{rangeData.label}<color=@activeTextColor>{rangeData.value}</color>" : "",
      events.getRespawnsText(this.curEvent),
      events.getEventDescriptionText(this.curEvent)
    ].extend(missArr.len() > 1 ? missArr : [])
    return "\n".join(descTxtArr, true)
  }

  function updateView(hasLeaderboard) {
    let { tournamentName, rank, tournamentType, battleDay, armyId, countries, sessions, isFinished, isTraining,
      isSesActive, isMyTournament } = getTourCommonViewParams(this.tournament, this.curTourParams)
    setESportTournamentField("view", {
      id = this.tournament.id, tournamentName, rank, tournamentType, battleDay, armyId, isFinished, isMyTournament,
      flags = countries, curSesIdx = this.curTourParams.sesIdx, isTraining, isSesActive
      descText = isFinished ? "" : this.getDescText()
      sessions = sessions.map(@(s) { num = s.sesNum, trainingTime = s.trainingTime, startTime = s.startTime })
      hasRewards = isRewardsAvailable(this.tournament)
      hasLeaderboard
    }.__update(isFinished ? { days = [], curDayIdx = -1 } : this.getDaysView()))
  }

  function updateLeaderboard(event) {
    let { dayNum } = this.curTourParams
    
    fetchLbData(event, @(lbData) !this.isValid() || this.curTourParams.dayNum != dayNum ? null
      : setESportTournamentField("top", lbData.rows.slice(0, 3)
          .map(@(row, idx) { pos = idx + 1, name = row.name, isMe = row._id == userIdStr.get() })),
      this)
  }

  function updateContentView() {
    let lbEvent = getEventByDay(this.tournament.id, this.curTourParams.dayNum, false)
    let hasLeaderboard = isLeaderboardsAvailable(lbEvent)
    this.updateView(hasLeaderboard)
    if (hasLeaderboard)
      this.updateLeaderboard(lbEvent)
    else
      setESportTournamentField("top", null)
    this.updateApplyButton()
  }

  function getActionView() {
    let { isMyTournament, isSesActive } = this.curTourParams
    if (!isMyTournament)
      return { text = loc("events/join_event"), isCancel = false }

    let hasActiveTicket = this.curEvent != null
      && getTourActiveTicket(this.curEvent.economicName, this.tournament.id) != null
    if (!hasActiveTicket || !isSesActive || this.isInEventQueue())
      return null

    let isReady = g_squad_manager.isMeReady()
    let isSquadMember = g_squad_manager.isSquadMember()
    let startText = !isSquadMember ? "mainmenu/toBattle" : isReady ? "multiplayer/btnNotReady" : "mainmenu/btnReady"
    return { text = $"{loc(startText)}{getActiveTicketTxt(this.curEvent)}", isCancel = isSquadMember && isReady }
  }

  function updateApplyButton() {
    setESportTournamentField("action", this.getActionView())
    setESportTournamentField("canLeave", this.curTourParams.isMyTournament && this.isInEventQueue())
  }

  function updateTime() {
    let { sesTime } = this.curTourParams
    setESportTournamentField("timeText", sesTime < 0 ? null : secondsToString(sesTime))
  }

  function registerForTournament() {
    let tourId = this.tournament.id
    let blk = DataBlock()
    blk["eventName"] = tourId

    let taskId = char_send_blk("cln_subscribe_tournament", blk)
    let taskOptions = {
      showProgressBox = true
      progressBoxText = loc("tournaments/registration_in_progress")
    }
    let onSuccess = @() broadcastEvent("TourRegistrationComplete", { id = tourId })
    addTask(taskId, taskOptions, onSuccess)
  }

  function onEventTourRegistrationComplete(_param) {
    this.curTourParams.isMyTournament = true
    this.updateContentView()
  }

  function onBtnAction() {
    if (this.curEvent == null)
      return

    if (this.curTourParams.isMyTournament)
      this.joinEvent()
    else
      this.registerForTournament()
  }

  function goToBattleFromDebriefing() {
    this.joinEvent("debriefing")
  }

  function joinEvent(actionPlace = "event_window") {
    if (!this.curEvent || !suggestAndAllowPsnPremiumFeatures())
      return

    let configForStatistic = {
      actionPlace = actionPlace
      economicName = getEventEconomicName(this.curEvent)
      difficulty = this.curEvent?.difficulty ?? ""
      canIntoToBattle = true
      missionsComplete = getMissionsComplete()
    }

    EventJoinProcess(this.curEvent, null,
      @(_curEvent) sendBqEvent("CLIENT_BATTLE_2", "to_battle_button", configForStatistic),
      function() {
        configForStatistic.canIntoToBattle <- false
        sendBqEvent("CLIENT_BATTLE_2", "to_battle_button", configForStatistic)
      })
  }

  function onLeaveEvent() {
    if (!canJoinFlightMsgBox(
      { isLeaderCanJoin = true, msgId = "squad/only_leader_can_cancel" },
      Callback(this.onLeaveEventActions, this)))
      return
    else
      this.onLeaveEventActions()
  }

  function onLeaveEventActions() {
    let q = this.getCurEventQueue()
    if (!q)
      return

    leaveQueue(q, { isCanceledByPlayer = true })
  }

  onEventSquadStatusChanged = @(_p) this.updateApplyButton()
  onEventSquadSetReady = @(_p) this.updateApplyButton()
  onEventSquadDataUpdated = @(_p) this.updateApplyButton()

  onLeaderboard = @()
    gui_modal_event_leaderboards({
      eventId = getMatchingEventId(this.tournament.id, this.curTourParams.dayNum, false)
      sharedEconomicName = this.tournament.sharedEconomicName
    })

  function onReward() {
    EventRewardsWnd.open([{
        header = loc("tournaments/rewards")
        event = this.curEvent
        tourId = this.tournament.id
      }, {
        header = loc("tournaments/seasonRewards")
        event = this.curEvent
        tourId = this.tournament.sharedEconomicName
      }])
  }

  function updateWnd() {
    this.updateCurTournament()
    let prevState = this.tourStatesList?[this.tournament.id]
    this.tourStatesList[this.tournament.id] <- this.curTourParams
    if (isTourStateChanged(prevState, this.curTourParams))
      this.updateContentView()
    this.updateTime()
  }

  function onTimer() {
    this.updateWnd()
    setESportTournamentField("queueText", !this.isInEventQueue() ? null
      : getQueueInfo(this.queueToShow, loc("yn1/waiting_for_game_query")))
  }

  onDestroy = @() clearTimer(this)

  function goBackImpl() {
    if (g_squad_manager.isSquadMember() && this.getCurEventQueue())
      return

    resetSlotbarOverrided()
    this.checkedForward(BaseGuiHandlerWT.goBack)
  }

  function goBack() {
    let q = this.getCurEventQueue()
    if (!q) {
      this.goBackImpl()
      return
    }

    scene_msg_box("requeue_question", null, loc("msg/cancel_queue_question"),
      [["ok", Callback(function() {
          this.onLeaveEvent()
          this.goBackImpl()
        }, this)], ["no", null]], "ok")
  }
}

register_gui_handler("ESportTournament", ESportTournament)

subscribeScreenActions("eSportTournament.action", ESportTournament, {
  battle = @(h, _) h.onBtnAction()
  leaderboard = @(h, _) h.onLeaderboard()
  rewards = @(h, _) h.onReward()
  leave = @(h, _) h.onLeaveEvent()
  back = @(h, _) h.goBack()
}.map(whenNoModals))

return @(params) handlersManager.loadHandler(ESportTournament, params)
