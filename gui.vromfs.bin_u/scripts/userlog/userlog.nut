from "dagor.workcycle" import defer
import "%scripts/penitentiary/antiCheat.nut" as antiCheat
import "%scripts/utils/getNavigationImagesText.nut" as getNavigationImagesText
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/utils_sa.nut" import getObjIdByPrefix
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child_by_value, move_mouse_on_obj
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/userLog/userlogUtils.nut" import saveOnlineJob, getUserLogsList, markUserlogPageSeen, markUserlogItemSeen
from "%scripts/userLog/userlogPages.nut" import userlogPages, gerRecentItemsLogs, getNewMessagesByPages
from "%scripts/userLog/userlogPlainText.nut" import get_userlog_plain_text
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_SEARCH, USEROPT_USERLOG_FILTER
from "%scripts/tasker.nut" import restoreCharCallback, addTask
from "%scripts/social/crossplay.nut" import isCrossPlayEnabled
from "%scripts/unlocks/battleTasksHandler.nut" import guiStartBattleTasksWnd
from "%scripts/popups/popups.nut" import addPopup
from "%scripts/userLog/userlogViewData.nut" import getUserlogViewData
from "%scripts/items/prizesDargView.nut" import getRewardsListDargView
from "%scripts/matchingRooms/sessionLobbyActions.nut" import joinBattle
from "%scripts/invites/invites.nut" import showLeaveSessionFirstPopup
from "%scripts/gamercard/gamercard.nut" import updateGamercards, getGamercardOwner
from "%scripts/clans/clanTextInfo.nut" import checkUGCAllowed
from "%scripts/dargScreenBridge.nut" import locText
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/userLog/getUserLogBattleRewardTooltip.nut" import getRewardViewForLog
from "%appGlobals/userLog/userLogScreenState.nut" import userLogScreen, setUserLogField, resetUserLogScreen, battleUserLogId, battleUserLogBlocked
from "%scripts/options/options.nut" import get_gui_option_in_mode, set_gui_option_in_mode
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/hud/serverMessages.nut" import getErrorText
from "eventbus" import eventbus_send, eventbus_subscribe
from "%sqstd/platform.nut" import isPC
from "string" import format
from "guiOptions" import get_gui_option, setGuiOptionsMode, getGuiOptionsMode
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_natives.nut" import copy_to_clipboard, set_char_cb
from "%globalScripts/loc_helpers.nut" import locByVendor, getVendorLocId
from "%scripts/dagui_library.nut" import *

let actionByLogType = {
  [EULT_PUNLOCK_ACCEPT]       = @(_log) guiStartBattleTasksWnd(),
  [EULT_PUNLOCK_EXPIRED]      = @(_log) guiStartBattleTasksWnd(),
  [EULT_PUNLOCK_CANCELED]     = @(_log) guiStartBattleTasksWnd(),
  [EULT_PUNLOCK_NEW_PROPOSAL] = @(_log) guiStartBattleTasksWnd(),
  [EULT_PUNLOCK_ACCEPT_MULTI] = @(_log) guiStartBattleTasksWnd(),
  [EULT_INVITE_TO_TOURNAMENT] = function (logObj) {
    let battleId = logObj?.battleId
    if (battleId == null)
      return

    if (!isInMenu.get())
      return showLeaveSessionFirstPopup()

    if (!antiCheat.showMsgboxIfEacInactive({ enableEAC = true }))
      return

    if (!isCrossPlayEnabled())
      return addPopup(null, colorize("warningTextColor", locByVendor("xbox/crossPlayRequired")))

    log($"join to tournament battle with id {battleId}")
    defer(@() joinBattle(logObj.battleId))
  }
}


let UserLogHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/userlog.blk"

  fullLogs = null 
  logs = null 
  listObj = null
  curPage = null

  nextLogId = 0
  logsPerPage = 10
  haveNext = false

  selectedIndex = 0
  currentLog = null

  slotbarActions = [ "take", "showroom", "infantry_camouflage",
    "testflight", "sec_weapons", "weapons", "info" ]

  logRowTplName = "%gui/userLog/userLogRow.tpl"

  ugcAllowed = false

  function initScreen() {
    let callback = Callback(function(isUgcAllowed) {
      this.ugcAllowed = isUgcAllowed
      this.actualInitScreen()
    }, this)
    checkUGCAllowed(callback)
  }

  function actualInitScreen() {
    if (!checkObj(this.scene))
      return this.goBack()

    this.listObj = this.scene.findObject("items_list")

    this.fillTabs()
  }

  function fillTabs() {
    this.mainOptionsMode = getGuiOptionsMode()
    setGuiOptionsMode(OPTIONS_MODE_SEARCH)
    let value = get_gui_option(USEROPT_USERLOG_FILTER)
    let curIdx = (value in userlogPages) ? value : 0

    let view = {
      tabs = []
    }
    foreach (idx, page in userlogPages) {
      if (page?.reqFeature && !hasFeature(page.reqFeature))
        continue
      view.tabs.append({
        id = $"page_{idx}"
        cornerImg = "#ui/gameuiskin#new_icon.svg"
        cornerImgId =$"img_new_{page.id}"
        cornerImgSmall = true
        tabName = $"#{getVendorLocId($"userlog/page/{page.id}")}"
        navImagesText = getNavigationImagesText(idx, userlogPages.len())
      })
    }
    let data = handyman.renderCached("%gui/frameHeaderTabs.tpl", view)
    let tabsObj = this.scene.findObject("tabs_list")
    this.guiScene.replaceContentFromText(tabsObj, data, data.len(), this)
    this.updateTabNewIconWidgets()

    tabsObj.setValue(curIdx)
  }

  getNewMessagesByPages = getNewMessagesByPages

  function initPage(page) {
    if (!page)
      return
    this.curPage = page

    this.fullLogs = getUserLogsList(this.curPage)
    this.logs = this.fullLogs.filter(@(p) !p?.isDubTrophy)
    this.guiScene.replaceContentFromText(this.listObj, "", 0, this)
    this.nextLogId = 0
    this.haveNext = false
    this.addLogsPage()
    let childrenCount = this.listObj.childrenCount() - (this.haveNext ? 1 : 0)
    if (this.selectedIndex < childrenCount || childrenCount > 0) {
      this.selectedIndex = clamp(this.selectedIndex, 0, childrenCount - 1)
      this.listObj.setValue(this.selectedIndex);
    }
    move_mouse_on_child_by_value(this.listObj)

    let msgObj = this.scene.findObject("middle_message")
    msgObj.show(this.logs.len() == 0)
    if (this.logs.len() == 0)
      msgObj.setValue(loc("userlog/noMessages"))
    this.setCurrentLogForCopy()
  }

  function setCurrentLogForCopy() {
    this.currentLog = this.logs?[this.selectedIndex]
    if(this.currentLog != null && ![EULT_EARLY_SESSION_LEAVE, EULT_SESSION_RESULT].contains(this.currentLog.type))
      this.currentLog = null
  }

  function addLogsPage() {
    if (this.nextLogId >= this.logs.len())
      return

    this.guiScene.setUpdatesEnabled(false, false)
    let showTo = (this.nextLogId + this.logsPerPage < this.logs.len()) ? this.nextLogId + this.logsPerPage : this.logs.len()

    local data = ""
    for (local i = this.nextLogId; i < showTo; i++)
      if (i != this.nextLogId || !this.haveNext) {
        let rowName = $"row{this.logs[i].idx}"
        data = "".concat(data, format("expandable { id:t='%s' } ", rowName))
      }
    this.guiScene.appendWithBlk(this.listObj, data, this)

    for (local i = this.nextLogId; i < showTo; i++)
      this.fillLog(this.logs[i])
    this.nextLogId = showTo

    this.haveNext = this.nextLogId < this.logs.len()
    if (this.haveNext)
      this.addNextButton(this.logs[this.nextLogId])

    this.guiScene.setUpdatesEnabled(true, true)
  }

  function fillLog(logObj) {
    let rowName =$"row{logObj.idx}"
    let rowObj = this.listObj.findObject(rowName)
    let rowData = getUserlogViewData(logObj, this.ugcAllowed)
    if ((rowData?.descriptionBlk ?? "") != "")
      rowData.hasExpandImg <- true
    let viewBlk = handyman.renderCached(this.logRowTplName, rowData)

    this.guiScene.replaceContentFromText(rowObj, viewBlk, viewBlk.len(), this)

    if (logObj.type != EULT_SESSION_RESULT) 
      rowObj.tooltip = rowData.tooltip

    if (logObj.enabled)
      rowObj.status = "owned"
  }

  function addNextButton(logObj) {
    let rowName =$"row{logObj.idx}"
    local rowObj = this.listObj.findObject(rowName)
    if (!rowObj) {
      let data = format("expandable { id:t='%s' } ", rowName)
      this.guiScene.appendWithBlk(this.listObj, data, this)
      rowObj = this.listObj.findObject(rowName)
    }

    let viewBlk = handyman.renderCached(this.logRowTplName,
      {
        middle = loc("userlog/showMore")
      })
    this.guiScene.replaceContentFromText(rowObj, viewBlk, viewBlk.len(), this)
  }

  function saveOnlineJobWithUpdate() {
    this.taskId = saveOnlineJob()
    log("saveOnlineJobWithUpdate")
    if (this.taskId >= 0) {
      set_char_cb(this, this.slotOpCb)
      this.afterSlotOp = this.updateTabNewIconWidgets
    }
  }

  function markCurrentPageSeen() {
    if (markUserlogPageSeen(this.fullLogs))
      this.saveOnlineJobWithUpdate()
  }

  function markItemSeen(index) {
    if (markUserlogItemSeen(this.logs?[index]))
      this.saveOnlineJobWithUpdate()
  }

  function updateTabNewIconWidgets() {
    if (!checkObj(this.scene))
      return

    let newMsgs = this.getNewMessagesByPages()
    foreach (idx, count in newMsgs) {
      let obj = this.scene.findObject($"img_new_{userlogPages[idx].id}")
      if (checkObj(obj))
        obj.show(count > 0)
    }
    updateGamercards()
  }

  function goBack() {
    this.markCurrentPageSeen()

    restoreCharCallback()
    this.afterSlotOp = null;
    this.taskId = null

    this.restoreMainOptions()
    BaseGuiHandlerWT.goBack.call(this)
  }

  function onUserLog(_obj) {
    this.goBack()
  }

  function onItemSelect(obj) {
    if (!obj)
      return

    let index = obj.getValue();
    let childrenCount = obj.childrenCount()
    if (index != this.selectedIndex && this.selectedIndex != -1) {
      this.markItemSeen(this.selectedIndex);
      if (this.selectedIndex < childrenCount)
        obj.getChild(this.selectedIndex).status = ""
    }
    this.selectedIndex = index;

    if (this.haveNext && this.selectedIndex == (childrenCount - 1)) {
      this.addLogsPage()
      obj.setValue(this.selectedIndex)
    }

    this.setCurrentLogForCopy()

    this.guiScene.applyPendingChanges(false)
    let childObj = obj.getChild(this.selectedIndex)
    if (!checkObj(childObj))
      return

    childObj.scrollToView()
    move_mouse_on_obj(childObj)
  }

  function onChangePage(obj) {
    let value = obj.getValue()
    if (value < 0 || value >= obj.childrenCount())
      return

    let idx = to_integer_safe(getObjIdByPrefix(obj.getChild(value), "page_"), -1)
    this.switchPage(userlogPages?[idx], value)
  }

  function switchPage(newPage, value) {
    if (!newPage || newPage == this.curPage)
      return

    if (this.logs) {
      this.markCurrentPageSeen()
      this.updateTabNewIconWidgets()
    }
    this.initPage(newPage)
    set_gui_option_in_mode(USEROPT_USERLOG_FILTER, value, OPTIONS_MODE_SEARCH)
    updateGamercards()
  }

  function onRefresh(_obj) {
    if (this.logs) {
      this.markCurrentPageSeen()
      this.updateTabNewIconWidgets()
    }
    this.initPage(this.curPage)
    updateGamercards()
  }

  function onUpdateItemsDef() {
    if (this.logs)
      for (local i = 0; i < this.nextLogId; i++) {
        let logObj = this.logs[i]
        if (isInArray(logObj.type, [ EULT_INVENTORY_ADD_ITEM, EULT_OPEN_TROPHY ])) {
          this.fillLog(logObj)
        }
      }
  }

  function onEventItemsShopUpdate(_params) {
    this.doWhenActiveOnce("onUpdateItemsDef")
  }

  function onUserLogAction(obj) {
    this.doLogAction(obj?.logIdx?.tointeger())
  }

  function doLogAction(logIdx) {
    let logObj = logIdx != null
      ? u.search(this.logs, @(l) l.idx == logIdx)
      : this.logs?[this.selectedIndex]
    if (!logObj)
      return

    actionByLogType?[logObj.type](logObj)
  }

  function copyToClipboard() {
    if(this.currentLog == null)
      return
    copy_to_clipboard(get_userlog_plain_text(this.currentLog))
  }
}

register_gui_handler("UserLogHandler", UserLogHandler)

let tabKey = @(idx) $"userlog_tab_{idx}"
let mkLbItemView = @(i) i.__merge({ name = locText(i.name) })


let descPartView = {
  item = @(p) p
  
  image = @(p) { kind = "image", image = (p?.isAnimated ?? false) ? format(p.image, 0) : p.image, size = p.size }
  text = @(p) p
  itemName = @(p) p
  link = @(p) p
  hint = @(p) p
  prizes = @(p) { kind = "prizes", view = getRewardsListDargView(p.view) }
  lbStats = @(p) { kind = "lbStats", items = p.items.map(mkLbItemView) }
}


let mkFlatPartsView = @(parts) parts.map(@(p) descPartView?[p.kind]?(p)).filter(@(p) p != null)
let mkDescPartsView = @(parts) parts.map(@(p) p.kind == "hflow" ? { kind = "hflow", parts = mkFlatPartsView(p.parts) }
  : descPartView?[p.kind]?(p)).filter(@(p) p != null)

let mkBattleRewardView = @(r) { name = r.name, count = $"{r?.count ?? ""}", wp = $"{r?.wp ?? ""}",
  exp = $"{r?.exp ?? ""}", tooltipId = r?.battleRewardTooltipId }

function mkUserLogRow(logObj, isUgcAllowed) {
  let v = getUserlogViewData(logObj, isUgcAllowed)
  let bonus = v?.logBonus
  return {
    idx = logObj.idx
    name = v.name
    time = v?.time ?? ""
    tooltip = v?.tooltip ?? ""
    logImg = v?.logImg
    logImg2 = v?.logImg2
    isCountryIcon = v?.logImg2Params != null
    bonus = bonus == null ? null : { image = bonus["background-image"], tooltip = bonus.tooltip, bonusType = bonus.bonusType }
    buttonName = v?.buttonName
    isNew = logObj.enabled
    hasDetails = (v?.descriptionBlk ?? "") != ""
    descParts = mkDescPartsView(v.descParts)
    battleRewards = (v?.battleRewards ?? []).map(mkBattleRewardView)
    description = v.isMissionExtrLog ? "" : (v?.description ?? "")
    extrItems = v?.extrItems ?? []
    compensation = v?.compensation ?? ""
    descriptionBottom = v?.descriptionBottom ?? ""
    copyHint = logObj.type == EULT_SESSION_RESULT && isPC ? loc("userlog/copyToClipboard") : ""
  }
}

local battleUserLog = null
local lastBattleUserLogId = 0
function closeBattleUserLog(_ = null) {
  if (battleUserLog == null)
    return
  battleUserLog = null
  battleUserLogId.set(null)
  battleUserLogBlocked.set(true)
  resetUserLogScreen()
}

let BattleUserLog = class (UserLogHandler) {
  tabPages = null
  owner = null
  id = null
  itemsUpdatePending = false

  constructor(owner, id) {
    this.owner = owner
    this.id = id
  }

  isValid = @() battleUserLog == this && this.owner.isValid()

  function actualInitScreen() {
    this.tabPages = userlogPages.filter(@(p) p?.reqFeature == null || hasFeature(p.reqFeature))
    setUserLogField("tabs", this.tabPages.map(@(p, idx) { id = tabKey(idx), tabName = locByVendor($"userlog/page/{p.id}") }))
    this.updateTabNewIconWidgets()
    let value = get_gui_option_in_mode(USEROPT_USERLOG_FILTER, OPTIONS_MODE_SEARCH)
    this.selectTab(value in this.tabPages ? value : 0)
  }

  function selectTab(idx) {
    if (this.tabPages?[idx] == null)
      return
    setUserLogField("curTabIdx", idx)
    this.switchPage(this.tabPages[idx], idx)
  }

  function initPage(page) {
    if (!page)
      return
    this.curPage = page
    this.fullLogs = getUserLogsList(page)
    this.logs = this.fullLogs.filter(@(p) !p?.isDubTrophy)
    this.nextLogId = 0
    setUserLogField("rows", [])
    this.addLogsPage()
    
    if (this.nextLogId > 0)
      this.selectedIndex = clamp(this.selectedIndex, 0, this.nextLogId - 1)
    setUserLogField("selectedIdx", this.selectedIndex)
    setUserLogField("noLogsText", this.logs.len() == 0 ? loc("userlog/noMessages") : "")
    this.setCurrentLogForCopy()
  }

  function addLogsPage() {
    let showTo = min(this.nextLogId + this.logsPerPage, this.logs.len())
    let rows = []
    for (local i = this.nextLogId; i < showTo; i++)
      rows.append(mkUserLogRow(this.logs[i], this.ugcAllowed))
    this.nextLogId = showTo
    let hasMore = showTo < this.logs.len()
    userLogScreen.mutate(@(s) s.__update({ rows = [].extend(s.rows, rows), hasMore }))
  }

  function fillLog(logObj) {
    let row = mkUserLogRow(logObj, this.ugcAllowed)
    userLogScreen.mutate(@(s) s.rows = s.rows.map(@(r) r.idx == row.idx ? row : r))
  }

  function selectRow(idx) {
    if (idx == this.selectedIndex || idx < 0 || idx >= this.logs.len() || idx > this.nextLogId)
      return
    this.markItemSeen(this.selectedIndex)
    let seenIdx = this.selectedIndex
    if (userLogScreen.get().rows?[seenIdx].isNew ?? false) {
      
      this.logs[seenIdx].enabled = false
      userLogScreen.mutate(@(s) s.rows = s.rows.map(@(r, i) i == seenIdx ? r.__merge({ isNew = false }) : r))
    }
    this.selectedIndex = idx
    if (idx == this.nextLogId)
      this.addLogsPage()
    setUserLogField("selectedIdx", idx)
    this.setCurrentLogForCopy()
  }

  function updateTabNewIconWidgets() {
    let newTabs = {}
    foreach (pageIdx, count in this.getNewMessagesByPages()) {
      let tabIdx = this.tabPages.indexof(userlogPages[pageIdx])
      if (tabIdx != null)
        newTabs[tabKey(tabIdx)] <- count > 0
    }
    setUserLogField("newTabs", newTabs)
    updateGamercards()
  }

  function saveOnlineJobWithUpdate() {
    let taskId = saveOnlineJob()
    this.taskId = taskId
    let onResult = Callback(function(result = 0) {
      if (this.taskId != taskId)
        return
      this.taskId = null
      eventbus_send("request_show_banned_status_msgbox", { showBanOnly = true })
      if (result == 0)
        this.updateTabNewIconWidgets()
      else
        this.owner.msgBox("char_connecting_error", getErrorText(result), [["ok", @() null]], "ok")
    }, this)
    addTask(taskId, null, onResult, onResult)
  }

  function goBack() {
    if (markUserlogPageSeen(this.fullLogs))
      saveOnlineJob()
    closeBattleUserLog()
    updateGamercards()
  }
}

function updateBattleUserLog(_ = null) {
  let wnd = battleUserLog
  if (wnd == null)
    return
  if (!wnd.owner.isValid())
    return closeBattleUserLog()
  let onTop = wnd.owner == getGamercardOwner()
  battleUserLogBlocked.set(!onTop || !wnd.owner.isSceneActiveNoModals())
  battleUserLogId.set(onTop ? wnd.id : null)
}

let canUseUserLog = @(owner) owner == getGamercardOwner() && owner.isSceneActiveNoModals()

function toggleBattleUserLog(p) {
  let owner = p.caller
  if (!canUseUserLog(owner))
    return
  if (battleUserLog?.owner == owner)
    return battleUserLog.goBack()
  battleUserLog = BattleUserLog(owner, ++lastBattleUserLogId)
  resetUserLogScreen()
  updateBattleUserLog()
  battleUserLog.initScreen()
}

addListenersWithoutEnv({
  BattleUserLogToggle = toggleBattleUserLog
  ActiveHandlersChanged = updateBattleUserLog
  WaitBoxCreated = updateBattleUserLog
  ModalWndDestroy = updateBattleUserLog
  CloseBattleDargModals = closeBattleUserLog
  GuiSceneCleared = closeBattleUserLog
  ItemsShopUpdate = function(_) {
    let wnd = battleUserLog
    if (wnd == null || wnd.itemsUpdatePending)
      return
    wnd.itemsUpdatePending = true
    wnd.owner.doWhenActive(function() {
      if (wnd.isValid())
        wnd.onUpdateItemsDef()
      wnd.itemsUpdatePending = false
    })
  }
})

addTooltipCardView("USER_LOG_REWARD", function(_id, params, _) {
  let view = getRewardViewForLog(battleUserLog?.logs, params)
  return view.rows.len() == 0 ? null : { view, side = "outside" }
})

let logActions = {
  tab = @(h, p) h.selectTab(p.idx)
  select = @(h, p) h.selectRow(p.idx)
  logAction = @(h, p) h.doLogAction(p?.logIdx)
  refresh = @(h, _) h.onRefresh(null)
}
eventbus_subscribe("battleUserLog.action", function(p) {
  let wnd = battleUserLog
  if (wnd == null || p?.id != wnd.id)
    return
  if (p.action == "drop") {
    closeBattleUserLog()
    return
  }
  if (!wnd.isValid() || !canUseUserLog(wnd.owner))
    return
  if (p.action == "goBack")
    wnd.goBack()
  else if (wnd.logs != null) {
    if (p.action == "copy")
      wnd.copyToClipboard()
    else
      logActions?[p.action](wnd, p)
  }
})

return freeze({
  gerRecentItemsLogs
  mkUserLogRow
  mkDescPartsView
  mkBattleRewardView
  BattleUserLog
})
