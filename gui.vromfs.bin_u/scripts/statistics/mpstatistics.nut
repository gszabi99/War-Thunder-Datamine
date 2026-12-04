import "%scripts/time.nut" as time
from "%scripts/events/eventsManager.nut" import events
from "%scripts/chat/mpChatModel.nut" import getLogForBanhammer
from "%scripts/statistics/mplayersList.nut" import getMplayersList
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_ORDER_AUTO_ACTIVATE
from "%scripts/statistics/mpStatisticsUtil.nut" import get_time_to_kick_show_timer, getMpKickCountdown, getLocalTeamForMpStats, getPlayerUnitName
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/items/orders.nut" import updateActiveOrder, orderCanBeActivated, activateSoonExpiredOrder
from "%scripts/items/dargOrderActivation.nut" import openOrdersInventory
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/options/optionsExt.nut" import get_option_in_mode
from "%scripts/wndLib/rightClickMenu.nut" import openRightClickMenu
from "%scripts/wishlist/wishlistManager.nut" import hasInWishlist, isWishlistFull
from "%scripts/wishlist/addWishWnd.nut" import addToWishlist
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "mission" import GET_MPLAYERS_LIST
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_race_checkpoints_count, is_race_started, get_race_winners_count, get_multiplayer_time_left
from "%scripts/dagui_library.nut" import *
from "%appGlobals/missions/missionScore.nut" import getMissionScore
from "types" import String

let mpStatisticsModel = require("%scripts/statistics/mpStatisticsModel.nut")
let { MISSION_OBJECTIVE } = require("%scripts/missions/missionsUtilsModule.nut")

function getCompoundedText(firstPart, secondPart, color) {
  return "".concat(firstPart, colorize(color, secondPart))
}

function showMpStatWishlistMenu(player, handler, position = null, orientation = null) {
  let unit = getAircraftByName(getPlayerUnitName(player))
  if (!unit)
    return

  let hasInWl = hasInWishlist(unit.name)
  let isWlFull = isWishlistFull()
  let isUnitBought = unit.isBought()
  let canAdd = !hasInWl && !isUnitBought && !isWlFull
  let disabledReason = isUnitBought ? loc("shop/unit_bought")
    : hasInWl  ? loc("wishlist/vehicleAlreadyExists")
    : isWlFull ? loc("wishlist/wishlist_full")
    : ""

  openRightClickMenu([{
    text = loc("mainmenu/add_to_wishlist")
    tooltip = disabledReason
    isVisualDisabled = !canAdd
    action = @() canAdd ? addToWishlist(unit) : null
  }], handler, position, orientation)
}

let MPStatistics = class (BaseGuiHandlerWT) {
  wndControlsAllowMask = CtrlsInGui.CTRL_ALLOW_MP_STATISTICS
                         | CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD | CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY

  needPlayersTbl = true
  showLocalTeamOnly = false
  isSpectate = false

  isWideScreenStatTbl = false
  showAircrafts = false

  missionTable = null

  tblSave1 = null
  tblSave2 = null

  gameMode = 0
  gameType = 0
  isOnline = false

  isTeamplay    = false
  isTeamsWithCountryFlags = false
  isTeamsRandom = true

  missionObjectives = MISSION_OBJECTIVE.NONE

  wasTimeLeft = -1000
  updateCooldown = 3

  numMaxPlayers = 16  
  isApplyPressed = false

  checkRaceDataOnStart = true
  numberOfWinningPlaces = -1

  function onActivateOrder() {
    openOrdersInventory()
  }

  function updateTimeToKick(dt) {
    this.updateTimeToKickTimer()
    this.updateTimeToKickAlert(dt)
  }

  function updateTimeToKickTimer() {
    let timeToKickObj = this.getTimeToKickObj()
    if (!checkObj(timeToKickObj))
      return
    let timeToKickValue = getMpKickCountdown()
    
    if (timeToKickValue <= 0 || get_time_to_kick_show_timer() < timeToKickValue)
      timeToKickObj.setValue("")
    else {
      let timeToKickText = time.secondsToString(timeToKickValue, true, true)
      let locParams = {
        timeToKick = colorize("activeTextColor", timeToKickText)
      }
      timeToKickObj.setValue(loc("respawn/timeToKick", locParams))
    }
  }

  function onOrderTimerUpdate() {
    updateActiveOrder()
    if (orderCanBeActivated() && get_option_in_mode(USEROPT_ORDER_AUTO_ACTIVATE, OPTIONS_MODE_GAMEPLAY).value)
      activateSoonExpiredOrder()
  }

  function setInfo() {
    let timeLeft = get_multiplayer_time_left()
    if (timeLeft < 0) {
      this.setGameEndStat(-1)
      return
    }
    local timeDif = this.wasTimeLeft - timeLeft
    if (timeDif < 0)
      timeDif = -timeDif
    if (timeDif >= 1 || ((this.wasTimeLeft * timeLeft) < 0)) {
      this.setGameEndStat(timeLeft)
      this.wasTimeLeft = timeLeft
    }
  }

  initStatsMissionParams = mpStatisticsModel.initStatsMissionParams

  getKillsTblColumnIds = mpStatisticsModel.getKillsTblColumnIds

  getKillsTblColumns = mpStatisticsModel.getKillsTblColumns

  sortTable = mpStatisticsModel.sortTable

  getKillsTblPlayers = mpStatisticsModel.getKillsTblPlayers

  getRoomEventEconomicName = mpStatisticsModel.getRoomEventEconomicName

  isShowEnemyAirs = mpStatisticsModel.isShowEnemyAirs

  getTeamSide = @(slot, playerTeam, friendlyTeam) (slot == 0) == (playerTeam == friendlyTeam) ? "blue" : "red"

  getTeamScoreText = mpStatisticsModel.getTeamScoreText

  updateTables = mpStatisticsModel.updateTables

  function goBack(_obj) {}

  function onUserCard(_obj) {
    let player = this.getSelectedPlayer();
    if (!player || player.isBot || !this.isOnline)
      return;

    gui_modal_userCard({ uid = player.userId });
  }

  showAddToFavRClickMenu = @(position = null, orientation = null)
    showMpStatWishlistMenu(this.getSelectedPlayer(), this, position, orientation)

  function updateRaceData() {
    if (!this.checkRaceDataOnStart || !is_race_started())
      return
    let chObj = this.getRaceCheckpointsObj()
    if (checkObj(chObj)) {
      let totalCheckpointsAmount = get_race_checkpoints_count()
      local text = ""
      if (totalCheckpointsAmount > 0)
        text = getCompoundedText("".concat(loc("multiplayer/totalCheckpoints"), loc("ui/colon")), totalCheckpointsAmount, "activeTextColor")
      chObj.setValue(text)
      this.checkRaceDataOnStart = false
    }

    this.numberOfWinningPlaces = get_race_winners_count()
  }

  getTeamFlags = mpStatisticsModel.getTeamFlags

  
  getEndTimeObj = @() null
  getScoreLimitObj = @() null
  getRaceCheckpointsObj = @() null
  getTimeToKickObj = @() null

  function setGameEndStat(timeLeft) {
    let gameEndsObj = this.getEndTimeObj()
    let scoreLimitTextObj = this.getScoreLimitObj()

    if (!(this.gameType & GT_VERSUS)) {
      foreach (obj in [gameEndsObj, scoreLimitTextObj])
        if (checkObj(obj))
          obj.setValue("")
      return
    }

    if (timeLeft < 0 || (this.gameType & GT_RACE)) {
      if (!checkObj(gameEndsObj))
        return

      let val = gameEndsObj.getValue()
      if (val instanceof String && val.len() > 0)
        gameEndsObj.setValue("")
    }
    else {
      if (checkObj(gameEndsObj))
        gameEndsObj.setValue(getCompoundedText("".concat(loc("multiplayer/timeLeft"), loc("ui/colon")),
                                                 time.secondsToString(timeLeft, false),
                                                 "activeTextColor"))

      let { ffaMaxScore } = getMissionScore()
      if (!this.isTeamplay && ffaMaxScore && checkObj(scoreLimitTextObj))
        scoreLimitTextObj.setValue(getCompoundedText("".concat(loc("options/scoreLimit"), loc("ui/colon")),
                                   ffaMaxScore,
                                   "activeTextColor"))
    }
  }

  function getChatLog() {
    return getLogForBanhammer()
  }

  function getCurrentEdiff() {
    return events.getCurBattleEdiff()
  }

  getLocalTeam = @() getLocalTeamForMpStats()
  getOverrideCountryIconByTeam = @(team)
    getCurMissionRules().getOverrideCountryIconByTeam(team)
  getMplayersList = @(t = GET_MPLAYERS_LIST) getMplayersList(t)

}

return freeze({ MPStatistics, showMpStatWishlistMenu })
