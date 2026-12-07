import "DataBlock" as DataBlock
from "%appGlobals/clans/squadronsState.nut" import SEARCH, STANDINGS
from "%scripts/clans/clanTextInfo.nut" import getClanRequirementsText
from "%scripts/clans/clanInfoTable.nut" import ranked_column_prefix
from "%scripts/clans/clanSeasons.nut" import getShowInSquadronStatistics
from "%scripts/dagui_natives.nut" import clan_evaluate_membership_requirements
from "%scripts/dagui_library.nut" import *
from "%globalScripts/difficultyConsts.nut" import *

let { g_difficulty } = require("%scripts/difficulty.nut")
let lbDataType = require("%scripts/leaderboard/leaderboardDataType.nut")

function isFitsRequirements(clanData) {
  let requirements = clanData?.membership_req
  if (requirements == null ||
    (requirements.blockCount() == 0 && requirements.paramCount() == 0))
    return true

  let resultBlk = DataBlock()
  clan_evaluate_membership_requirements(requirements, resultBlk)
  return resultBlk?.result
}

let clanTableFieldsByPage = {
  [SEARCH] = [
    { id = "fits_requirements", icon = "#ui/gameuiskin#lb_fits_requirements.svg",
      type = lbDataType.TEXT, sort = false, byDifficulty = false
      getCellImage = @(clanData) isFitsRequirements(clanData) ? "#ui/gameuiskin#favorite"
        : "#ui/gameuiskin#icon_primary_fail.svg"
      getCellTooltipText = function(clanData) {
        let reqText = getClanRequirementsText(clanData?.membership_req)
        return reqText != "" ? reqText : loc("clan/no_requirements")
      }
    }
    { id = "activity", field = @() hasFeature("ClanVehicles") ? "clan_activity_by_periods" : "activity",
      byDifficulty = false }
    { id = "members_cnt", sort = false, byDifficulty = false }
    { id = $"{ranked_column_prefix}_arc", icon = "#ui/gameuiskin#lb_elo_rating_arcade.svg",
      tooltip = "#clan/dr_era/desc", byDifficulty = false, diffCode = DIFFICULTY_ARCADE }
    { id = $"{ranked_column_prefix}_hist", icon = "#ui/gameuiskin#lb_elo_rating.svg",
      tooltip = "#clan/dr_era/desc", byDifficulty = false, diffCode = DIFFICULTY_REALISTIC }
    { id = "slogan", icon = "", tooltip = "", text = "#clan/clan_slogan", byDifficulty = false, sort = false,
      type = lbDataType.TEXT, width = "0.4@sf", autoScrollText = "hoverOrSelect" }
  ],
  [STANDINGS] = [
    { id = ranked_column_prefix, tooltip = "#clan/dr_era/desc"
      getIcon = @(diffCode) g_difficulty.getDifficultyByDiffCode(diffCode).clanRatingImage }
    { id = "members_cnt", sort = false, byDifficulty = false }
    { id = "air_kills", field = "akills", sort = false }
    { id = "ground_kills", field = "gkills", sort = false }
    { id = "deaths", sort = false }
    { id = "time_pvp_played", type = lbDataType.TIME_MIN, field = "ftime", sort = false }
  ]
}

foreach (page in clanTableFieldsByPage)
  foreach (category in page) {
    if (!("type" in category))
      category.type <- lbDataType.NUM
    if (!("sort" in category))
      category.sort <- true
    if (!("byDifficulty" in category))
      category.byDifficulty <- true
    if (!("field" in category))
      category.field <- category.id
    if (!("icon" in category))
      category.icon <- $"#ui/gameuiskin#lb_{category.id}.svg"
    if (!("tooltip" in category))
      category.tooltip <- $"#clan/{category.id}/desc"
    if (!("getIcon" in category))
      category.getIcon <- @(_diffCode) this.icon
  }

let helpLocIds = {
  fits_requirements = "clan/fits_requirements/desc"
  activity = "multiplayer/activity/squadron"
  members_cnt = "multiplayer/members_cnt",
  [$"{ranked_column_prefix}_arc"] = "multiplayer/dr_era_arc",
  [$"{ranked_column_prefix}_hist"] = "multiplayer/dr_era_hist",
  [ranked_column_prefix] = "multiplayer/dr_era1",
  air_kills = "multiplayer/air_kills"
  ground_kills = "multiplayer/ground_kills"
  deaths = "multiplayer/deaths"
  time_pvp_played = "multiplayer/time_pvp_played"
}

function getClanTableFieldsByPage(page) {
  return clanTableFieldsByPage[page].filter(@(f) ("diffCode" not in f)
    || getShowInSquadronStatistics(g_difficulty.getDifficultyByDiffCode(f.diffCode)))
}

let defaultSortIds = freeze({ [STANDINGS] = ranked_column_prefix, [SEARCH] = "activity" })
let getClanTableSortField = @(page, id) getClanTableFieldsByPage(page).findvalue(@(f) f.sort && f.id == id)
let getClanTableSortFields = @(ids = null) defaultSortIds.map(@(id, page)
  getClanTableSortField(page, ids?[page]) ?? getClanTableSortField(page, id))

return freeze({
  getClanTableSortFields
  getClanTableSortField
  getClanTableFieldsByPage
  getClanTableHelpText = @(id) id in helpLocIds ? loc(helpLocIds[id]) : null
})
