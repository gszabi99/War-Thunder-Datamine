from "dagor.workcycle" import defer
import "DataBlock" as DataBlock
from "%scripts/briefing.nut" import getBriefingOptions, openRestartBriefing
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler, is_gui_handler_instance
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%scripts/dargScreenBridge.nut" import locText
from "%appGlobals/flightMenu/flightMenuScreenState.nut" import setFlightMenuButtons, setFlightMenuLastSelectedButton,
  setFlightMenuDefaultButton
from "%scripts/flightMenu/flightMenuState.nut" import canRestart, canBailout
from "%scripts/options/handlers/optionsWnd.nut" import openFlightMenuOptionsWnd
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/statistics/mpStatisticsUtil.nut" import guiStartMPStatScreen
from "%scripts/missions/missionsUtilsModule.nut" import restartCurrentMission
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/controls/startControls.nut" import gui_start_controls
from "%scripts/missions/startMissionsList.nut" import guiStartCdOptions
from "%scripts/missions/missionsStates.nut" import currentCampaignMission
from "%scripts/items/orders.nut" import disableOrders
from "%scripts/missions/missionsUtils.nut" import isMissionExtr
from "%scripts/help/helpWnd.nut" import gui_modal_help
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "eventbus" import eventbus_subscribe
from "multiplayer" import is_mplayer_host
from "replays" import is_replay_playing
from "mission" import get_game_mode, get_game_type
from "guiMission" import leave_mp_session, quit_to_debriefing, interrupt_multiplayer, quit_mission_after_complete, restart_mission, restart_replay, get_mission_status
  , get_meta_mission_info_by_gm_and_name, get_mission_difficulty, MISSION_STATUS_RUNNING, MISSION_STATUS_FAIL
from "guiOptions" import get_gui_option
from "blkGetters" import get_current_mission_info_cached
from "%scripts/dagui_natives.nut" import toggle_freecam, set_context_to_player
from "%globalScripts/gameModeNativeConsts.nut" import *
from "gameplayBinding" import doPlayerBailout, inFlightMenu, getIsInFlightMenu, isInFlight
from "app" import is_offline_version, isGamePaused, pauseGame
from "%scripts/dagui_library.nut" import *
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET
from "%scripts/options/optionsExtNames.nut" import USEROPT_DIFFICULTY
from "%scripts/utils_sa.nut" import is_multiplayer

let { HudBattleLog } = require("%scripts/hud/hudBattleLog.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let flightMenuButtonTypes = require("%scripts/flightMenu/flightMenuButtonTypes.nut")
let ludeo = require_optional("acesludeo")


let menuState = {
  buttonsCfg = []
  isMissionFailed = false
  usePause = true
  isWaitForResume = false
}

function gui_start_briefing_restart(_ = {}) {
  if (!isInFlight())
    return
  log("gui_start_briefing_restart")
  let missionName = currentCampaignMission.get()
  if (missionName != null) {
    let missionBlk = DataBlock()
    let gm = get_game_mode()
    let missionInfoBlk = get_meta_mission_info_by_gm_and_name(gm, missionName)
    if (missionInfoBlk != null)
      missionBlk.setFrom(missionInfoBlk)
    let briefingOptions = getBriefingOptions(gm, get_game_type(), missionBlk)
    if (briefingOptions.len() == 0)
      return restartCurrentMission()
  }

  let finalApplyFunc = function() {
    set_context_to_player("difficulty", get_mission_difficulty())
    restartCurrentMission()
  }
  let apply = function(briefing) {
    if (get_gui_option(USEROPT_DIFFICULTY) == "custom")
      guiStartCdOptions(finalApplyFunc, briefing)
    else
      finalApplyFunc()
  }

  local holder = handlersManager.getActiveBaseHandler()
  if (!is_gui_handler_instance(holder, "BattleBase") || handlersManager.needFullReload)
    holder = handlersManager.loadHandler(get_gui_handler("BattleBase"), { holderRoute = "flightMenu" })
  if (holder == null)
    return
  if (battleHolderRoute.get() != "flightMenu")
    holder.setRoute("flightMenu")
  openRestartBriefing(holder, apply)
}

eventbus_subscribe("gui_start_briefing_restart", gui_start_briefing_restart)

function enterFlightMenu() {
  menuState.buttonsCfg = flightMenuButtonTypes.types.filter(@(btn) btn.isAvailableInMission())
  menuState.isMissionFailed = get_mission_status() == MISSION_STATUS_FAIL
  setFlightMenuDefaultButton(menuState.isMissionFailed ? "btn_restart" : "btn_resume")
  menuState.usePause = !isGamePaused()
  if (!getIsInFlightMenu())
    setFlightMenuLastSelectedButton(null)

  if (!handlersManager.isFullReloadInProgress) {
    inFlightMenu(true)
    if (menuState.usePause)
      pauseGame(true)
  }

  setFlightMenuButtons(menuState.buttonsCfg.map(function(btn) {
    if (!btn.isVisible())
      throw null
    let { buttonId, labelText, brBefore, brAfter } = btn
    let text = btn.getUpdatedLabelText()
    return { id = buttonId, text = text != "" ? text : locText(labelText), brBefore, brAfter }
  }))
}

function resumeFlightMenuRaw(owner) {
  if (menuState.isMissionFailed || menuState.isWaitForResume)
    return

  menuState.isWaitForResume = true
  defer(function() {
    menuState.isWaitForResume = false
    if (!owner?.isValid())
      return
    setFlightMenuLastSelectedButton(null)
    inFlightMenu(false) 
    if (menuState.usePause)
      pauseGame(false)
  })
}

function restartBriefing(owner) {
  if (!canRestart())
    return
  if ([ GM_CAMPAIGN, GM_SINGLE_MISSION, GM_DYNAMIC ].contains(get_game_mode()))
    owner.goForward(@() owner == handlersManager.getActiveBaseHandler() && battleHolderRoute.get() == "flightMenu"
      ? gui_start_briefing_restart() : null)
  else
    restartCurrentMission()
}

function onRestart(owner) {
  if (!canRestart())
    return
  if (is_offline_version())
    return restart_mission()

  if (menuState.isMissionFailed)
    restartBriefing(owner)
  else if (get_mission_status() == MISSION_STATUS_RUNNING) {
    owner.msgBox("question_restart_mission", loc("flightmenu/questionRestartMission"),
    [
      ["yes", @() restartBriefing(owner)],
      ["no"]
    ], "no", { cancel_fn = @() null })
  }
  else if (is_replay_playing())
    restart_replay()
  else
    restartCurrentMission()
}

function quitToDebriefing(owner) {
  disableOrders()
  quit_to_debriefing()
  interrupt_multiplayer(true)
  HudBattleLog.reset()
  resumeFlightMenuRaw(owner)
}

function sendDisconnectMessage(owner) {
  broadcastEvent("PlayerQuitMission")
  if (is_multiplayer()) {
    leave_mp_session()
    resumeFlightMenuRaw(owner)
  }
  else
    quitToDebriefing(owner)
}

function onQuitMission(owner) {
  if (is_offline_version() && !ludeo?.is_running())
    return restart_mission()

  if (is_replay_playing()) {
    quitToDebriefing(owner)
  }
  else if (get_mission_status() == MISSION_STATUS_RUNNING) {
    local text = ""
    if (is_mplayer_host())
      text = loc("flightmenu/questionQuitMissionHost")
    else if (get_game_mode() == GM_DOMINATION) {
      let misBlk = get_current_mission_info_cached()
      local unitsData = getCurMissionRules().getAvailableToSpawnUnitsData()
      if (isMissionExtr())
        unitsData = unitsData.filter(@(ud) ud.unit.name not in misBlk?.editSlotbar[ud.unit.shopCountry])

      let unitsTexts = unitsData.map(function(ud) {
        local res = colorize("userlogColoredText", getUnitName(ud.unit))
        if (ud.comment.len())
          res = "".concat(res, loc("ui/parentheses/space", { text = ud.comment }))
        return res
      })
      if (unitsTexts.len())
        text = "".concat(loc("flightmenu/haveAvailableCrews"), "\n", ", ".join(unitsTexts, true), "\n\n")

      text = "".concat(text, (misBlk?.gt_use_wp && misBlk?.gt_use_xp)
        ? loc("flightmenu/questionQuitMissionInProgress")
        : loc("flightmenu/questionQuitMission"))
    }
    else
      text = loc("flightmenu/questionQuitMission")
    owner.msgBox("question_quit_mission", text,
    [
      ["yes", @() sendDisconnectMessage(owner)],
      ["no"]
    ], "no", { cancel_fn = @() null })
  }
  else if (menuState.isMissionFailed) {
    let text = loc("flightmenu/questionQuitMission")
    owner.msgBox("question_quit_mission", text,
    [
      ["yes", function() {
        quit_to_debriefing()
        interrupt_multiplayer(true)
        inFlightMenu(false)
        if (menuState.usePause)
          pauseGame(false)
      }],
      ["no"]
    ], "yes", { cancel_fn = @() null })
  }
  else {
    quit_mission_after_complete()
    resumeFlightMenuRaw(owner)
  }
}

function doBailout(owner) {
  if (canBailout())
    doPlayerBailout()

  resumeFlightMenuRaw(owner)
}

function onBailout(owner) {
  if (canBailout()) {
    owner.msgBox("question_bailout", getPlayerCurUnit()?.unitType.getBailoutQuestionText() ?? "",
      [
        ["yes", @() doBailout(owner)],
        ["no"]
      ], "no", { cancel_fn = @() null })
  }
  else
    resumeFlightMenuRaw(owner)
}

function onFreecam(owner) {
  resumeFlightMenuRaw(owner)
  toggle_freecam?()
}


let buttonActions = freeze({
  onResume = resumeFlightMenuRaw
  onOptions = @(_) openFlightMenuOptionsWnd()
  onControls = @(_) gui_start_controls()
  onStats = @(_) guiStartMPStatScreen()
  onControlsHelp = @(_) gui_modal_help(HELP_CONTENT_SET.MISSION)
  onRestart
  onBailout
  onQuitMission
  onFreecam
})

function onFlightMenuButton(owner, id) {
  let btn = menuState.buttonsCfg.findvalue(@(b) b.buttonId == id)
  if (btn != null)
    buttonActions[btn.onClickFuncName](owner)
}

return freeze({
  enterFlightMenu
  resumeFlightMenuRaw
  onFlightMenuButton
})
