from "dagor.workcycle" import clearTimer, defer, resetTimeout
from "eventbus" import eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/baseGuiHandlerManagerWT.nut" import handlersManager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/sqDagui/daguiUtil.nut" import getSelectedChild, move_mouse_on_child_by_value
from "%scripts/user/xboxFeatures.nut" import checkAndShowMultiplayerPrivilegeWarning, checkAndShowCrossplayWarning, isMultiplayerPrivilegeAvailable
from "%scripts/user/balanceFeatures.nut" import isShowGoldBalanceWarning
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/invites/invites.nut" import getInvitesList, findInviteByUid, markAllInvitesSeen
from "%sqstd/string.nut" import clearBorderSymbols, utf8ToLower
from "%appGlobals/invites/invitesScreenState.nut" import battleInvitesId, invitesScreen, setInvitesField, resetInvitesScreen
from "%scripts/contacts/contactsInfo.nut" import createPsnBlackIcon
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%scripts/dagui_library.nut" import *

const INVITES_PER_PAGE = 30
const MORE_BTN_ID = "showMoreBtn"
const LIST_UPDATE_TIMER_ID = "timer_invite_list_update"
const AUTO_CLOSE_SETTING = "wnd/invites_auto_close"

let mkInviteView = @(invite) {
  uid = invite.uid
  inviterName = invite.hasInviter() ? getPlayerName(invite.inviterName) : null
  icon = invite.getIcon()
  text = invite.getInviteText().replace(createPsnBlackIcon(), PSN_ICON)
  restrictions = invite.getRestrictionText()
  hasRestrictions = invite.haveRestrictions()
}

function filterInvites(list, search) {
  let filterText = utf8ToLower(clearBorderSymbols(search))
  return filterText == "" ? list
    : list.filter(@(invite) getPlayerName(invite.inviterNameToLower).indexof(filterText) != null)
}

let loadVisibleInvites = @() getInvitesList().filter(@(invite) invite.isVisible()).sortby(@(a) -a.receivedTime)

function tryAcceptInvite(invite) {
  if (!invite.haveRestrictions()) {
    invite.accept()
    return true
  }
  if (!invite.needCheckSystemRestriction)
    showInfoMsgBox(invite.getRestrictionText())
  else if (!isMultiplayerPrivilegeAvailable.get())
    checkAndShowMultiplayerPrivilegeWarning()
  else if (!isShowGoldBalanceWarning() && !invite.isAvailableByCrossPlay())
    checkAndShowCrossplayWarning(@() showInfoMsgBox(invite.getRestrictionText()))
  return false
}

let InvitesWnd = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/chat/invitesWnd.blk"

  isAutoClose = true
  showedInvites = INVITES_PER_PAGE
  searchString = ""
  invitesList = null

  function initScreen() {
    this.updateList()
    this.initAutoClose()
    let listObj = this.scene.findObject("invites_list")
    listObj.setValue(0)
    move_mouse_on_child_by_value(listObj)
  }

  function createInvitesObjInList(listObj, count) {
    this.guiScene.createMultiElementsByObject(listObj, "%gui/chat/inviteListRows.blk", "expandable", count, this)
  }

  function updateListView() {
    let list = filterInvites(this.invitesList, this.searchString)
    let listObj = this.scene.findObject("invites_list")
    this.guiScene.setUpdatesEnabled(false, false)
    let isFullListVisible = this.showedInvites >= list.len()
    let childrenCount = listObj.childrenCount()
    if (this.showedInvites > childrenCount)
      this.createInvitesObjInList(listObj, this.showedInvites - childrenCount)
    let lastIdx = listObj.childrenCount() - 1
    for (local fIdx = 0; fIdx <= lastIdx; fIdx++) {
      let obj = listObj.getChild(fIdx)
      let invite = list?[fIdx]
      if (invite == null) {
        obj.show(false)
        obj.enable(false)
        continue
      }
      obj.show(true)
      obj.enable(true)
      if (!isFullListVisible && ((this.showedInvites - 1) == fIdx)) {
        obj.id = MORE_BTN_ID
        showObjById("inviterBlock", false, obj)
        obj.findObject("inviteIcon")["background-image"] = ""
        obj.findObject("inviteText").setValue(loc("mainmenu/showMore"))
        obj.findObject("restrictions").setValue("")
        showObjById("buttonsPlace", false, obj)
        continue
      }

      let { uid } = invite
      obj.id = $"invite_{uid}"
      obj.inviteUid = uid
      let hasInviter = invite.hasInviter()
      let inviterBlockObj = showObjById("inviterBlock", hasInviter, obj)
      if (hasInviter) {
        let inviterNameObj = inviterBlockObj.findObject("inviterName")
        inviterNameObj.inviteUid = uid
        inviterNameObj.setValue(invite.getInviterName())
      }
      obj.findObject("inviteIcon")["background-image"] = invite.getIcon()
      obj.findObject("inviteText").setValue(invite.getInviteText())
      obj.findObject("restrictions").setValue(invite.getRestrictionText())
      showObjById("buttonsPlace", true, obj)
      let acceptBtnObj = obj.findObject("acceptBtn")
      acceptBtnObj.inviteUid = uid
      acceptBtnObj.inactiveColor = invite.haveRestrictions() ? "yes" : "no"
      obj.findObject("rejectBtn").inviteUid = uid
    }
    this.guiScene.setUpdatesEnabled(true, true)
  }

  function updateList() {
    this.invitesList = loadVisibleInvites()
    let hasInvites = this.invitesList.len() > 0
    this.scene.findObject("invites_list_place").show(hasInvites)
    this.scene.findObject("now_new_invites").show(!hasInvites)
    if (hasInvites)
      this.updateListView()
  }

  function updateSingleInvite(invite) {
    let inviteObj = this.scene.findObject($"invite_{invite.uid}")
    if (!checkObj(inviteObj))
      return

    inviteObj.findObject("inviteText").setValue(invite.getInviteText())
    inviteObj.findObject("restrictions").setValue(invite.getRestrictionText())
    inviteObj.findObject("acceptBtn").inactiveColor = invite.haveRestrictions() ? "yes" : "no"
  }

  function getInviteByObj(obj = null) {
    let uid = obj?.inviteUid
    if (uid)
      return findInviteByUid(uid)

    let listObj = this.scene.findObject("invites_list")
    let value = listObj.getValue() ?? 0
    if (0 <= value && value < listObj.childrenCount())
      return findInviteByUid(listObj.getChild(value)?.inviteUid)
    return null
  }

  function onAccept(obj) {
    let invite = this.getInviteByObj(obj)
    if (!invite)
      return

    defer(function() {
      if (tryAcceptInvite(invite) && (this?.isAutoClose ?? false))
        this.goBack()
    }.bindenv(this))
  }

  function onReject(obj) {
    let invite = this.getInviteByObj(obj)
    if (!invite)
      return

    defer(@() invite.reject())
  }

  function initAutoClose() {
    this.isAutoClose = loadLocalByAccount(AUTO_CLOSE_SETTING, true)
    this.scene.findObject("auto_close").setValue(this.isAutoClose)
  }

  function onAutoCloseChange(obj) {
    if (obj)
      this.setAutoClose(obj.getValue())
  }

  function setAutoClose(value) {
    if (value == this.isAutoClose)
      return

    this.isAutoClose = value
    saveLocalByAccount(AUTO_CLOSE_SETTING, this.isAutoClose)
  }

  function onInviterInfo(obj) {
    let invite = this.getInviteByObj(obj)
    if (invite)
      invite.showInviterMenu()
  }

  function onInviterInfoAccessKey() {
    let invite = this.getInviteByObj()
    if (!invite)
      return

    if (!invite.hasInviter())
      return

    let inviteObj = this.scene.findObject($"invite_{invite.uid}")
    if (!(inviteObj?.isValid() ?? false))
      return
    inviteObj.scrollToView()
    let nameObj = inviteObj.findObject("inviterName")
    let pos = nameObj.getPosRC()
    pos[0] += nameObj.getSize()[0]
    invite.showInviterMenu(pos)
  }

  function onEventInviteReceived(_p) {
    this.updateList()
  }

  function onEventInviteRemoved(_p) {
    this.updateList()
  }

  function onEventXboxMultiplayerPrivilegeUpdated(_p) {
    this.updateList()
  }

  function onEventCrossPlayOptionChanged(_p) {
    this.updateList()
  }

  function onEventInviteUpdated(p) {
    this.updateSingleInvite(p.invite)
  }

  function onEventChatOpenPrivateRoom(_p) {
    this.goBack() 
  }

  function onDestroy() {
    markAllInvitesSeen()
  }

  function onInviteSelect(obj) {
    let childId = getSelectedChild(obj)?.id ?? ""
    if (childId == MORE_BTN_ID)
      this.showMore()
  }

  function showMore() {
    this.showedInvites = this.showedInvites + INVITES_PER_PAGE
    this.updateListView()
  }

  function searchCancel() {
    this.searchString = ""
    this.scene.findObject("search_edit_box").setValue("")
    this.updateList()
  }

  function onSearchEditBoxCancelEdit() {
    if (this.searchString != "")
      this.searchCancel()
    else
      this.goBack()
  }

  onSearchEditBoxChangeValue = @(obj) this.setSearch(obj.getValue())

  function setSearch(value) {
    this.searchString = value
    resetTimeout(0.3, (@() (this?.isValid() ?? false) ? this.updateListView() : null).bindenv(this), LIST_UPDATE_TIMER_ID)
  }
}
register_gui_handler("InvitesWnd", InvitesWnd)

local active = null
local lastId = 0

function updateBattleInvites(_ = null) {
  if (active == null)
    return
  let visible = loadVisibleInvites()
  let list = filterInvites(visible, invitesScreen.get().search)
  let hasMore = active.pageSize < list.len()
  let rows = list.slice(0, hasMore ? active.pageSize - 1 : list.len()).map(mkInviteView)
  let hasInvites = visible.len() > 0
  invitesScreen.mutate(@(s) s.__update({ rows, hasMore, hasInvites }))
}

function closeBattleInvites(_ = null) {
  let wnd = active
  if (wnd == null)
    return
  active = null
  clearTimer(wnd.update)
  wnd.closeMenu?()
  battleInvitesId.set(null)
  resetInvitesScreen()
  markAllInvitesSeen()
}

function openBattleInvites(_) {
  let owner = handlersManager.getActiveBaseHandler()
  if (active != null || !(owner?.isSceneActiveNoModals() ?? false))
    return
  let id = ++lastId
  active = { id, owner, pageSize = INVITES_PER_PAGE, closeMenu = null,
    update = @() active?.id == id ? updateBattleInvites() : null }
  setInvitesField("isAutoClose", loadLocalByAccount(AUTO_CLOSE_SETTING, true))
  updateBattleInvites()
  battleInvitesId.set(id)
}

let isCurrent = @(wnd) active == wnd && wnd.owner == handlersManager.getActiveBaseHandler()
  && wnd.owner.isSceneActiveNoModals()

let actions = {
  more = function(_) {
    active.pageSize += INVITES_PER_PAGE
    updateBattleInvites()
  }
  autoClose = function(p) {
    if (p.value == invitesScreen.get().isAutoClose)
      return
    saveLocalByAccount(AUTO_CLOSE_SETTING, p.value)
    setInvitesField("isAutoClose", p.value)
  }
  search = function(p) {
    setInvitesField("search", p.value)
    resetTimeout(0.3, active.update)
  }
  back = function(_) {
    if (invitesScreen.get().search == "")
      return closeBattleInvites()
    setInvitesField("search", "")
    clearTimer(active.update)
    updateBattleInvites()
  }
  goBack = closeBattleInvites
}

eventbus_subscribe("invites.action", function(p) {
  let wnd = active
  if (wnd == null || wnd.id != p?.id)
    return
  if (p.action == "drop")
    return closeBattleInvites()
  if (!isCurrent(wnd))
    return
  if (p.action in actions)
    return actions[p.action](p)
  let invite = findInviteByUid(p?.uid)
  if (invite == null)
    return
  let canApply = @() isCurrent(wnd) && findInviteByUid(invite.uid) == invite
  if (p.action == "inviter")
    invite.showInviterMenu(p?.pos, { canOpen = canApply, onOpened = @(close) wnd.closeMenu = close })
  else if (p.action == "accept")
    defer(@() canApply() && tryAcceptInvite(invite) && active == wnd && invitesScreen.get().isAutoClose
      ? closeBattleInvites() : null)
  else if (p.action == "reject")
    defer(@() canApply() ? invite.reject() : null)
})

addListenersWithoutEnv({
  OpenBattleInvites = openBattleInvites
  CloseBattleDargModals = closeBattleInvites
  GuiSceneCleared = closeBattleInvites
  ChatOpenPrivateRoom = closeBattleInvites
  InviteReceived = updateBattleInvites
  InviteRemoved = updateBattleInvites
  XboxMultiplayerPrivilegeUpdated = updateBattleInvites
  CrossPlayOptionChanged = updateBattleInvites
  function InviteUpdated(p) {
    if (active != null) {
      let view = mkInviteView(p.invite)
      invitesScreen.mutate(@(s) s.rows = s.rows.map(@(r) r.uid == view.uid ? view : r))
    }
  }
})
