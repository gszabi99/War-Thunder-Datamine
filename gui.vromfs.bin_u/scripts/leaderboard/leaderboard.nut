import "%scripts/time.nut" as time
import "%scripts/user/playerContextMenu.nut" as playerContextMenu
import "%scripts/clans/clanContextMenu.nut" as clanContextMenu
import "%scripts/utils/getNavigationImagesText.nut" as getNavigationImagesText
import "%scripts/clans/showClanPageModal.nut" as showClanPageModal
from "%scripts/events/eventsManager.nut" import events
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/leaderboard/leaderboardTable.nut" import LeaderboardTable
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/user/features.nut" import hasAllFeatures
from "%scripts/social/crossplay.nut" import getSeparateLeaderboardPlatformName
from "%scripts/userstat/userstat.nut" import refreshUserstatCustomLeaderboardStats, userstatCustomLeaderboardStats, addTimerForRefreshStatsWhenTableEnd, getTableActiveIndex
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/leaderboard/leaderboardCategoryType.nut" import getLbCategoryTypeByField, getLbCategoryTypeById
from "%scripts/viewUtils/paginator.nut" import generatePaginator, hidePaginator
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/clans/clanRequests.nut" import requestMembership
from "%scripts/wndLib/rightClickMenu.nut" import openRightClickMenu
from "%scripts/events/eventInfo.nut" import getEventLeaderboardModes, getLeagueNameByLevel
from "%sqStdLibs/helpers/u.nut" import isEqual
from "math" import ceil, floor
from "string" import format
from "%scripts/dagui_natives.nut" import clan_get_requested_clan_id
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/battleMetaConsts.nut" import *
from "%scripts/clans/clanState.nut" import is_in_clan
from "%scripts/options/optionsCtors.nut" import create_option_list
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/mainmenu/backToMainScene.nut" import backToMainMenuWithoutChecks

let { g_difficulty } = require("%scripts/difficulty.nut")
let { handlersManager, loadHandler } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { eventsTableConfig, leaderboardsList, leaderboardModes } = require("%scripts/leaderboard/leaderboardCategoryType.nut")
let { leaderboardModel } = require("%scripts/leaderboard/leaderboardHelpers.nut")

function gui_modal_event_leaderboards(params) {
  loadHandler(get_gui_handler("EventsLeaderboardWindow"), params)
}

let LeaderboardWindow = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/leaderboard/leaderboard.blk"

  lbType        = ETTI_VALUE_INHISORY
  curLbCategory = null
  lbField       = ""
  lbModel       = null
  lbMode        = ""
  lbModesList   = null
  lb_presets    = null
  lbData        = null
  userId        = null
  forClans      = false

  pos         = 0
  rowsInPage  = 0
  maxRows     = 1000

  platformFilter = ""
  request = {
    lbType     = null
    lbField    = null
    rowsInPage = null
    pos        = null
    lbMode     = ""
    platformFilter = ""
    userId     = null
  }
  pageData    = null
  selfRowData = null

  curDataRowIdx = -1

  afterLoadSelfRow = null
  tableWeak = null

  function initScreen() {
    reqUnlockByClient("view_leaderboards")
    if (!this.lbModel) {
      this.lbModel = leaderboardModel
      this.lbModel.reset()
    }
    if (!this.lb_presets)
      this.lb_presets = leaderboardsList

    this.curLbCategory = this.lb_presets[0]
    this.lbType = loadLocalByAccount("leaderboards_type", ETTI_VALUE_INHISORY)
    this.platformFilter = getSeparateLeaderboardPlatformName()
    this.setRowsInPage()

    sendBqEvent("CLIENT_POPUP_1", "global_leaderboard.open", { platformFilter = this.platformFilter })

    this.initTable()
    this.initModes()
    this.initTopItems()
    this.fetchLbData()
    this.updateButtons()
  }

  
  function setRowsInPage() {
    this.rowsInPage = this.rowsInPage > 0
      ? this.rowsInPage
      : max(ceil((this.scene.findObject("lb_table_nest").getSize()[1]
        - to_pixels("1@leaderboardHeaderHeight"))
          / max(to_pixels("1@rows16height"), 1)).tointeger() - 2, 19)
  }

  getSelfPos = @() this.selfRowData?[0].pos ?? -1

  function requestSelfPage(selfPos) {
    if (!selfPos) {
      this.pos = 0
      return
    }
    if (this.rowsInPage == 0)
      return  

    let selfPagePos = this.rowsInPage * floor(selfPos / this.rowsInPage)
    this.pos = selfPagePos / this.rowsInPage < this.maxRows ? selfPagePos : 0
  }

  function goToPage(obj) {
    this.pos = obj.to_page.tointeger() * this.rowsInPage
    this.fetchLbData(true)
  }

  function getSelectedRowData() {
    if (!checkObj(this.scene) || !this.pageData)
      return null

    let row = this.getLbRows()?[this.curDataRowIdx]
    if (row)
      return row

    if (this.curDataRowIdx == this.rowsInPage + 1 && this.selfRowData && this.selfRowData.len())
      return this.selfRowData[0]

    return null
  }

  function onSelect(dataIdx) {
    this.curDataRowIdx = dataIdx
    this.updateButtons()
  }

  function updateButtons() {
    let rowData = this.getSelectedRowData()
    let isCountriesLb = this.isCountriesLeaderboard()
    let showPlayer = rowData != null && !this.forClans && !isCountriesLb
    let showClan = rowData != null && this.forClans

    let userCardBtn = this.scene.findObject("btn_usercard")
    if (userCardBtn?.isValid())
      userCardBtn.setValue(locByVendor("mainmenu/btnProfile"))
    showObjectsByTable(this.scene, {
      btn_usercard = showPlayer
      btn_clan_info = showClan
      btn_membership_req = showClan && !is_in_clan() && clan_get_requested_clan_id() != this.getLbClanUid(rowData)
    })
  }

  function getLbPlayerUid(rowData) {
    return rowData?._id ? rowData._id.tostring() : null
  }

  function getLbPlayerName(rowData) {
    return (rowData?.name ?? "")
  }

  function getLbClanUid(rowData) {
    return rowData?._id ? rowData._id.tostring() : null
  }

  function onUserCard() {
    let rowData = this.getSelectedRowData()
    if (!rowData)
      return

    
    let params = { name = this.getLbPlayerName(rowData) }
    let uid = this.getLbPlayerUid(rowData)
    if (uid)
      params.uid <- uid
    gui_modal_userCard(params)
  }

  function onUserDblClick() {
    if (this.forClans)
      this.onClanInfo()
    else
      this.onUserCard()
  }

  function onUserRClick() {
    if (this.isCountriesLeaderboard())
      return

    let rowData = this.getSelectedRowData()
    if (!rowData)
      return

    if (this.forClans) {
      let clanUid = this.getLbClanUid(rowData)
      if (clanUid)
        openRightClickMenu(clanContextMenu.getClanActions(clanUid), this)
      return
    }

    playerContextMenu.showMenu(null, this, {
      playerName = this.getLbPlayerName(rowData)
      uid = this.getLbPlayerUid(rowData)
      canInviteToChatRoom = false
    })
  }

  function onRewards() {
  }
  function onTabChange() {}
  function onClanInfo() {
    let rowData = this.getSelectedRowData()
    if (rowData)
      showClanPageModal(this.getLbClanUid(rowData), "", "")
  }

  function onMembershipReq() {
    let rowData = this.getSelectedRowData()
    if (rowData)
      requestMembership(this.getLbClanUid(rowData))
  }

  function onEventClanMembershipRequested(_p) {
    this.updateButtons()
  }

  function onModeSelect(obj) {
    if (!checkObj(obj) || this.lbModesList == null)
      return

    let val = obj.getValue()

    if (val >= 0 && val < this.lbModesList.len() && this.lbMode != this.lbModesList[val]) {
      this.lbMode = this.lbModesList[val]

      
      if (!this.curLbCategory.isVisibleByLbModeName(this.lbMode))
        this.curLbCategory = this.lb_presets[0]

      this.afterLoadSelfRow = this.requestSelfPage
      this.fetchLbData()

      sendBqEvent("CLIENT_POPUP_1", "global_leaderboard.select_mode", { select_mode = this.lbMode })
    }
  }

  onMapSelect = @(_obj) null
  onCountrySelect = @(_obj) null

  function prepareRequest() {
    let newRequest = {}
    foreach (fieldName, field in this.request)
      newRequest[fieldName] <- (fieldName in this) ? this[fieldName] : field
    foreach (tableConfigRow in this.lb_presets)
      if (tableConfigRow.field == newRequest.lbField)
        newRequest.inverse <- tableConfigRow.inverse
    return newRequest
  }

  function onChangeType(obj) {
    this.lbType = obj.getValue() ? ETTI_VALUE_INHISORY : ETTI_VALUE_TOTAL
    saveLocalByAccount("leaderboards_type", this.lbType)
    this.fetchLbData()
  }

  function onCategory(obj) {
    if (!checkObj(obj))
      return

    if (this.curLbCategory.id == obj.id) {
      if (this.rowsInPage != 0) {  
        let selfPos = this.getSelfPos()
        let selfPagePos = this.rowsInPage * floor(selfPos / this.rowsInPage)
        if (this.pos != selfPagePos)
          this.requestSelfPage(selfPos)
        else
          this.pos = 0
      }
    }
    else {
      this.curLbCategory = getLbCategoryTypeById(obj.id)
      this.pos = 0
    }
    this.fetchLbData(true)
  }

  function isCountriesLeaderboard() {
    return false
  }

  function onDaySelect(_obj) {
  }
  

  
  function initTable() {
    this.tableWeak = LeaderboardTable.create({
      scene = this.scene.findObject("lb_table_nest")
      rowsInPage = this.rowsInPage
      onCategoryCb = Callback(this.onCategory, this)
      onRowSelectCb = Callback(this.onSelect, this)
      onRowHoverCb = showConsoleButtons.get() ? Callback(this.onSelect, this) : null
      onRowDblClickCb = Callback(this.onUserDblClick, this)
      onRowRClickCb = Callback(this.onUserRClick, this)
    }).weakref()
    this.registerSubHandler(this.tableWeak)
  }

  function initModes() {
    this.lbMode      = ""
    this.lbModesList = []

    local data = []
    foreach (_idx, mode in leaderboardModes) {
      let diffCode = mode?.diffCode
      if (!g_difficulty.isDiffCodeAvailable(diffCode, GM_DOMINATION))
        continue
      let reqFeature = mode?.reqFeature
      if (!hasAllFeatures(reqFeature))
        continue

      this.lbModesList.append(mode.mode)
      data.append(format("option {text:t='%s'}", mode.text))
    }

    let modesObj = showObjById("modes_list", true, this.scene)
    let markup = "".join(data)
    this.guiScene.replaceContentFromText(modesObj, markup, markup.len(), this)
    modesObj.setValue(0)
  }

  function getTopItemsTplView() {
    return {
      filter = [{
        id = "month_filter"
        text = "#mainmenu/btnMonthLb"
        cb = "onChangeType"
        filterCbValue = this.lbType == ETTI_VALUE_INHISORY ? "yes" : "no"
      }]
    }
  }

  function initTopItems() {
    let holder = this.scene.findObject("top_holder")
    if (!checkObj(holder))
      return

    let tplView = this.getTopItemsTplView()
    let data = handyman.renderCached("%gui/leaderboard/leaderboardTopItem.tpl", tplView)

    this.guiScene.replaceContentFromText(holder, data, data.len(), this)
  }

  function fetchLbData(_isForce = false) {
    if (this.tableWeak)
      this.tableWeak.showLoadingAnimation()

    this.lbField = this.curLbCategory.field
    this.lbModel.requestSelfRow(
      this.prepareRequest(),
      function (self_row_data) {
        this.selfRowData = self_row_data
        if (!this.selfRowData)
          return

        if (this.afterLoadSelfRow)
          this.afterLoadSelfRow(this.getSelfPos())

        this.afterLoadSelfRow = null
        this.lbModel.requestLeaderboard(this.prepareRequest(),
          function (leaderboard_data) {
            this.pageData = leaderboard_data
            this.fillLeaderboard(this.pageData)
          },
          this)
      },
      this)
  }

  function getLbRows() {
    return (this.pageData?.rows ?? [])
  }

  function fillLeaderboard(pgData) {
    if (!checkObj(this.scene))
      return

    let lbRows = this.getLbRows()
    let showHeader = pgData != null
    let showTable = (this.pos > 0 || lbRows.len() > 0) && this.selfRowData != null

    if (this.tableWeak) {
      this.tableWeak.updateParams(this.lbModel, this.lb_presets, this.curLbCategory, this, this.forClans)
      this.tableWeak.fillTable(lbRows, this.selfRowData, this.getSelfPos(), showHeader, showTable)
    }

    if (showTable)
      this.fillPagintator()
    else {
      hidePaginator(this.scene.findObject("paginator_place"))
      this.updateButtons()
    }

    this.fillAdditionalLeaderboardInfo(pgData)
  }

  function fillAdditionalLeaderboardInfo(_pgData) {
  }

  function fillPagintator() {
    if (this.rowsInPage == 0)
      return  

    let nestObj = this.scene.findObject("paginator_place")
    let curPage = (this.pos / this.rowsInPage).tointeger()
    if (this.tableWeak.isLastPage && (curPage == 0))
      hidePaginator(nestObj)
    else {
      let lastPageNumber = curPage + (this.tableWeak.isLastPage ? 0 : 1)
      let myPlace = this.getSelfPos()
      local myPage = myPlace >= 0 ? floor(myPlace / this.rowsInPage) : null
      generatePaginator(nestObj, this, curPage, lastPageNumber, myPage)
    }
  }
  
}
register_gui_handler("LeaderboardWindow", LeaderboardWindow)

let EventsLeaderboardWindow = class (LeaderboardWindow) {
  eventId = null
  sharedEconomicName = null

  inverse  = false
  request = null
  customSelfStats = null

  function initScreen() {
    let eventData = events.getEvent(this.eventId)
    if (!eventData)
      return this.goBack()

    let event = events.getEvent(this.eventId)
    if (event?.leaderboardEventTable != null) {
      this.customSelfStats = userstatCustomLeaderboardStats.get()?.stats[event.leaderboardEventTable]
      refreshUserstatCustomLeaderboardStats()
    }

    this.request = events.getMainLbRequest(eventData)
    let { lbContactTable = null } = this.request
    if (lbContactTable != null)
      addTimerForRefreshStatsWhenTableEnd(lbContactTable)
    if (!this.lbModel)
      this.lbModel = events

    this.forClans = this.request?.forClans ?? this.forClans
    if (this.lb_presets == null)
      this.lb_presets = eventsTableConfig

    let sortLeaderboard = eventData?.sort_leaderboard
    this.curLbCategory = (sortLeaderboard != null)
      ? getLbCategoryTypeByField(sortLeaderboard)
      : events.getTableConfigShortRowByEvent(eventData)

    this.fillTabsList(eventData)
    this.initModes()
    this.updateLeaderboard()
  }

  function fillTabsList(eventData) {
    let nestObj = this.scene.findObject("tabs_list")
    if (!nestObj?.isValid())
      return

    let tabsArr = [
      {
        id = eventData.economicName
        name = events.getEventLeaderboardName(eventData)
      },
      {
        id = this.sharedEconomicName
        name = loc($"tournament/{this.sharedEconomicName}")
      }
    ].filter(@(v) v.id != null)
    let view = { tabs = [] }
    foreach (idx, tab in tabsArr)
      view.tabs.append({
        id = tab.id
        tabName = tab.name
        navImagesText = tabsArr.len() > 1 ? getNavigationImagesText(idx, tabsArr.len()) : ""
        selected = idx == 0
      })

    let data = handyman.renderCached("%gui/frameHeaderTabs.tpl", view)
    this.guiScene.replaceContentFromText(nestObj, data, data.len(), this)
  }

  function initModes() {
    let { modes, modesNames } = getEventLeaderboardModes(events.getEvent(this.eventId))
    if (modes.len() == 0 || isEqual(modes, this.lbModesList))
      return

    this.lbModesList = modes
    let curMode = this.request.lbContactIndex
    let curValue = modes.findindex(@(v) v == curMode) ?? 0
    const modesObjId = "modes_list"
    let modesObj = showObjById(modesObjId, true, this.scene)
    modesObj.width = "0.4@sf"
    let markup = create_option_list(modesObjId, modesNames, curValue, "onModeSelect", false)
    this.guiScene.replaceContentFromText(modesObj, markup, markup.len(), this)
    modesObj.setValue(curValue)
  }

  function onModeSelect(obj) {
    if (!obj?.isValid() || this.lbModesList == null)
      return

    let val = obj.getValue()
    if (val >= 0 && val < this.lbModesList.len()
        && this.request.lbContactIndex != this.lbModesList[val]) {
      this.request.lbContactIndex = this.lbModesList[val]
      this.pos = 0
    }

    this.fetchLbData()
  }

  function updateMainLeaderboardTabName(pageData) {
    let event = events.getEvent(this.eventId)
    if (event == null)
      return

    let { leaderboardContactTable = null, economicName } = event
    if (leaderboardContactTable == null)
      return

    let nestObj = this.scene.findObject("tabs_list")
    if (!nestObj?.isValid())
      return

    let obj = nestObj.findObject($"{economicName}_text")
    if (!obj?.isValid())
      return

    let { leagueLevel = null } = pageData
    obj.setValue(getLeagueNameByLevel(leagueLevel))
  }

  function updateLeaderboard() {
    this.setRowsInPage()
    this.initTable()
    this.initTopItems()
    this.fetchLbData()
    this.updateButtons()
  }

  function updateNoLeaderboardsText() {
    let { lbContactTable = null } = this.request
    if (lbContactTable == null)
      return

    let noLeaderboardObj = this.scene.findObject("no_leaderboads_text")
    if (!noLeaderboardObj?.isValid())
      return

    let isCurrentLeague = this.isCurrentLeagueSelected()
    let locId = isCurrentLeague ? "noLeaderboard/earnPoints"
      : "noLeaderboard/didNotParticipate"
    noLeaderboardObj.setValue(loc(locId))
  }

  function getTopItemsTplView() {
    let res = {
      updateTime = [{}]
    }
    return res
  }

  isCurrentLeagueSelected = @() this.lbModesList == null
    || this.request.lbContactIndex == this.lbModesList[0]

  function fillAdditionalLeaderboardInfo(pageData) {
    this.updateMainLeaderboardTabName(pageData)
    this.updateNoLeaderboardsText()
    let lbUpdateTime = this.scene.findObject("lb_update_time")
    if (!lbUpdateTime?.isValid())
      return

    let { updateTime = 0, isEnoughPlayers = null } = pageData
    let timeStr = updateTime > 0
                    ? format("%s %s %s",
                               loc("mainmenu/lbUpdateTime"),
                               time.buildDateStr(updateTime),
                               time.buildTimeStr(updateTime, false, false))
                    : ""

    if (isEnoughPlayers != false || !this.isCurrentLeagueSelected()) { 
      lbUpdateTime.tooltip = ""
      lbUpdateTime.setValue(timeStr)
      return
    }

    lbUpdateTime.tooltip = loc("leaderboard/canNotBePromoted/tooltip")
    lbUpdateTime.setValue("".concat(
      loc("leaderboard/canNotBePromoted")
      timeStr != "" ? loc("ui/parentheses/space", { text = timeStr }) : ""
    ))
  }

  function onTabChange(obj) {
    let curTabObj = obj.getChild(obj.getValue())
    if (!curTabObj?.isValid())
      return

    this.request.economicName = curTabObj.id
    this.updateLeaderboard()
  }

  function onEventUserstatCustomLeaderboardStats(_) {
    let event = events.getEvent(this.eventId)
    if (event?.leaderboardEventTable == null)
      return

    this.customSelfStats = userstatCustomLeaderboardStats.get()?.stats[event.leaderboardEventTable]
    this.fillLeaderboard(this.pageData)
  }

  function onEventUserInfoManagerDataUpdated(p) {
    let rows = this.pageData?.rows
    if (!rows || rows.len() == 0)
      return

    let { usersInfo = null } = p
    if (!usersInfo)
      return

    local updated = false
    foreach (row in rows) {
      let uid = row?._id.tostring()
      if (uid == null || uid not in usersInfo)
        continue
      let newName = usersInfo[uid]?.name ?? ""
      if (newName != "" && newName != row.name) {
        row.name = newName
        updated = true
      }
    }
    if (updated)
      this.fillLeaderboard(this.pageData)
  }

  function onEventUserstatTablesUpdated(p) {
    let { lbContactTable = null } = this.request
    if (lbContactTable == null || !p.updatedTables.contains(lbContactTable))
      return

    this.initModes()
    if (this.lbModesList == null) {
      this.request.lbContactIndex = getTableActiveIndex(lbContactTable)
      this.fetchLbData()
    }
    addTimerForRefreshStatsWhenTableEnd(lbContactTable)
  }
}
register_gui_handler("EventsLeaderboardWindow", EventsLeaderboardWindow)

let HangarLeaderboardWindow = class (LeaderboardWindow) {
  wndType = handlerType.BASE
  handlerLocId = "mainmenu/btnLeaderboards"
  shouldBlurSceneBgFn = needUseHangarDof
}
register_gui_handler("HangarLeaderboardWindow", HangarLeaderboardWindow)

function openLeaderboardWindow() {
  handlersManager.releaseMainMenuUnlessResearchOpen()
  loadHandler(HangarLeaderboardWindow, { backSceneParams = backToMainMenuWithoutChecks() })
}

return freeze({
  LeaderboardWindow
  openLeaderboardWindow
  gui_modal_event_leaderboards
})
