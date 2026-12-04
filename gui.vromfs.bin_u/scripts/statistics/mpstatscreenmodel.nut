import "DataBlock" as DataBlock
from "%scripts/items/orders.nut" import showActivateOrderButton, orderCanBeActivated, getActivateButtonLabel
from "%appGlobals/controls/mousePointerInitialPos.nut" import canSetMousePointerInitialPos
from "%scripts/statistics/mpStatisticsInfo.nut" import getSkillBonusTooltipText
from "%scripts/statistics/mpStatisticsTableView.nut" import mkColumnView, mkCellView
from "%scripts/statistics/mpStatisticsUtil.nut" import mkMpTableRows
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/dargScreenBridge.nut" import resolveColorTags, mkScreenTextObj
from "%scripts/missions/missionsUtils.nut" import getMissionEnviromentText, getBadWeatherTooltipText
from "%scripts/respawn/respawnState.nut" import needToShowBadWeatherWarning, hasAirfieldRespawn
from "%appGlobals/mpStatistics/mpStatScreenState.nut" import mpStatScreen, setMpStatField, setMpStatItem, selectMpStatRow
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/teamsConsts.nut" import Team
from "%globalScripts/gameTypeConsts.nut" import GT_COOPERATIVE, GT_USE_UNLOCKS, GT_VERSUS
from "%scripts/dagui_library.nut" import *
from "mission" import get_game_type
from "guiMission" import MISSION_STATUS_SUCCESS, MISSION_STATUS_FAIL, get_mission_status, get_mp_tbl_teams,
  get_player_army_for_hud, get_current_mission_desc

let setChangedField = @(field, text) mpStatScreen.get()[field] == text ? null : setMpStatField(field, text)
let mkTextFieldObj = @(fieldName) mkScreenTextObj(mpStatScreen, setChangedField, fieldName)

let getEndTimeObj = @() mkTextFieldObj("timeEnd")

let getScoreLimitObj = @() mkTextFieldObj("scoreLimit")

let getTimeToKickObj = @() mkTextFieldObj("timeToKick")

let getRaceCheckpointsObj = @() mkTextFieldObj("raceCheckpoints")

function setSceneMissionEnviroment() {
  let misBlk = DataBlock()
  get_current_mission_desc(misBlk)
  setMpStatField("environment", resolveColorTags(getMissionEnviromentText(misBlk)))
  let hasBadWeather = needToShowBadWeatherWarning.get()
  setMpStatField("weatherTooltip", !hasBadWeather ? "" : getBadWeatherTooltipText(hasBadWeather, hasAirfieldRespawn.get()))
}

function createTableCfgs() {
  let isVersus = (this.gameType & GT_VERSUS) != 0
  let cfgs = !this.isTeamplay ? [{ showUnits = this.showAircrafts }, { showUnits = this.showAircrafts }]
    : !isVersus ? [null, { showUnits = this.showAircrafts }]
    : [{ showUnits = this.showAircrafts, invert = true }, { showUnits = this.isShowEnemyAirs() }]
  this.tableCfgs = cfgs.map(function(cfg) {
    if (cfg == null)
      return null
    let ids = this.getKillsTblColumnIds(cfg.showUnits)
    let columns = this.getKillsTblColumns(ids)
    return { ids, invert = cfg?.invert ?? false, columns = ids.map(@(id) mkColumnView(id, columns[id])) }
  }.bindenv(this))
}

function getTeamFlagsView(slot, playerTeam) {
  let { teamIco, countries, overrideCountry } = this.getTeamFlags(slot, playerTeam)
  return {
    teamIco
    countries = countries.map(@(c) getCountryIcon(c, false))
    overrideCountry = overrideCountry == null ? null : getCountryIcon(overrideCountry)
  }
}

function getSlotTeams(playerTeam) {
  if (this.isTeamplay && !(this.gameType & GT_VERSUS))
    return [null, -1]
  return [playerTeam, playerTeam > 0 ? 3 - playerTeam : null]
}

let hasOrderButton = @() !this.isResultMPStatScreen && showActivateOrderButton()

function updateNav() {
  let player = this.getSelectedPlayer()
  let hasOrder = hasOrderButton.call(this)
  setMpStatItem("btn_user_options", "shown",
    this.isOnline && player != null && !player.isBot && !this.isSpectate && showConsoleButtons.get())
  setMpStatItem("btn_personal_tasks", "shown",
    !this.isResultMPStatScreen && (get_game_type() & GT_USE_UNLOCKS) != 0)
  setMpStatItem("btn_activateorder", "shown", hasOrder)
  if (hasOrder) {
    setMpStatItem("btn_activateorder", "value", getActivateButtonLabel())
    setMpStatItem("btn_activateorder", "enabled", orderCanBeActivated())
  }
  setMpStatItem("btn_back", "value", loc(this.isResultMPStatScreen ? "flightmenu/btnQuitMission" : "mainmenu/btnBack"))
}

function updateStats() {
  this.updateRaceData()
  let playerTeam = this.isTeamplay ? this.getLocalTeam() : Team.A
  let friendlyTeam = get_player_army_for_hud()
  let showEnemyAirs = this.isShowEnemyAirs()
  let isLeftPlayerTeam = playerTeam == friendlyTeam
  let tblTeams = get_mp_tbl_teams()
  let roomEventName = this.getRoomEventEconomicName()
  let bonusTooltip = getSkillBonusTooltipText(roomEventName)
  let hasTeamInfo = this.isTeamplay && playerTeam > 0
  let hasHeader = (this.gameType & GT_COOPERATIVE) == 0
  let slotTeams = getSlotTeams.call(this, playerTeam)
  let saves = [null, null]
  let teams = this.tableCfgs.map(function(cfg, slot) {
    let team = slotTeams?[slot]
    if (cfg == null || team == null)
      return null
    let { tbl, minRow } = this.getKillsTblPlayers(slot == 1, team)
    if (tbl != null && this.isTeamplay)
      this.sortTable(tbl)
    saves[slot] = tbl
    let side = this.getTeamSide(slot, playerTeam, friendlyTeam)
    let rows = mkMpTableRows(tbl ?? [], cfg.ids, {
      showUnitsInfo = team == -1 || (slot == 0) == isLeftPlayerTeam ? this.showAircrafts : showEnemyAirs
      continueRowNum = minRow
      canHasBonusIcon = true
      numberOfWinningPlaces = this.numberOfWinningPlaces
      roomEventName
      hasCustomTooltip = true
      friendlyTeamCode = friendlyTeam
      isTeamplay = this.isTeamplay
      tableTeam = side
    }).map(@(cells) cfg.ids.map(@(id) mkCellView(cells[id], side, bonusTooltip)))
    let playerTeamIdx = clamp(playerTeam - 1, 0, 1)
    let teamTbl = tblTeams?[slot == 0 ? playerTeamIdx : 1 - playerTeamIdx]
    return {
      side
      invert = cfg.invert
      columns = cfg.columns
      hasHeader
      rows
      isVisible = slot == 0 || rows.len() > 0
      hasTeamInfo
      text = hasTeamInfo && teamTbl != null ? this.getTeamScoreText(teamTbl) : null
    }.__update(hasTeamInfo ? getTeamFlagsView.call(this, slot, playerTeam) : {})
  }.bindenv(this))
  this.tblSave1 = saves[0]
  this.tblSave2 = saves[1]
  setMpStatField("teams", teams)
  updateNav.call(this)
}

function getSelectedPlayer() {
  let { selected } = mpStatScreen.get()
  return selected == null ? null : [this.tblSave1, this.tblSave2]?[selected.slot]?[selected.row]
}

function selectPlayerByIndexes(tblIdx, playerIdx) {
  if ([this.tblSave1, this.tblSave2]?[tblIdx]?[playerIdx] == null)
    return false
  this.onSelectRow({ slot = tblIdx, row = playerIdx }, true)
  return true
}

function selectLocalPlayer() {
  if (!this.needPlayersTbl)
    return false
  foreach (tblIdx, tbl in [ this.tblSave1, this.tblSave2 ])
    if (tbl)
      foreach (playerIdx, player in tbl)
        if ((player?.isLocal ?? false))
          return this.selectPlayerByIndexes(tblIdx, playerIdx)
  return false
}

function onSelectRow(selected, needFocus = false) {
  selectMpStatRow(selected, needFocus && canSetMousePointerInitialPos())
  this.refreshPlayerInfo()
  updateNav.call(this)
}

function updateOrder(dt) {
  this.orderTimer -= dt
  if (this.orderTimer > 0)
    return
  this.orderTimer = 1.0
  if (hasOrderButton.call(this))
    this.onOrderTimerUpdate()
  updateNav.call(this)
}

function updateMissionResultText(_eventData = null) {
  let status = get_mission_status()
  let isSuccess = !this.isResultMPStatScreen ? null
    : status == MISSION_STATUS_SUCCESS ? true
    : status == MISSION_STATUS_FAIL ? false
    : null
  if (isSuccess == mpStatScreen.get().missionResult?.isSuccess)
    return
  setMpStatField("missionResult", isSuccess == null ? null : {
    text = loc(isSuccess ? "MISSION_SUCCESS" : "MISSION_FAIL")
    isSuccess
  })
}

return freeze({
  getEndTimeObj
  getScoreLimitObj
  getTimeToKickObj
  getRaceCheckpointsObj
  setSceneMissionEnviroment
  createTableCfgs
  updateStats
  getSelectedPlayer
  selectPlayerByIndexes
  selectLocalPlayer
  onSelectRow
  updateOrder
  updateMissionResultText
})
