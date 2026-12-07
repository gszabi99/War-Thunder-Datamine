from "%scripts/dagui_library.nut" import *
from "%globalScripts/battleMetaConsts.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%globalScripts/loc_helpers.nut" import locByVendor
from "eventbus" import eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%appGlobals/leaderboard/leaderboardWndState.nut" import leaderboardWndView, leaderboardRowSelection
from "%scripts/leaderboard/leaderboardTable.nut" import getLbHeaderView, getLbRowView
from "%scripts/leaderboard/leaderboardCategoryType.nut" import getLbCategoryTypeById, leaderboardsList, leaderboardModes
from "%scripts/leaderboard/leaderboardHelpers.nut" import leaderboardModel
from "%scripts/difficulty.nut" import g_difficulty
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/social/crossplay.nut" import getSeparateLeaderboardPlatformName
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/user/features.nut" import hasAllFeatures
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/user/playerContextMenu.nut" import showMenu
from "%scripts/dargScreenBridge.nut" import locText

const MAX_PAGE_ROWS = 1000

local wnd = {}
let covered = []

let getAvailableLbModes = @() leaderboardModes.filter(@(m) g_difficulty.isDiffCodeAvailable(m?.diffCode, GM_DOMINATION)
  && hasAllFeatures(m?.reqFeature))
let getSelfPos = @() wnd.selfRow?[0].pos ?? -1
let getLbMode = @() wnd.modes?[wnd.modeIdx].mode ?? ""

function getSelfPageStart() {
  let selfPage = max(getSelfPos(), 0) / wnd.rowsInPage
  return selfPage < MAX_PAGE_ROWS ? selfPage * wnd.rowsInPage : 0
}

function mkRequest() {
  let { lbType, category, rowsInPage, pos, platformFilter, userId } = wnd
  return { lbType, lbField = category.field, rowsInPage, pos, lbMode = getLbMode(), platformFilter, userId,
    inverse = category.inverse }
}

function publish() {
  leaderboardRowSelection.set(null)
  if (wnd.len() == 0) {
    leaderboardWndView.set(null)
    return
  }
  let { category, lbType, rowsInPage, pos, selfRow, pageData, isLoading, modes, modeIdx, owner } = wnd
  let p = { lbModel = leaderboardModel, lbPresets = leaderboardsList, lbParams = { lbMode = getLbMode() },
    lbCategory = category, isClanLb = false }
  let rows = pageData?.rows ?? []
  let selfPos = getSelfPos()
  let hasTable = !isLoading && (pos > 0 || rows.len() > 0) && selfRow != null
  let cur = pos / rowsInPage
  let isLastPage = rows.len() < rowsInPage
  
  if (!isLoading)
    wnd.page = !hasTable || (isLastPage && cur == 0) ? null
      : { cur, last = cur + (isLastPage ? 0 : 1), my = selfPos >= 0 ? selfPos / rowsInPage : null }
  leaderboardWndView.set({
    isBattle = owner == null
    battleDepth = wnd.battleDepth
    modes = modes.map(@(m) locText(m.text))
    modeIdx
    isMonth = lbType == ETTI_VALUE_INHISORY
    hasHeader = !isLoading && pageData != null
    hasTable
    header = hasTable ? getLbHeaderView(p).map(@(h) h.__merge({ tooltip = locText(h.tooltip) })) : []
    rows = hasTable ? rows.map(@(row) getLbRowView(row, selfPos, p)) : []
    selfRow = hasTable && (selfRow?.len() ?? 0) > 0 ? getLbRowView(selfRow[0], selfRow[0].pos, p) : null
    rowsInPage
    page = wnd.page
    userCardText = locByVendor("mainmenu/btnProfile")
  })
}

function fetch() {
  wnd.isLoading = true
  publish()
  let token = {}
  wnd.token <- token
  leaderboardModel.requestSelfRow(mkRequest(), function(selfRow) {
    if (wnd?.token != token)
      return
    wnd.selfRow = selfRow
    if (selfRow == null)
      return
    if (wnd.needSelfPage) {
      wnd.needSelfPage = false
      wnd.pos = getSelfPageStart()
    }
    leaderboardModel.requestLeaderboard(mkRequest(), function(pageData) {
      if (wnd?.token != token)
        return
      wnd.pageData = pageData
      wnd.isLoading = false
      publish()
    })
  })
}

let findCovered = @(owner) covered.findindex(@(previous) previous.wnd.owner == owner)

function removeCovered(owner) {
  let idx = findCovered(owner)
  if (idx != null)
    covered.remove(idx)
}

function open(p) {
  let owner = p?.owner
  if (owner != null)
    removeCovered(owner)
  if (wnd.len() && (owner == null || wnd.owner != owner))
    covered.append({ wnd, view = leaderboardWndView.get(), selection = leaderboardRowSelection.get() })
  reqUnlockByClient("view_leaderboards")
  leaderboardModel.reset()
  let platformFilter = getSeparateLeaderboardPlatformName()
  wnd = {
    owner
    battleDepth = owner != null ? 0 : covered.filter(@(previous) previous.wnd.owner == null).len() + 1
    userId = p?.userId
    rowsInPage = p.rowsInPage
    category = leaderboardsList[0]
    lbType = loadLocalByAccount("leaderboards_type", ETTI_VALUE_INHISORY)
    modes = getAvailableLbModes()
    modeIdx = 0
    platformFilter
    pos = 0
    page = null
    needSelfPage = true
    selfRow = null
    pageData = null
    isLoading = true
  }
  sendBqEvent("CLIENT_POPUP_1", "global_leaderboard.open", { platformFilter })
  
  sendBqEvent("CLIENT_POPUP_1", "global_leaderboard.select_mode", { select_mode = getLbMode() })
  fetch()
}

function selectMode(idx) {
  let mode = wnd.modes?[idx].mode
  if (mode == null || idx == wnd.modeIdx)
    return
  wnd.modeIdx = idx
  if (!wnd.category.isVisibleByLbModeName(mode))
    wnd.category = leaderboardsList[0]
  wnd.needSelfPage = true
  fetch()
  sendBqEvent("CLIENT_POPUP_1", "global_leaderboard.select_mode", { select_mode = mode })
}

function setMonth(value) {
  wnd.lbType = value ? ETTI_VALUE_INHISORY : ETTI_VALUE_TOTAL
  saveLocalByAccount("leaderboards_type", wnd.lbType)
  fetch()
}


function selectCategory(id) {
  if (wnd.category.id != id) {
    wnd.category = getLbCategoryTypeById(id)
    wnd.pos = 0
  }
  else if (wnd.pos != getSelfPageStart())
    wnd.pos = getSelfPageStart()
  else
    wnd.pos = 0
  fetch()
}

let getRow = @(idx) idx == -1 ? wnd.selfRow?[0] : wnd.pageData?.rows[idx]

function openUserCard(idx) {
  let row = getRow(idx)
  if (row == null)
    return
  let params = { name = row?.name ?? "" }
  if (row?._id)
    params.uid <- row._id.tostring()
  gui_modal_userCard(params)
}

function openRowMenu(idx) {
  let row = getRow(idx)
  if (row != null)
    showMenu(null, wnd.owner, { playerName = row?.name ?? "",
      uid = row?._id ? row._id.tostring() : null, canInviteToChatRoom = false })
}

function closeView(owner = null) {
  if (wnd?.owner != owner) {
    removeCovered(owner)
    return
  }
  if (!covered.len()) {
    wnd = {}
    publish()
    return
  }
  let previous = covered.pop()
  wnd = previous.wnd
  if (wnd.isLoading)
    fetch()
  else {
    leaderboardWndView.set(previous.view)
    leaderboardRowSelection.set(previous.selection)
  }
}

function closeBattleViews(_) {
  covered.replace_with(covered.filter(@(previous) previous.wnd.owner != null))
  if (wnd?.owner == null)
    closeView()
}

let actions = {
  closeBattleViews
  open
  close = @(_) wnd.owner != null ? wnd.owner.goBack() : closeView()
  mode = @(p) selectMode(p.idx)
  month = @(p) setMonth(p.value)
  category = @(p) selectCategory(p.id)
  function page(p) {
    wnd.pos = p.page * wnd.rowsInPage
    fetch()
  }
  userCard = @(p) openUserCard(p.idx)
  rowMenu = @(p) openRowMenu(p.idx)
}


eventbus_subscribe("leaderboardWnd.action", function(p) {
  if (p.action == "open" || (wnd.len() > 0 && (wnd.owner?.isSceneActiveNoModals() ?? true)))
    actions?[p.action](p)
})

add_event_listener("CloseBattleDargModals", closeBattleViews)

return freeze({
  openLeaderboardView = open
  closeLeaderboardView = closeView
  isLeaderboardViewCovered = @(owner) findCovered(owner) != null
})
