import "%scripts/time.nut" as time
import "%scripts/clans/clanMembershipAcceptance.nut" as clanMembershipAcceptance
import "%scripts/rewards/clanRewardsModal.nut" as clanRewardsModal
import "%sqStdLibs/helpers/u.nut" as u
from "%sqstd/platform.nut" import isSony, isXbox
from "%appGlobals/clientState/platform.nut" import isPlayerFromPS4, isPlayerFromXboxOne
from "%scripts/social/crossplay.nut" import getSeparateLeaderboardPlatformValue
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/user/profileStates.nut" import userName, userIdStr
from "%scripts/clans/clanTextInfo.nut" import getLeadersCount, getClanRequirementsText, getClanMembersCountText
from "%scripts/clans/clanInfoTable.nut" import ranked_column_prefix
from "%scripts/clans/clanSeasons.nut" import getShowInSquadronStatistics
from "%scripts/clans/clanInfo.nut" import getClanPlaceRewardLogData
from "string" import format
from "blkGetters" import get_warpoints_blk
from "%globalScripts/chardConsts.nut" import *
from "%scripts/dagui_natives.nut" import clan_get_role_rank, ps4_is_ugc_enabled, clan_get_my_role,
  clan_get_requested_clan_id, clan_get_role_rights, clan_get_my_clan_id, clan_get_admin_editor_mode
from "%scripts/dagui_library.nut" import *
from "%globalScripts/clanNativeConsts.nut" import *
from "%scripts/chat/chatUtils.nut" import filterMessageText

let { g_clan_type } = require("%scripts/clans/clanType.nut")
let { g_difficulty } = require("%scripts/difficulty.nut")
let lbDataType = require("%scripts/leaderboard/leaderboardDataType.nut")

let clan_member_list = [
  { id = "onlineStatus", lbDataType = lbDataType.TEXT, myClanOnly = true, iconStyle = true, needHeader = false }
  { id = "nick", lbDataType = lbDataType.NICK, align = "left", textType = "textareaNoTab" }
  { id = ranked_column_prefix, lbDataType = lbDataType.NUM, loc = "rating"
    tooltip = "#clan/personal/dr_era/desc" }
  {
    id = "activity"
    lbDataType = lbDataType.NUM
    field = @() hasFeature("ClanVehicles") ? "totalPeriodActivity" : "totalActivity"
    getCellTooltipText = function(_data) { return loc($"clan/personal/{this.id}/cell/desc") }
    getTooltipText  = @(depth) loc("clan/personal/activity/desc",
      { historyDepth = depth })
  }
  {
    id = "role",
    lbDataType = lbDataType.ROLE,
    sortId = "roleRank"
    sortPrepare = function(member) { member[this.sortId] <- clan_get_role_rank(member.role) }
    getCellTooltipText = function(data) { return this.lbDataType.getPrimaryTooltipText(data?[this.id]) }
  }
  { id = "date", lbDataType = lbDataType.DATE }
]

let clan_data_list = [
  { id = "air_kills", lbDataType = lbDataType.NUM, field = "akills" }
  { id = "ground_kills", lbDataType = lbDataType.NUM, field = "gkills" }
  { id = "deaths", lbDataType = lbDataType.NUM, field = "deaths" }
  { id = "time_pvp_played", lbDataType = lbDataType.TIME_MIN, field = "ftime" }
]

foreach (item in clan_member_list)
  if (!("tooltip" in item))
    item.tooltip <- $"#clan/personal/{item.id}/desc"

let consolePlatforms = isSony ? [TP_PS4, TP_PS5]
  : isXbox ? [TP_XBOXONE, TP_XBOX_SCARLETT]
  : [TP_UNKNOWN]

let getClanMemberColumn = @(id) u.search(clan_member_list, @(c) c.id == id)

function getClanMemberFieldName(columnId, diffCode) {
  if (columnId == ranked_column_prefix)
    return $"{ranked_column_prefix}{g_difficulty.getDifficultyByDiffCode(diffCode).clanDataEnding}"
  let field = getClanMemberColumn(columnId)?.field ?? columnId
  return u.isFunction(field) ? field() : field
}

function getLastChangesText(clanData) {
  if (!hasFeature("ClanChangedInfoData") || clanData.changedByUid == "" || clanData.changedByNick == ""
      || !clanData.changedTime)
    return ""
  let color = userIdStr.get() == clanData.changedByUid ? "mainPlayerColor" : "activeTextColor"
  return "".concat(loc("clan/lastChanges"), loc("ui/colon"), loc("ui/comma").join(
    [colorize(color, getPlayerName(clanData.changedByNick)), clanData.getInfoChangeDateText()], true))
}

function getClanInfoView(clanData) {
  let { region, desc, announcement, slogan, clanType } = clanData
  let clanName = $"{clanData.tag} {clanData.name}"
  let countText = "".concat(loc("clan/memberListTitle"),
    loc("ui/parentheses/space", { text = colorize("activeTextColor", getClanMembersCountText(clanData)) }))
  let dateText = $"{loc("clan/creationDate")} {colorize("activeTextColor", clanData.getCreationDateText())}"
  let updTimeText = format(loc("clan/updateStatsTime"), time.buildTimeStr(time.getUtcMidnight(), false, false))
  return {
    headerText = colorize(clanType.color, loc($"clan/clanInfo/{clanType.getTypeName()}", { clanName }))
    titleText = colorize(clanType.color, clanName)
    regionText = filterMessageText(region != "" ? $"{loc("clan/clan_region")}{loc("ui/colon")}{region}" : "", false)
    aboutText = filterMessageText((desc != "" || announcement != "") ? "\n".join([desc, announcement], true) : "", false)
    mottoText = filterMessageText(slogan != "" ? $"{loc("clan/clan_slogan")}{loc("ui/colon")}{slogan}" : "", false)
    lastChangesText = getLastChangesText(clanData)
    membersText = " ".join([countText, dateText], true)
    requirementsText = getClanRequirementsText(clanData.membershipRequirements)
    statsUpdateText = "<b>{0}</b> {1}".subst(colorize("commonTextColor", loc("clan/stats")),
      loc("ui/parentheses/space", { text = updTimeText }))
    isLocked = !clanMembershipAcceptance.getValue(clanData)
  }
}

function getClanManagementView(clanData) {
  let adminMode = clan_get_admin_editor_mode()
  let myClanId = clan_get_my_clan_id()
  let isMyClan = myClanId == clanData.id
  let showMembershipsButton = !isMyClan && myClanId == "-1" && clan_get_requested_clan_id() != clanData.id
    && clanMembershipAcceptance.getValue(clanData)
  let myRights = (isMyClan || adminMode) ? clan_get_role_rights(adminMode ? ECMR_CLANADMIN : clan_get_my_role()) : []

  let showBtnLock = clanMembershipAcceptance.canChange(clanData)
  let hasLeaderRight = isInArray("LEADER", myRights)
  let showMembershipsReqEditorButton = (isMyClan && isInArray("CHANGE_INFO", myRights)) || adminMode
  let showClanSeasonRewards = hasFeature("ClanSeasonRewardsLog") && (clanData.rewardLog.len() > 0)

  let visible = {
    btn_showRequests = ((isMyClan && (isInArray("MEMBER_ADDING", myRights) || isInArray("MEMBER_REJECT", myRights))) || adminMode) && clanData.candidates.len() > 0
    btn_leaveClan = isMyClan && (!hasLeaderRight || getLeadersCount(clanData) > 1)
    btn_edit_clan_info = ps4_is_ugc_enabled() && ((isMyClan && isInArray("CHANGE_INFO", myRights)) || adminMode)
    btn_upgrade_clan = clanData.clanType.getNextType() != g_clan_type.UNKNOWN && (adminMode || (isMyClan && hasLeaderRight))
    btn_showBlacklist = ((isMyClan && isInArray("MEMBER_BLACKLIST", myRights)) || adminMode) && clanData.blacklist.len()
    btn_lock_clan_req = showBtnLock
    img_lock_clan_req = !showBtnLock && !clanMembershipAcceptance.getValue(clanData)
    btn_complain = !isMyClan
    btn_membership_req = showMembershipsButton
    btn_log = true
    clan_actions = true 
    btn_season_reward_log = showClanSeasonRewards
    clan_awards_container = showClanSeasonRewards
    btn_clan_membership_req_edit = showMembershipsReqEditorButton
    btn_clanSquads = isMyClan
    btn_clanActivity = hasFeature("ClanVehicles") && isMyClan
    btn_clanVehicles = hasFeature("ClanVehicles") && isMyClan
  }

  let medals = []
  if (showClanSeasonRewards) {
    let allMedals = getClanPlaceRewardLogData(clanData)
    local rest = min(allMedals.len(), get_warpoints_blk()?.maxClanBestRewards ?? 6)
    foreach (m in allMedals)
      if (clanRewardsModal.isRewardVisible(m, clanData) && rest-- > 0)
        medals.append({ iconStyle = m.iconStyle, iconParams = m.iconParams, iconConfig = m.iconConfig })
  }

  return {
    isMyClan
    myRights
    visible
    requestsText = $"{loc("clan/btnShowRequests")} ({clanData.candidates.len()})"
    medals
  }
}

function getClanEloView(astat, diffCode) {
  let difficulty = g_difficulty.getDifficultyByDiffCode(diffCode)
  return {
    image = difficulty.clanRatingImage
    text = (astat?[getClanMemberFieldName(ranked_column_prefix, diffCode)] ?? 0).tostring()
  }
}

let getClanActivityView = @(astat) {
  image = "#ui/gameuiskin#lb_activity.svg"
  text = (astat?.clan_activity_by_periods ?? astat?.activity ?? 0).tostring()
}

let getClanStatsView = @(astat) {
  header = clan_data_list.map(@(item) { id = item.id, image = $"#ui/gameuiskin#lb_{item.id}.svg",
    tooltip = $"#multiplayer/{item.id}" })
  rows = g_difficulty.types.filter(@(diff) diff.isAvailable() && getShowInSquadronStatistics(diff)).map(@(diff) {
    name = diff.getLocName()
    cells = clan_data_list.map(function(item) {
      let dataId = $"{item.field}{diff.clanDataEnding}"
      return item.lbDataType.getShortTextByValue(dataId in astat ? astat[dataId] : "0")
    })
  })
}

function sortClanMembers(members, sortBy, isReverse) {
  let columnData = getClanMemberColumn(sortBy)
  let sortId = columnData?.sortId ?? sortBy
  if ("sortPrepare" in columnData)
    foreach (m in members)
      columnData.sortPrepare(m)

  members.sort(function(left, right) {
    local res = 0
    if (sortId != "" && sortId != "nick") {
      local leftSort = left[sortId]
      local rightSort = right[sortId]
      if (sortId == "onlineStatus") {
        leftSort = leftSort.sortOrder
        rightSort = rightSort.sortOrder
      }
      res = rightSort <=> leftSort
    }

    if (!res) {
      let nickLeft  = left.nick.tolower()
      let nickRight = right.nick.tolower()
      if (nickLeft < nickRight)
        res = 1
      else if (nickLeft > nickRight)
        res = -1
    }
    return isReverse ? -res : res
  })
}

function isMemberOnOtherPlatform(member) {
  if (member?.platform != null)
    return !isInArray(member.platform, consolePlatforms)
  return (isSony && !isPlayerFromPS4(member.nick)) || (isXbox && !isPlayerFromXboxOne(member.nick))
}

let getMemberCellView = @(member, column, diffCode) {
  text = column.lbDataType.getShortTextByValue(member[getClanMemberFieldName(column.id, diffCode)])
  align = column?.align ?? "center"
  tooltip = column?.getCellTooltipText(member)
  textType = column?.textType
  isIcon = column?.iconStyle ?? false
}

function getClanMembersView(members, p) {
  let { isMyClan, diffCode, sortBy, isSortReverse, historyDepth } = p
  
  members = members.map(@(m) { ...m })
  sortClanMembers(members, sortBy, isSortReverse)
  let columns = clan_member_list.filter(@(column) isMyClan || !(column?.myClanOnly ?? false))
  let isConsoleOnlyPlayers = getSeparateLeaderboardPlatformValue()
  let rows = []
  foreach (member in members)
    if (!isConsoleOnlyPlayers || !isMemberOnOtherPlatform(member))
      rows.append({
        nick = member.nick
        posText = (rows.len() + 1).tostring()
        isMainPlayer = member.nick == userName.get()
        cells = columns.map(@(column) getMemberCellView(member, column, diffCode))
      })
  return {
    header = columns.map(@(column) {
      id = column.id
      text = (column?.needHeader ?? true) ? $"#clan/{column?.loc ?? column.id}" : ""
      align = column?.align ?? "center"
      tooltip = column?.getTooltipText(historyDepth.tostring()) ?? column.tooltip
      active = getClanMemberFieldName(column.id, diffCode) == sortBy
      isIcon = column?.iconStyle ?? false
    })
    rows
  }
}


let getWwRequestKey = @(clanData) ",".join([clanData.id].extend(clanData.members.map(@(m)
  $"{m.uid}:{m.nick}:{m?.max_unit_rank}")))

return freeze({
  getWwRequestKey
  getClanMemberFieldName
  getClanInfoView
  getClanManagementView
  getClanEloView
  getClanActivityView
  getClanStatsView
  getClanMembersView
})
