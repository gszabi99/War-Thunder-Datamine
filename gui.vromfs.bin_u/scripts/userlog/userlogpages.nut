import "DataBlock" as DataBlock
from "%scripts/userLog/userlogUtils.nut" import getUserLogsList, isUserlogVisible
from "%scripts/unlocks/battleTasks.nut" import isUserlogForBattleTasksGroup
from "%scripts/missions/missionsUtils.nut" import isMissionExtrByName
from "dagor.time" import get_local_unixtime
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_user_logs_count, get_user_log_blk_body

let { hiddenUserlogs } = require("%scripts/userLog/userlogConsts.nut")

function isMissionExtrCheckFucn(userLog) {
  if (userLog?.type != EULT_INVENTORY_ADD_ITEM || userLog?.roomId == null)
    return true

  return getUserLogsList({ show = [EULT_SESSION_RESULT] }).findvalue(function(battleLog) {
    let isMissionExtrLog = isMissionExtrByName(battleLog?.mission ?? "")
    return isMissionExtrLog && (battleLog?.roomId == userLog.roomId)
  }) == null
}

let userlogPages = [
  {
    id = "all"
    hide = hiddenUserlogs
    checkFunc = isMissionExtrCheckFucn
  }
  {
    id = "battle"
    show = [EULT_EARLY_SESSION_LEAVE, EULT_SESSION_RESULT,
            EULT_AWARD_FOR_PVE_MODE]
  }
  {
    id = "economic"
    show = [EULT_BUYING_AIRCRAFT, EULT_REPAIR_AIRCRAFT, EULT_REPAIR_AIRCRAFT_MULTI,
            EULT_BUYING_WEAPON, EULT_BUYING_WEAPONS_MULTI, EULT_BUYING_WEAPON_FAIL,
            EULT_SESSION_RESULT, EULT_BUYING_MODIFICATION, EULT_BUYING_SPARE_AIRCRAFT,
            EULT_BUYING_UNLOCK, EULT_BUYING_RESOURCE,
            EULT_CHARD_AWARD, EULT_ADMIN_ADD_GOLD,
            EULT_ADMIN_REVERT_GOLD, EULT_BUYING_SCHEME, EULT_OPEN_ALL_IN_TIER,
            EULT_BUYING_MODIFICATION_MULTI, EULT_BUYING_MODIFICATION_FAIL, EULT_BUY_ITEM,
            EULT_BUY_BATTLE, EULT_CONVERT_EXPERIENCE,
            EULT_EXCHANGE_WARBONDS, EULT_CLAN_ACTION,
            EULT_BUYENTITLEMENT, EULT_OPEN_TROPHY, EULT_CLAN_UNITS]
    checkFunc = function(userlogBlk) {
      let body = userlogBlk?.body
      if (!body)
        return true

      let logType = userlogBlk?.type
      if (logType == EULT_CLAN_ACTION
          || logType == EULT_BUYING_UNLOCK
          || logType == EULT_BUYING_RESOURCE)
        return (body?.goldCost ?? 0) > 0 || (body?.wpCost ?? 0) > 0

      if (logType == EULT_BUYENTITLEMENT)
        return (body?.cost ?? 0) > 0

      if (logType == EULT_OPEN_TROPHY)
        return (body?.gold ?? 0) > 0 || (body?.warpoints ?? 0) > 0

      return true
    }
  }
  {
    id = "achivements"
    show = [EULT_NEW_RANK, EULT_NEW_UNLOCK, EULT_CHARD_AWARD]
    checkFunc = function(userlog) { return !isUserlogForBattleTasksGroup(userlog.body) }
  }
  {
    id = "battletasks"
    reqFeature = "BattleTasks"
    show = [EULT_PUNLOCK_ACCEPT, EULT_PUNLOCK_CANCELED, EULT_PUNLOCK_REROLL_PROPOSAL,
            EULT_PUNLOCK_EXPIRED, EULT_PUNLOCK_NEW_PROPOSAL, EULT_NEW_UNLOCK, EULT_PUNLOCK_ACCEPT_MULTI]
    unlocks = [UNLOCKABLE_ACHIEVEMENT, UNLOCKABLE_TROPHY, UNLOCKABLE_WARBOND, UNLOCKABLE_AWARD]
    checkFunc = function(userlog) { return isUserlogForBattleTasksGroup(userlog.body) }
  }
  {
    id = "crew"
    show = [EULT_BUYING_SLOT, EULT_TRAINING_AIRCRAFT, EULT_UPGRADING_CREW,
            EULT_SPECIALIZING_CREW, EULT_PURCHASINGSKILLPOINTS]
  }
  {
    id = "items"
    reqFeature = "Items"
    show = [EULT_BUY_ITEM, EULT_OPEN_TROPHY, EULT_NEW_ITEM, EULT_NEW_UNLOCK,
            EULT_ACTIVATE_ITEM, EULT_REMOVE_ITEM, EULT_TICKETS_REMINDER,
            EULT_INVENTORY_ADD_ITEM, EULT_INVENTORY_FAIL_ITEM]
    unlocks = [UNLOCKABLE_TROPHY]
    checkFunc = isMissionExtrCheckFucn
  }
  {
    id = "onlineShop"
    show = [EULT_BUYENTITLEMENT, EULT_BUYING_UNLOCK]
  }
  {
    id = "worldWar"
    reqFeature = "WorldWar"
    show = [EULT_WW_START_OPERATION, EULT_WW_CREATE_OPERATION, EULT_WW_END_OPERATION, EULT_WW_AWARD]
  }
  {
    id = "systemNotifications"
    show = [EULT_COMPLAINT_UPHELD]
  }
]

function gerRecentItemsLogs(timeDistInSeconds) {
  let page = userlogPages.findvalue(@(p) p.id == "items")
  if (page == null)
    return
  let fullLogs = getUserLogsList(page)
  let localTime = get_local_unixtime()
  return fullLogs.filter(@(p) (!p?.isDubTrophy && (localTime - p.time < timeDistInSeconds)))
}

function getNewMessagesByPages() {
  let res = array(userlogPages.len(), 0)
  let total = get_user_logs_count()
  for (local i = 0; i < total; i++) {
    let blk = DataBlock()
    get_user_log_blk_body(i, blk)

    if (blk?.disabled) 
      continue

    foreach (idx, page in userlogPages)
      if (isUserlogVisible(blk, page, i))
        res[idx]++
  }
  return res
}

return freeze({ userlogPages, gerRecentItemsLogs, getNewMessagesByPages })
