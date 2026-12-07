from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/leaderboard/requestLeaderboardData.nut" import requestLeaderboardData, convertLeaderboardData
from "%scripts/user/profileStates.nut" import userIdInt64
from "%scripts/dagui_library.nut" import *
from "%globalScripts/battleMetaConsts.nut" import *
from "%scripts/leaderboard/leaderboardConsts.nut" import LEADERBOARD_VALUE_TOTAL, LEADERBOARD_VALUE_INHISTORY
from "types" import String

local selfRowData       = null
local leaderboardData   = null
local lastRequestData   = null
local lastRequestSRData = null 
local canRequestLb      = true
local cacheGeneration   = 0

local isLbPending       = false
local isSelfRowPending  = false

let defaultRequest = {
  lbType = ETTI_VALUE_INHISORY
  lbField = "each_player_victories"
  rowsInPage = 1
  pos = 0
  lbMode = ""
  platformFilter = ""
  userId = null
}

function checkLbRowVisibility(row, params = {}) {
  
  if ((row?.ownProfileOnly ?? false) && !(params?.isOwnStats ?? false))
    return false

  
  if (!row.isVisibleByFeature())
    return false

  
  let lbMode = params?.lbMode
  if (!row.isVisibleByLbModeName(lbMode))
    return false

  return true
}

function compareRequests(req1, req2) {
  foreach (name, _field in defaultRequest) {
    if ((name in req1) != (name in req2))
      return false
    if (!(name in req1)) 
      continue
    if (req1[name] != req2[name])
      return false
  }
  return true
}

function reset() {
  cacheGeneration++
  selfRowData       = null
  leaderboardData   = null
  lastRequestData   = null
  lastRequestSRData = null
  canRequestLb      = true
  isLbPending       = false
  isSelfRowPending  = false
}

function validateRequestData(requestData) {
  foreach (name, field in defaultRequest)
    if (!(name in requestData))
      requestData[name] <- field
  return requestData
}

function handleLbRequest(requestData, lbData) {
  let { callBack = null, handler = null } = requestData
  if (callBack == null)
    return

  if (handler != null)
    callBack.call(handler, lbData)
  else
    callBack(lbData)
}

let loadSeflRow;

function loadLeaderboard(requestData) {
  lastRequestData = requestData
  leaderboardData = null
  isLbPending = !canRequestLb
  if (isLbPending)
    return

  canRequestLb = false
  let { pos, lbField, lbType, lbMode, platformFilter, rowsInPage } = requestData
  let valueType = lbType == ETTI_VALUE_INHISORY ? LEADERBOARD_VALUE_INHISTORY : LEADERBOARD_VALUE_TOTAL
  let dataParams = {
    gameMode = lbMode
    start    = pos
    count    = rowsInPage
    category = lbField
    platformFilter
    valueType
  }
  let headers = {
    appId = 0 
  }

  let self = callee()
  let generation = cacheGeneration
  requestLeaderboardData(dataParams, headers, function(response) {
    if (generation != cacheGeneration)
      return
    leaderboardData = convertLeaderboardData(response, false, valueType)
    canRequestLb = true
    isLbPending = false
    if (!compareRequests(lastRequestData, requestData))
      return self(lastRequestData)
    handleLbRequest(lastRequestData, leaderboardData)
    if (isSelfRowPending)
      loadSeflRow?(lastRequestSRData)
  })
}

loadSeflRow = function(requestData) {
  lastRequestSRData = requestData
  selfRowData = null
  isSelfRowPending = !canRequestLb
  if (isSelfRowPending)
    return
  canRequestLb = false
  let { lbField, lbType, lbMode, platformFilter, userId = null } = requestData
  let valueType = lbType == ETTI_VALUE_INHISORY ? LEADERBOARD_VALUE_INHISTORY : LEADERBOARD_VALUE_TOTAL
  let dataParams = {
    gameMode = lbMode
    count    = 0
    category = lbField
    platformFilter
    valueType
  }
  let headers = {
    appId = 0 
    userId = userId ?? userIdInt64.get()
  }

  let self = callee()
  let generation = cacheGeneration
  requestLeaderboardData(dataParams, headers, function(response) {
    if (generation != cacheGeneration)
      return
    selfRowData = convertLeaderboardData(response, false, valueType).rows
    canRequestLb = true
    isSelfRowPending = false
    if (!compareRequests(lastRequestSRData, requestData))
      return self(lastRequestSRData)
    handleLbRequest(lastRequestSRData, selfRowData)
    if (isLbPending)
      loadLeaderboard(lastRequestData)
  })
}





function requestLeaderboard(requestData, callback, context = null) {
  requestData = validateRequestData(requestData)

  
  if (leaderboardData && compareRequests(lastRequestData, requestData)) {
    if (context)
      callback.call(context, leaderboardData)
    else
      callback(leaderboardData)
    return
  }

  requestData.callBack <- Callback(callback, context)
  loadLeaderboard(requestData)
}





function requestSelfRow(requestData, callback, context = null) {
  requestData = validateRequestData(requestData)
  if (lastRequestSRData)
    lastRequestSRData.pos <- requestData.pos

  
  if (selfRowData && compareRequests(lastRequestSRData, requestData)) {
    if (context)
      callback.call(context, selfRowData)
    else
      callback(selfRowData)
    return
  }

  requestData.callBack <- Callback(callback, context)
  loadSeflRow(requestData)
}

let leaderboardModel = {
  reset
  requestLeaderboard
  requestSelfRow
  checkLbRowVisibility
}













function getLbDiff(a, b) {
  let res = {}
  foreach (fieldId, fieldValue in a) {
    if (fieldId == "_id")
      continue
    if (fieldValue instanceof String)
      continue
    let compareToValue = (b?[fieldId] ?? 0)
    if (fieldValue != compareToValue)
      res[fieldId] <- fieldValue - compareToValue
  }
  return res
}












function getLeaderboardItemView(lbCategory, lb_value, lb_value_diff = null) {
  let view = lbCategory.getItemCell(lb_value)
  view.name <- lbCategory.headerTooltip
  view.icon <- lbCategory.headerImage

  if (lb_value_diff) {
    view.progress <- {
      positive = lb_value_diff > 0
      diff = lbCategory.getItemCell(lb_value_diff, null, true)
    }
  }

  return view
}






let getLeaderboardItemWidgets = @(view) handyman.renderCached("%gui/leaderboard/leaderboardItemWidget.tpl", view)

function getLbItemCell(id, value, dataType, allowNegative = false) {
  let res = {
    id   = id
    text = dataType.getShortTextByValue(value, allowNegative)
  }

  let tooltipText =  dataType.getPrimaryTooltipText(value, allowNegative)
  if (tooltipText != "")
    res.tooltip <- tooltipText

  return res
}

return {
  leaderboardModel
  checkLbRowVisibility
  getLbDiff
  getLeaderboardItemView
  getLeaderboardItemWidgets
  getLbItemCell
}
