import "%scripts/events/eSportTournamentModal.nut" as eSportTournamentModal
import "DataBlock" as DataBlock
import "%sqstd/math.nut" as stdMath
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/breadcrumb.nut" import setBreadcrumbGoBackParams, getBackSceneName
from "%scripts/time.nut" import buildDateTimeStr, getTimestampFromStringUtc
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID
from "%scripts/events/eSport.nut" import getCurrentSeason, checkByFilter, getMatchingEventId, fetchLbData, getTourById, removeItemFromList
  , getEventByDay, isTourStateChanged, getTourParams, getTourCommonViewParams, isTournamentWndAvailable
  , hasAnyTickets, getTourDay
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/events/eSportListState.nut" import eSportListScreen, setESportListField, setESportListItem,
  resetESportListScreen
from "%appGlobals/timeLoc.nut" import secondsToString
from "%sqstd/underscore.nut" import isEqual
from "%scripts/promo/promoActions.nut" import addPromoAction
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/leaderboard/leaderboard.nut" import gui_modal_event_leaderboards
from "%sqStdLibs/helpers/u.nut" import appendOnce
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "%sqstd/string.nut" import utf8ToUpper
from "chard" import get_charserver_time_sec
from "dagor.workcycle" import setInterval, clearTimer
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let unitTypesList = require("%scripts/unit/unitTypesList.nut")
let { TOURNAMENT_TYPES } = require("%scripts/events/eSport.nut")

const MY_FILTERS = "tournaments/filters"

let FILTER_CHAPTERS = ["tour", "unit"]

local ESportList = class (BaseGuiHandlerWT) {
  wndType         = handlerType.BASE
  sceneBlkName    = "%gui/wndLib/emptySceneWithDarg.blk"
  handlerLocId    = "mainmenu/btnTournament"

  currSeason      = null
  tournamentList  = null
  filter          = {
    unitStates    = []
    tourStates    = []
  }
  unitTypes       = null
  tourTypes       = null
  tourStatesList  = null
  ratingFetched   = null

  
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "eSportList" }]

  function initScreen() {
    resetESportListScreen()
    this.initIncomingParams()
    setBreadcrumbGoBackParams(this)
    setESportListField("backSceneName", getBackSceneName())
    if (!this.currSeason)
      return

    this.ratingFetched = {}
    this.tourStatesList = {}
    setInterval(1.0, this.onTimer.bindenv(this), this)
    setESportListField("header", "\n".join([utf8ToUpper(loc("mainmenu/btnTournament")),
      $"{loc("tournaments/season")} {this.currSeason.competitiveSeason}"]))
    setESportListField("dates", "".concat(
      buildDateTimeStr(getTimestampFromStringUtc(this.currSeason.beginDate), false, false),
      loc("ui/mdash"),
      buildDateTimeStr(getTimestampFromStringUtc(this.currSeason.endDate), false, false)))
    setESportListField("scrollToId", this.tournamentList.findvalue(@(tour) getTourDay(tour) >= 0)?.id)
    setESportListField("filterView", this.getFiltersView())
    this.updateRatingByTournaments()
    this.updateAllEventsByFilters()
  }

  function initIncomingParams() {
    this.currSeason = getCurrentSeason()
    if (!this.currSeason)
      return

    this.tournamentList = this.currSeason.tournamentList
    if (isProfileReceived.get()) {
      let myFilters = loadLocalAccountSettings(MY_FILTERS, DataBlock())
      this.filter.__update({
        tourStates = myFilters?.tourStates ? myFilters.tourStates.getAllByName("array") : []
        unitStates = myFilters?.unitStates ? myFilters.unitStates.getAllByName("array") : []
      })
    }
    this.fillUnitTypesList()
    this.fillTournamentTypesList()
  }

  function updateRatingByTournaments() {
    foreach (tour in this.tournamentList) {
      let curTourParams = getTourParams(tour)
      let id = tour.id
      if (id in this.ratingFetched)
        continue

      let { beginDate = "" } = tour
      if (beginDate != "" && getTimestampFromStringUtc(beginDate) > get_charserver_time_sec())
        continue
      let event = getEventByDay(tour.id, curTourParams.dayNum, false)
      if (event == null)
        continue
      fetchLbData(event, function(lbData) {
        this.ratingFetched[id] <- true
        let rating = lbData.rows.findvalue(@(row) row._id == userIdStr.get())?.rating ?? 0
        setESportListItem(id, "rating", stdMath.round(rating))
      }, this)
    }
  }

  
  function updateTour(tour) {
    let { id } = tour
    let params = getTourParams(tour)
    let prevState = this.tourStatesList?[id]
    this.tourStatesList[id] <- params
    if (prevState == null || isTourStateChanged(prevState, params))
      setESportListItem(id, "view", getTourCommonViewParams(tour, params))
    setESportListItem(id, "timeText", params.sesTime < 0 ? null : secondsToString(params.sesTime))
  }

  function updateAllEventsByFilters() {
    if (!this.tournamentList)
      return
    let { tourTypes, unitTypes } = this
    let enabledIn = @(types) @(key) !(types?[key].isDisable ?? true)
    
    let appliedFilter = { tourStates = this.filter.tourStates.filter(enabledIn(tourTypes)),
      unitStates = this.filter.unitStates.filter(enabledIn(unitTypes)) }
    let visible = this.tournamentList.filter(@(tour) checkByFilter(tour, appliedFilter))
    let visibleIds = visible.map(@(tour) tour.id)
    if (!isEqual(visibleIds, eSportListScreen.get().visibleIds))
      setESportListField("visibleIds", visibleIds)
    foreach (tour in visible)
      this.updateTour(tour)
  }

  isUnitTypeInEvents = @(typeName) this.tournamentList.findindex(@(p) p.armyId == typeName) != null
  isTournamentTypeInEvents = @(typeName)
    this.tournamentList.findindex(@(p) p.competitive_type == typeName) != null

  function getFiltersView() {
    let res = []
    foreach (_i, tName in FILTER_CHAPTERS) {
      let selectedArr = this.filter[$"{tName}States"]
      let referenceArr = this[$"{tName}Types"]

      let view = { typeName = tName, checkbox = [] }
      foreach (idx, inst in referenceArr)
        view.checkbox.append({
          id        = inst.id
          sortId    = inst.sortId
          image     = inst?.image
          text      = inst.text
          isDisable = inst.isDisable
          value     = !inst.isDisable && selectedArr.findindex(@(v) v == idx) != null
        })

      view.checkbox.sortby("sortId")
      res.append(view)
    }

    return res
  }

  function fillUnitTypesList() {
    this.unitTypes = {}

    foreach (unitType in unitTypesList.types) {
      if (!unitType.isAvailable())
        continue

      let armyId = unitType.armyId
      let typeIdx = unitType.esUnitType
      this.unitTypes[armyId] <- {
        id        = $"unit_{typeIdx}"
        sortId    = typeIdx
        image     = unitType.testFlightIcon
        isDisable = !this.isUnitTypeInEvents(armyId)
        text      = unitType.getArmyLocName()
      }
    }
    this.unitTypes.mix <- {
        id        = "unit_mix"
        sortId    = this.unitTypes.len()
        image     = "#ui/gameuiskin#all_unit_types.svg"
        isDisable = !this.isUnitTypeInEvents("mix")
        text      = loc("mainmenu/mix_battles")
      }
  }

  function fillTournamentTypesList() {
    this.tourTypes = {}
    foreach (idx, tType in TOURNAMENT_TYPES)
      this.tourTypes[tType] <- {
        id        = $"tour_{tType}"
        sortId    = idx
        isDisable = tType != "my" ? !this.isTournamentTypeInEvents(tType) : !hasAnyTickets()
        text  = loc($"tournaments/{tType}")
      }
  }

  function onFilterCbChange(objId, tName, value) {
    let selectedArr = this.filter[$"{tName}States"]
    let referenceArr = this[$"{tName}Types"]

    if (objId == RESET_ID)
      selectedArr.clear()
    else if (objId == SELECT_ALL_ID)
      referenceArr.each(@(_v, idx) appendOnce(idx, selectedArr))
    else
      foreach (idx, inst in referenceArr) {
        if (inst.id != objId)
          continue

        if (value)
          appendOnce(idx, selectedArr)
        else
          removeItemFromList(idx, selectedArr)
        break
      }

    setESportListField("filterView", this.getFiltersView())
    this.updateAllEventsByFilters()
    saveLocalAccountSettings(MY_FILTERS, this.filter)
  }

  function onEvent(id) {
    let tournament = getTourById(id)
    if (!tournament)
      return

    let curTourParams = getTourParams(tournament)
    let curEvent = getEventByDay(tournament.id, curTourParams.dayNum, curTourParams.isTraining)
    if (curEvent != null && isTournamentWndAvailable(curTourParams.dayNum))
      eSportTournamentModal({ tournament, curTourParams, curEvent })
  }

  function onLeaderboard(id) {
    let tournament = getTourById(id)
    if (tournament)
      gui_modal_event_leaderboards({ 
        eventId = getMatchingEventId(tournament.id, 0, false)
        sharedEconomicName = tournament.sharedEconomicName
      })
  }

  onTimer = @() this.isSceneActiveNoModals() ? this.updateAllEventsByFilters() : null
  onDestroy = @() clearTimer(this)

  onEventGameModesUpdated = @(_) this.updateRatingByTournaments()
}

register_gui_handler("ESportList", ESportList)

subscribeScreenActions("eSportList.action", ESportList, {
  event = @(h, p) h.onEvent(p.id)
  leaderboard = @(h, p) h.onLeaderboard(p.id)
  filter = @(h, p) h.onFilterCbChange(p.id, p.typeName, p.value)
  back = @(h, _) h.goBack()
}.map(whenNoModals))

function openESportListWnd() {
  handlersManager.releaseMainMenuUnlessResearchOpen()
  handlersManager.loadHandler(ESportList)
}

addPromoAction("open_rating_battles", @(_handler, _params, _obj) openESportListWnd())

return freeze({
  openESportListWnd
})
