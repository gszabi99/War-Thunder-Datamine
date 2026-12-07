import "%scripts/time.nut" as time
import "%scripts/clans/clanContextMenu.nut" as clanContextMenu
import "%scripts/clans/showClanPageModal.nut" as showClanPageModal
import "DataBlock" as DataBlock
from "eventbus" import eventbus_subscribe, eventbus_send
from "string" import format
from "blkGetters" import get_game_settings_blk
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dagui_library.nut" import *
from "%scripts/dagui_natives.nut" import clan_get_current_season_info, ps4_is_ugc_enabled, ps4_show_ugc_restriction,
  clan_get_requested_clan_id, clan_get_my_clan_name, clan_get_my_clan_id
from "%scripts/clans/clanTablesConfig.nut" import getClanTableSortFields, getClanTableSortField,
  getClanTableFieldsByPage, getClanTableHelpText
from "%scripts/clans/clanPageDargView.nut" import createClanPageController, getCurDMode, setCurDMode
from "%scripts/clans/clanState.nut" import is_in_clan, myClanInfo
from "%scripts/clans/clanInfoTable.nut" import getFilteredClanData
from "%scripts/clans/clanTextInfo.nut" import checkUGCAllowed
from "%scripts/clans/clanRequests.nut" import requestMembership, cancelMembership
from "%scripts/clans/clanType.nut" import g_clan_type
from "%scripts/clans/modify/createClanModalHandler.nut" import openCreateClanWnd
from "%scripts/clans/clanSeasonInfoModal.nut" import openClanSeasonInfoWnd
from "%scripts/clans/clanSeasons.nut" import isClanSeasonsEnabled, getShowInSquadronStatistics,
  getClanCurrentSeasonName, getClanCurrentSeasonEndDate, getClanSeasonFirstPrizePlacesRewards
from "%scripts/dargScreenBridge.nut" import locText, isDargModalOverShell
from "%scripts/difficulty.nut" import g_difficulty
from "%scripts/leaderboard/leaderboardHelpers.nut" import getLbItemCell
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/mainmenu/backToMainScene.nut" import backToMainMenuWithoutChecks
from "%scripts/missionBuilder/testFlightState.nut" import withResearchTreeState
from "%scripts/tasker.nut" import charRequestBlk
from "%scripts/wndLib/rightClickMenu.nut" import openRightClickMenu
from "%scripts/chat/chatUtils.nut" import filterMessageText
from "%scripts/user/clanName.nut" import getMyClanTag, getMyClanName
from "%scripts/money.nut" import Cost
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%appGlobals/clans/squadronsState.nut" import squadronsView, squadronsModalView,
  SQUADRONS_SCREEN, SQUADRONS_MODAL_SCREEN, SEARCH, STANDINGS, MY_CLAN, sheets, searchFilters
from "%sqstd/datablock.nut" import getBlkValueByPath
from "%sqstd/string.nut" import clearBorderSymbols, trim
from "%sqstd/underscore.nut" import isFunction

const FILTER_SETTING = "clan/leaderboard_filter"


let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let rewardLine = @(place, gold) "".concat(colorize("activeTextColor", place), " ", Cost(0, gold).tostring())

function getSeasonView(diff) {
  let title = loc("clan/battle_season/title")
  let comingSoon = { title = loc("clan/battle_season/coming_soon") }
  if (isClanSeasonsEnabled()) {
    let attributes = hasFeature("ClanSeasonAttributes")
    let name = getClanCurrentSeasonName()
    let rewards = getClanSeasonFirstPrizePlacesRewards(3, diff).map(@(reward) rewardLine(
      loc($"clan/season_award/place/place{reward.place}"), reward.gold))
    return {
      title = attributes ? "".concat(title, loc("ui/colon"), colorize("userlogColoredText", name)) : title
      date = "".concat(loc("clan/battle_season/ends"), loc("ui/colon"), " ", getClanCurrentSeasonEndDate())
      rewards
      medal = attributes
        ? LayersIcon.getIconData($"clan_season_logo_{diff.egdLowercaseName}", null, null, null, {
            season_title = { text = name },
            [$"clan_medal_g_diff{diff.diffCode}_txt"] = { text = loc(diff.abbreviation) }
          })
        : null
      warning = loc("clan/battle_season/warning")
      more = attributes
    }
  }

  let rewardDay = clan_get_current_season_info()?.rewardDay ?? 0
  let blk = get_game_settings_blk()
  let rewards = blk == null ? null : getBlkValueByPath(blk, $"clanDuel/reward/{diff.egdLowercaseName}/era5")
  if (!hasFeature("ClanBattleSeasonAvailable") || rewardDay <= 0 || rewards == null)
    return comingSoon
  return {
    title
    date = "".concat(loc("clan/battle_season/ends"), loc("ui/colon"), time.buildDateTimeStr(rewardDay, false, false))
    description = format(loc("clan/battle_season/reward_description"),
      getBlkValueByPath(blk, "clanDuel/reward/topPlayersRewarded", 10))
    rewards = [1, 2, 3].map(@(place) rewardLine(loc($"clan/battle_season/place_{place}"), rewards?[$"place{place}Gold"] ?? 0))
  }
}

let ClansModalHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  screenId = SQUADRONS_MODAL_SCREEN
  view = squadronsModalView
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = this.screenId }]

  startPage = ""
  curPage = ""
  curMode = 0
  statsSortBy = ""
  statsSortReverse = false
  card = null
  cardView = null
  cardId = null

  searchRequest = ""
  filterMask = 0
  sortIdsByPage = null
  sortByPage = null
  header = null
  modes = null
  season = null
  curClanLbPage = 0
  clansPerPage = 0
  pageCapacity = null
  isLastPage = true
  rows = null
  selfRow = null
  selectedId = null
  status = "pending"
  requestId = 0
  ready = false
  ugcAllowed = false

  function initScreen() {
    this.rows = []
    this.sortByPage = getClanTableSortFields(this.sortIdsByPage)
    this.curMode = getCurDMode()
    this.modes = g_difficulty.types.filter(@(diff) diff.isAvailable() && getShowInSquadronStatistics(diff))
      .map(@(diff) { id = diff.diffCode, text = diff.getLocName() })
    this.filterMask = loadLocalAccountSettings(FILTER_SETTING, (1 << searchFilters.len()) - 1)
    this.curPage = sheets.contains(this.startPage) ? this.startPage
      : this.startPage == "" && is_in_clan() ? MY_CLAN : SEARCH
    this.publish()
    let requestId = this.requestId
    checkUGCAllowed(Callback(function(allowed) {
      if (requestId != this.requestId)
        return
      this.ugcAllowed = allowed
      this.ready = true
      this.showCurPage()
    }, this))
  }

  function getHandlerRestoreData() {
    return { openData = { startPage = this.curPage, sortIdsByPage = this.sortByPage.map(@(field) field.id),
      ...(this.card?.getSort() ?? { statsSortBy = this.statsSortBy, statsSortReverse = this.statsSortReverse }) } }
  }

  function onDestroy() {
    ++this.requestId
    this.card?.close()
    this.view.set(null)
  }

  function publish() {
    let { curPage, curMode, cardView, filterMask, rows, header, selfRow, status, season, searchRequest, selectedId } = this
    let selectedRow = this.getSelectedRow()
    let reqClan = clan_get_requested_clan_id()
    this.view.set({
      curPage, curMode, cardView, filterMask, rows, header, selfRow, status, season, searchRequest, selectedId
      modes = this.modes
      rowsInPage = this.clansPerPage
      ownClan = myClanInfo.get() != null
      requestedName = reqClan == "-1" || clan_get_my_clan_name() == "" ? null
        : " ".concat(getMyClanTag(), getMyClanName())
      canApply = selectedRow != null && !is_in_clan() && reqClan != selectedId
      isClosed = selectedRow?.isClosed ?? false
      page = status != "ready" ? null : { cur = this.curClanLbPage,
        last = this.curClanLbPage + (this.isLastPage ? 0 : 1),
        my = selfRow == null ? null : selfRow.position / this.clansPerPage }
    })
  }

  function setCardView(value) {
    this.cardView = value
    this.publish()
  }

  function showMyClanPage() {
    let clanId = myClanInfo.get()?.id
    if (clanId == this.cardId && (clanId == null || this.card?.isOpen())) {
      this.publish()
      return
    }
    this.closeCard()
    this.cardId = clanId
    if (clanId == null)
      this.setCardView(null)
    else {
      let owner = this
      this.card = createClanPageController({ id = clanId, isMyClanPage = true,
        statsSortBy = this.statsSortBy, statsSortReverse = this.statsSortReverse },
        @(value) owner.setCardView(value), @() owner.setCardView(null))
      this.card.start()
    }
  }

  function closeCard() {
    if (this.card == null)
      return
    let sort = this.card.getSort()
    this.statsSortBy = sort.statsSortBy
    this.statsSortReverse = sort.statsSortReverse
    this.card.close()
    this.card = null
    this.cardId = null
  }

  function showCurPage() {
    if (!this.ready)
      return this.publish()
    ++this.requestId
    this.curClanLbPage = 0
    this.selectedId = null
    this.rows = []
    this.selfRow = null
    this.status = "pending"
    if (this.curPage == MY_CLAN)
      return this.showMyClanPage()
    this.closeCard()
    this.curMode = getCurDMode()
    this.updateColumns()
    this.season = this.curPage == STANDINGS ? getSeasonView(g_difficulty.getDifficultyByDiffCode(this.curMode)) : null
    this.publish()
    this.requestClansLbData(this.curPage == STANDINGS)
  }

  function selectSheet(page) {
    if (page == this.curPage || !sheets.contains(page))
      return
    this.curPage = page
    this.pageCapacity = null
    this.showCurPage()
  }

  function fieldName(category) {
    let { field, byDifficulty } = category
    let name = isFunction(field) ? field() : field
    return byDifficulty ? "".concat(name, g_difficulty.getDifficultyByDiffCode(this.curMode).clanDataEnding) : name
  }

  function updateColumns() {
    let sortId = this.sortByPage[this.curPage].id
    let mode = this.curMode
    this.header = getClanTableFieldsByPage(this.curPage).map(@(col) {
      id = col.id, image = col.getIcon(mode), text = locText(col?.text), tooltip = locText(col.tooltip),
      width = col?.width, active = col.id == sortId, sortable = col.sort, helpText = getClanTableHelpText(col.id)
    })
  }

  function makeRequest(isOwn = false) {
    let blk = DataBlock()
    blk.addParam("shortMode", "on")
    let prefix = isOwn ? "" : this.searchRequest
    if (prefix != "") {
      blk.addParam("namePrefix", prefix)
      blk.addParam("tagPrefix", prefix)
    }
    else {
      blk.addParam("seasonOrdinalNumber", -1)
      blk.addParam("sortField", this.fieldName(this.sortByPage[this.curPage]))
    }
    if (isOwn)
      blk.addParam("clanId", clan_get_my_clan_id())
    else {
      blk.addParam("start", this.curClanLbPage * this.clansPerPage)
      blk.addParam("count", this.clansPerPage + 1)
    }
    if (this.curPage == SEARCH)
      foreach (idx, filter in searchFilters)
        if ((1 << idx) & this.filterMask)
          blk.addParam(filter.id, "on")
    return blk
  }

  function requestClansLbData(updateMyClanRow = false) {
    if (!this.ready || this.pageCapacity == null || this.curPage == MY_CLAN)
      return
    let requestId = ++this.requestId
    this.status = "pending"
    this.publish()
    if (!is_in_clan() || this.curPage == SEARCH)
      this.selfRow = null
    else if (updateMyClanRow) {
      let clanId = clan_get_my_clan_id()
      let success = Callback(function(data) {
        if (requestId != this.requestId || clanId != clan_get_my_clan_id())
          return
        let own = data.getAllByName("clan").findvalue(@(row) row?._id == clanId)
        this.selfRow = own == null ? null
          : this.makeRow(own, getClanTableFieldsByPage(this.curPage)).__update({ position = own.pos })
        this.requestLbData(requestId)
      }, this)
      let onFailure = Callback(function() {
        if (requestId != this.requestId)
          return
        this.selfRow = null
        this.requestLbData(requestId)
      }, this)
      if (charRequestBlk("cln_clan_get_leaderboard", this.makeRequest(true), null, success, onFailure) < 0)
        onFailure()
      return
    }
    this.requestLbData(requestId)
  }

  function requestLbData(requestId) {
    let { count, countWithOwn } = this.pageCapacity
    let pageSize = this.selfRow == null ? count : countWithOwn
    if (pageSize != this.clansPerPage) {
      this.clansPerPage = pageSize
      this.curClanLbPage = 0
    }
    let prefixSearch = this.searchRequest != ""
    let success = Callback(@(data) requestId == this.requestId ? this.lbDataCb(data) : null, this)
    let onFailure = Callback(function() {
      if (requestId != this.requestId)
        return
      this.rows = []
      this.status = "unavailable"
      this.publish()
    }, this)
    let request = prefixSearch ? "cln_clan_find_by_prefix" : "cln_clan_get_leaderboard"
    if (charRequestBlk(request, this.makeRequest(), null, success, onFailure) < 0)
      onFailure()
  }

  function makeRow(blk, fields) {
    let row = getFilteredClanData(blk, this.ugcAllowed)
    let { _id, name, tag, slogan = "", desc = "" } = row
    let id = _id.tostring()
    let cells = fields.map(function(col) {
      let field = this.fieldName(col)
      let value = field == "members_cnt" ? row?[field] ?? 0
        : field == "slogan" ? filterMessageText(slogan, false)
        : field == "fits_requirements" ? "" : row?.astat?[field] ?? 0
      let item = getLbItemCell(col.id, value, col.type)
      let { text } = item
      return { id = col.id, text, image = col?.getCellImage(row),
        tooltip = col?.getCellTooltipText(row) ?? item?.tooltip ?? (col?.autoScrollText ? text : null) }
    }.bindenv(this))
    let isOwn = id == clan_get_my_clan_id()
    return {
      id, tag, name, cells, isOwn
      color = g_clan_type.getTypeByName(row?.type ?? "").color
      place = row.pos + 1
      tooltip = trim(slogan).len() == 0 && trim(desc).len() == 0 ? null : "\n".concat(slogan, desc)
      isClosed = row?.status == "closed"
    }
  }

  function lbDataCb(data) {
    let raw = data.getAllByName("clan").filter(@(row) type(row) == "instance")
    this.isLastPage = raw.len() <= this.clansPerPage
    let owner = this
    let fields = getClanTableFieldsByPage(this.curPage)
    this.rows = raw.slice(0, min(raw.len(), this.clansPerPage)).map(@(row) owner.makeRow(row, fields))
    if (this.getSelectedRow() == null)
      this.selectedId = showConsoleButtons.get() ? null : this.rows?[0].id
    this.status = this.searchRequest != "" && this.rows.len() == 0 ? "empty" : "ready"
    this.publish()
  }

  function setRowsInPage(page, count, countWithOwn) {
    if (page != this.curPage || (count == this.pageCapacity?.count && countWithOwn == this.pageCapacity?.countWithOwn))
      return
    this.pageCapacity = { count, countWithOwn }
    this.requestClansLbData(this.curPage == STANDINGS)
  }

  function onFilterEditBoxActivate(text) {
    if (this.curPage == MY_CLAN)
      return
    this.searchRequest = clearBorderSymbols(text, [" "])
    this.curClanLbPage = 0
    this.requestClansLbData()
  }

  function changeFilter(idx) {
    if (this.curPage != SEARCH || !(idx in searchFilters))
      return
    this.filterMask = this.filterMask ^ (1 << idx)
    saveLocalAccountSettings(FILTER_SETTING, this.filterMask)
    this.curClanLbPage = 0
    this.requestClansLbData()
  }

  function selectMode(mode) {
    if (this.curPage != STANDINGS || this.curMode == mode)
      return
    let diff = g_difficulty.getDifficultyByDiffCode(mode)
    if (!getShowInSquadronStatistics(diff))
      return
    this.curMode = mode
    setCurDMode(mode)
    this.season = getSeasonView(diff)
    this.updateColumns()
    this.requestClansLbData(true)
  }

  function selectCategory(id) {
    let category = getClanTableSortField(this.curPage, id)
    if (category == null)
      return
    this.sortByPage[this.curPage] = category
    this.curClanLbPage = 0
    this.updateColumns()
    this.requestClansLbData(this.curPage == STANDINGS)
  }

  function getSelectedRow() {
    let { selectedId } = this
    return this.rows?.findvalue(@(row) row.id == selectedId)
      ?? (this.selfRow?.id == selectedId ? this.selfRow : null)
  }

  function selectClan(id) {
    if (this.status != "ready" || this.selectedId == id)
      return
    this.selectedId = id
    this.publish()
  }

  function onClanInfo() {
    if (this.status == "ready" && this.getSelectedRow() != null)
      showClanPageModal(this.selectedId, "", "")
  }

  function onClanRclick() {
    if (this.status == "ready" && this.getSelectedRow() != null)
      openRightClickMenu(clanContextMenu.getClanActions(this.selectedId), this)
  }

  function onMembershipReq() {
    if (this.status == "ready" && this.getSelectedRow()?.isClosed == false && !is_in_clan()
        && clan_get_requested_clan_id() != this.selectedId)
      requestMembership(this.selectedId)
  }

  function goToPage(page) {
    if (page < 0 || page == this.curClanLbPage || this.status != "ready")
      return
    this.curClanLbPage = page
    this.requestClansLbData()
  }

  function onCreateClanWnd() {
    if (!ps4_is_ugc_enabled())
      ps4_show_ugc_restriction()
    else
      openCreateClanWnd()
  }

  function onCancelRequest() {
    this.msgBox("cancel_request_question", loc("clan/cancel_request_question"),
      [["ok", @() cancelMembership()], ["cancel", @() null]], "ok", { cancel_fn = @() null })
  }

  function onClanSeasonInfo() {
    if (this.curPage == STANDINGS && this.season?.more)
      openClanSeasonInfoWnd(g_difficulty.getDifficultyByDiffCode(this.curMode))
  }

  function getWndHelpConfig() {
    let screenId = this.screenId
    return { open = @() eventbus_send("clanHelp.open", { screenId }) }
  }

  function onEventClanInfoUpdate(_p) {
    if (!this.ready)
      return
    if (this.curPage == MY_CLAN)
      this.showMyClanPage()
    else if (this.curPage == STANDINGS)
      this.requestClansLbData(true)
    else
      this.publish()
  }

  onEventClanMembershipRequested = @(_) this.publish()
  onEventClanMembershipCanceled = @(_) this.publish()
}
register_gui_handler("ClansModalHandler", ClansModalHandler)

let HangarClansWindow = class (ClansModalHandler) {
  wndType = handlerType.BASE
  handlerLocId = "mainmenu/btnClans"
  screenId = SQUADRONS_SCREEN
  view = squadronsView
  shouldBlurSceneBgFn = needUseHangarDof

  function onMyClanOpen() {
    this.selectSheet(MY_CLAN)
  }
}
register_gui_handler("HangarClansWindow", HangarClansWindow)

let actions = {
  close = @(h, _) h.goBack()
  sheet = @(h, p) h.selectSheet(p.page)
  layout = @(h, p) h.setRowsInPage(p.page, p.count, p.countWithOwn)
  search = @(h, p) h.onFilterEditBoxActivate(p.text)
  filter = @(h, p) h.changeFilter(p.idx)
  mode = @(h, p) h.selectMode(p.mode)
  category = @(h, p) h.curPage != MY_CLAN && h.selectCategory(p.id)
  page = @(h, p) h.goToPage(p.page)
  select = @(h, p) h.selectClan(p.id)
  detail = @(h, _) h.onClanInfo()
  menu = @(h, _) h.onClanRclick()
  apply = @(h, _) h.onMembershipReq()
  create = @(h, _) h.curPage == MY_CLAN && myClanInfo.get() == null && h.onCreateClanWnd()
  cancel = @(h, _) h.curPage == MY_CLAN && clan_get_requested_clan_id() != "-1" && h.onCancelRequest()
  season = @(h, _) h.onClanSeasonInfo()
  help = @(h, _) h.getWndHelpConfig().open()
  card = @(h, p) h.card?.action(p.params)
}

eventbus_subscribe("squadrons.action", function(p) {
  let h = handlersManager.findHandlerClassInScene(p.screenId == SQUADRONS_MODAL_SCREEN ? ClansModalHandler : HangarClansWindow)
  if (h == null)
    return
  if (p.action == "layout" || (h.isSceneActiveNoModals() && !isDargModalOverShell()))
    actions?[p.action](h, p)
})

function openHangarClansWindow(params = {}) {
  let backSceneParams = withResearchTreeState(backToMainMenuWithoutChecks())
  handlersManager.markfullReloadOnSwitchScene(false)
  handlersManager.loadHandler(HangarClansWindow, { backSceneParams, ...params })
}

return freeze({ openHangarClansWindow })
