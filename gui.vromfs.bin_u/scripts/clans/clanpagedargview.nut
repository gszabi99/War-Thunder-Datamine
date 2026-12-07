from "%scripts/dagui_library.nut" import *
from "%scripts/dagui_natives.nut" import clan_get_my_clan_tag, gchat_is_connected, is_myself_clan_moderator,
  clan_request_info, clan_request_leave, sync_handler_simulate_signal, clan_get_my_clan_name,
  clan_set_admin_editor_mode, set_char_cb, clan_get_researching_unit, clan_get_my_clan_id, clan_get_admin_editor_mode
from "eventbus" import eventbus_subscribe
from "string" import format
import "%scripts/user/playerContextMenu.nut" as playerContextMenu
import "%scripts/unit/vehiclesModal.nut" as vehiclesModal
import "%scripts/clans/clanMembershipAcceptance.nut" as clanMembershipAcceptance
import "%sqStdLibs/helpers/u.nut" as u
import "%scripts/worldWar/operations/model/wwLeaderboardData.nut" as wwLeaderboardData
from "%appGlobals/clans/clanPageState.nut" import clanPageView
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/dargScreenBridge.nut" import locText
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, add_event_listener, removeAllListenersByEnv, addListenersWithoutEnv
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentShopDifficulty
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/user/profileStates.nut" import userName
from "%scripts/contacts/contactsInfo.nut" import createPsnBlackIcon
from "%scripts/contacts/contactPresence.nut" import contactPresence
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/difficulty.nut" import g_difficulty
from "%scripts/social/crossplay.nut" import getSeparateLeaderboardPlatformValue
from "%scripts/globalWorldWarScripts.nut" import isWorldWarEnabled, isWWSeasonActive
from "%scripts/worldWar/handler/wwLeaderboard.nut" import wwLeaderboardsList
from "%scripts/leaderboard/leaderboardHelpers.nut" import leaderboardModel
from "%scripts/leaderboard/leaderboardCategoryType.nut" import lbCategoryTypes, getLbCategoryTypeById
from "%scripts/leaderboard/requestLeaderboardData.nut" import convertLeaderboardData
from "%scripts/leaderboard/leaderboardTable.nut" import getLbHeaderView, getLbRowView
from "%scripts/clans/clanState.nut" import is_in_clan, myClanInfo
from "%scripts/clans/clanActions.nut" import getMyClanMemberPresence, requestMyClanData
from "%scripts/clans/clanTextInfo.nut" import getClanRequirementsText, checkUGCAllowed
from "%scripts/clans/clanInfoTable.nut" import ranked_column_prefix, get_clan_info_table, getFilteredClanData
from "%scripts/clans/clanSeasons.nut" import getShowInSquadronStatistics
from "%scripts/clans/clanSquadsModal.nut" import MyClanSquadsListModal
from "%scripts/clans/clanChangeMembershipReqWnd.nut" import clanChangeMembershipReqWnd
from "%scripts/clans/clanAverageActivityModal.nut" import clanAverageActivityModal
from "%scripts/clans/clanBlacklistModal.nut" import openClanBlacklistWnd
from "%scripts/clans/clanLogModal.nut" import openClanLogWnd
from "%scripts/clans/clanCandidates.nut" import openClanRequestsWnd
from "%scripts/clans/modify/editClanModalhandler.nut" import openEditClanWnd
from "%scripts/clans/modify/upgradeClanModalHandler.nut" import openUpgradeClanWnd
from "%scripts/clans/clanModalHelpers.nut" import openComplainWnd, showClanRewardLog
from "%scripts/clans/clanRequests.nut" import requestMembership
from "%scripts/tasker.nut" import restoreCharCallback
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/clans/clanPageView.nut" import getClanMemberFieldName, getClanInfoView, getWwRequestKey,
  getClanManagementView, getClanEloView, getClanActivityView, getClanStatsView, getClanMembersView

const WW_LB_MODE = "ww_users_clan"
const VIEW_ACTIONS = ["tab", "adminMode", "sort"]
const CLAN_DIFF_MODE_SETTING = "wnd/clanDiffMode"

let psnBlackIcon = createPsnBlackIcon()

let ClanPageTaskOwner = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  page = null
  operationPending = false
  isValid = @() this.page?.isOpen() ?? false
  reinitClanWindow = @() this.isValid() ? this.page.reinit() : null

  function showTaskProgressBox(text = null, cancelFunc = null, delayedButtons = 30) {
    this.operationPending = true
    BaseGuiHandlerWT.showTaskProgressBox.call(this, text, cancelFunc, delayedButtons)
  }

  function slotOpCb(id, taskType, result, onErrorDismiss = null) {
    let completed = this.operationPending && id == this.taskId
    BaseGuiHandlerWT.slotOpCb.call(this, id, taskType, result, onErrorDismiss)
    if (!completed)
      return
    this.operationPending = false
    if (this.isValid())
      this.page.refreshAfterOperation()
  }
}

function getCurDMode() {
  let diffMode = loadLocalByAccount(CLAN_DIFF_MODE_SETTING, getCurrentShopDifficulty().diffCode)
  let diff = g_difficulty.getDifficultyByDiffCode(diffMode)
  if (getShowInSquadronStatistics(diff))
    return diffMode
  return g_difficulty.REALISTIC.diffCode
}
let setCurDMode = @(mode) saveLocalByAccount(CLAN_DIFF_MODE_SETTING, mode)

function createClanPageController(params, setView, onExit) {
  let owner = ClanPageTaskOwner(get_cur_gui_scene())
  let wnd = {}
  local isClosed = false
  let isOpen = @() !isClosed
  let isAdminMode = @() clan_get_admin_editor_mode()

  let getRowPlayers = @() wnd.isWorldWarMode ? wnd.playerByRowLb : wnd.playerByRow
  
  let getHoveredPlayer = @() showConsoleButtons.get() ? getRowPlayers()?[wnd.lastHoveredIdx] : null

  let presenceView = @(presence) presence == null ? null
    : { image = presence.getIcon(), color = presence.getIconColor(), tooltip = loc(presence.getTooltip()) }

  
  function getMembersView() {
    let { members, presence } = wnd
    if (wnd.membersView == null && members != null)
      wnd.membersView = members.__merge({
        rows = members.rows.map(@(row) row.__merge({ status = presenceView(presence?[row.nick]) }))
      })
    return wnd.membersView
  }

  function publish() {
    if (!isOpen()) {
      setView(null)
      return
    }
    let { management, curPlayer } = wnd
    setView({
      clanId = wnd.clanData?.id
      headerText = wnd.info?.headerText ?? loc("clan/clanInfo")
      isLoading = wnd.info == null
      info = wnd.info
      adminSwitch = management != null && is_myself_clan_moderator() ? { value = isAdminMode() } : null
      visible = management?.visible ?? {}
      requestsText = management?.requestsText ?? ""
      medals = management?.medals ?? []
      stats = wnd.stats
      elo = wnd.elo
      activity = wnd.activity
      tabs = wnd.tabs ?? []
      tabIdx = wnd.tabIdx
      isWorldWarMode = wnd.isWorldWarMode
      isSeasonOver = wnd.isSeasonOver
      members = getMembersView()
      ww = wnd.ww
      selectedIdx = curPlayer == null ? null : getRowPlayers().indexof(curPlayer)
      hasPlayer = curPlayer != null
      userCardText = locByVendor("mainmenu/btnProfile")
    })
  }

  function close() {
    if (!isOpen())
      return
    isClosed = true
    if (isAdminMode())
      clan_set_admin_editor_mode(false)
    removeAllListenersByEnv(owner)
    publish()
  }

  function exitPage() {
    close()
    onExit()
  }

  let setDefaultSort = @()
    wnd.statsSortBy = $"{ranked_column_prefix}{g_difficulty.getDifficultyByDiffCode(wnd.curMode).clanDataEnding}"

  function selectPlayerIdx(idx) {
    wnd.curPlayer = getRowPlayers()?[idx]
  }

  function updateMembersStatus() {
    if (!wnd.isMyClan || !gchat_is_connected())
      return
    let info = myClanInfo.get()
    if ("members" not in (info ?? {}))
      return
    foreach (it in info.members) {
      it.onlineStatus = getMyClanMemberPresence(it.nick)
      wnd.presence[it.nick] <- it.onlineStatus
    }
    wnd.membersView = null
  }


  function fillMembers() {
    let { clanData } = wnd
    let { header, rows } = getClanMembersView(clanData.members, { isMyClan = wnd.isMyClan, diffCode = wnd.curMode,
      sortBy = wnd.statsSortBy, isSortReverse = wnd.statsSortReverse, historyDepth = clanData?.historyDepth })
    wnd.playerByRow = rows.map(@(row) row.nick)
    wnd.curPlayer = getHoveredPlayer()
    wnd.members = {
      header = header.map(@(h) h.__merge({ text = locText(h.text), tooltip = locText(h.tooltip) }))
      rows = rows.map(@(row) row.__merge({ cells = row.cells.map(@(c) c.__merge({
        text = c.text.replace(psnBlackIcon, PSN_ICON), tooltip = locText(c.tooltip) })) }))
    }
    wnd.membersView = null
    wnd.presence = {}
    updateMembersStatus()
  }

  function updateCurWwMembers(membersData = {}) {
    let res = {}
    foreach (member in wnd.clanData.members) {
      res[member.nick] <- { idx = -1, _id = member.uid.tointeger(),
        unit_rank = { value_total = member?.max_unit_rank ?? 1 } }
      let data = u.search(membersData, @(inst) inst?._id == member.uid.tointeger())
      if (data != null)
        res[member.nick].__update(data)
    }
    wnd.wwMembers = convertLeaderboardData(res).rows
  }

  function fillWwMembers() {
    if (wnd.wwMembers == null)
      updateCurWwMembers()
    let { curWwCategory } = wnd
    let { field } = curWwCategory
    let eloField = lbCategoryTypes.EVENTS_PERSONAL_ELO.field
    wnd.wwMembers.sort(@(a, b) (b?[field] ?? 0) <=> (a?[field] ?? 0)
      || (b?[eloField] ?? 0) <=> (a?[eloField] ?? 0))
    wnd.wwMembers = wnd.wwMembers.map(@(member, idx) member.__update({ pos = idx }))
    wnd.playerByRowLb = wnd.wwMembers.map(@(member) member.name)
    wnd.curPlayer = getHoveredPlayer()
    let myPos = wnd.wwMembers.findindex(@(member) member.name == userName.get()) ?? -1
    let p = { lbModel = leaderboardModel, lbPresets = wwLeaderboardsList, lbParams = { lbMode = WW_LB_MODE },
      lbCategory = curWwCategory, isClanLb = false }
    let rows = wnd.wwMembers.map(@(row) getLbRowView(row, myPos, p))
    wnd.ww = { header = getLbHeaderView(p).map(@(h) h.__merge({ tooltip = locText(h.tooltip) })), rows,
      selfRow = null, rowsInPage = rows.len(), hasHeader = true, hasTable = true }
  }

  function requestWwMembersList() {
    let { clanData } = wnd
    let requestKey = getWwRequestKey(clanData)
    wnd.wwRequestKey = requestKey
    wwLeaderboardData.requestWwLeaderboardData(WW_LB_MODE,
      {
        gameMode = WW_LB_MODE
        table    = "season"
        group    = clanData.id.tostring()
        start    = 0
        count    = clanData.mlimit
        category = lbCategoryTypes.EVENTS_PERSONAL_ELO.field
      },
      function(membersData) {
        if (!isOpen() || wnd.wwRequestKey != requestKey)
          return
        
        if (membersData?.error != null)
          wnd.wwRequestKey = ""
        updateCurWwMembers(membersData)
        if (!wnd.isWorldWarMode)
          return
        fillWwMembers()
        publish()
      })
  }

  function getAdditionalTabs() {
    if (!isWorldWarEnabled() || !hasFeature("WorldWarLeaderboards"))
      return []
    if (getSeparateLeaderboardPlatformValue() && !hasFeature("ConsoleSeparateWWLeaderboards"))
      return []
    requestWwMembersList()
    return [{ id = "worldwar_mode", tabName = loc("userlog/page/worldWar"), isWorldWarMode = true,
      tooltip = loc("worldwar/ClanMembersLeaderboard/tooltip") }]
  }

  function mkDiffTabs(selectedDiffCode) {
    let tabs = g_difficulty.types.filter(@(diff) diff.isAvailable() && getShowInSquadronStatistics(diff))
      .map(@(diff) { tabName = diff.getLocName(), diffCode = diff.diffCode })
    return { tabs, tabIdx = tabs.findindex(@(t) t.diffCode == selectedDiffCode) ?? 0 }
  }

  function fillElo() {
    wnd.elo = getClanEloView(wnd.clanData.astat, wnd.curMode)
  }

  function selectTab(idx) {
    let tab = wnd.tabs?[idx]
    if (tab == null)
      return
    wnd.tabIdx = idx
    wnd.isWorldWarMode = tab?.isWorldWarMode ?? false
    wnd.isSeasonOver = wnd.isWorldWarMode && !isWWSeasonActive()
    if (wnd.isWorldWarMode) {
      fillWwMembers()
      return
    }
    wnd.curMode = tab.diffCode
    if (wnd.statsSortBy.indexof(ranked_column_prefix) == 0)
      setDefaultSort()
    fillMembers()
    fillElo()
    wnd.activity = getClanActivityView(wnd.clanData.astat)
  }

  function fillManagement() {
    if (wnd?.clanData == null)
      return
    let { isMyClan, myRights, visible, requestsText, medals } = getClanManagementView(wnd.clanData)
    wnd.isMyClan = isMyClan
    wnd.myRights = myRights
    wnd.management = { visible, requestsText,
      medals = medals.map(@(m) LayersIcon.getIconData(m.iconStyle, null, null, null, m.iconParams, m.iconConfig)) }
  }

  function fillPage() {
    let clanData = getFilteredClanData(wnd.clanData, wnd.ugcAllowed)
    wnd.clanData = clanData
    wnd.info = getClanInfoView(clanData)
    fillManagement()
    wnd.stats = getClanStatsView(clanData.astat)
    wnd.stats.header = wnd.stats.header.map(@(h) h.__merge({ tooltip = locText(h.tooltip) }))
    if (wnd.tabs != null) {
      if (wnd.wwRequestKey != null && wnd.wwRequestKey != getWwRequestKey(clanData))
        requestWwMembersList()
      return fillMembers()
    }
    let { tabs, tabIdx } = mkDiffTabs(getCurDMode())
    wnd.tabs = tabs.extend(getAdditionalTabs())
    selectTab(tabIdx)
  }

  local refreshPending = false
  local contactRefreshPending = false

  function usesOwnClanInfo() {
    let { clanIdStrReq, clanNameReq, clanTagReq } = wnd
    return params?.isMyClanPage || (is_in_clan() && (clan_get_my_clan_id() == clanIdStrReq
      || (clanNameReq != "" && clan_get_my_clan_name() == clanNameReq)
      || (clanTagReq != "" && clan_get_my_clan_tag() == clanTagReq)))
  }

  function reinit(fromContacts = false) {
    if (owner.operationPending) {
      refreshPending = true
      contactRefreshPending = contactRefreshPending || fromContacts
      return
    }
    refreshPending = false
    contactRefreshPending = false
    let { clanIdStrReq, clanNameReq, clanTagReq } = wnd
    if (usesOwnClanInfo()) {
      requestMyClanData()
      let info = myClanInfo.get()
      if (!info)
        return
      wnd.clanData = info
      fillPage()
      publish()
      return
    }
    owner.taskId = clan_request_info(clanIdStrReq, clanNameReq, clanTagReq)
    if (owner.taskId >= 0) {
      let requestId = owner.taskId
      let dismissLookupError = @() owner.taskId == requestId && isOpen() ? exitPage() : null
      set_char_cb(owner, function(id, tType, result) {
        if (id == this.taskId && !this.isValid())
          restoreCharCallback()
        else
          this.slotOpCb(id, tType, result, dismissLookupError)
      })
      owner.afterSlotOp = function() {
        if (!isOpen())
          return
        wnd.clanData = get_clan_info_table(wnd.ugcAllowed)
        if (!wnd.clanData)
          return exitPage()
        fillPage()
        publish()
        broadcastEvent("ClanInfoAvailable", { clanId = wnd.clanData.id })
      }
      return
    }
    owner.msgBox("unknown_identification", loc("charServer/updateError/13"), [["ok", function() {}]], "ok")
    log(format("Failed to find clan by id: %s", clanIdStrReq))
    exitPage()
  }

  function start() {
    wnd.__update({
      clanIdStrReq = params?.id ?? ""
      clanNameReq = params?.name ?? ""
      clanTagReq = params?.tag ?? ""
      ugcAllowed = false
      info = null
      clanData = null
      isMyClan = false
      myRights = []
      management = null
      stats = null
      elo = { image = "#ui/gameuiskin#lb_elo_rating.svg", text = "" }
      activity = null
      tabs = null
      tabIdx = 0
      isWorldWarMode = false
      isSeasonOver = false
      wwRequestKey = null
      curMode = 0
      curWwCategory = lbCategoryTypes.EVENTS_PERSONAL_ELO
      statsSortBy = params?.statsSortBy ?? ""
      statsSortReverse = params?.statsSortReverse ?? false
      wwMembers = null
      members = null
      membersView = null
      ww = null
      presence = {}
      playerByRow = []
      playerByRowLb = []
      curPlayer = null
      lastHoveredIdx = -1
    })
    if (wnd.clanIdStrReq == "" && wnd.clanNameReq == "" && wnd.clanTagReq == "")
      return exitPage()
    publish()
    checkUGCAllowed(function(isUgcAllowed) {
      if (!isOpen())
        return
      wnd.ugcAllowed = isUgcAllowed
      wnd.curMode = getCurDMode()
      if (wnd.statsSortBy == "")
        setDefaultSort()
      reinit()
    })
  }

  function enableAdminMode(enable) {
    if (enable == isAdminMode())
      return
    if (enable && !is_myself_clan_moderator())
      return
    clan_set_admin_editor_mode(enable)
    fillManagement()
  }

  function leaveClan() {
    if (!isOpen())
      return
    if (!is_in_clan())
      return exitPage()
    owner.taskId = clan_request_leave()
    if (owner.taskId < 0)
      return
    set_char_cb(owner, owner.slotOpCb)
    owner.showTaskProgressBox()
    sync_handler_simulate_signal("clan_info_reload")
    owner.afterSlotOp = function() {
      updateGamercards()
      if (isOpen())
        owner.msgBox("left_clan", loc("clan/leftClan"),
          [["ok", @() isOpen() && !(params?.isMyClanPage ?? false) ? exitPage() : null]], "ok")
    }
  }

  function openUserRClickMenu() {
    if (!wnd.curPlayer)
      return
    let curMember = u.search(wnd.clanData.members, @(member) member.nick == wnd.curPlayer)
    if (!curMember)
      return
    playerContextMenu.showMenu(null, owner, { uid = curMember.uid, playerName = curMember.nick,
      clanData = wnd.clanData })
  }

  
  function selectClicked(p) {
    if (p?.idx != null && !showConsoleButtons.get())
      selectPlayerIdx(p.idx)
  }

  function sortBy(id) {
    let field = getClanMemberFieldName(id, wnd.curMode)
    if (wnd.statsSortBy == field)
      wnd.statsSortReverse = !wnd.statsSortReverse
    else {
      wnd.statsSortBy = field
      wnd.statsSortReverse = false
    }
    fillMembers()
  }

  let pageActions = {
    function lock(_) {
      let value = clanMembershipAcceptance.getValue(wnd.clanData)
      clanMembershipAcceptance.setValue(wnd.clanData, !value, owner, @() !contactRefreshPending || usesOwnClanInfo())
    }
    function requests(_) {
      if ((!wnd.isMyClan || !isInArray("MEMBER_ADDING", wnd.myRights)) && !isAdminMode())
        return
      openClanRequestsWnd(wnd.clanData.candidates, wnd.clanData.id, owner)
    }
    activity = @(_) clanAverageActivityModal.open(wnd.clanData)
    vehicles = @(_) vehiclesModal.open(@(unit) unit.isSquadronVehicle() && unit.isVisibleInShop(), {
      wndTitleLocId = "clan/vehicles"
      lastSelectedUnit = getAircraftByName(clan_get_researching_unit())
      extendedFilters = true
    })
    squads = @(_) MyClanSquadsListModal.open()
    clanLog = @(_) openClanLogWnd(wnd.clanData.id)
    complain = @(_) openComplainWnd(wnd.clanData)
    membershipReq = @(_) requestMembership(wnd.clanData.id)
    function leave(_) {
      if (!wnd.isMyClan)
        return
      owner.msgBox("leave_clan", loc("clan/leaveConfirmation"), [["yes", leaveClan], ["no", function() {}]], "no",
        { cancel_fn = function() {} })
    }
    edit = @(_) openEditClanWnd(wnd.clanData, owner)
    reqEdit = @(_) loadHandler(clanChangeMembershipReqWnd, { clanData = wnd.clanData, owner = owner })
    blacklist = @(_) openClanBlacklistWnd(wnd.clanData)
    upgrade = @(_) openUpgradeClanWnd(wnd.clanData, owner)
    seasonRewards = @(_) showClanRewardLog(wnd.clanData)
    adminMode = @(_) enableAdminMode(!isAdminMode())
    function userCard(p) {
      selectClicked(p)
      if (wnd.curPlayer)
        gui_modal_userCard({ name = wnd.curPlayer })
    }
    userOptions = @(_) openUserRClickMenu()
    function menu(p) {
      selectClicked(p)
      openUserRClickMenu()
    }
    function tab(p) {
      if (p.idx == wnd.tabIdx)
        return
      selectTab(p.idx)
      
      if (!wnd.isWorldWarMode)
        setCurDMode(wnd.curMode)
    }
    function sort(event) {
      let { id } = event
      if (!wnd.isWorldWarMode)
        return sortBy(id)
      if (!params?.isMyClanPage || wnd.curWwCategory.id == id)
        return
      wnd.curWwCategory = getLbCategoryTypeById(id)
      fillWwMembers()
    }
    select = selectClicked
    function hover(p) {
      let { idx, isHover } = p
      if (!showConsoleButtons.get() || isHover == (idx == wnd.lastHoveredIdx))
        return
      wnd.lastHoveredIdx = isHover ? idx : -1
      selectPlayerIdx(wnd.lastHoveredIdx)
    }
  }

  function action(event) {
    let name = event.action
    if (!isOpen() || wnd.clanData == null || name not in pageActions)
      return
    let { curPlayer } = wnd
    pageActions[name](event)
    if (isOpen() && (VIEW_ACTIONS.contains(name) || curPlayer != wnd.curPlayer))
      publish()
  }

  function onMyClanInfoUpdate(_) {
    if (!isOpen() || (!params?.isMyClanPage && wnd.clanIdStrReq != clan_get_my_clan_id()
        && wnd.clanData?.id != clan_get_my_clan_id()))
      return
    let info = myClanInfo.get()
    if (!info)
      return params?.isMyClanPage ? close() : exitPage()
    wnd.clanData = info
    fillPage()
    publish()
  }

  function whenOpen(func) {
    return function(p) {
      if (!isOpen() || wnd.clanData == null)
        return
      func(p)
      if (isOpen())
        publish()
    }
  }

  let reinitInAdminMode = @(_) isAdminMode() ? reinit() : null

  function onRoomMembersChanged(event) {
    if (!wnd.isMyClan)
      return
    let presence = event?.presence ?? contactPresence.UNKNOWN
    let nick = event?.nick ?? ""
    if (nick == "")
      return updateMembersStatus()
    let info = myClanInfo.get()
    if ("members" not in (info ?? {}))
      return
    let member = u.search(info.members, @(m) m.nick == nick)
    if (!member)
      return
    member.onlineStatus = presence
    wnd.presence[nick] <- presence
    wnd.membersView = null
  }

  let listeners = {
    ClanInfoUpdate = onMyClanInfoUpdate
    ProfileUpdated = whenOpen(@(_) fillManagement())
    ContactsGroupUpdate = whenOpen(@(_) reinit(true))
    ContactsUpdated = whenOpen(@(_) reinit(true))
    ClanRoomMembersChanged = whenOpen(onRoomMembersChanged)
    ClanRquirementsChanged = whenOpen(function(_) {
      wnd.info = wnd.info.__merge({ requirementsText = getClanRequirementsText(wnd.clanData.membershipRequirements) })
    })
    ClanMembershipRequested = whenOpen(@(_) fillManagement())
    ClanMemberDismissed = whenOpen(function(_) {
      if (isAdminMode())
        sync_handler_simulate_signal("clan_info_reload")
      reinitInAdminMode(null)
    })
    ClanMembersUpgraded = whenOpen(@(p) isAdminMode() && p.clanId == wnd.clanIdStrReq ? reinit() : null)
    ClanMemberRoleChanged = whenOpen(reinitInAdminMode)
    ClanMembershipAcceptanceChanged = whenOpen(reinitInAdminMode)
  }

  let page = { start, action, close, isOpen, reinit,
    refreshAfterOperation = @() refreshPending ? reinit() : null,
    getSort = @() { statsSortBy = wnd.statsSortBy, statsSortReverse = wnd.statsSortReverse } }
  owner.page = page
  foreach (name, listener in listeners)
    add_event_listener(name, listener, owner)
  return page
}

local battlePage = null
function closeBattlePage() {
  battlePage?.close()
  battlePage = null
}

eventbus_subscribe("clanPage.action", function(p) {
  if (p.action == "open") {
    closeBattlePage()
    battlePage = createClanPageController(p, @(view) clanPageView.set(view), closeBattlePage)
    battlePage.start()
  }
  else if (p.action == "close")
    closeBattlePage()
  else
    battlePage?.action(p)
})
addListenersWithoutEnv({ SwitchedBaseHandler = @(_) closeBattlePage() })

return freeze({ createClanPageController, getCurDMode, setCurDMode })
