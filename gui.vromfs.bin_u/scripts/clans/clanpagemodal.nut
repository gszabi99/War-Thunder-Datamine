from "dagor.workcycle" import defer
import "%scripts/user/playerContextMenu.nut" as playerContextMenu
import "%scripts/unit/vehiclesModal.nut" as vehiclesModal
import "%scripts/clans/clanMembershipAcceptance.nut" as clanMembershipAcceptance
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentShopDifficulty
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/leaderboard/leaderboardTable.nut" import LeaderboardTable
from "%scripts/clans/clanSquadsModal.nut" import MyClanSquadsListModal
from "%scripts/clans/clanChangeMembershipReqWnd.nut" import clanChangeMembershipReqWnd
from "%scripts/clans/clanAverageActivityModal.nut" import clanAverageActivityModal
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/social/crossplay.nut" import getSeparateLeaderboardPlatformValue
from "%scripts/leaderboard/requestLeaderboardData.nut" import convertLeaderboardData
from "%scripts/options/optionsCtors.nut" import create_option_switchbox
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/user/profileStates.nut" import userName
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/clans/clanBlacklistModal.nut" import openClanBlacklistWnd
from "%scripts/clans/clanLogModal.nut" import openClanLogWnd
from "%scripts/clans/clanCandidates.nut" import openClanRequestsWnd
from "%scripts/clans/modify/editClanModalhandler.nut" import openEditClanWnd
from "%scripts/clans/modify/upgradeClanModalHandler.nut" import openUpgradeClanWnd
from "%scripts/globalWorldWarScripts.nut" import isWorldWarEnabled, isWWSeasonActive
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/clans/clanTextInfo.nut" import getClanRequirementsText, checkUGCAllowed
from "%scripts/clans/clanModalHelpers.nut" import openComplainWnd, showClanRewardLog
from "%scripts/clans/clanRequests.nut" import requestMembership
from "%scripts/clans/clanInfoTable.nut" import ranked_column_prefix, get_clan_info_table, getFilteredClanData
from "%scripts/clans/clanSeasons.nut" import getShowInSquadronStatistics
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/clans/clanActions.nut" import getMyClanMemberPresence, requestMyClanData
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "string" import format
from "%sqstd/string.nut" import cutPrefix
from "%scripts/dagui_natives.nut" import clan_get_my_clan_tag, gchat_is_connected, is_myself_clan_moderator, clan_request_info, clan_request_leave
  , sync_handler_simulate_signal, clan_get_my_clan_name, clan_set_admin_editor_mode, set_char_cb
  , clan_get_researching_unit, clan_get_my_clan_id, clan_get_admin_editor_mode
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import buildTableRowNoPad
from "%scripts/clans/clanState.nut" import is_in_clan, myClanInfo
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/clans/clanPageView.nut" import getClanMemberFieldName, getClanInfoView, getWwRequestKey,
  getClanManagementView, getClanEloView, getClanActivityView, getClanStatsView, getClanMembersView

let { g_difficulty } = require("%scripts/difficulty.nut")
let wwLeaderboardData = require("%scripts/worldWar/operations/model/wwLeaderboardData.nut")
let { lbCategoryTypes } = require("%scripts/leaderboard/leaderboardCategoryType.nut")
let { contactPresence } = require("%scripts/contacts/contactPresence.nut")
let { leaderboardModel } = require("%scripts/leaderboard/leaderboardHelpers.nut")
let { wwLeaderboardsList } = require("%scripts/worldWar/handler/wwLeaderboard.nut")

function mkMemberCell(cell, nick) {
  let res = { text = cell.text, tdalign = cell.align }
  if (cell.textType != null)
    res.textType <- cell.textType
  if (cell.tooltip != null)
    res.tooltip <- cell.tooltip
  if (cell.isIcon)
    res.__update({ id = $"icon_{nick}", needText = false, imageType = "contactStatusImg", image = "",
      tooltip = cell.tooltip ?? "", width = "0.01@sf" })
  return res
}

let clanPageModal = class (BaseGuiHandlerWT) {
  wndType      = handlerType.MODAL
  sceneBlkName = "%gui/clans/clanPageModal.blk"

  clanIdStrReq = ""
  clanNameReq  = ""
  clanTagReq   = ""

  isClanInfo = true
  isMyClan = false
  myRights = []

  statsSortReverse = false
  statsSortBy      = ""
  clanData         = null
  curMode          = 0

  lbTableWeak = null
  isWorldWarMode = false
  curWwCategory = null
  curWwMembers = null
  wwRequestKey = null

  playerByRow      = null
  playerByRowLb    = null
  curPlayer        = null
  lastHoveredDataIdx = -1
  needFillModeListBox = true
  ugcAllowed = false

  function initScreen() {
    let callback = Callback(function(isUgcAllowed) {
      this.ugcAllowed = isUgcAllowed
      this.actualInitScreen()
    }, this)
    checkUGCAllowed(callback)
  }

  function actualInitScreen() {
    this.playerByRow   = []
    this.playerByRowLb = []

    if (this.clanIdStrReq == "" && this.clanNameReq == "" && this.clanTagReq == "") {
      this.goBack()
      return
    }
    this.curWwCategory = lbCategoryTypes.EVENTS_PERSONAL_ELO
    this.initLbTable()
    this.curMode = this.getCurDMode()
    this.setDefaultSort()
    this.reinitClanWindow()
  }

  setDefaultSort = @() this.statsSortBy = $"{ranked_column_prefix}{g_difficulty.getDifficultyByDiffCode(this.curMode).clanDataEnding}"

  function reinitClanWindow() {
    if (is_in_clan() &&
      (clan_get_my_clan_id() == this.clanIdStrReq ||
       clan_get_my_clan_name() == this.clanNameReq ||
       clan_get_my_clan_tag() == this.clanTagReq)) {
      requestMyClanData()
      let myClanInfoV = myClanInfo.get()
      if (!myClanInfoV)
        return

      this.clanData = myClanInfoV
      this.fillClanPage()
      return
    }
    if (this.clanIdStrReq == "" && this.clanNameReq == "" && this.clanTagReq == "")
      return

    this.taskId = clan_request_info(this.clanIdStrReq, this.clanNameReq, this.clanTagReq)
    if (this.taskId >= 0) {
      set_char_cb(this, this.slotOpCb)
      this.afterSlotOp = function() {
        this.clanData = get_clan_info_table(this.ugcAllowed)
        if (!this.clanData)
          return this.goBack()
        this.fillClanPage()
        broadcastEvent("ClanInfoAvailable", { clanId = this.clanData.id })
      }
      this.afterSlotOpError = function(_result) {
        this.goBack()
        return
      }
    }
    else {
      this.goBack()
      this.msgBox("unknown_identification", loc("charServer/updateError/13"),
        [["ok", function() {} ]], "ok")
      log(format("Failed to find clan by id: %s", this.clanIdStrReq))
      return
    }
  }

  function initLbTable() {
    this.lbTableWeak = LeaderboardTable.create({
      scene = this.scene.findObject("lb_table_nest")
      onCategoryCb = Callback(this.onCategory, this)
      onRowSelectCb = Callback(this.onSelectedPlayerIdxLb, this)
      onRowHoverCb = showConsoleButtons.get() ? Callback(this.onSelectedPlayerIdxLb, this) : null
      onRowDblClickCb = Callback(this.onUserCard, this)
      onRowRClickCb = Callback(this.onUserRClick, this)
    })
  }

  function onEventClanInfoUpdate(_params = {}) {
    if (this.clanIdStrReq == clan_get_my_clan_id()
        || (this.clanData && this.clanData.id == clan_get_my_clan_id())) {
      let myClanInfoV = myClanInfo.get()
      if (!myClanInfoV)
        return this.goBack()
      this.clanData = myClanInfoV
      this.fillClanPage()
    }
  }

  function onEventProfileUpdated(_p) {
    this.fillClanManagment()
  }

  function onEventContactsGroupUpdate(_p) {
    this.doWhenActiveOnce("reinitClanWindow")
  }

  function onEventContactsUpdated(_p) {
    this.doWhenActiveOnce("reinitClanWindow")
  }

  function fillClanInfoRow(id, text) {
    let obj = this.scene.findObject(id)
    if (!checkObj(obj))
      return

    obj.setValue(text)
  }

  function fillClanPage() {
    if (!checkObj(this.scene))
      return

    this.clanData = getFilteredClanData(this.clanData, this.ugcAllowed)
    let view = getClanInfoView(this.clanData)

    this.isMyClan = clan_get_my_clan_id() == this.clanData.id;
    this.scene.findObject("clan_loading").show(false)

    showObjById("clan-icon", true, this.scene)
    this.fillClanInfoRow("clan-region", view.regionText)
    this.fillClanInfoRow("clan-about", view.aboutText)
    this.fillClanInfoRow("clan-motto", view.mottoText)
    this.fillClanInfoRow("clan-prevChanges", view.lastChangesText)

    this.scene.findObject("nest_lock_clan_req").clan_locked = view.isLocked ? "yes" : "no"

    let headerTextObj = this.scene.findObject("clan_page_header_text")
    let clanTitleObj = this.scene.findObject("clan-title")
    if (checkObj(headerTextObj)) {
      headerTextObj.setValue(view.headerText)
      clanTitleObj.setValue("")
    }
    else
      clanTitleObj.setValue(view.titleText)

    this.scene.findObject("clan-memberCount-date").setValue(view.membersText)
    this.scene.findObject("clan-membershipReq").setValue(view.requirementsText)
    this.scene.findObject("update_stats_info_text").setValue(view.statsUpdateText)
    this.onceFillModeList(this.scene.findObject("clan_container"), this.getCurDMode(),
      getShowInSquadronStatistics)
    if (this.wwRequestKey != null && this.wwRequestKey != getWwRequestKey(this.clanData))
      this.requestWwMembersList()
    this.fillClanManagment()

    showObjById("clan_main_stats", true, this.scene)
    this.fillClanStats(this.clanData.astat)
    this.fillClanMemberList(this.clanData.members)
  }

  
  function onceFillModeList(scene, mode, statistics) {
    if(this.needFillModeListBox)
      this.fillModeListBox(scene, mode, statistics, this.getAdditionalTabsArray())
    this.needFillModeListBox = false
  }

  function fillClanRequirements() {
    if (!this.clanData)
      return

    this.scene.findObject("clan-membershipReq").setValue(
      getClanRequirementsText(this.clanData.membershipRequirements))
  }


  function fillClanManagment() {
    if (!this.clanData)
      return

    let { isMyClan, myRights, visible, requestsText, medals } = getClanManagementView(this.clanData)
    this.isMyClan = isMyClan
    this.myRights = myRights
    showObjectsByTable(this.scene, visible)

    let showRequestsBtn = this.scene.findObject("btn_showRequests")
    if (checkObj(showRequestsBtn)) {
      showRequestsBtn.setValue(requestsText)
      showRequestsBtn.wink = visible.btn_showRequests ? "yes" : "no"
    }

    if (visible.clan_awards_container) {
      let containerObj = this.scene.findObject("clan_awards_container")
      if (containerObj?.isValid() ?? false) {
        let markup = "".join(medals.map(@(m) "".concat("layeredIconContainer { size:t='@clanMedalSizeMin,",
          "@clanMedalSizeMin'; overflow:t='hidden' ",
          LayersIcon.getIconData(m.iconStyle, null, null, null, m.iconParams, m.iconConfig), "}")))
        this.guiScene.replaceContentFromText(containerObj, markup, markup.len(), this)
      }
    }

    this.updateAdminModeSwitch()
    this.updateUserOptionButton()
  }

  function getCurClan() {
    return this.clanData?.id
  }

  function updateUserOptionButton() {
    let userCardBtn = this.scene.findObject("btn_usercard")
    if (userCardBtn?.isValid())
      userCardBtn.setValue(locByVendor("mainmenu/btnProfile"))
    showObjectsByTable(this.scene, {
      btn_usercard      = this.curPlayer != null
      btn_user_options  = this.curPlayer != null && showConsoleButtons.get()
    })
  }

  function fillClanElo() {
    let { image, text } = getClanEloView(this.clanData.astat, this.curMode)
    let lbImageObj = this.scene.findObject("clan_elo_icon")
    if (checkObj(lbImageObj))
      lbImageObj["background-image"] = image
    this.fillClanInfoRow("clan_elo_value", text)
  }

  function fillClanActivity() {
    let activityTextObj = this.scene.findObject("clan_activity_value")
    let activityIconObj = this.scene.findObject("clan_activity_icon")
    if (!checkObj(activityTextObj) || !checkObj(activityIconObj))
      return

    let { image, text } = getClanActivityView(this.clanData.astat)
    activityTextObj.setValue(text)
    activityIconObj["background-image"] = image
    activityTextObj.show(true)
    activityIconObj.show(true)
  }

  function setCurDMode(mode) {
    saveLocalByAccount("wnd/clanDiffMode", mode)
  }

  function getCurDMode() {
    let diffMode = loadLocalByAccount(
      "wnd/clanDiffMode",
      getCurrentShopDifficulty().diffCode
    )

    let diff = g_difficulty.getDifficultyByDiffCode(diffMode)

    if (getShowInSquadronStatistics(diff))
      return diffMode
    return g_difficulty.REALISTIC.diffCode
  }

  function cp_onStatsModeChange(obj) {
    let tabObj = obj.getChild(obj.getValue())
    this.isWorldWarMode = tabObj?.isWorldWarMode == "yes"
    showObjById("clan_members_list_nest", !this.isWorldWarMode, this.scene)
    showObjById("lb_table_nest", this.isWorldWarMode, this.scene)
    showObjById("season_over_notice", this.isWorldWarMode && !isWWSeasonActive(), this.scene)

    this.curPlayer = null

    if (this.isWorldWarMode) {
      this.fillClanWwMemberList()
      return
    }

    let diffCode = tabObj.holderDiffCode.tointeger()
    let diff = g_difficulty.getDifficultyByDiffCode(diffCode)
    if (!getShowInSquadronStatistics(diff))
      return

    this.curMode = diffCode
    this.setCurDMode(this.curMode)
    this.updateSortingField()
    this.fillClanMemberList(this.clanData.members)
    this.fillClanElo()
    this.fillClanActivity()
  }

  function updateSortingField() {
    if (this.statsSortBy.len() >= ranked_column_prefix.len() &&
        this.statsSortBy.indexof(ranked_column_prefix) == 0)
      this.setDefaultSort()
  }

  function updateAdminModeSwitch() {
    let show = this.isClanInfo && is_myself_clan_moderator()
    let enable = clan_get_admin_editor_mode()
    local obj = this.scene.findObject("admin_mode_switch")
    if (!checkObj(obj)) {
      if (!show)
        return
      let containerObj = this.scene.findObject("header_buttons")
      if (!checkObj(containerObj))
        return
      let text = loc("clan/admin_mode")
      let markup = create_option_switchbox({
        id = "admin_mode_switch"
        value = enable
        textChecked = text
        textUnchecked = text
        cb = "onSwitchAdminMode"
      })
      this.guiScene.replaceContentFromText(containerObj, markup, markup.len(), this)
      obj = containerObj.findObject("admin_mode_switch")
      if (!checkObj(obj))
        return
    }
    else
      obj.setValue(enable)
    obj.show(show)
  }

  function onSwitchAdminMode() {
    this.enableAdminMode(!clan_get_admin_editor_mode())
  }

  function enableAdminMode(enable) {
    if (enable == clan_get_admin_editor_mode())
      return
    if (enable && (!this.isClanInfo || !is_myself_clan_moderator()))
      return
    clan_set_admin_editor_mode(enable)
    this.fillClanManagment()
    this.onSelectUser()
  }

  function onShowRequests() {
    if ((!this.isMyClan || !isInArray("MEMBER_ADDING", this.myRights)) && !clan_get_admin_editor_mode())
      return;

    openClanRequestsWnd(this.clanData.candidates, this.clanData.id, this)
  }

  function onLockNewReqests() {
    let value = clanMembershipAcceptance.getValue(this.clanData)
    clanMembershipAcceptance.setValue(this.clanData, !value, this)
  }

  function onLeaveClan() {
    if (!this.isMyClan)
      return;

    this.msgBox("leave_clan", loc("clan/leaveConfirmation"),
      [
        ["yes", function() {
          this.leaveClan();
        }],
        ["no",  function() {} ],
      ], "no", { cancel_fn = function() {} })
  }

  function leaveClan() {
    if (!is_in_clan())
      return this.afterClanLeave()

    this.taskId = clan_request_leave()

    if (this.taskId >= 0) {
      set_char_cb(this, this.slotOpCb)
      this.showTaskProgressBox()
      sync_handler_simulate_signal("clan_info_reload")
      this.afterSlotOp = function() {
        updateGamercards()
        if (this.isValid())
          this.msgBox("left_clan", loc("clan/leftClan"),
            [["ok", function() { if (this.isValid()) this.afterClanLeave() } ]], "ok")
      }
    }
  }

  function afterClanLeave() {
    this.goBack()
  }

  function fillClanStats(data) {
    let clanTableObj = this.scene.findObject("clan_stats_table");
    let { header, rows } = getClanStatsView(data)
    let rowHeader = [{ width = "0.25pw" }].extend(header.map(@(h) { image = h.image,
      imageRawParams = "input-transparent:t='yes';", tooltip = h.tooltip, tdalign = "center", active = false }))
    let markup = [buildTableRowNoPad("row_0", rowHeader, null,
      "class:t='smallIconsStyle'; background-color:t='@separatorBlockColor'")]
    foreach (idx, row in rows)
      markup.append(buildTableRowNoPad($"row_{idx + 1}", [{ text = row.name, active = false, tdalign = "left" }]
        .extend(row.cells.map(@(text) { text, active = false, tdalign = "center" })), null, ""))
    let rowBlock = "".join(markup)
    this.guiScene.replaceContentFromText(clanTableObj, rowBlock, rowBlock.len(), this)
  }

  function fillClanWwMemberList() {
    if (this.curWwMembers == null)
      this.updateCurWwMembers() 
    this.lbTableWeak.updateParams(
      leaderboardModel,
      wwLeaderboardsList,
      this.curWwCategory,
      { lbMode = "ww_users_clan" })

    this.sortWwMembers()
    this.playerByRowLb = this.curWwMembers.map(@(member) member.name)
    this.curPlayer = null
    let myPos = this.curWwMembers.findindex(@(member) member.name == userName.get()) ?? -1
    this.lbTableWeak.fillTable(this.curWwMembers, null, myPos, true, true)

    this.updateUserOptionButton()
  }

  function sortWwMembers() {
    let field = this.curWwCategory.field
    let addField = lbCategoryTypes.EVENTS_PERSONAL_ELO.field
    local idx = 0
    this.curWwMembers.sort(@(a, b) (b?[field] ?? 0) <=> (a?[field] ?? 0)
      || (b?[addField] ?? 0) <=> (a?[addField] ?? 0))

    this.curWwMembers = this.curWwMembers.map(@(member) member.__update({ pos = idx++ }))
  }

  function fillClanMemberList(membersData) {
    let { header, rows } = getClanMembersView(membersData, { isMyClan = this.isMyClan, diffCode = this.curMode,
      sortBy = this.statsSortBy, isSortReverse = this.statsSortReverse, historyDepth = this.clanData?.historyDepth })
    let headerRow = [{ text = "#clan/number", width = "0.1@sf" }].extend(header.map(function(h) {
      let cell = { id = h.id, text = h.text, tdalign = h.align, callback = "onStatsCategory", active = h.active,
        tooltip = h.tooltip }
      
      if (h.isIcon)
        cell.width <- "0.01@sf"
      return cell
    }))

    this.playerByRow = rows.map(@(row) row.nick)
    this.curPlayer = null
    let markup = [buildTableRowNoPad("row_header", headerRow, null, "isShortLeaderBoardHeader:t='yes'")]
    foreach (idx, row in rows)
      markup.append(buildTableRowNoPad($"row_{idx}",
        [{ text = row.posText }].extend(row.cells.map(@(cell) mkMemberCell(cell, row.nick))),
        idx % 2 != 0, row.isMainPlayer ? "mainPlayer:t='yes';" : ""))
    let data = "".join(markup)

    this.guiScene.setUpdatesEnabled(false, false)
    let tblObj = this.scene.findObject("clan_members_list")
    this.guiScene.replaceContentFromText(tblObj, data, data.len(), this)
    this.guiScene.setUpdatesEnabled(true, true)

    this.onSelectUser()
    this.updateMembersStatus()
  }

  function onEventClanRoomMembersChanged(params = {}) {
    if (!this.isMyClan)
      return

    let presence = params?.presence ?? contactPresence.UNKNOWN
    let nick = params?.nick ?? ""

    if (nick == "") {
      this.updateMembersStatus()
      return
    }

    let myClanInfoV = myClanInfo.get()
    if (!("members" in myClanInfoV))
      return

    let member = u.search(
      myClanInfoV.members,
      function (member) { return member.nick == nick }
    )

    if (member) {
      member.onlineStatus = presence
      this.drawIcon(nick, presence)
    }
  }

  function onEventClanRquirementsChanged(_params) {
    this.fillClanRequirements()
  }

  function updateMembersStatus() {
    if (!this.isMyClan)
      return
    if (!gchat_is_connected())
      return
    let myClanInfoV = myClanInfo.get()
    if ("members" not in myClanInfoV)
      return

    foreach (it in myClanInfoV.members) {
      it.onlineStatus = getMyClanMemberPresence(it.nick)
      this.drawIcon(it.nick, it.onlineStatus)
    }
  }

  function drawIcon(nick, presence) {
    let gObj = this.scene.findObject("clan_members_list")
    let imgObj = gObj.findObject($"img_icon_{nick}")
    if (!checkObj(imgObj))
      return

    imgObj["background-image"] = presence.getIcon()
    imgObj["background-color"] = presence.getIconColor()
    imgObj["tooltip"] = loc(presence.getTooltip())
  }

  function onStatsCategory(obj) {
    if (!obj)
      return
    let value = obj.id
    let sortBy = getClanMemberFieldName(value, this.curMode)

    if (this.statsSortBy == sortBy)
      this.statsSortReverse = !this.statsSortReverse
    else {
      this.statsSortBy = sortBy
      this.statsSortReverse = false
    }
    defer(function() {
      if (this == null)
        return
      this.fillClanMemberList(this.clanData.members)
    }.bindenv(this))
  }

  function onSelectUser(obj = null) {
    if (showConsoleButtons.get())
      return
    obj = obj ?? this.scene.findObject("clan_members_list")
    if (!checkObj(obj))
      return

    let dataIdx = obj.getValue() - 1 
    this.onSelectedPlayerIdx(dataIdx)
  }

  function onRowHover(obj) {
    if (!showConsoleButtons.get())
      return
    if (!checkObj(obj))
      return

    let isHover = obj.isHovered()
    let dataIdx = to_integer_safe(cutPrefix(obj.id, "row_", ""), -1, false)
    if (isHover == (dataIdx == this.lastHoveredDataIdx))
     return

    this.lastHoveredDataIdx = isHover ? dataIdx : -1
    this.onSelectedPlayerIdx(this.lastHoveredDataIdx)
  }

  function onSelectedPlayerIdx(dataIdx) {
    this.curPlayer = this.playerByRow?[dataIdx]
    this.updateUserOptionButton()
  }

  function onSelectedPlayerIdxLb(dataIdx) {
    this.curPlayer = this.playerByRowLb?[dataIdx]
    this.updateUserOptionButton()
  }

  function onChangeMembershipRequirementsWnd() {
    loadHandler(clanChangeMembershipReqWnd,
      {
        clanData = this.clanData,
        owner = this,
      })
  }

  function onOpenClanBlacklist() {
    openClanBlacklistWnd(this.clanData)
  }

  function onUserCard() {
    if (this.curPlayer)
      gui_modal_userCard({ name = this.curPlayer })
  }

  function onUserRClick() {
    this.openUserRClickMenu()
  }

  function openUserRClickMenu() {
    if (!this.curPlayer)
      return

    let curMember = u.search(this.clanData.members, (@(member) member.nick == this.curPlayer).bindenv(this))
    if (!curMember)
      return

    playerContextMenu.showMenu(null, this, {
      uid = curMember.uid
      playerName = curMember.nick
      clanData = this.clanData
    })
  }

  function onMembershipReq(_obj = null) {
    let curClan = this.getCurClan()
    if (curClan)
      requestMembership(curClan)
  }

  function onClanAverageActivity(_obj = null) {
    if (this.clanData)
      clanAverageActivityModal.open(this.clanData)
  }

  function onClanVehicles(_obj = null) {
    vehiclesModal.open(@(unit) unit.isSquadronVehicle() && unit.isVisibleInShop(), {
      wndTitleLocId = "clan/vehicles"
      lastSelectedUnit = getAircraftByName(clan_get_researching_unit())
      extendedFilters = true
    })
  }

  function onClanSquads(_obj = null) {
    if (this.clanData)
      MyClanSquadsListModal.open()
  }

  function onClanLog(_obj = null) {
    if (this.clanData)
      openClanLogWnd(this.clanData.id)
  }

  function onClanSeasonRewardLog(_obj = null) {
    if (this.clanData)
      showClanRewardLog(this.clanData)
  }

  function onEventClanMembershipRequested(_p) {
    this.fillClanManagment()
  }

  function onEventClanMemberDismissed(_p) {
    if (clan_get_admin_editor_mode())
      sync_handler_simulate_signal("clan_info_reload")

    if (clan_get_admin_editor_mode())
      this.reinitClanWindow()
  }

  function onEditClanInfo() {
    openEditClanWnd(this.clanData, this)
  }

  function onUpgradeClan() {
    openUpgradeClanWnd(this.clanData, this)
  }

  function onClanComplain() {
    openComplainWnd(this.clanData)
  }

  function goBack() {
    if (clan_get_admin_editor_mode())
      clan_set_admin_editor_mode(false)
    BaseGuiHandlerWT.goBack.call(this)
  }

  function onUserOption() {
    this.openUserRClickMenu()
  }

  function onEventClanMembersUpgraded(p) {
    if (clan_get_admin_editor_mode() && p.clanId == this.clanIdStrReq)
      this.reinitClanWindow()
  }

  function onEventClanMemberRoleChanged(_p) {
    if (clan_get_admin_editor_mode())
      this.reinitClanWindow()
  }

  function onEventClanMembershipAcceptanceChanged(_p) {
    if (clan_get_admin_editor_mode())
      this.reinitClanWindow()
  }

  function onCategory(_obj) {
  }

  function getWndHelpConfig() {
    let res = {
      textsBlk = "%gui/clans/clanPageModalHelp.blk"
      objContainer = this.scene.findObject("clan_container")
    }

    let links = [
      { obj = ["clan_activity_icon", "clan_activity_value"]
        msgId = "hint_clan_activity"
      }

      { obj = ["clan_elo_icon", "clan_elo_value"]
        msgId = "hint_clan_elo"
      }

      { obj = "img_td_1"
        msgId = "hint_air_kills"
      }

      { obj = "img_td_2"
        msgId = "hint_ground_kills"
      }

      { obj = "img_td_3"
        msgId = "hint_death"
      }

      { obj = "img_td_4"
        msgId = "hint_time_pvp_played"
      }

      { obj = "txt_activity"
        msgId = "hint_membership_activity"
      }
    ]

    res.links <- links
    return res
  }

  function requestWwMembersList() {
    this.wwRequestKey = getWwRequestKey(this.clanData)
    let cb = Callback(function(membersData) {
        
        if (membersData?.error != null)
          this.wwRequestKey = ""
        this.updateCurWwMembers(membersData)
        this.updateWwMembersList()
      }, this)
    wwLeaderboardData.requestWwLeaderboardData(
      "ww_users_clan",
      {
        gameMode = "ww_users_clan"
        table    = "season"
        group    = this.clanData.id.tostring()
        start    = 0
        count    = this.clanData.mlimit
        category = lbCategoryTypes.EVENTS_PERSONAL_ELO.field
      },
      @(membersData) cb(membersData))
  }

  function getAdditionalTabsArray() {
    if (!isWorldWarEnabled() || !hasFeature("WorldWarLeaderboards"))
      return []

    if (getSeparateLeaderboardPlatformValue() && !hasFeature("ConsoleSeparateWWLeaderboards"))
      return []

    this.requestWwMembersList()
    return [{
      id = "worldwar_mode"
      hidden = false
      tabName = loc("userlog/page/worldWar")
      selected = false
      isWorldWarMode = true
      tooltip = loc("worldwar/ClanMembersLeaderboard/tooltip")
    }]
  }

  function getDefaultWwMemberData(member) {
    return {
      idx = -1
      _id = member.uid.tointeger()
      unit_rank = { value_total = member?.max_unit_rank ?? 1 }
    }
  }

  function updateDataByUnitRank(membersData) {
    let res = {}
    foreach (member in this.clanData.members) {
      res[member.nick] <- this.getDefaultWwMemberData(member)
      let data = u.search(membersData, @(inst) inst?._id == member.uid.tointeger())
      if (data != null)
        res[member.nick].__update(data)
    }
    return res
  }

  function updateCurWwMembers(membersData = {}) {
    this.curWwMembers = convertLeaderboardData(
      this.updateDataByUnitRank(membersData)).rows
  }


  function updateWwMembersList() {
    if (!this.isClanInfo)
      return

    if (this.isWorldWarMode)
      this.fillClanWwMemberList()
  }
}
register_gui_handler("clanPageModal", clanPageModal)

return freeze({ clanPageModal })
