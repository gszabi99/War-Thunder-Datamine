import "%scripts/time.nut" as time
import "%scripts/global/updateExtWatched.nut" as updateExtWatched
import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/statistics/mpStatisticsUtil.nut" import get_in_battle_time_to_kick_show_timer, get_in_battle_time_to_kick_show_alert, getMpKickCountdown
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "%scripts/replays/spectator.nut" import Spectator
from "%scripts/hud/startHud.nut" import isHudLoadedForCurrentMission
from "%scripts/hud/hitCameraSettings.nut" import updateHitCameraSettings
from "%scripts/hud/hudUnitType.nut" import hudTypeByHudUnitType, HUD_UNIT_TYPE
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/options/optionsExtNames.nut" import USEROPT_TACTICAL_MAP_SIZE, USEROPT_HUD_VISIBLE_KILLLOG, USEROPT_HUD_VISIBLE_CHAT_PLACE, USEROPT_HUD_VISIBLE_ORDERS, OPTIONS_MODE_GAMEPLAY
from "%scripts/hud/maybeOfferControlsHelp.nut" import maybeOfferControlsHelp
from "%scripts/hud/unitHudController.nut" import getCurrentHud, getHostedHudController, setCurrentHud
from "%scripts/hud/hudAir.nut" import HudAir
from "%scripts/hud/hudTank.nut" import HudTank
from "%scripts/hud/hudShip.nut" import HudShip
from "%scripts/hud/hudHeli.nut" import HudHeli
from "%scripts/hud/hudInfantry.nut" import HudInfantry
from "%scripts/hud/hudInfantryDrone.nut" import HudInfantryDrone
from "%scripts/hud/hudCutscene.nut" import HudCutscene
from "%scripts/hud/hudFreeCam.nut" import HudFreeCam
from "%scripts/chat/mpChatState.nut" import initMpChatStates
from "%scripts/user/matchingFeature.nut" import hasBattleChatModeAll, hasBattleChatModeTeam, hasBattleChatModeSquad
from "%scripts/hud/hudState.nut" import isInKillerCamera, updateHudStatesSubscribes
from "%scripts/streaks.nut" import clearStreaks, onUpdateStreaks
from "%scripts/options/options.nut" import get_gui_option_in_mode
from "%scripts/options/optionsExt.nut" import get_option
from "%scripts/controls/controlsUtils.nut" import getUnmappedControlsForCurrentMission
from "%scripts/matchingRooms/sessionLobbyMembersInfo.nut" import isPlayerDedicatedSpectator
from "%scripts/hud/hudHintsManager.nut" import hudHintsManagerInit, hudHintsManagerReinit
from "%scripts/hud/hudDisplayTimers.nut" import hudDisplayTimersDeinit
from "%scripts/options/initOptions.nut" import initOptions
from "%scripts/missions/missionsUtils.nut" import getLevelMapBackgroundColors
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, subscribe_handler, addListenersWithoutEnv
from "%appGlobals/hud/hudState.nut" import isAAComplexMenuActive
from "%appGlobals/hud/hudMessageStacks.nut" import killFeed
from "%appGlobals/hud/hudHintsState.nut" import isLowQualityModelWarning, hasIconedHints, hasShipObstacle
from "%appGlobals/hud/hudRootWarningsState.nut" import unmappedControlsWarning, timeToKickAlert
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapColumn, hudMapSize, hudMapBgColor
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "blkGetters" import get_current_mission_info_cached
from "controls" import isXInputDevice
from "dagor.time" import get_time_msec
from "dagor.workcycle" import setInterval
from "string" import format
from "eventbus" import eventbus_send, eventbus_subscribe
from "hudState" import isProgressVisible, getHudUnitType, hud_is_in_cutscene, is_hud_visible
from "hudActionBar" import getActionBarItems, getActionBarUnitName
from "replays" import is_replay_playing
from "mission" import is_benchmark_game_mode, get_game_mode, get_game_type
from "%globalScripts/gameTypeConsts.nut" import GT_RACE
from "guiMission" import get_current_mission_desc
from "debug.config" import was_screenshot_applied_to_config
from "%scripts/dagui_natives.nut" import is_tank_damage_indicator_visible, is_freecam_enabled, is_hero_highquality, set_option_hud_screen_safe_area, is_cursor_visible_in_gui, set_hud_width_limit, is_unlocked
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/hud/hudConsts.nut" import HUD_VIS_PART, HUD_TYPE
from "%scripts/utils_sa.nut" import is_multiplayer
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/missions/fleetTrainingMission.nut" import fleetTrainingMissionMap

let { initTutorialElements, updateTutorialAnchors } = require("%scripts/hud/hudTutorialElements.nut")
let { g_hud_live_stats } = require("%scripts/hud/hudLiveStats.nut")
let { HudBattleLog } = require("%scripts/hud/hudBattleLog.nut")
let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")
let { g_hud_message_stack } = require("%scripts/hud/hudMessageStack.nut")
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let safeAreaHud = require("%scripts/options/safeAreaHud.nut")
let { HudExpo } = require("%scripts/hud/hudExpo.nut")
let { isExpoActive } = require("%scripts/hud/hudExpoHelpers.nut")
let { g_mp_chat_mode } = require("%scripts/chat/mpChatMode.nut")

dagui_propid_add_name_id("fontSize")
const UNMAPPED_CONTROLS_WARNING_TIME_WINK = 3.0
const HUD_UPDATE_SEC = 1.0

local lastHudUpdateMsec = get_time_msec()
let getUnmappedControlsWarningTime = @() get_game_mode() == GM_TRAINING ? 180000.0 : 30.0

let getMissionProgressHeight = @() isProgressVisible() ? to_pixels("@missionProgressHeight") : 0

let unitTypesWithMfmHint = {
  [HUD_UNIT_TYPE.AIRCRAFT] = true,
  [HUD_UNIT_TYPE.HELICOPTER] = true,
  [HUD_UNIT_TYPE.HUMAN_DRONE] = true,
  [HUD_UNIT_TYPE.HUMAN_DRONE_HELI] = true
}


local hudHandler = null
local curHudType = HUD_TYPE.NONE
local isSpectatorMode = false
local isXinput = false
local curHudVisMode = null
local isReinitDelayed = false
local sideBlockMaxWidth = null
local ucWarningActive = false
local ucWarningTimeShow = 0.0
local ucNoWinkTime = 0.0
local ucPrevList = []
let pendingWhenActive = {}

let isHudValid = @() hudHandler?.isValid() ?? false
let getHudHandler = @() handlersManager.isHandlerValid(hudHandler, true) ? hudHandler : null



let pushMpChatHint = @() updateExtWatched({ mpChatHint = g_mp_chat_mode.getChatHint() })
let mpChatHintListener = { onEventSquadStatusChanged = @(_p) pushMpChatHint() }
subscribe_handler(mpChatHintListener)
foreach (w in [hasBattleChatModeAll, hasBattleChatModeTeam, hasBattleChatModeSquad])
  w.subscribe(@(_) pushMpChatHint())

let getCurActionBar = @() getCurrentHud()?.actionBar

eventbus_subscribe("collapseActionBar", @(_) getCurActionBar()?.collapse())
eventbus_subscribe("getActionBarState", function(_) {
  let actionBar = getCurActionBar()
  if (actionBar != null)
    eventbus_send("setActionBarState", actionBar.getState())
})

eventbus_subscribe("preload_ingame_scenes", function preload_ingame_scenes(...) {
  if (!isHudLoadedForCurrentMission()) {
    handlersManager.clearScene()
    handlersManager.loadHandler(get_gui_handler("BattleBase"))
  }
  initMpChatStates()
})

eventbus_subscribe("on_multifunc_menu_request", function hideMfmHintOnMenuOpen(_d) {
  if (getHudUnitType() in unitTypesWithMfmHint)
    g_hud_event_manager.onHudEvent("hint:suggest_mfm:hide")
})

function doWhenHudActiveOnce(id, action) {
  if (id in pendingWhenActive)
    return
  pendingWhenActive[id] <- true
  hudHandler.doWhenActive(function() {
    pendingWhenActive.$rawdelete(id)
    action()
  })
}

function updateHudControlsMask() {
  local mask = isSpectatorMode
    ? CtrlsInGui.CTRL_ALLOW_MP_STATISTICS | CtrlsInGui.CTRL_ALLOW_MP_CHAT
      | CtrlsInGui.CTRL_ALLOW_FLIGHT_MENU | CtrlsInGui.CTRL_ALLOW_SPECTATOR
      | CtrlsInGui.CTRL_ALLOW_TACTICAL_MAP
    : CtrlsInGui.CTRL_ALLOW_FULL

  if (showConsoleButtons.get() && is_cursor_visible_in_gui())
    mask = mask & ~CtrlsInGui.CTRL_ALLOW_VEHICLE_XINPUT

  hudHandler.switchControlsAllowMask(mask)
}

function updateHudMapSize() {
  let option = get_option(USEROPT_TACTICAL_MAP_SIZE)
  let value = (option && option.value != null) ? option.value : 0
  let vMax   = (option?.max ?? 0) != 0 ? option.max : 2
  let isSmall = hudMapColumn.get()?.map == "left"
  let size = to_pixels(format("%.3f*%s", 1.0 + 0.333 * value / vMax, isSmall ? "@sizeTacticalMapSmall" : "@sizeTacticalMap"))
  hudMapSize.set(isSmall || sideBlockMaxWidth == null ? size : min(size, sideBlockMaxWidth))
}

function updateObjectsSize(params = null) {
  let actionBarItemsAmount = params?.actionBarItemsAmount ?? getActionBarItems().len()
  if (actionBarItemsAmount) {
    let actionBarSize = to_pixels("1@hudActionBarItemSize")
    let actionBarOffset = to_pixels("1@hudActionBarItemOffset")
    let screenWidth = to_pixels("sw")
    let borderWidth = to_pixels("1@bwHud")
    let actionBarWidth = actionBarItemsAmount * actionBarSize + (actionBarItemsAmount + 1) * actionBarOffset

    sideBlockMaxWidth = (screenWidth - actionBarWidth) / 2 - borderWidth - to_pixels("1@blockInterval")
  }
  else
    sideBlockMaxWidth = null

  updateHudMapSize()
}

let updateMissionProgressPlace = @() eventbus_send("updateMissionProgressHeight", getMissionProgressHeight())

function updateHudVisMode(forceUpdate = false) {
  let visMode = g_hud_vis_mode.getCurMode()
  if (!forceUpdate && visMode == curHudVisMode)
    return
  curHudVisMode = visMode

  getHostedHudController()?.updateTacticalMapVisibility()

  if (!get_gui_option_in_mode(USEROPT_HUD_VISIBLE_KILLLOG, OPTIONS_MODE_GAMEPLAY, true))
    killFeed.clear()

  let isDmgPanelVisible = !isInKillerCamera.get()
    && visMode.isPartVisible(HUD_VIS_PART.DMG_PANEL)
    && is_tank_damage_indicator_visible()

  updateExtWatched({
    isChatPlaceVisible = get_gui_option_in_mode(USEROPT_HUD_VISIBLE_CHAT_PLACE, OPTIONS_MODE_GAMEPLAY, true)
    isOrderStatusVisible = get_gui_option_in_mode(USEROPT_HUD_VISIBLE_ORDERS, OPTIONS_MODE_GAMEPLAY, true)
    isDmgPanelVisible
    isKillCameraPartVisible = visMode.isPartVisible(HUD_VIS_PART.KILLCAMERA)
  })

  handlersManager.updateWidgets()
}

let updateHudVisModeForce = @() updateHudVisMode(true)
let updateHudVisModeWhenActive = @() doWhenHudActiveOnce("visMode", updateHudVisModeForce)

function unmappedControlsUpdate(dt = 0.0) {
  if (!ucWarningActive)
    return

  let winkingOld = ucWarningTimeShow > ucNoWinkTime
  ucWarningTimeShow -= dt
  let winkingNew = ucWarningTimeShow > ucNoWinkTime

  if (ucWarningTimeShow <= 0) {
    unmappedControlsWarning.set(null)
    ucWarningActive = false
  }
  else if (winkingOld != winkingNew)
    unmappedControlsWarning.set(unmappedControlsWarning.get()?.__merge({ isWinking = false }))
}

function unmappedControlsCheck() {
  if (isSpectatorMode || !is_hud_visible())
    return

  let unmapped = getUnmappedControlsForCurrentMission()

  if (!unmapped.len()) {
    if (ucWarningActive) {
      ucPrevList = unmapped
      ucWarningTimeShow = 0.0
      unmappedControlsUpdate()
    }
    return
  }

  if (u.isEqual(unmapped, ucPrevList))
    return

  let unmappedLocalized = unmapped.map(@(v) loc(v))
  let text = "".concat(loc("controls/warningUnmapped"), loc("ui/colon"), "\n",
    loc("ui/comma").join(unmappedLocalized, true))
  unmappedControlsWarning.set({ text, isWinking = true })

  ucWarningTimeShow = getUnmappedControlsWarningTime()
  ucNoWinkTime = ucWarningTimeShow - UNMAPPED_CONTROLS_WARNING_TIME_WINK
  ucPrevList = unmapped
  ucWarningActive = true
  unmappedControlsUpdate()
}

function warnLowQualityModelCheck() {
  if (!is_hud_visible())
    return
  isLowQualityModelWarning.set(!isSpectatorMode && !is_hero_highquality() && !g_hud_live_stats.isVisible())
}

function updateAFKTimeKickText(sec) {
  if (hudHandler.scene.getModalCounter() != 0)
    return

  let afkTimeToKick = getMpKickCountdown()
  let showAlertText = get_in_battle_time_to_kick_show_alert() >= afkTimeToKick
  let showTimerText = get_in_battle_time_to_kick_show_timer() >= afkTimeToKick
  let showMessage = afkTimeToKick >= 0 && (showTimerText || showAlertText)
  if (!showMessage) {
    timeToKickAlert.set(null)
    return
  }

  let text = !showAlertText ? loc("inBattle/timeToKickAlert")
    : afkTimeToKick > 0 ? loc("inBattle/timeToKick", { timeToKick = time.secondsToString(afkTimeToKick, true, true) })
    : ""
  let alert = { text, isAlert = showAlertText }
  if (!u.isEqual(alert, timeToKickAlert.get()))
    timeToKickAlert.set(alert)
  if (!showAlertText)
    return

  let curTime = get_time_msec()
  let prevSeconds = ((curTime - 1000 * sec) / 1000).tointeger()
  let currSeconds = (curTime / 1000).tointeger()
  if (currSeconds != prevSeconds)
    hudHandler.guiScene.playSound("kick_alert")
}

function onHudUpdate(dt = 0.0) {
  onUpdateStreaks(dt)
  unmappedControlsUpdate(dt)
  updateAFKTimeKickText(dt)
}

function calcHudType() {
  if (hud_is_in_cutscene())
    return HUD_TYPE.CUTSCENE
  if (isSpectatorMode)
    return HUD_TYPE.SPECTATOR
  if (is_benchmark_game_mode() && !get_current_mission_info_cached()?.forceHudInBenchmark)
    return HUD_TYPE.BENCHMARK
  if (is_freecam_enabled())
    return HUD_TYPE.FREECAM
  
  if (getActionBarUnitName() == "dummy_plane")
    return HUD_TYPE.NONE
  if (isExpoActive())
    return HUD_TYPE.EXPO
  return hudTypeByHudUnitType?[getHudUnitType()] ?? HUD_TYPE.NONE
}

function switchHud(newHudType) {
  if (getHudHandler() == null)
    return false

  if (newHudType == curHudType) {
    let xinput = isXInputDevice()
    if (isXinput == xinput)
      return false
    isXinput = xinput
  }

  getHostedHudController()?.onDestroy()
  hudDisplayTimersDeinit()
  hudMapColumn.set(null)

  local currentHud = null
  if (newHudType == HUD_TYPE.CUTSCENE)
    currentHud = HudCutscene()
  else if (newHudType == HUD_TYPE.SPECTATOR)
    currentHud = Spectator()
  else if (newHudType == HUD_TYPE.AIR)
    currentHud = HudAir()
  else if (newHudType == HUD_TYPE.HUMAN_DRONE || newHudType == HUD_TYPE.HUMAN_DRONE_HELI)
    currentHud = HudInfantryDrone()
  else if (newHudType == HUD_TYPE.TANK)
    currentHud = HudTank()
  else if (newHudType == HUD_TYPE.SHIP)
    currentHud = HudShip()
  else if (newHudType == HUD_TYPE.HELICOPTER)
    currentHud = HudHeli()
  else if (newHudType == HUD_TYPE.EXPO)
    currentHud = HudExpo()
  else if (newHudType == HUD_TYPE.HUMAN)
    currentHud = HudInfantry()
  else if (newHudType == HUD_TYPE.FREECAM && !was_screenshot_applied_to_config())
    currentHud = HudFreeCam()
  setCurrentHud(currentHud)

  let layoutType = currentHud?.layoutType
  updateExtWatched({ hudLayout = layoutType == null ? null
    : { type = layoutType, isRace = (get_game_type() & GT_RACE) != 0 } })

  hasShipObstacle.set(newHudType == HUD_TYPE.SHIP)
  hasIconedHints.set(newHudType == HUD_TYPE.TANK)

  curHudType = newHudType

  updateHudVisModeForce()
  updateHitCameraSettings()
  eventbus_send("hudTypeSwitched", {})
  updateObjectsSize()
  updateMissionProgressPlace()

  broadcastEvent("HudTypeSwitched", newHudType)
  maybeOfferControlsHelp()
  return true
}

function reinitHud(params = {}) {
  
  isReinitDelayed = !hudHandler.scene.isVisible() || battleHolderRoute.get() != "hud"
  if (isReinitDelayed)
    return

  isSpectatorMode = params?.spectatorMode ?? isSpectatorMode
  if (!switchHud(calcHudType())) {
    let currentHud = getHostedHudController()
    if (currentHud && ("reinitScreen" in currentHud))
      currentHud.reinitScreen()
    updateHitCameraSettings()
  }
  g_hud_message_stack.reinit()
  g_hud_live_stats.reinit()
  hudHintsManagerReinit(hudHandler)
  updateTutorialAnchors()

  unmappedControlsCheck()
  warnLowQualityModelCheck()
  updateHudVisMode()
  onHudUpdate()
}

function reqFirstBattleUnlock(gameMode, missionBlk) {
  if (is_unlocked(UNLOCKABLE_ACHIEVEMENT, "first_battle_offline"))
    return
  
  
  if (gameMode != GM_DOMINATION) {
    let missionName = missionBlk?.name
    let isFleetTrainingMission = fleetTrainingMissionMap.values()
      .findindex(@(names) names.contains(missionName)) != null
    if (!isFleetTrainingMission)
      return
  }
  reqUnlockByClient("first_battle_offline")
}

function initHud(handler) {
  hudHandler = handler
  setCurrentHud(null)
  curHudType = HUD_TYPE.NONE
  curHudVisMode = null
  isReinitDelayed = false
  sideBlockMaxWidth = null
  ucWarningActive = false
  ucPrevList = []
  pendingWhenActive.clear()

  
  lastHudUpdateMsec = get_time_msec()
  initOptions()
  g_hud_event_manager.reset()

  updateHudStatesSubscribes()
  clearStreaks()
  g_hud_event_manager.subscribe(["ReinitHud", "Cutscene"], @(_eventData) reinitHud(), handler)
  g_hud_event_manager.subscribe("LiveStatsVisibilityToggled", @(_ed) warnLowQualityModelCheck(), handler)
  g_hud_event_manager.subscribe("LocalPlayerAlive", function tryShowMfmHint(_eventData) {
    if (getHudUnitType() in unitTypesWithMfmHint)
      g_hud_event_manager.onHudEvent("hint:suggest_mfm:show")
  })

  set_hud_width_limit(safeAreaHud.getSafearea()[0])
  set_option_hud_screen_safe_area(safeAreaHud.getValue())

  isXinput = isXInputDevice()
  let isDedicatedSpectator = isPlayerDedicatedSpectator()
  isSpectatorMode = isDedicatedSpectator || is_replay_playing()
  updateExtWatched({ isSpectatorMode, isDedicatedSpectator })
  pushMpChatHint()
  unmappedControlsWarning.set(null)
  timeToKickAlert.set(null)
  unmappedControlsCheck()
  warnLowQualityModelCheck()
  switchHud(calcHudType())

  HudBattleLog.init()
  g_hud_message_stack.init()
  g_hud_message_stack.clearMessageStacks()
  g_hud_live_stats.init(!isSpectatorMode && is_multiplayer())
  hudHintsManagerInit(handler)

  let misBlk = DataBlock()
  get_current_mission_desc(misBlk)
  initTutorialElements(misBlk)

  updateHudControlsMask()
  let { customMapBackColor } = getLevelMapBackgroundColors(misBlk?.level ?? "")
  hudMapBgColor.set(customMapBackColor == "" ? null : customMapBackColor)
  reqFirstBattleUnlock(get_game_mode(), misBlk)
}

function showCurrentHud(show, needApplyPending) {
  let currentHud = getHostedHudController()
  if (currentHud && ("onShowHud" in currentHud))
    currentHud.onShowHud(show, needApplyPending)
}

function reinitDelayedHud() {
  if (isReinitDelayed)
    reinitHud()
}


function destroyHud(handler) {
  if (handler != hudHandler)
    return
  getHostedHudController()?.onDestroy()
  setCurrentHud(null)
  isReinitDelayed = false
  hudHandler = null
}

addListenersWithoutEnv({
  function ChangedCursorVisibility(_) {
    if (isHudValid() && showConsoleButtons.get())
      updateHudControlsMask()
  }
  HudActionbarInited = @(params) isHudValid() ? updateObjectsSize(params) : null
  ChangedPartHudVisible = @(_) isHudValid() ? updateHudVisModeWhenActive() : null
  function HudIndicatorChangedSize(params) {
    if (isHudValid() && params?.option == USEROPT_TACTICAL_MAP_SIZE)
      updateHudMapSize()
  }
})

function updateActiveHud() {
  let now = get_time_msec()
  let dt = 0.001 * (now - lastHudUpdateMsec)
  lastHudUpdateMsec = now
  if (getHudHandler() != null)
    onHudUpdate(dt)
}
setInterval(HUD_UPDATE_SEC, updateActiveHud)

let updateActiveHudVisMode = @(_) getHudHandler() != null ? updateHudVisModeWhenActive() : null
isInKillerCamera.subscribe(updateActiveHudVisMode)
isAAComplexMenuActive.subscribe(updateActiveHudVisMode)

eventbus_subscribe("hudProgress:visibilityChanged", function(_) {
  if (getHudHandler() != null)
    doWhenHudActiveOnce("missionProgress", updateMissionProgressPlace)
})

return freeze({
  initHud
  reinitHud
  destroyHud
  showCurrentHud
  reinitDelayedHud
  getHudHandler
  getHudType = @() getHudHandler() != null ? curHudType : HUD_TYPE.NONE
  switchHud
})
