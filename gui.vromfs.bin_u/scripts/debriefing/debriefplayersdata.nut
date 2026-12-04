from "%scripts/statistics/mpStatisticsUtil.nut" import mkMpTableRows
from "%scripts/statistics/mpStatisticsTableView.nut" import mkColumnView, mkCellView
from "%scripts/statistics/mpStatisticsInfo.nut" import getSkillBonusTooltipText
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/teamsConsts.nut" import Team
from "%globalScripts/gameTypeConsts.nut" import GT_COOPERATIVE, GT_VERSUS
from "guiMission" import get_player_army_for_hud
from "math" import clamp
from "mission" import GET_MPLAYERS_LIST

let getDebriefPlayerKey = @(slot, row) $"{slot}_{row}"

function mkDebriefPlayers(handler) {
  let { friendlyTeam, mpTblTeams } = handler.debriefingResult
  let playerTeam = handler.isTeamplay ? handler.getLocalTeam() : Team.A
  let roomEventName = handler.getRoomEventEconomicName()
  let bonusTooltip = getSkillBonusTooltipText(roomEventName)
  let hasTeamInfo = handler.isTeamplay && playerTeam > 0
  let showEnemyAirs = handler.isShowEnemyAirs()
  let isLeftPlayerTeam = playerTeam == friendlyTeam
  let playerById = {}
  let useCombinedTable = handler.isTeamplay && !(handler.gameType & GT_VERSUS)
  let slotTeams = useCombinedTable ? [null, GET_MPLAYERS_LIST]
    : [playerTeam, playerTeam > 0 && !handler.showLocalTeamOnly ? 3 - playerTeam : null]
  let teams = slotTeams
    .map(function(team, slot) {
      if (team == null)
        return null
      let { tbl, minRow } = handler.getKillsTblPlayers(slot == 1, team, { playersTbl = handler.curPlayersTbl })
      let players = tbl ?? []
      let side = handler.isTeamplay ? handler.getTeamSide(slot, playerTeam, friendlyTeam)
        : friendlyTeam > 0 ? "red" : null
      let showUnitsInfo = useCombinedTable || (slot == 0) == isLeftPlayerTeam ? handler.showAircrafts : showEnemyAirs
      let ids = handler.getKillsTblColumnIds(showUnitsInfo)
      let columns = handler.getKillsTblColumns(ids)
      let rows = mkMpTableRows(players, ids, {
        showUnitsInfo
        continueRowNum = minRow
        canHasBonusIcon = true
        numberOfWinningPlaces = handler.numberOfWinningPlaces
        roomEventName
        isDebriefing = true
        hasCustomTooltip = true
        friendlyTeamCode = useCombinedTable ? -1 : friendlyTeam
        isTeamplay = handler.isTeamplay
        tableTeam = side
      }).map(function(cells, idx) {
        playerById[getDebriefPlayerKey(slot, idx)] <- { player = players[idx], slot }
        return ids.map(@(key) mkCellView(cells[key], side, bonusTooltip))
      })
      let teamIdx = clamp(playerTeam - 1, 0, 1)
      let teamResult = mpTblTeams?[slot == 0 ? teamIdx : 1 - teamIdx]
      let { teamIco = null, countries = [], overrideCountry = null } =
        hasTeamInfo ? handler.getTeamFlags(slot, playerTeam) : {}
      let text = hasTeamInfo && teamResult != null ? handler.getTeamScoreText(teamResult) : null
      return {
        key = $"debrief_team_{slot}"
        side = hasTeamInfo && text == null ? handler.getTeamSide(slot, playerTeam, get_player_army_for_hud()) : side
        invert = hasTeamInfo && slot == 0
        columns = ids.map(@(id) mkColumnView(id, columns[id]))
        widthOrder = (handler.gameType & GT_COOPERATIVE) ? [] : columns.keys().map(@(id) ids.indexof(id))
        rows
        hasHeader = true
        isVisible = slot == 0 || rows.len() > 0
        hasTeamInfo
        text
        teamIco
        countries = countries.map(@(country) getCountryIcon(country, false))
        overrideCountry = overrideCountry == null ? null : getCountryIcon(overrideCountry)
      }
    })
  return { teams, playerById }
}

return { mkDebriefPlayers, getDebriefPlayerKey }
