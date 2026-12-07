


import "%scripts/user/externalIdsService.nut" as externalIDsService
import "DataBlock" as DataBlock
from "eventbus" import eventbus_subscribe, eventbus_send
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%scripts/tasker.nut" import addTask
from "%scripts/user/userInfoStats.nut" import getPlayerStatsFromBlk, getProfileInfo
from "%scripts/myStats.nut" import getStats
from "%scripts/user/profileShowcasesData.nut" import generateShowcaseInfo
from "%scripts/user/profileShowcase.nut" import trySetBestShowcaseMode
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/user/usersInfoManager.nut" import forceRequestUserInfoData, getUserInfo
from "%scripts/clans/clanTextInfo.nut" import checkUGCAllowed
from "%scripts/user/userCard/userCardView.nut" import getUserCardView, mkUserCardTerseInfo, getMedalsView,
  getStatisticsView
from "%scripts/user/serviceRecords/serviceRecordsHandler.nut" import getUnitsStatsByMode
from "%scripts/user/userCard/userCardActions.nut" import getUserCardButtons, userCardActions
from "%scripts/dagui_natives.nut" import get_nicks_find_result_blk, req_player_public_statinfo, find_nicks_by_prefix,
  get_player_public_stats, req_player_public_statinfo_by_player_id
from "mission" import get_local_mplayer
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler, canOpenBattleDargModal
from "gameplayBinding" import isInFlight
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "dagor.workcycle" import defer
from "%scripts/dagui_library.nut" import *

local card = null
local pendingCard = null
local cardCount = 0

function beginCardRequest() {
  cardCount++
  pendingCard = { openId = cardCount, isMyPage = false }
  return cardCount
}

function checkCardRequest(openId) {
  if (pendingCard?.openId != openId)
    return false
  if (canOpenBattleDargModal())
    return true
  pendingCard = null
  return false
}

function sendCard(eventName) {
  let { openId, player, terseInfo, isMyPage, ugcAllowed, externalIds, isOwnProfile = false, onView = null } = card
  if (onView != null)
    return onView(openId, player, terseInfo, ugcAllowed)
  let buttons = isOwnProfile ? {} : getUserCardButtons(player, externalIds, isMyPage)
  let view = getUserCardView(player, terseInfo, { isMyPage, ugcAllowed, externalIds, isOwnProfile }).__update({ buttons })
  eventbus_send(eventName, { openId, view })
}

let updateCard = @() card?.player != null ? sendCard("userCardWnd.update") : null

function queueStats(openId) {
  if (!checkCardRequest(openId))
    return
  let blk = DataBlock()
  get_player_public_stats(blk)
  pendingCard.statsBlk <- blk
  
  eventbus_send("userCardWnd.statsReady", { openId })
}

eventbus_subscribe("userCardWnd.statsReady", function({ openId }) {
  if (!checkCardRequest(openId))
    return
  let nextCard = pendingCard
  pendingCard = null
  let blk = nextCard.$rawdelete("statsBlk")
  if ((blk?.nick ?? "") == "") {
    showInfoMsgBox(loc("msg/player_not_played_our_game"), "user_not_played")
    return
  }
  let player = getPlayerStatsFromBlk(blk)
  let uid = player?.uid ?? ""
  let hasUid = uid != ""
  if (hasUid)
    forceRequestUserInfoData(uid)
  let info = hasUid ? getUserInfo(uid) : null
  card = nextCard.__update({
    player
    terseInfo = info == null ? null : mkUserCardTerseInfo(info, player)
    externalIds = nextCard.isMyPage ? externalIDsService.getSelfExternalIds() : null
  })
  sendCard("userCardWnd.open")
  if (!nextCard.isMyPage && hasUid)
    externalIDsService.reqPlayerExternalIDsByUserId(uid, {}, null, false, openId)
})

function notFound(name) {
  pendingCard = null
  showInfoMsgBox(loc("chat/error/item-not-found", { nick = name }), "incorrect_user")
}

function forget(openId) {
  if (pendingCard?.openId == openId)
    pendingCard = null
  if (card?.openId == openId)
    card = null
}

function requestStats(openId, taskId, onSuccess = null) {
  if (addTask(taskId, null, onSuccess ?? @() queueStats(openId), @(_) forget(openId)))
    return
  forget(openId)
  showInfoMsgBox(loc("charServer/updateError/1073741824"), "char_connecting_error")
}

function findByNick(openId, name) {
  if (!checkCardRequest(openId))
    return
  foreach (uid, nick in get_nicks_find_result_blk())
    if (nick == name)
      return requestStats(openId, req_player_public_statinfo(uid))
  notFound(name)
}

function requestCard(openId, info) {
  let { uid = "", id = null, name = "" } = info
  if (uid != "") {
    pendingCard.isMyPage = userIdStr.get() == uid
    requestStats(openId, req_player_public_statinfo(uid))
  }
  else if (id != null) {
    pendingCard.isMyPage = get_local_mplayer()?.uid == id
    requestStats(openId, req_player_public_statinfo_by_player_id(id))
  }
  else
    requestStats(openId, find_nicks_by_prefix(name, 1, false), @() findByNick(openId, name))
}

function openBattleUserCard(info) {
  let openId = beginCardRequest()
  checkUGCAllowed(function(isAllowed) {
    if (!checkCardRequest(openId))
      return
    pendingCard.ugcAllowed <- isAllowed
    requestCard(openId, info)
  })
}

let getOwnProfilePlayer = @() { ...getPlayerStatsFromBlk(DataBlock()), ...getProfileInfo(), ...getStats() }

function setOwnCard(isAllowed) {
  let nextCard = pendingCard
  pendingCard = null
  let player = getOwnProfilePlayer()
  let info = getUserInfo(player?.uid ?? "")
  let terseInfo = info == null ? generateShowcaseInfo("") : mkUserCardTerseInfo(info, player)
  if (info == null && terseInfo != null)
    trySetBestShowcaseMode(player, terseInfo)
  card = nextCard.__update({ player, terseInfo, isMyPage = true, ugcAllowed = isAllowed, externalIds = null, isOwnProfile = true })
  sendCard("userCardWnd.open")
}

function openOwnBattleProfile() {
  let openId = beginCardRequest()
  checkUGCAllowed(@(isAllowed) checkCardRequest(openId) ? setOwnCard(isAllowed) : null)
}


function openOwnProfileCard(onView) {
  let openId = beginCardRequest()
  pendingCard.onView <- onView
  checkUGCAllowed(@(isAllowed) pendingCard?.openId == openId ? setOwnCard(isAllowed) : null)
  return openId
}

function gui_modal_userCard(playerInfo) {
  
  if (isInFlight())
    return canOpenBattleDargModal() ? openBattleUserCard(playerInfo) : null
  let guiScene = get_gui_scene()
  if (guiScene?.isInAct()) {
    defer(@() loadHandler(get_gui_handler("UserCardHandler"), { info = playerInfo }))
    return
  }
  loadHandler(get_gui_handler("UserCardHandler"), { info = playerInfo })
}

add_event_listener("UserInfoManagerDataUpdated", function(p) {
  let info = p?.usersInfo[card?.player?.uid ?? ""]
  if (info == null)
    return
  card.terseInfo = mkUserCardTerseInfo(info, card.player)
  updateCard()
})

add_event_listener("UpdateExternalsIDs", function(p) {
  let uid = card?.player?.uid
  if (p?.externalIds == null || uid == null || p?.request?.uid != uid || p?.request?.requestId != card.openId)
    return
  card.externalIds = p.externalIds
  updateCard()
})

add_event_listener("ContactsGroupUpdate", @(_) updateCard())

add_event_listener("ClanInfoUpdate", @(_) card?.isMyPage ? updateCard() : null)
add_event_listener("BattleProfileOpen", @(_) openOwnBattleProfile())
add_event_listener("CloseBattleDargModals", function(_) {
  if (pendingCard?.onView == null)
    pendingCard = null
  if (card != null && card?.onView == null)
    eventbus_send("userCardWnd.hide", { openId = card.openId })
})


add_event_listener("AllShowcasesDataUpdated", function(_) {
  let terseInfo = card?.isOwnProfile ? generateShowcaseInfo("") : null
  if (terseInfo == null)
    return
  trySetBestShowcaseMode(card.player, terseInfo)
  card.terseInfo = (card.terseInfo ?? {}).__merge(terseInfo)
  updateCard()
})

eventbus_subscribe("userCardWnd.close", function(p) {
  let openId = p?.openId
  if (card != null && card.openId == openId)
    pendingCard = null
  forget(openId)
})

eventbus_subscribe("userCardWnd.medals", function(p) {
  if (p?.openId == card?.openId && card?.player != null)
    eventbus_send("userCardWnd.medalsView", { openId = p.openId, medals = getMedalsView(card.player, card?.isOwnProfile ?? false, p?.initialCountry) })
})

function sendStatistics(query) {
  let { openId, player, isOwnProfile = false } = card
  card.statsUnits <- card?.statsUnits ?? getUnitsStatsByMode(player, isOwnProfile)
  let stats = getStatisticsView(card.statsUnits, isOwnProfile, query)
  if (isOwnProfile)
    card.statsQuery <- { ...query, page = stats.page.cur, mode = null, filterChange = null }
  eventbus_send("userCardWnd.statsView", { openId, stats })
}

eventbus_subscribe("userCardWnd.stats", function(p) {
  if (p?.openId == card?.openId && card?.player != null)
    sendStatistics(p.query)
})

add_event_listener("MyStatsUpdated", function(_) {
  if (!(card?.isOwnProfile ?? false))
    return
  card.player = getOwnProfilePlayer()
  updateCard()
  if (card?.statsQuery != null) {
    card.statsUnits = null
    sendStatistics(card.statsQuery)
  }
})

eventbus_subscribe("userCardWnd.action", function(p) {
  if (p?.openId == card?.openId && card?.player != null)
    userCardActions?[p?.id]?(card.player, card.externalIds)
})

return freeze({ gui_modal_userCard, openOwnProfileCard, forgetCard = forget })
