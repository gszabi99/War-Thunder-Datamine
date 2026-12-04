




from "%scripts/dagui_library.nut" import *
from "%globalScripts/battleMetaConsts.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%globalScripts/loc_helpers.nut" import locByVendor
from "eventbus" import eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%appGlobals/leaderboard/leaderboardWndState.nut" import leaderboardWndView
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


let wnd = {}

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
  if (wnd.len() == 0) {
    leaderboardWndView.set(null)
    return
  }
  let { category, lbType, rowsInPage, pos, selfRow, pageData, isLoading, modes, modeIdx } = wnd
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
  let { token } = wnd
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

function open(p) {
  reqUnlockByClient("view_leaderboards")
  leaderboardModel.reset()
  let modes = leaderboardModes.filter(@(m) g_difficulty.isDiffCodeAvailable(m?.diffCode, GM_DOMINATION)
    && hasAllFeatures(m?.reqFeature))
  let platformFilter = getSeparateLeaderboardPlatformName()
  wnd.__update({
    token = {}
    userId = p?.userId
    rowsInPage = p.rowsInPage
    category = leaderboardsList[0]
    lbType = loadLocalByAccount("leaderboards_type", ETTI_VALUE_INHISORY)
    modes
    modeIdx = 0
    platformFilter
    pos = 0
    page = null
    needSelfPage = true
    selfRow = null
    pageData = null
    isLoading = true
  })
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

function openUserCard(row) {
  let params = { name = row?.name ?? "" }
  if (row?._id)
    params.uid <- row._id.tostring()
  gui_modal_userCard(params)
}

let openRowMenu = @(row) showMenu(null, null, { playerName = row?.name ?? "",
  uid = row?._id ? row._id.tostring() : null, canInviteToChatRoom = false })

let actions = {
  open
  function close(_) {
    wnd.clear()
    publish()
  }
  mode = @(p) selectMode(p.idx)
  month = @(p) setMonth(p.value)
  category = @(p) selectCategory(p.id)
  function page(p) {
    wnd.pos = p.page * wnd.rowsInPage
    fetch()
  }
  userCard = @(p) getRow(p.idx) != null ? openUserCard(getRow(p.idx)) : null
  rowMenu = @(p) getRow(p.idx) != null ? openRowMenu(getRow(p.idx)) : null
}

eventbus_subscribe("leaderboardWnd.action", function(p) {
  if (p.action == "open" || wnd.len() > 0)
    actions?[p.action](p)
})

add_event_listener("CloseBattleDargModals", @(_) actions.close(null))

return {}
