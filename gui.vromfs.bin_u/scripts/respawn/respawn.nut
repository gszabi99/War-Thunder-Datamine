from "dagor.workcycle" import defer, deferOnce, setInterval, clearTimer
import "%scripts/time.nut" as time
import "%scripts/customization/contentPreset.nut" as contentPreset
import "%scripts/hud/hudActionBarInfo.nut" as actionBarInfo
import "%scripts/global/updateExtWatched.nut" as updateExtWatched
import "%sqStdLibs/helpers/u.nut" as u
import "statsd" as statsd
import "DataBlock" as DataBlock
import "%sqstd/math.nut" as stdMath
import "%sqstd/ecs.nut" as ecs
from "%scripts/events/eventsManager.nut" import events
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler, is_gui_handler_instance
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/battle/battleHolderRoutes.nut" import registerBattleHolderRoute
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%scripts/hud/hudVisibility.nut" import needShowHud
from "%scripts/wndLib/skipableMsgBox.nut" import SkipableMsgBox
from "%scripts/weaponry/weaponWarningHandler.nut" import WeaponWarningHandler
from "%scripts/statistics/mpStatistics.nut" import MPStatistics
from "%scripts/money.nut" import Cost
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/weaponry/weaponryDescription.nut" import getWeaponNameText
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, setLastWeapon, isWeaponEnabled, isWeaponVisible, getOverrideBullets, getWeaponByName, isWeaponAllowedByGameModeRestrictions, getWeaponBlockedByGameModeText, getItemMrankReqAddMrank, isMrankAddLocked
from "%scripts/unit/unitMrankSelectionState.nut" import getUnitSelectedBattleRating
from "%scripts/weaponry/bulletsInfo.nut" import getModificationName, getUnitLastBullets, getBeltlessGunsWeapNames
from "%scripts/weaponry/ammoInfo.nut" import AMMO, getAmmoAmount, getAmmoMaxAmountInSession, getAmmoAmountData
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName
from "%appGlobals/controls/mousePointerInitialPos.nut" import canSetMousePointerInitialPos
from "%scripts/slotbar/slotbarOverride.nut" import getEventSlotbarHint, getOverridedSlotbarSkins
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/slotbar/playerCurUnit.nut" import showedUnit
from "%appGlobals/clientState/touchScreen.nut" import useTouchscreen
from "%scripts/statistics/mpStatisticsUtil.nut" import guiStartMPStatScreenFromGame, getCurMpTitle, guiStartMPStatScreen,
  get_time_to_kick_show_alert, getMpKickCountdown
from "%scripts/statistics/mplayersList.nut" import getMplayersList
from "%scripts/customization/skins.nut" import setCurSkinToHangar, getRealSkin, getSkinsOption
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/unlocks/personalTasks.nut" import openPersonalTasks
from "%scripts/options/optionsExt.nut" import set_option, get_option
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/options/optionsExtNames.nut" import USEROPT_SKIP_WEAPON_WARNING, USEROPT_FUEL_AMOUNT_CUSTOM, USEROPT_HOLD_BUTTON_FOR_TACTICAL_MAP, USEROPT_LOAD_FUEL_AMOUNT, USEROPT_RADAR_SCAN_PATTERN_SELECTED_UNIT_SELECT, USEROPT_IGNORE_BAD_WEATHER, USEROPT_RADAR_SCAN_RANGE_SELECTED_UNIT_SELECT
  , USEROPT_SAVE_AIRCRAFT_SPAWN, USEROPT_SHOW_HUD_MAP_TOOLTIP, OPTIONS_MODE_GAMEPLAY
from "%appGlobals/clientState/localProfile.nut" import loadLocalUnitSettings, getRandUnitOptPath
from "%scripts/clientState/localProfile.nut" import loadLocalByScreenSize, saveLocalByScreenSize
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/contacts/contactsHandlerState.nut" import getContactsHandler
from "%scripts/respawn/respawnState.nut" import isCrewAvailableInSession, isSpareAircraftInSlot, isRespawnWithUniversalSpare, getWasReadySlotsMask, getDisabledSlotsMask, needToShowBadWeatherWarning, hasAirfieldRespawn
  , hasDailyFreeSpares, canUseOnlyDailyFreeSpares
from "%scripts/items/itemsManagerModule.nut" import getUniversalSparesForUnit
from "%scripts/slotbar/slotbarState.nut" import isUnitUnlockedInSlotbar
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/respawn/respawnSpareChoice.nut" import getRespawnSpares, mkSpareChoiceView, confirmSpare, setSpareConfirmSkipped
from "%scripts/items/usedItemsInBattle.nut" import markUsedItemCount
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView
from "%scripts/flightMenu/flightMenu.nut" import gui_start_flight_menu
from "%scripts/hud/startHud.nut" import quitMission
from "%scripts/dargWindowWidgets.nut" import mkMpScoreWidget
from "%scripts/items/orders.nut" import collectOrdersToActivate, showActivateOrderButton, orderCanBeActivated, getActivateButtonLabel
from "%scripts/popups/popups.nut" import addPopup, registerDargPopupAnchor, unregisterDargPopupAnchor, updateDargPopups,
  refreshDargPopupAnchor
from "%scripts/crew/crew.nut" import getCrewUnit, getCrew
from "%scripts/respawn/additionalUnits.nut" import createAdditionalUnitsViewData, updateUnitSelection, isLockedUnit, setUnitUsed
from "%scripts/slotbar/crewsList.nut" import getCrewsList, getCrewsListByCountry
from "%scripts/slotbar/hasAvailableSlots.nut" import hasAvailableSlots
from "%scripts/chat/mpChat.nut" import getWindowChatFields, showPlayerRClickMenu, switchChatMode
from "%appGlobals/chat/windowChatState.nut" import setWindowChatFields, CHAT_TAB
from "%scripts/weaponry/unitForWeapons.nut" import unitNameForWeapons
from "%scripts/missions/missionType.nut" import isGroundAndAirMission, isShipBattle
from "%scripts/streaks.nut" import clearStreaks
from "%scripts/misObjectives/objectiveViews.nut" import getObjectiveViews
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/assistantMapQr.nut" import guiStartAssistantMapQrWindow, isAssistantMapEnabled, isAssistantMapAvailable
from "%scripts/gameModes/gameModeManagerState.nut" import isGameModeWithSpendableWeapons
from "%scripts/missions/missionsUtils.nut" import isMissionWithBadWeatherConditions, getBadWeatherTooltipText, getLevelMapBackgroundColors, getMissionEnviromentText
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomEvent, getRoomUnitTypesMask, getNotAvailableUnitByBRText
from "%scripts/chat/chatUtils.nut" import addTagsForMpPlayers
from "%scripts/respawn/respawnDailyFreeSpare.nut" import DAILY_FREE_SPARE_UID
from "%scripts/customization/infantryCamouflageStorage.nut" import getReleasedLocationSkin, getLocationInfantrySkins, getTierByMrank
from "%scripts/customization/infantryCamouflageUtils.nut" import convertLevelNameToLocation
from "%scripts/options/initOptions.nut" import initOptions
from "%scripts/hud/hudUnitType.nut" import unitTypeByHudUnitType
from "%scripts/unit/unitStatus.nut" import isUnitRandomUnit
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/unit/unitInfoRoles.nut" import getUnitRole, getUnitRoleIcon
from "%scripts/respawn/mapMarkersFilter.nut" import getTacticalMapMarksFiltersView, applyTacticalMapMarksFilterChange, getTacticalMapMarksSelectedFilters
from "%scripts/respawn/aimMemPointsSelector.nut" import MapAimPointWeaponSelector
from "%scripts/options/options.nut" import get_gui_option_in_mode, set_gui_option_in_mode
from "%appGlobals/config/infantryCfg.nut" import speedGrades
from "%appGlobals/missions/missionScore.nut" import getAllowedNuclearYield
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, subscribe_handler, removeAllListenersByEnv
from "%appGlobals/ranks_common_shared.nut" import calcBattleRatingFromRank, reset_cur_mission_mode
from "eventbus" import eventbus_subscribe, eventbus_send
from "blkGetters" import get_game_params_blk, get_wpcost_blk
from "dagor.time" import get_time_msec
from "guiOptions" import get_gui_option
from "math" import ceil
from "string" import format
from "multiplayer" import is_has_multiplayer
from "mission" import get_current_mission_name, get_game_type, get_mplayer_by_id, get_local_mplayer, get_mp_local_team, get_mplayers_list
from "guiSpectator" import onSpectatorMode, switchSpectatorTarget, getSpectatorTargetId, getSpectatorTargetName, getSpectatorTargetTitle
from "guiMission" import quit_to_debriefing, get_mission_difficulty_int, get_unit_wp_to_respawn, get_mp_respawn_countdown, get_mission_status, get_current_mission_desc, is_allow_to_choose_hud_icon_preset
  , MISSION_STATUS_RUNNING
from "console" import register_command
from "guiTacticalMap" import setAllowMoveCenter, setForcedHudType, getCurHudType, setPointSettingMode, isPointSettingMode, resetPointOfInterest, isPointOfInterestSet
  , setHudIconsPreset, getHudIconsPresetsList, getCurHudIconsPreset, setTacticalMapIconsFilter
from "hudActionBar" import getActionBarUnitName
from "%scripts/respawn/tacticalMapHudTypeState.nut" import getCachedMapHudType, setCachedMapHudType, applyMapHudType
from "aimingMemPoints" import can_use_aiming_points, is_aiming_points_enabled
from "controls" import isXInputDevice
from "vehicleModel" import hasSightStabilization
from "%globalScripts/unlockConsts.nut" import *
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import is_crew_slot_was_ready_at_host, wp_get_cost2, set_aircraft_accepted_cb, race_finished_by_local_player, get_local_player_country, get_slot_delay, get_cur_warpoints
  , shop_get_spawn_score, get_slot_delay_by_slot, get_cur_rank_info, force_spectator_camera_rotation
from "%globalScripts/unitTypeConsts.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "guiRespawn" import fetchChangeAircraftOnStart, canRespawnCaNow, canRequestAircraftNow, setSelectedUnitInfo, getRespawnBaseTimeLeftById, getSquadmateRespawnBase, selectSquadmateRespawnBase
  , getBestSquadmateRespawnId, selectRespawnBase, highlightRespawnBase, highlightSquadmateRespawnBase, getRespawnBase, doRespawnPlayer, requestAircraftAndWeaponWithSpare
  , isRespawnScreen, getSpawnDelayTimesRecvTime, selectZoneRespawnBase, getZoneRespawnBase, highlightZoneRespawnBase, getFullRespawnBasesList, is_respawnbase_selectable
  , getSavedRespawnBaseForSlot, getRespawnBaseZoneId, getSupplyPointAt, getRespawnBaseIconAt, getMobileSpawnAt, setMapAvailableSpawns
from "gameplayBinding" import closeIngameGui, disableFlightMenu
from "%scripts/dagui_library.nut" import *
from "%globalScripts/hudNativeConsts.nut" import *
from "%globalScripts/changeAircraftErrConsts.nut" import *
from "%globalScripts/hangarMiscConsts.nut" import *
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "%scripts/items/itemsConsts.nut" import itemType
from "%scripts/respawn/respawnConsts.nut" import RespawnOptUpdBit
from "%scripts/respawn/respawnSlots.nut" import RespawnSlotbar
from "%scripts/respawn/respawnWeapons.nut" import RespawnWeapons
from "%scripts/weaponry/shipWeaponsTutor.nut" import checkShowShipWeaponsTutor
from "%scripts/respawn/respawnOptionControl.nut" import mkRespawnOptionControl
from "%scripts/dargScreenBridge.nut" import resolveColorTags, mkScreenTextObj, whenNoModals, isDargModalOverShell
from "%scripts/sqDagui/daguiUtil.nut" import removeTextareaTags
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen, respawnItems, setRespawnField, setRespawnItem, resetRespawnScreen, respawnMapBox
from "%appGlobals/respawn/respawnSlotbarState.nut" import setRespawnSlotbarFields
from "radarOptions" import set_option_radar_name, set_option_radar_scan_pattern_name
from "hudState" import getHudUnitType, show_hud
from "%scripts/utils_sa.nut" import get_mplayer_color
from "%sqstd/platform.nut" import isPC

const ROUTE = "respawn"
const HUD_TYPE_SHORTCUT = "ID_SWITCH_TACTICAL_MAP_TYPE"

let RespawnBase = require("%scripts/respawn/respawnBase.nut")
let { g_mis_loading_state } = require("%scripts/respawn/misLoadingState.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")
let respawnBases = require("%scripts/respawn/respawnBases.nut")
let respawnOptions = require("%scripts/respawn/respawnOptionsType.nut")
let gamepadIcons = require("%scripts/controls/gamepadIcons.nut")
let AdditionalUnits = require("%scripts/misCustomRules/ruleAdditionalUnits.nut")
let { g_mission_type } = require("%scripts/missions/missionType.nut")
let { MISSION_OBJECTIVE } = require("%scripts/missions/missionsUtilsModule.nut")


let currentSquadSpawnsDataQuery = ecs.SqQuery("currentSquadSpawnsDataQuery", {
  comps_ro=[["dynamic_respawn__playerId", ecs.TYPE_INT],
            ["dynamic_respawn__active", ecs.TYPE_BOOL],
            ["dynamic_respawn__blocked", ecs.TYPE_BOOL]]
})

let currentSquadSpawnModeQuery = ecs.SqQuery("currentSquadSpawnModeQuery", {
  comps_rq=[["squad_dynamic_respawn"]]
})

let localPlayerExtraSpawnsQuery = ecs.SqQuery("localPlayerExtraSpawnsQuery", {
  comps_ro=[["is_local", ecs.TYPE_BOOL],
            ["dynamic_respawn__extraSpawnPlayers", ecs.TYPE_INT_LIST]]
})

let zoneSpawnsDataComps = [["capture_zone__zoneId", ecs.TYPE_INT],
                           ["infantry_spawn__owningTeam", ecs.TYPE_INT],
                           ["capzone__hasEnemyInside", ecs.TYPE_BOOL],
                           ["infantry_spawn__available", ecs.TYPE_BOOL],
                           ["infantry_spawn__zoneName", ecs.TYPE_STRING],
                           ["dynamic_respawn__prevPositions", ecs.TYPE_POINT3_LIST]]

let currentZoneSpawnsDataQuery = ecs.SqQuery("currentZoneSpawnsDataQuery", {
  comps_ro=zoneSpawnsDataComps
  comps_no=["vehicle_spawn_proxy"]
})

let currentVehicleSpawnsDataQuery = ecs.SqQuery("currentVehicleSpawnsDataQuery", {
  comps_ro=zoneSpawnsDataComps
  comps_rq=["vehicle_spawn_proxy"]
})

let totalNuclearYieldCache = {}

function getTotalNuclearYield(unitName, weaponName) {
  let key = $"{unitName}#{weaponName}"
  if (key not in totalNuclearYieldCache)
    totalNuclearYieldCache[key] <- get_wpcost_blk()?[unitName].weapons[weaponName]?.totalNuclearYield ?? 0

  return totalNuclearYieldCache[key]
}

function getUnitWeightKey(unitName, weaponName) {
  return $"{unitName}#{weaponName}"
}

function isSelectedWeaponAllowedByGameModeRestrictions(unit) {
  return isWeaponAllowedByGameModeRestrictions(unit, getWeaponByName(unit, getLastWeapon(unit.name)))
}

function getHumanSpeed(weight) {
  local curSpeed = speedGrades[0].speed
  for (local i = 1; i < speedGrades.len(); i++) {
    if (weight >= speedGrades[i].weight)
      curSpeed = speedGrades[i].speed
    else
      return loc($"infantry/speed/{curSpeed}")
  }
  return loc($"infantry/speed/{curSpeed}")
}

function getZoomIconByUnitType(uType) {
  if (uType == HUD_TYPE_TANK)
    return "objective_tank.svg"
  if (uType == HUD_TYPE_INFANTRY)
    return "objective_human.svg"
  return "objective_fighter.svg"
}

function getCrewSlotReadyMask() {
  if (!g_mis_loading_state.isCrewsListReceived())
    return 0

  return getWasReadySlotsMask() & ~getDisabledSlotsMask()
}

function getCompoundedText(firstPart, secondPart, color) {
  return "".concat(firstPart, colorize(color, secondPart))
}

function getMouseRelativeCoordsInBox(box) {
  if (box == null)
    return null

  let { pos, size } = box
  let cursorPos = get_dagui_mouse_cursor_pos_RC()
  if (cursorPos[0] >= pos[0] && cursorPos[0] <= pos[0] + size[0] && cursorPos[1] >= pos[1] && cursorPos[1] <= pos[1] + size[1])
    return [
      1.0 * (cursorPos[0] - pos[0]) / size[0],
      1.0 * (cursorPos[1] - pos[1]) / size[1],
    ]

  return null
}

let mkTextFieldObj = @(fieldName) mkScreenTextObj(respawnScreen, setRespawnField, fieldName)

let navActions = freeze({
  btn_mpStat = @(h) h.onMpStatScreen(null)
  btn_spectator = @(h) h.onSpectator()
  btn_personal_tasks = @(h) h.onPersonalTasksOpen()
  btn_activateorder = @(h) h.onActivateOrder()
  btn_back = @(h) h.goBack()
  btn_QuitMission = @(h) h.onQuitMission(null)
  btn_spectator_prev = @(h) h.onSpectatorPrev(null)
  btn_spectator_next = @(h) h.onSpectatorNext(null)
  btn_spectator_hide_hud = @(h) h.onHideHUD(null)
})

let hardPersist = mkHardPersist("respawn.respawn")
let respawnWndState = hardPersist("respawnWndState", {
  lastCaAircraft = null
  needRaceFinishResults = false
  beforeFirstFlightInSession = false
  selectedUnitIdInCountry = null
  firstSessionUnits = {}
})
let usedPlanes = hardPersist("usedPlanes", {})

function onMissionStartedMp(_) {
  log("on_mission_started_mp - CLIENT")
  clearStreaks()
  respawnWndState.beforeFirstFlightInSession = true
  respawnWndState.selectedUnitIdInCountry = null
  reset_cur_mission_mode()
  broadcastEvent("MissionStarted")
}

eventbus_subscribe("on_mission_started_mp", onMissionStartedMp)

enum ESwitchSpectatorTarget {
  E_DO_NOTHING,
  E_NEXT,
  E_PREV
}

function onTacticalMapMarksFilterChange(objId, tName, value) {
  applyTacticalMapMarksFilterChange(objId, tName, value)
  setTacticalMapIconsFilter(getTacticalMapMarksSelectedFilters())
  setRespawnField("markerFilter", getTacticalMapMarksFiltersView())
}

local needSkipAvailableCrewToSelect = false

let RespawnController = class (BaseGuiHandlerWT) {
  holder = null
  isRouteActive = false
  mapTimerId = null
  updateTimerId = null
  updateTimeMsec = 0

  gameMode = 0
  gameType = 0
  isOnline = false
  isTeamplay = false
  isTeamsRandom = true
  isTeamsWithCountryFlags = false
  missionObjectives = MISSION_OBJECTIVE.NONE
  wasTimeLeft = -1000
  updateCooldown = 3
  checkRaceDataOnStart = true
  numberOfWinningPlaces = -1
  isApplyPressed = false
  isSpectate = false
  shouldBlurSceneBg = true
  wndControlsAllowMask = CtrlsInGui.CTRL_ALLOW_NONE
  aircraftCallbackPending = false

  initStatsMissionParams = MPStatistics.initStatsMissionParams
  updateTables = MPStatistics.updateTables
  refreshStats = @() this.updateRaceData()
  updateRaceData = MPStatistics.updateRaceData
  updateTimeToKick = MPStatistics.updateTimeToKick
  updateTimeToKickTimer = MPStatistics.updateTimeToKickTimer
  setInfo = MPStatistics.setInfo
  setGameEndStat = MPStatistics.setGameEndStat
  onActivateOrder = MPStatistics.onActivateOrder
  onOrderTimerUpdate = MPStatistics.onOrderTimerUpdate

  showButtons = true
  sessionWpBalance = 0

  slotDelayDataCached = {}
  lastRespawnBaseLockState = null

  
  needCheckSlotReady = true 
  slotReadyAtHostMask = 0
  slotsCostSum = 0 

  selectedUnitWeight = 0
  unitWeightByLoadout = {}

  isFirstInit = true
  isFirstUnitOptionsInSession = false
  weaponsSelector = null
  weaponsModel = null
  needCheckWeaponsTutor = true


  haveSlots = false
  haveSlotbar = false
  isGTCooperative = false
  canChangeAircraft = false
  stayOnRespScreen = false
  haveRespawnBases = false
  selectedSquadRepawnBaseAvailable = false
  canChooseRespawnBase = false
  respawnBasesList = []
  hasSquadRespawnBasesList = false
  curRespawnBase = null
  curSquadRespawnBase = null
  curZoneRespawnBase = null
  isNoRespawns = false
  isRespawn = false 
  needRefreshSlotbarOnReinit = false

  noRespText = ""
  applyText = ""
  selectBtnText = ""
  selectBtnState = null

  mapCursor = "normal"
  slotbarModel = null
  openDargModals = 0
  isChatInputOpen = false
  spareChoice = null

  lastRequestData = null
  lastSpawnUnitName = ""
  requestInProgress = false
  isSilentRequestPending = false

  readyForRespawn = true  
  doRespawnCalled = false
  respawnRecallTimer = -1.0
  autostartTimer = -1
  secondTimer = 0.0
  airCardUnit = null
  autostartTime = 0
  autostartShowTime = 0
  autostartShowInColorTime = 0

  isFriendlyUnitsExists = true
  spectator_switch_timer_max = 0.5
  spectator_switch_timer = 0
  spectator_switch_direction = ESwitchSpectatorTarget.E_DO_NOTHING
  lastSpectatorTargetName = ""

  bulletsDescr = array(BULLETS_SETS_QUANTITY, null)

  optionsFilled = null

  missionRules = null
  slotbarInited = false
  leftRespawns = -1
  customStateCrewAvailableMask = 0
  curSpawnScore = 0
  crewsSpawnScoreMask = 0 
  unitSpawnScoreNoWeaponsMul = null

  curSpawnRageTokens = 0
  crewsSpawnRageTokensMask = 0 

  
  timeToAutoSelectAircraft = 0.0
  timeToAutoStart = 0.0

  
  timeToAutoRespawn = 0.0

  prevUnitAutoChangeTimeMsec = -1
  prevAutoChangedUnit = null
  delayAfterAutoChangeUnitMsec = 1000

  universalSpareUidForRespawn = ""

  isInUpdateLoadFuelOptions = false

  ignoreBadWeather = false

  zoomUnitTypesOrder = []
  mplayerTable = null

  missionBlk = null
  missionTable = null

  overridedUnitSkins = null
  fullListBases = null
  aimMemPointsSelector = null
  popupAnchor = null

  constructor(holder) {
    BaseGuiHandlerWT.constructor.call(this, holder.guiScene)
    this.scene = holder.scene
    this.holder = holder.weakref()
    this.mapTimerId = $"respawnMap{holder.holderId}"
    this.updateTimerId = $"respawnUpdate{holder.holderId}"
    subscribe_handler(this)
  }

  isValid = @() this.holder?.isValid() ?? false
  isSceneActive = @() this.isRouteActive && this.holder?.isSceneActive()
  isSceneActiveNoModals = @() this.isRouteActive && this.holder?.isSceneActiveNoModals()
  msgBox = @(id, text, buttons, defBtn, options = {}) this.holder?.msgBox(id, text, buttons, defBtn, options)

  function initScreen() {
    if (this.isFirstInit) {
      resetRespawnScreen()
      
      setWindowChatFields({ tab = CHAT_TAB })
    }
    if (this.unitSpawnScoreNoWeaponsMul == null)
      this.unitSpawnScoreNoWeaponsMul = {}
    if (this.missionBlk == null) {
      let misBlk = DataBlock()
      get_current_mission_desc(misBlk)
      this.missionBlk = misBlk
    }

    setRespawnField("hudTypeHotkey", g_shortcut_type.getShortcutTypeByShortcutId(HUD_TYPE_SHORTCUT)
      .getGuiAccessKeys(HUD_TYPE_SHORTCUT).replace("J:Dpad.", "J:D."))

    let { customMapBackColor } = getLevelMapBackgroundColors(this.missionBlk?.level ?? "")
    setRespawnField("mapBgColor", customMapBackColor == "" ? null : customMapBackColor)

    this.ignoreBadWeather = get_option(USEROPT_IGNORE_BAD_WEATHER)?.value ?? false
    needToShowBadWeatherWarning.set(isMissionWithBadWeatherConditions(this.missionBlk))
    if (this.curRespawnBase != null && this.curSquadRespawnBase == null)
      selectRespawnBase(this.curRespawnBase.id)

    this.missionRules = getCurMissionRules()
    this.fullListBases = []
    if (this.missionRules.isSpawnDelayEnabled)
      this.updateFullListBases()
    this.checkFirstInit()

    disableFlightMenu(true)

    this.isApplyPressed = false
    this.doRespawnCalled = false
    this.isSilentRequestPending = false
    let wasIsRespawn = this.isRespawn
    this.isRespawn = isRespawnScreen()
    this.needRefreshSlotbarOnReinit = this.isRespawn || wasIsRespawn

    this.initStatsMissionParams()

    this.isFriendlyUnitsExists = this.isModeWithFriendlyUnits(this.gameType)

    this.updateCooldown = -1
    this.wasTimeLeft = -1000
    this.mplayerTable = get_local_mplayer() ?? {}
    this.missionTable = this.missionRules.missionParams
    this.overridedUnitSkins = getOverridedSlotbarSkins(this.missionTable)

    this.readyForRespawn = this.readyForRespawn && this.isRespawn
    this.recountStayOnRespScreen()

    this.updateSpawnScore(true)
    this.updateSpawnRageTokens(true)
    this.updateLeftRespawns()

    let blk = get_game_params_blk()
    this.autostartTime = blk.autostartTime;
    this.autostartShowTime = blk.autostartShowTime;
    this.autostartShowInColorTime = blk.autostartShowInColorTime;

    log($"stayOnRespScreen = {this.stayOnRespScreen}")

    let spectator = this.isSpectator()
    this.haveSlotbar = (this.gameType & (GT_VERSUS | GT_COOPERATIVE)) &&
                  (this.gameMode != GM_SINGLE_MISSION && this.gameMode != GM_DYNAMIC) &&
                  !spectator
    this.isGTCooperative = (this.gameType & GT_COOPERATIVE) != 0
    this.canChangeAircraft = this.haveSlotbar && !this.stayOnRespScreen && this.isRespawn

    if (fetchChangeAircraftOnStart() && !this.stayOnRespScreen && !spectator) {
      log("fetchChangeAircraftOnStart() true")
      this.isRespawn = true
      this.stayOnRespScreen = false
      this.canChangeAircraft = true
    }

    if (this.missionRules.isScoreRespawnEnabled)
      this.canChangeAircraft = this.canChangeAircraft && this.curSpawnScore >= this.missionRules.getMinimalRequiredSpawnScore()
    this.canChangeAircraft = this.canChangeAircraft && this.leftRespawns != 0

    this.setSpectatorMode(this.isRespawn && this.stayOnRespScreen && this.isFriendlyUnitsExists, true)
    this.createRespawnOptions()

    this.updateRespawnBasesStatus()
    this.initAircraftSelect()
    initOptions() 

    this.updateApplyText()
    this.updateButtons()
    addTagsForMpPlayers()

    setRespawnField("canTouchBack", useTouchscreen && !this.isRespawn)
    setRespawnField("isHoldMap", !this.isRespawn && (get_gui_option(USEROPT_HOLD_BUTTON_FOR_TACTICAL_MAP) ?? true))
    setRespawnField("hasGamercard", this.isRespawn)

    if (this.gameType & GT_RACE) {
      let finished = race_finished_by_local_player()
      if (finished && respawnWndState.needRaceFinishResults)
        defer((@() this.isSceneActive() ? guiStartMPStatScreenFromGame() : null).bindenv(this))
      respawnWndState.needRaceFinishResults = !finished
    }

    collectOrdersToActivate()

    this.updateControlsAllowMask()
    getContactsHandler()?.sceneShow(false)
    this.updateRespawnBases(true)

    let showAimingMemPointsHint = !this.isRespawn && !isXInputDevice() && is_aiming_points_enabled()
    setRespawnField("aimPointsHint", showAimingMemPointsHint ? { canEdit = can_use_aiming_points() } : null)

    if (this.aimMemPointsSelector == null)
      this.aimMemPointsSelector = MapAimPointWeaponSelector(Callback(@() this.isSceneActive(), this))
    this.updateMissionObjectives()
  }

  function setPointerOnKey(key) {
    if (canSetMousePointerInitialPos())
      setRespawnField("focusKey", { key, time = get_time_msec() })
  }

  function moveCursorToInitailPosition() {
    defer(function() {
      if (this?.isValid())
        this.setPointerOnKey("respawnMapView")
    }.bindenv(this))
  }

  function setMapCursor(cursor) {
    if (cursor == this.mapCursor)
      return
    this.mapCursor = cursor
    this.scene.findObject("darg_host").cursor = cursor
    
    this.guiScene.setCursor(cursor, false)
  }

  updateMissionObjectives = @() setRespawnField("objectives", getObjectiveViews())

  function setWeaponsModel(model) {
    this.weaponsModel = model
    this.showWeapons()
  }

  showWeapons = @() setRespawnField("weapons", this.isWeaponsSelectorShown() ? this.weaponsModel : null)

  
  function onWeaponBoxes(boxes) {
    let selector = this.weaponsSelector
    if (!this.needCheckWeaponsTutor || selector?.columnsConfig == null)
      return
    this.needCheckWeaponsTutor = false
    checkShowShipWeaponsTutor(selector.unit, selector.columnsConfig,
      @(steps) eventbus_send("respawn.showTutor", { steps = steps.map(@(s) { text = s.text, boxes = s.obj }) }),
      boxes.grid, @(id) boxes.cells?[id])
  }

  function isModeWithFriendlyUnits(gt = null) {
    if (gt == null)
      gt = get_game_type()
    return !!(gt & GT_RACE) || !(gt & (GT_FFA_DEATHMATCH | GT_FFA))
  }

  function recountStayOnRespScreen() { 
    let newHaveSlots = hasAvailableSlots()
    let newStayOnRespScreen = this.missionRules.isStayOnRespScreen() || !newHaveSlots
    if ((newHaveSlots == this.haveSlots) && (newStayOnRespScreen == this.stayOnRespScreen))
      return false

    this.haveSlots = newHaveSlots
    this.stayOnRespScreen = newStayOnRespScreen
    return true
  }

  function checkFirstInit() {
    if (!this.isFirstInit)
      return
    this.isFirstInit = false

    this.isFirstUnitOptionsInSession = respawnWndState.beforeFirstFlightInSession
    
    updateGamercards()
    setRespawnField("isChatFullSize", loadLocalByScreenSize("isRespawnChatFullSize", null) ?? false)
    this.updateUnitsLeft()
    getMplayersList()

    setRespawnField("markerFilter", getTacticalMapMarksFiltersView())
  }

  function updateRespawnBaseTimerText() {
    local text = ""
    if (this.isRespawn && this.respawnBasesList.len()) {
      let timeLeft = this.curRespawnBase ? getRespawnBaseTimeLeftById(this.curRespawnBase.id) : -1
      if (timeLeft > 0)
        text = loc("multiplayer/respawnBaseAvailableTime", { time = time.secondsToString(timeLeft) })
    }
    setRespawnField("baseTimerText", text)
  }

  function resetPointOfInterestMode() {
    setPointSettingMode(false)
    this.setMapCursor("normal")
    this.updatePoiField()
  }

  function updatePoiField() {
    setRespawnField("isPoiActive", isPointOfInterestSet() || isPointSettingMode())
    setRespawnField("isPoiSetting", isPointSettingMode())
  }

  function updateUnitsLeft() {
    let rules = this.missionRules
    if (!rules.hasCustomUnitRespawns())
      return setRespawnField("unitsLeft", null)
    let getText = @(limit) resolveColorTags(limit?.getText() ?? "")
    let header = @(locId) resolveColorTags(colorize("activeTextColor", loc(locId)))
    let limits = rules.getFullUnitLimitsData().unitLimits.map(getText)
    let texts = [header(rules.customUnitRespawnsAllyListHeaderLocId)].extend(limits)
    let enemyLimits = rules.isEnemyLimitedUnitsVisible() ? rules.getFullEnemyUnitLimitsData()?.unitLimits ?? [] : []
    if (enemyLimits.len() > 0)
      texts.append("".concat("\n", header(rules.customUnitRespawnsEnemyListHeaderLocId)))
        .extend(enemyLimits.map(getText))
    setRespawnField("unitsLeft", { full = "\n".join(texts, true), limits })
  }

  function updateZoomMapTypes() {
    this.zoomUnitTypesOrder = []
    let objectives = g_mission_type.getCurrentObjectives()
    if (!!(objectives & MISSION_OBJECTIVE.KILLS_AIR))
      this.zoomUnitTypesOrder.append(HUD_TYPE_AIRPLANE)
    if (!!(objectives & MISSION_OBJECTIVE.KILLS_GROUND))
      this.zoomUnitTypesOrder.append(HUD_TYPE_TANK)
    if (!!(objectives & MISSION_OBJECTIVE.KILLS_HUMAN))
      this.zoomUnitTypesOrder.append(HUD_TYPE_INFANTRY)
  }

  function onSceneActivate(show) {
    if (this.isRouteActive == show)
      return
    this.isRouteActive = show
    updateExtWatched({ isInRespawnWnd = show })
    this.updateSpectatorRotationForced(show)
    this.updateZoomMapTypes()
    this.updateTacticalMapUnitType(show)
    setAllowMoveCenter(false)
    this.resetPointOfInterestMode()
    if (show) {
      this.popupAnchor = registerDargPopupAnchor(@() respawnMapBox.get()?.pos)
      this.onShowHud(needShowHud.get())
      this.updateTimeMsec = get_time_msec()
      setInterval(0.1, (@() this.isSceneActive() ? this.onMapUpdate() : null).bindenv(this), this.mapTimerId)
      setInterval(0.25, function() {
        if (!this.isSceneActive())
          return
        let now = get_time_msec()
        let elapsed = (now - this.updateTimeMsec) / 1000.0
        this.updateTimeMsec = now
        this.onUpdate(elapsed)
      }.bindenv(this), this.updateTimerId)
      this.popDelayedActions()
      return
    }

    clearTimer(this.mapTimerId)
    clearTimer(this.updateTimerId)
    if (this.popupAnchor != null) {
      unregisterDargPopupAnchor(this.popupAnchor)
      this.popupAnchor = null
    }
    updateDargPopups()
    this.clearTooltipCards(true)
    this.weaponsSelector?.closeChooser()
    this.weaponsSelector?.closePresets()
    this.closeSpareChoice()
    this.openDargModals = 0
    this.isChatInputOpen = false
  }

  function isSpectator() {
    return (this.mplayerTable?.spectator ?? false)
  }

  function getRespawnUnitWpTotalCost(unit) {
    let airRespawnCost = unit ? get_unit_wp_to_respawn(unit.name) : 0
    let weaponPrice = unit ? this.getWeaponPrice(unit.name, getLastWeapon(unit.name)) : 0
    return airRespawnCost + weaponPrice
  }

  function hasEnouhgWPToSpawn() {
    if (!this.missionRules.isWarpointsRespawnEnabled)
      return true

    let wpBalance = this.sessionWpBalance
    foreach (crew in getCrewsListByCountry(get_local_player_country())) {
      let unit = getCrewUnit(crew)
      if (unit != null
        && isCrewAvailableInSession(crew, unit)
        && get_unit_wp_to_respawn(unit.name) <= wpBalance
      )
        return true
    }

    return false
  }

  function updateRespawnBasesStatus() { 
    let wasIsNoRespawns = this.isNoRespawns
    if (this.isGTCooperative) {
      this.isNoRespawns = false
      this.updateNoRespawnText()
      return wasIsNoRespawns != this.isNoRespawns
    }

    this.noRespText = ""
    if (!g_mis_loading_state.isReadyToShowRespawn()) {
      this.isNoRespawns = true
      this.readyForRespawn = false
      this.noRespText = loc("multiplayer/loadingMissionData")
    }
    else {
      let isAnyBases = this.missionRules.isAnyUnitHaveRespawnBases()
      this.readyForRespawn = this.readyForRespawn && isAnyBases
      this.isNoRespawns = true
      if (!isAnyBases)
        this.noRespText = loc("multiplayer/noRespawnBasesLeft")
      else if (this.missionRules.isScoreRespawnEnabled && this.curSpawnScore < this.missionRules.getMinimalRequiredSpawnScore())
        this.noRespText = this.isRespawn ? loc("multiplayer/noSpawnScore") : ""
      else if (this.leftRespawns == 0)
        this.noRespText = loc("multiplayer/noRespawnsInMission")
      else if (!this.haveSlots)
        this.noRespText = loc("multiplayer/noCrewsLeft")
      else {
        this.updateSessionWpBalance()
        this.isNoRespawns = !this.hasEnouhgWPToSpawn()
      }
    }

    this.updateNoRespawnText()
    return wasIsNoRespawns != this.isNoRespawns
  }

  function updateCurSpawnScoreText() {
    let scoreText = this.missionRules.isScoreRespawnEnabled ? $"{loc("multiplayer/spawnScore")} {colorize("activeTextColor", this.curSpawnScore)}"
      : this.missionRules.isRageTokensRespawnEnabled ? $"{loc("multiplayer/rageTokens")} {colorize("activeTextColor", this.curSpawnRageTokens)}"
      : ""
    mkTextFieldObj("spawnScore").setValue(scoreText)
  }

  function updateSpawnScore(isOnInit = false) {
    if (!this.missionRules.isScoreRespawnEnabled ||
      !g_mis_loading_state.isReadyToShowRespawn())
      return

    let newSpawnScore = this.missionRules.getCurSpawnScore()
    if (!isOnInit && this.curSpawnScore == newSpawnScore)
      return

    this.curSpawnScore = newSpawnScore

    let newSpawnScoreMask = this.calcCrewSpawnScoreMask()
    if (this.crewsSpawnScoreMask != newSpawnScoreMask) {
      this.crewsSpawnScoreMask = newSpawnScoreMask
      if (!isOnInit && this.isRespawn)
        return this.reinitScreen({})
      else
        this.updateAllCrewSlots()
    }

    this.updateCurSpawnScoreText()
  }

  function getSpawnScoreNoWeaponsMul(unit) {
    let unitName = unit.name
    if (unitName in this.unitSpawnScoreNoWeaponsMul)
      return this.unitSpawnScoreNoWeaponsMul[unitName]
    let score = shop_get_spawn_score(unitName, getLastWeapon(unitName),
      getUnitLastBullets(unit), { addWeaponMul = false, addBulletMul = false })
    this.unitSpawnScoreNoWeaponsMul[unitName] <- score
    return score
  }

  function clearCacheSpawnScore(unitName) {
    if (unitName not in this.unitSpawnScoreNoWeaponsMul)
      return
    this.unitSpawnScoreNoWeaponsMul.$rawdelete(unitName)
  }

  function calcCrewSpawnScoreMask() {
    local res = 0
    foreach (idx, crew in getCrewsListByCountry(get_local_player_country())) {
      let unit = getCrewUnit(crew)
      if (unit) {
        let curScore = shop_get_spawn_score(unit.name, getLastWeapon(unit.name),
          getUnitLastBullets(unit))
        if (curScore >= this.curSpawnScore && this.missionRules.canRespawnOnUnitByRageTokens(unit))
          res = res | (1 << idx)
      }
    }
    return res
  }

  function updateSpawnRageTokens(isOnInit = false) {
    if (!this.missionRules.isRageTokensRespawnEnabled ||
      !g_mis_loading_state.isReadyToShowRespawn())
      return

    let newSpawnRageTokens = this.missionRules.getSpawnRageTokens()
    if (!isOnInit && this.curSpawnRageTokens == newSpawnRageTokens)
      return

    this.curSpawnRageTokens = newSpawnRageTokens

    let newSpawnRageTokensMask = this.calcCrewSpawnRageTokensMask()
    if (this.crewsSpawnRageTokensMask != newSpawnRageTokensMask) {
      this.crewsSpawnRageTokensMask = newSpawnRageTokensMask
      if (!isOnInit && this.isRespawn)
        return this.reinitScreen({})
      else
        this.updateAllCrewSlots()
    }

    this.updateCurSpawnScoreText()
  }

  function calcCrewSpawnRageTokensMask() {
    local res = 0
    foreach (idx, crew in getCrewsListByCountry(get_local_player_country())) {
      let unit = getCrewUnit(crew)
      if (unit && this.missionRules.getUnitSpawnRageTokens(unit) >= this.curSpawnRageTokens)
        res = res | (1 << idx)
    }
    return res
  }

  function updateLeftRespawns() {
    this.leftRespawns = this.missionRules.getLeftRespawns()
    this.customStateCrewAvailableMask = this.missionRules.getCurCrewsRespawnMask()
  }

  function updateFullListBases() {
    let localTeam = get_mp_local_team()
    this.fullListBases = getFullRespawnBasesList()
      .filter(@(v) respawnBases.isBaseForTeam(v.team, localTeam) && is_respawnbase_selectable(v.id))
  }

  function updateRespawnWhenChangedMissionRespawnBasesStatus() {
    if (this.missionRules.isSpawnDelayEnabled)
      this.updateFullListBases()
    let isStayOnrespScreenChanged = this.recountStayOnRespScreen()
    let isNoRespawnsChanged = this.updateRespawnBasesStatus()
    if (!this.stayOnRespScreen  && !this.isNoRespawns
        && (isStayOnrespScreenChanged || isNoRespawnsChanged)) {
      this.reinitScreen({})
      return
    }

    if (!this.updateRespawnBases())
      return

    this.reinitSlotbar()
    this.updateButtons()
    this.updateApplyText()
    this.checkReady()
  }

  function onEventSelectedUnitWeightChanged(p) {
    let request = this.lastRequestData
    if (!request)
      return
    this.unitWeightByLoadout[getUnitWeightKey(request.name, request.weapon)] <- p.weight
    let unit = this.getCurSlotUnit()
    if (!unit)
      return
    this.updateSelectedUnitWeight(unit)
    this.updateUnitInfo(unit)
  }

  function updateSelectedUnitWeight(unit) {
    this.selectedUnitWeight = this.unitWeightByLoadout?[getUnitWeightKey(unit.name, getLastWeapon(unit.name))] ?? 0
  }

  function updateRespawnWhenSquadSpawnsChanged() {
    let wasAvailable = this.curSquadRespawnBase?.isAvailable ?? true
    this.updateRespawnBases()
    if (wasAvailable && !(this.curSquadRespawnBase?.isAvailable ?? true)) {
      let control = this.getOptionControl("respawn_base")
      let selectedSpawn = control.isValid() ? this.respawnBasesList?[control.getValue()] : null
      if (selectedSpawn?.isSquadRespawnBase) {
        let nearestId = getBestSquadmateRespawnId()
        let nearestIdx = this.respawnBasesList.findindex(
          @(s) s.isSquadRespawnBase && s.id == nearestId)
        control.setValue(nearestIdx ?? 0)
      }
    }
    this.updateButtons()
    this.updateApplyText()
    this.checkReady()
  }

  function onEventSquadSpawnsChanged(_p = null) {
    this.doWhenActiveOnce("updateRespawnWhenSquadSpawnsChanged")
  }

  function onEventZoneSpawnsChanged(_p = null) {
    let hadZone = this.curZoneRespawnBase != null
    this.updateRespawnBases()
    if (hadZone && this.curZoneRespawnBase == null) {
      selectZoneRespawnBase(-1)
      let control = this.getOptionControl("respawn_base")
      if (control.isValid())
        control.setValue(0)
    }
    this.updateButtons()
    this.updateApplyText()
    this.checkReady()
  }

  function onEventChangedMissionRespawnBasesStatus(_params) {
    this.doWhenActiveOnce("updateRespawnWhenChangedMissionRespawnBasesStatus")
  }

  updateNoRespawnText = @() setRespawnField("noRespawnText", this.isNoRespawns ? this.noRespText : "")

  function reinitScreen(params = {}) {
    this.clearTooltipCards()
    this.setParams(params)
    this.initScreen()
    if (!this.isRespawn)
      defer(function() { this?.moveCursorToInitailPosition() }.bindenv(this))
  }

  function createRespawnOptions() {
    if (this.optionsFilled != null)
      return
    this.optionsFilled = array(respawnOptions.types.len(), false)

    let rows = respawnOptions.types
      .filter(@(o) o.isAvailableInMission())
      .map(@(o) {
          id = o.id
          label = o.getLabelText()
          kind = o.cType == optionControlType.CHECKBOX ? "switchbox"
            : o.cType == optionControlType.SLIDER ? "slider"
            : "combobox"
        })
    foreach (row in rows)
      setRespawnItem(row.id, "value", row.kind == "switchbox" ? false : row.kind == "slider" ? 0 : -1)
    setRespawnField("optionRows", rows)
  }

  function onOptionChanged(control) {
    let { cb } = respawnOptions.get(control.id)
    this?[cb].call(this, control)
  }

  function getOptionsParams() {
    let unit = this.getCurSlotUnit()
    return {
      handler = this
      unit
      canChangeAircraft = this.canChangeAircraft
      respawnBasesList = this.respawnBasesList
      hasSquadRespawnBasesList = this.hasSquadRespawnBasesList
      curRespawnBase = this.curRespawnBase
      curSquadRespawnBase = this.curSquadRespawnBase
      curZoneRespawnBase = this.curZoneRespawnBase
      haveRespawnBases = this.haveRespawnBases
      isBadWeatherForAircraft = ES_UNIT_TYPE_AIRCRAFT == unit?.esUnitType
        && needToShowBadWeatherWarning.get()
      location = unit?.isHuman() ? convertLevelNameToLocation(this.missionTable.level) : null
      overridedUnitSkin = this.overridedUnitSkins?[unit?.name]
    }
  }

  function updateOptions(trigger) {
    this.isInUpdateLoadFuelOptions = true
    let optionsParams = this.getOptionsParams()
    foreach (idx, option in respawnOptions.types)
      this.optionsFilled[idx] = option.update(optionsParams, trigger, this.optionsFilled[idx]) || this.optionsFilled[idx]

    this.isInUpdateLoadFuelOptions = false
  }

  getOptionControl = @(id) mkRespawnOptionControl(this, id, this.onOptionChanged.bindenv(this))

  function updateOption(userOptionId, trigger) {
    let optionsParams = this.getOptionsParams()
    let option = respawnOptions.getByUserOptionId(userOptionId)
    let idx = option.sortIdx
    this.optionsFilled[idx] = option.update(optionsParams, trigger, this.optionsFilled[idx]) || this.optionsFilled[idx]
  }

  function initAircraftSelect() {
    let { lastCaAircraft } = respawnWndState
    log($"initScreen aircraft {lastCaAircraft} showedUnit {showedUnit.get()}")

    setRespawnField("haveSlotbar", this.haveSlotbar)
    this.updateSessionWpBalance()

    if(this.missionRules instanceof AdditionalUnits)
      this.clearAdditionalUnits()

    if (this.haveSlotbar) {
      let needWaitSlotbar = !g_mis_loading_state.isReadyToShowRespawn() && !this.isSpectator()
      setRespawnField("needWaitSlotbar", needWaitSlotbar)
      if (!this.isSpectator() && g_mis_loading_state.isReadyToShowRespawn()
          && (this.needRefreshSlotbarOnReinit || !this.slotbarWeak)) {
        this.slotbarInited = false
        this.beforeRefreshSlotbar()
        let slotbarParams = this.getSlotbarParams()
        let slotId = this.getCurSlotId(slotbarParams.singleCountry)
        setRespawnSlotbarFields({ hintText = getEventSlotbarHint(getRoomEvent(), get_local_player_country()) })
        this.createSlotbar(slotbarParams.__update({ curSlotIdInCountry = slotId }))
        this.afterRefreshSlotbar()
        this.slotReadyAtHostMask = getCrewSlotReadyMask()
        this.slotbarInited = true
        this.updateZoomMapTypes()
        this.updateUnitOptions()

        if (this.canChangeAircraft)
          this.readyForRespawn = false

        if (this.isRespawn)
          this.setPointerOnKey($"respawnSlot{this.getSlotbar()?.curSlotIdInCountry}")

        this.requestChangeUnitSilent()
      }
      this.updateTacticalMapUnitType()
    }
    else {
      this.destroySlotbar()
      local airName = lastCaAircraft
      if (this.isGTCooperative)
        airName = (this.mplayerTable?.aircraftName ?? "")
      this.airCardUnit = getAircraftByName(airName)
      this.updateAirCard()
      if (this.airCardUnit)
        showedUnit.set(this.airCardUnit)
    }

    this.setRespawnCost()
    this.reset_mp_autostart_countdown();
  }

  function createSlotbar(params = {}) {
    if (this.slotbarWeak) {
      this.slotbarWeak.setParams(params)
      return
    }
    this.slotbarModel = RespawnSlotbar(this, params)
    this.slotbarWeak = this.slotbarModel.weakref()
  }

  function getCurSlotId(country) {
    let { beforeFirstFlightInSession, selectedUnitIdInCountry } = respawnWndState
    return beforeFirstFlightInSession && selectedUnitIdInCountry == null
      ? this.loadFirstSessionUnitSlot(country)
      : selectedUnitIdInCountry ?? -1
  }

  function getCrewSlotParams(crew) {
    let unit = getCrewUnit(crew)
    if (!unit)
      return {}

    let { idInCountry } = crew
    let spawnDelay = this.getInterpolatedSlotDelay(idInCountry, this.curRespawnBase?.id ?? 0)
    local hasAlternativeBase = false
    if (this.missionRules.isSpawnDelayEnabled && spawnDelay > 0) {
      let savedBaseForSlot = getSavedRespawnBaseForSlot(idInCountry)
      let hasSavedBase = this.fullListBases.findvalue(@(rb) rb.id == savedBaseForSlot) != null
      foreach (rb in this.fullListBases) {
        let { id } = rb
        if (id == this.curRespawnBase?.id)
          continue
        let isSavedForSlot = id == savedBaseForSlot
        let canSelect = !hasSavedBase || isSavedForSlot
        if (canSelect && get_slot_delay(unit.name, id) <= 0) {
          hasAlternativeBase = true
          break
        }
      }
    }

    let res = {
      unlocked = isUnitUnlockedInSlotbar(unit, crew, get_local_player_country(), this.missionRules)
      weaponPrice = this.getWeaponPrice(unit.name, getLastWeapon(unit.name))
      spawnDelay
      hasAlternativeBase
    }
    if (!this.missionRules.isRespawnAvailable(unit))
      res.status <- this.missionRules instanceof AdditionalUnits ? "locked" : "disabled"
    return res
  }

  function getSlotbarParams() {
    let playerCountry = get_local_player_country()
    return {
      singleCountry = playerCountry
      showNewSlot = false
      showEmptySlot = false
      toBattle = this.canChangeAircraft
      haveRespawnCost = this.missionRules.hasRespawnCost
      haveSpawnDelay = this.missionRules.isSpawnDelayEnabled
      totalSpawnScore = this.curSpawnScore
      sessionWpBalance = this.sessionWpBalance
      checkRespawnBases = true
      missionRules = this.missionRules
      hasExtraInfoBlock = true
      hasExtraInfoBlockTop = true
      showAdditionExtraInfo = true
      showCrewInfoTranslucent = true
      shouldSelectAvailableUnit = this.isRespawn
      customViewCountryData = { [playerCountry] = {
        icon = this.missionRules.getOverrideCountryIconByTeam(get_mp_local_team())
      } }
      getEdiffFunc = this.getCurrentEdiff.bindenv(this)
      getCrewParams = this.getCrewSlotParams.bindenv(this)
    }
  }

  function updateSessionWpBalance() {
    if (!this.missionRules.isWarpointsRespawnEnabled || this.isSpectator())
      return

    let info = get_cur_rank_info()
    this.sessionWpBalance = info?.session_wp_balance
      ?? (get_cur_warpoints() + info.cur_award_positive - info.cur_award_negative)
  }

  function setRespawnCost() {
    let showWPSpend = this.missionRules.isWarpointsRespawnEnabled && !this.isSpectator()
    local wpBalance = ""
    if (showWPSpend) {
      this.updateSessionWpBalance()
      let info = get_cur_rank_info()
      let total = this.sessionWpBalance
      let curWpBalance = total - info.cur_award_positive + info.cur_award_negative
      if (curWpBalance != total || (info.cur_award_positive != 0 && info.cur_award_negative != 0)) {
        let curWpBalanceString = Cost(curWpBalance).toStringWithParams({ isWpAlwaysShown = true })
        local curPositiveIncrease = ""
        local curNegativeDecrease = ""
        local color = info.cur_award_positive > 0 ? "@goodTextColor" : "@badTextColor"
        local curDifference = info.cur_award_positive
        if (info.cur_award_positive < 0) {
          curDifference = info.cur_award_positive - info.cur_award_negative
          color = "@badTextColor"
        }
        else if (info.cur_award_negative != 0)
          curNegativeDecrease = colorize("@badTextColor",
            Cost(-1 * info.cur_award_negative).toStringWithParams({ isWpAlwaysShown = true }))

        if (curDifference != 0)
          curPositiveIncrease = colorize(color, "".concat(curDifference > 0 ? "+" : "",
            Cost(curDifference).toStringWithParams({ isWpAlwaysShown = true })))

        let totalString = "".concat(" = ", colorize("@activeTextColor",
          Cost(total).toStringWithParams({ isWpAlwaysShown = true })))

        wpBalance = "".concat(curWpBalanceString, curPositiveIncrease, curNegativeDecrease, totalString)
      }
    }

    mkTextFieldObj("wpBalance").setValue(wpBalance == "" ? ""
      : getCompoundedText(loc("multiplayer/wp_header"), wpBalance, "activeTextColor"))
  }

  function getRespawnWpTotalCost() {
    return !this.missionRules.isWarpointsRespawnEnabled ? 0
      : this.getRespawnUnitWpTotalCost(this.getCurSlotUnit())
  }

  function isInAutoChangeDelay() {
    return get_time_msec() - this.prevUnitAutoChangeTimeMsec < this.delayAfterAutoChangeUnitMsec
  }

  function beforeRefreshSlotbar() {
    if (!this.isInAutoChangeDelay())
      this.prevAutoChangedUnit = this.getCurSlotUnit()
  }

  function afterRefreshSlotbar() {
    let curUnit = this.getCurSlotUnit()
    if (curUnit && curUnit != this.prevAutoChangedUnit)
      this.prevUnitAutoChangeTimeMsec = get_time_msec()

    this.updateApplyText()

    if (!this.needCheckSlotReady)
      return

    this.slotReadyAtHostMask = getCrewSlotReadyMask()
    this.slotsCostSum = this.getSlotsSpawnCostSumNoWeapon()
  }


  
  function checkCrewAccessChange() {
    if (!this.getSlotbar()?.singleCountry || !this.slotbarInited)
      return

    local needReinitSlotbar = false

    let newMask = getCrewSlotReadyMask()
    if (newMask != this.slotReadyAtHostMask) {
      log("Error: is_crew_slot_was_ready_at_host or isCrewAvailableInSession have changed without cb. force reload slots")
      statsd.send_counter("sq.errors.change_disabled_slots", 1, { mission = get_current_mission_name() })
      needReinitSlotbar = true
    }

    let newSlotsCostSum = this.getSlotsSpawnCostSumNoWeapon()
    if (newSlotsCostSum != this.slotsCostSum) {
      log("Error: slots spawn cost have changed without cb. force reload slots")
      statsd.send_counter("sq.errors.changed_slots_spawn_cost", 1, { mission = get_current_mission_name() })
      needReinitSlotbar = true
    }

    if (needReinitSlotbar && this.getSlotbar())
      this.getSlotbar().fullUpdate()
  }

  function getSlotsSpawnCostSumNoWeapon() {
    local res = 0
    let crewsCountry = getCrewsList()?[this.getCurCrew()?.idCountry]
    if (!crewsCountry)
      return res

    foreach (idx, crew in crewsCountry.crews) {
      if ((this.slotReadyAtHostMask & (1 << idx)) == 0)
        continue
      let unit = getCrewUnit(crew)
      if (unit)
        res += this.getSpawnScoreNoWeaponsMul(unit)
    }
    return res
  }

  function beforeSlotbarSelect(onOk, onCancel, selSlot) {
    if (!this.canChangeAircraft && this.slotbarInited) {
      onCancel()
      return
    }

    let crew = getCrew(selSlot.countryId, selSlot.crewIdInCountry)
    if (crew == null) {
      onCancel()
      return
    }

    let unit = getCrewUnit(crew)
    let isAvailable = needSkipAvailableCrewToSelect
      || ((isCrewAvailableInSession(crew, unit))
        && this.missionRules.isUnitEnabledBySessionRank(unit))
    if (unit && (isAvailable || !this.slotbarInited)) {  
      onOk()
      return
    }

    if (!hasAvailableSlots())
      return onOk()

    onCancel()

    let cantSpawnReason = this.getCantSpawnReason(crew)
    if (cantSpawnReason)
      showInfoMsgBox(cantSpawnReason.text, cantSpawnReason.id, true)
  }

  function getNextType(curType) {
    let nextIdx = (this.zoomUnitTypesOrder.findindex(@(ut) ut == curType) ?? -2) + 1
    if (nextIdx < 0 || (nextIdx >= this.zoomUnitTypesOrder.len()))
      return this.zoomUnitTypesOrder?[0] ?? HUD_TYPE_AIRPLANE
    return this.zoomUnitTypesOrder[nextIdx]
  }

  function onChangeUnit() {
    let unit = this.getCurSlotUnit()
    if (!unit)
      return

    if (this.slotbarInited)
      this.prevUnitAutoChangeTimeMsec = -1
    respawnWndState.selectedUnitIdInCountry = this.getCurCrew()?.idInCountry ?? -1
    this.updateSelectedUnitWeight(unit)
    this.slotbarInited = true
    this.updateUnitOptions()
    this.updateTacticalMapUnitType()
    this.checkReady()

    this.requestChangeUnitSilent()
  }

  function updateUnitInfo(unit) {
    let isHuman = unit?.isHuman() ?? false
    if (!isHuman) {
      setRespawnField("unitInfo", null)
      return
    }

    let roleText = getUnitRole(unit)
    let roleIcon = getUnitRoleIcon(unit)

    let rows = ["{0}{1}{2}".subst(loc("xray/filter/weapon"), loc("ui/colon"),
      colorize("activeTextColor", getUnitName(unit)))]
    if (this.selectedUnitWeight > 0) {
      rows.append("{0}{1}{2}".subst(loc("unit/weight"), loc("ui/colon"),
        colorize("activeTextColor", " ".concat(stdMath.round_by_value(this.selectedUnitWeight, 0.1), loc("measureUnits/kg")))))
      rows.append("{0}{1}{2}".subst(loc("unit/speed"), loc("ui/colon"),
        colorize("activeTextColor", getHumanSpeed(this.selectedUnitWeight))))
    }
    setRespawnField("unitInfo", {
      roleText = roleText == "" ? "" : loc($"role/{roleText}")
      roleIcon
      text = resolveColorTags("\n".join(rows))
    })
  }

  function updateWeaponsSelector(isUnitChanged) {
    
    if (this.spareChoice != null)
      this.closeSpareChoice()
    let unit = this.getCurSlotUnit()
    let shouldShowWeaponry = !getOverrideBullets(unit)
    let canChangeWeaponry = this.canChangeAircraft && shouldShowWeaponry

    if (this.weaponsSelector == null)
      this.weaponsSelector = RespawnWeapons(unit, canChangeWeaponry, Callback(@() this.getCurrentEdiff(), this),
        Callback(@(model) this.setWeaponsModel(model), this), @(chooser) setRespawnField("weaponChooser", chooser),
        @(view) setRespawnField("weaponPresets", view))
    else {
      this.weaponsSelector.setUnit(unit)
      this.weaponsSelector.setCanChangeWeaponry(canChangeWeaponry, this.isRespawn && !isUnitChanged)
    }
    this.showWeapons()
  }

  isWeaponsSelectorShown = @() this.weaponsSelector != null && !this.isSpectate
    && !getOverrideBullets(this.getCurSlotUnit())

  function getWeaponPrice(airName, weapon) {
    if (this.missionRules.isWarpointsRespawnEnabled
       && this.isRespawn
       && airName in usedPlanes
       && isInArray(weapon, usedPlanes[airName])) {
      let unit = getAircraftByName(airName)
      let count = getAmmoMaxAmountInSession(unit, weapon, AMMO.WEAPON) - getAmmoAmount(unit, weapon, AMMO.WEAPON)
      return (count * wp_get_cost2(airName, weapon))
    }
    return 0
  }

  function onSmokeTypeUpdate(obj) {
    this.checkReady(obj)
    this.updateOptions(RespawnOptUpdBit.SMOKE_TYPE)
  }

  function onRespawnbaseOptionUpdate(obj) {
    if (!this.isRespawn)
      return

    let spawn = this.respawnBasesList?[checkObj(obj) ? obj.getValue() : 0]
    if (!spawn)
      return

    if (!spawn.canSelect) {
      let prevBaseId = this.curRespawnBase.id
      local prevBaseIdx = null
      local savedBase = null
      foreach (idx, rb in this.respawnBasesList) {
        if (rb.isSavedForSlot)
          savedBase = rb
        if (rb.id == prevBaseId)
          prevBaseIdx = idx
        if (savedBase != null && prevBaseIdx != null)
          break
      }
      if (prevBaseIdx != null && prevBaseIdx < obj.childrenCount()) {
        obj.setValue(prevBaseIdx)
        let unit = this.getCurSlotUnit()
        showInfoMsgBox(loc("multiplayer/unitOnAnotherBase", {
          unitName = unit != null ? getUnitName(unit) : ""
          baseName = savedBase?.getTitle() ?? ""
        }))
        return
      }
    }

    let unit = this.getCurSlotUnit()
    if (spawn.isSquadRespawnBase) {
      if (!unit?.isHuman())
        return
      if (this.curSquadRespawnBase != spawn)
        respawnBases.saveSelectedBase(spawn, this.getSaveSpawnForMissionValue())
      selectRespawnBase(-1)
      selectSquadmateRespawnBase(spawn.id)
      selectZoneRespawnBase(-1)
      respawnBases.selectedSquadmateBasePlayerId = spawn.id
      this.curSquadRespawnBase = spawn
      this.curZoneRespawnBase = null
    }
    else if (spawn.isZoneRespawnBase) {
      if (!unit?.isHuman())
        return
      selectRespawnBase(-1)
      selectSquadmateRespawnBase(-1)
      selectZoneRespawnBase(spawn.id)
      respawnBases.selectedSquadmateBasePlayerId = -1
      this.curSquadRespawnBase = null
      this.curZoneRespawnBase = spawn
    }
    else {
      if (this.curRespawnBase != spawn) {
        if (unit?.isAir())
          respawnBases.saveSelectedBase(spawn, this.getSaveSpawnForMissionValue())
        respawnBases.selectBase(unit, spawn)
      }
      selectSquadmateRespawnBase(-1)
      selectZoneRespawnBase(-1)
      respawnBases.selectedSquadmateBasePlayerId = -1
      selectRespawnBase(spawn.id)
      this.curSquadRespawnBase = null
      this.curZoneRespawnBase = null
      this.curRespawnBase = spawn
      if (this.missionRules.isSpawnDelayEnabled)
        this.updateSlotDelays(true)
      this.updateRespawnBaseTimerText()
      this.updateRespawnOptionsTooltip()
    }
    this.checkReady()
  }

  function getSupplyTooltip() {
    if (!get_gui_option_in_mode(USEROPT_SHOW_HUD_MAP_TOOLTIP, OPTIONS_MODE_GAMEPLAY, true))
      return null
    let coords = getMouseRelativeCoordsInBox(respawnMapBox.get())
    if (!coords)
      return null
    let [x, y] = coords
    let unit = this.getCurSlotUnit()
    local eid = getSupplyPointAt(x, y)
    if (eid != ecs.INVALID_ENTITY_ID)
      return respawnBases.getSupplyPointTooltip(eid, unit, this.isRespawn)
    let spawnId = getRespawnBaseIconAt(x, y)
    if (spawnId != respawnBases.MAP_ID_NOTHING) {
      let hqTooltip = respawnBases.getHqSpawnTooltip(spawnId)
      if (hqTooltip != null)
        return hqTooltip
    }
    let zoneId = spawnId != respawnBases.MAP_ID_NOTHING ? getRespawnBaseZoneId(spawnId) : getZoneRespawnBase(x, y)
    eid = respawnBases.getSupplyNodeEid(zoneId)
    if (eid != ecs.INVALID_ENTITY_ID)
      return respawnBases.getSupplyPointTooltip(eid, unit, this.isRespawn)
    return respawnBases.getMobileSpawnTooltip(getMobileSpawnAt(x, y), unit)
  }

  function updateTacticalMapHint() {
    local hint = ""
    local hintIcon = showConsoleButtons.get()
     ? gamepadIcons.getTexture("r_trigger")
     : "#ui/gameuiskin#mouse_left"
    local highlightSpawnMapId = -1
    local highlightSquadSpawnPlayerId = -1
    local highlightZoneId = -1
    if (!this.isRespawn) {
      hint = colorize("activeTextColor", loc("voice_message_attention_to_point_2"))
    }
    else {
      let coords = getMouseRelativeCoordsInBox(respawnMapBox.get())
      if (!coords)
        hintIcon = ""
      else if (!this.canChooseRespawnBase) {
        hint = colorize("commonTextColor", loc("guiHints/respawn_base/choice_disabled"))
        hintIcon = ""
      }
      else {
        let spawnId = getRespawnBase(coords[0], coords[1])
        if (spawnId != respawnBases.MAP_ID_NOTHING) {
          foreach (spawn in this.respawnBasesList)
            if (spawn.id == spawnId && spawn.isMapSelectable) {
              highlightSpawnMapId = spawn.id
              hint = colorize("userlogColoredText", spawn.getTitle())
              if (spawnId == this.curRespawnBase?.id)
                hint = "".concat(hint, colorize("activeTextColor", loc("ui/parentheses/space",
                  { text = loc(this.curRespawnBase.isAutoSelected ? "ui/selected_auto" : "ui/selected") })))
              break
            }
        }
        else {
          let respawnPlayerId = getSquadmateRespawnBase(coords[0], coords[1])
          let zoneId = respawnPlayerId == -1 ? getZoneRespawnBase(coords[0], coords[1]) : -1
          foreach (spawn in this.respawnBasesList) {
            if (spawn.isSquadRespawnBase && spawn.id == respawnPlayerId) {
              highlightSquadSpawnPlayerId = respawnPlayerId
              hint = colorize("activeTextColor", spawn.name)
              break
            }
            else if (spawn.isZoneRespawnBase && spawn.id == zoneId) {
              highlightZoneId = zoneId
              hint = colorize("activeTextColor", spawn.getTitle())
              break
            }
          }
        }

        if (!hint.len()) {
          hint = colorize("activeTextColor", loc("guiHints/respawn_base/choice_enabled"))
          hintIcon = ""
        }
      }
    }

    highlightRespawnBase(highlightSpawnMapId)
    highlightSquadmateRespawnBase(highlightSquadSpawnPlayerId)
    highlightZoneRespawnBase(highlightZoneId)
    setRespawnField("mapHint", resolveColorTags(hint))
    setRespawnField("mapHintIcon", hintIcon)
    setRespawnField("supplyTooltip", this.getSupplyTooltip())
  }

  function onTacticalmapClick() {
    if (this.aimMemPointsSelector)
      this.aimMemPointsSelector.hide()

    if (!this.isRespawn || !checkObj(this.scene) || !this.canChooseRespawnBase)
      return

    let control = this.getOptionControl("respawn_base")
    if (!control.isValid())
      return

    let coords = getMouseRelativeCoordsInBox(respawnMapBox.get())
    if (!coords)
      return

    let spawnId = getRespawnBase(coords[0], coords[1])
    let selIdx = spawnId == respawnBases.MAP_ID_NOTHING ? -1
      : this.respawnBasesList.findindex(@(s) s.id == spawnId && s.isMapSelectable) ?? -1

    if (selIdx != -1 && control.getValue() != selIdx) {
      control.setValue(selIdx)
      return
    }

    let respawnPlayerId = getSquadmateRespawnBase(coords[0], coords[1])
    if (respawnPlayerId != -1) {
      let spawnIdx = this.respawnBasesList
        .findindex(@(v) v.isSquadRespawnBase && v.id == respawnPlayerId)
      if (spawnIdx != null && control.getValue() != spawnIdx)
        control.setValue(spawnIdx)
      return
    }

    let zoneId = getZoneRespawnBase(coords[0], coords[1])
    if (zoneId == -1)
      return

    let zoneIdx = this.respawnBasesList
      .findindex(@(v) v.isZoneRespawnBase && v.id == zoneId)
    if (zoneIdx != null && control.getValue() != zoneIdx)
      control.setValue(zoneIdx)
  }

  function onOtherOptionUpdate(obj) {
    this.reset_mp_autostart_countdown()
    if (!obj)
      return

    let air = this.getCurSlotUnit()
    if (!air)
      return

    unitNameForWeapons.set(air.name)

    let option = respawnOptions.get(obj?.id)
    if (option.userOption != -1) {
      let context = {}
      if (air.isHuman()) {
        context.team <- this?.mplayerTable.team ?? 1
        context.level <- this.missionTable.level

        let ediff = this.getCurrentEdiff()
        let unitMRank = air.getEconomicRank(ediff)
        let tier = getTierByMrank(convertLevelNameToLocation(context.level), context.team, unitMRank)
        context.tier <- tier
      }

      let userOpt = get_option(option.userOption, context)
      let value = obj.getValue()
      set_option(userOpt.type, value, userOpt)
    }
  }

  function updateRespawnBases(searchNearestUnit = false) {
    let hasListChanged = this.updateRespawnBasesList(searchNearestUnit)
    this.updateMapAvailableSpawns()
    return hasListChanged
  }

  function updateMapAvailableSpawns() {
    let baseIds = []
    let zoneIds = []
    foreach (s in this.respawnBasesList) {
      if (!s.isAvailable || !s.canSelect)
        continue
      if (s.isMapSelectable)
        baseIds.append(s.id)
      if (s.isZoneRespawnBase)
        zoneIds.append(s.id)
    }
    setMapAvailableSpawns(baseIds, zoneIds)
  }

  function updateRespawnBasesList(searchNearestUnit) {
    let unit = this.getCurSlotUnit()
    if (!unit)
      return false

    let currBasesList = clone this.respawnBasesList
    let crew = this.getCurCrew()
    setSelectedUnitInfo(unit.name, crew.idInCountry)
    if (this.canChangeAircraft) {
      let rbData = respawnBases.getRespawnBasesData(unit, needToShowBadWeatherWarning.get() && !this.ignoreBadWeather)
      this.curRespawnBase = rbData.selBase
      this.respawnBasesList = rbData.basesList
      this.haveRespawnBases = rbData.hasRespawnBases
      this.canChooseRespawnBase = rbData.canChooseRespawnBase
    }
    else {
      this.curRespawnBase = respawnBases.getSelectedBase()
      this.respawnBasesList = this.curRespawnBase ? [this.curRespawnBase] : []
      this.haveRespawnBases = this.curRespawnBase != null
      this.canChooseRespawnBase = false
    }

    if (!unit.isHuman()) {
      selectSquadmateRespawnBase(-1)
      selectZoneRespawnBase(-1)
      this.curSquadRespawnBase = null
      this.curZoneRespawnBase = null
      this.hasSquadRespawnBasesList = false
      let hasListChanged = !u.isEqual(this.respawnBasesList, currBasesList)
      if (hasListChanged)
        this.updateOptions(RespawnOptUpdBit.RESPAWN_BASES)
      return hasListChanged
    }

    let localTeam = this?.mplayerTable.team ?? 1
    let respawnZoneBases = []
    function addZoneBase(_, comp, needPositions = true) {
      if (needPositions && comp.dynamic_respawn__prevPositions.getAll().len() == 0)
        return
      let zoneBase = RespawnBase(comp.capture_zone__zoneId, false, false, true)
      zoneBase.fillRespawnBaseData({
        name = comp.infantry_spawn__zoneName
        isAvailable = comp.infantry_spawn__owningTeam == localTeam && !comp.capzone__hasEnemyInside && comp.infantry_spawn__available
      })
      respawnZoneBases.append(zoneBase)
    }
    currentZoneSpawnsDataQuery(addZoneBase)
    currentVehicleSpawnsDataQuery(function(eid, comp) {
      if (comp.infantry_spawn__owningTeam == localTeam)
        addZoneBase(eid, comp, false)
    })
    this.respawnBasesList.extend(respawnZoneBases)
    let curZoneBase = this.curZoneRespawnBase
    if (curZoneBase != null) {
      let matched = respawnZoneBases.findvalue(@(z) z.id == curZoneBase.id)
      this.curZoneRespawnBase = matched
      if (matched == null)
        selectZoneRespawnBase(-1)
    }

    if (!(currentSquadSpawnModeQuery(@(...) true) ?? false)) {
      selectSquadmateRespawnBase(-1)
      this.curSquadRespawnBase = null
      this.hasSquadRespawnBasesList = false
      let hasListChanged = !u.isEqual(this.respawnBasesList, currBasesList)
      if (hasListChanged)
        this.updateOptions(RespawnOptUpdBit.RESPAWN_BASES)
      return hasListChanged
    }

    let respawnSquadBases = []
    let team = localTeam
    local extraSpawnPlayerIds = []
    localPlayerExtraSpawnsQuery(function(_, comp) {
      if (comp.is_local)
        extraSpawnPlayerIds = comp.dynamic_respawn__extraSpawnPlayers.getAll()
    })
    foreach (player in get_mplayers_list(team, true)) {
      let { id, name, isLocal, isInHeroSquad } = player
      if (!isLocal && (isInHeroSquad || extraSpawnPlayerIds.indexof(id) != null)) {
        local isAvailable = false
        currentSquadSpawnsDataQuery(function(_, comp) {
          if (id == comp.dynamic_respawn__playerId)
            isAvailable = comp.dynamic_respawn__active && !comp.dynamic_respawn__blocked
        })
        let playerRespawnBase = RespawnBase(id, false, true)
        playerRespawnBase.fillRespawnBaseData({ name = getPlayerName(name), isAvailable })
        respawnSquadBases.append(playerRespawnBase)
      }
    }

    this.hasSquadRespawnBasesList = respawnSquadBases.len() > 0
    this.respawnBasesList.extend(respawnSquadBases)

    let hasListChanged = !u.isEqual(this.respawnBasesList, currBasesList)
    if (hasListChanged)
      this.updateOptions(RespawnOptUpdBit.RESPAWN_BASES)

    if (!this.hasSquadRespawnBasesList)
      return hasListChanged

    local isSelectedValid = false
    if (respawnBases.selectedSquadmateBasePlayerId != -1)
      foreach (idx, spawn in respawnSquadBases)
        if (spawn.id == respawnBases.selectedSquadmateBasePlayerId) {
          this.curSquadRespawnBase = respawnSquadBases[idx]
          isSelectedValid = spawn.isAvailable
          break
        }
    else if (this.curRespawnBase == null)
      this.curSquadRespawnBase = respawnSquadBases[0]
    else
      this.curSquadRespawnBase = null

    if (!isSelectedValid && searchNearestUnit && this.curRespawnBase == null) {
      let nearestId = getBestSquadmateRespawnId()
      foreach (idx, spawn in respawnSquadBases)
        if (spawn.id == nearestId) {
          this.curSquadRespawnBase = respawnSquadBases[idx]
          break
        }
    }

    return hasListChanged
  }

  onEventSquadDataUpdated = @(_p) this.updateRespawnBases()

  hasAirfieldSpawnPoint = @()
    this.respawnBasesList.findvalue(@(spawn) spawn.isSpawnIsAirfiled()) != null

  function isAircraftInNavalBattle() {
    let unit = this.getCurSlotUnit()
    return unit.esUnitType == ES_UNIT_TYPE_AIRCRAFT && isShipBattle()
  }

  function updateTopLeftWeatherWarning() {
    let hasBadWeather = needToShowBadWeatherWarning.get()
    setRespawnField("weatherTooltip", !hasBadWeather ? ""
      : getBadWeatherTooltipText(hasBadWeather, hasAirfieldRespawn.get()))
  }

  function setSceneMissionEnviroment() {
    setRespawnField("environment", resolveColorTags(getMissionEnviromentText(this.missionBlk)))
    this.updateTopLeftWeatherWarning()
  }

  function updateRespawnOptionsTooltip() {
    let control = this.getOptionControl("respawn_base")
    if (!control.isValid())
      return

    local tooltipText = ""
    let unit = this.getCurSlotUnit()
    if (unit) {
      let baseDelays = respawnBases.getPerBaseRespawnDelays(this.respawnBasesList, unit.name)
      let selectedBaseDelay = baseDelays?[this.curRespawnBase?.id ?? -1]
      if (selectedBaseDelay != null && selectedBaseDelay > 0) {
        local hasFreeBase = false
        foreach (delay in baseDelays)
          if (delay <= 0) {
            hasFreeBase = true
            break
          }
        tooltipText = loc(hasFreeBase ? "respawn_base_locked_by_timer" : "respawn_base_locked_by_timer_all")
      }
    }
    if (tooltipText == "") {
      let hasAirfield = hasAirfieldRespawn.get()
      tooltipText = getBadWeatherTooltipText(
        hasAirfield && needToShowBadWeatherWarning.get(),
        hasAirfield,
        hasAirfield && this.curRespawnBase?.isAutoSelected && !this.ignoreBadWeather
          && !this.isAircraftInNavalBattle()
      )
    }
    control.setTooltip(tooltipText)
  }

  function updateWeatherWarnings() {
    this.updateTopLeftWeatherWarning()
    this.updateRespawnOptionsTooltip()
  }

  function updateUnitOptions() {
    let unit = this.getCurSlotUnit()
    local isUnitChanged = false
    if (unit) {
      isUnitChanged = unitNameForWeapons.get() != unit.name
      unitNameForWeapons.set(unit.name)
      showedUnit.set(unit)

      if (isUnitChanged || this.isFirstUnitOptionsInSession)
        this.preselectUnitWeapon(unit)
    }

    this.updateUnitInfo(unit)
    this.updateWeaponsSelector(isUnitChanged)
    let isRespawnBasesChanged = this.updateRespawnBases()

    let needToUpdateBadWeatherVariables = !!this.curRespawnBase && isRespawnBasesChanged
    if (needToUpdateBadWeatherVariables)
      hasAirfieldRespawn.set(this.hasAirfieldSpawnPoint())

    this.updateOptions(RespawnOptUpdBit.UNIT_ID)
    this.updateWeatherWarnings()
    this.isFirstUnitOptionsInSession = false
    this.updateSkinOptionTooltipId()
    this.universalSpareUidForRespawn = ""

    if(this.missionRules instanceof AdditionalUnits && unit != null)
      this.fillAdditionalUnits(unit.name)
  }

  fillAdditionalUnits = @(unitName) setRespawnSlotbarFields({ additionalUnits = createAdditionalUnitsViewData(unitName) ?? [] })
  clearAdditionalUnits = @() setRespawnSlotbarFields({ additionalUnits = [] })


  function preselectUnitWeapon(unit) {
    if (unit == null)
      return

    let isRandomUnit = isUnitRandomUnit(unit.name)

    local forceWeapon = null
    if (isRandomUnit)
      forceWeapon = loadLocalUnitSettings(getRandUnitOptPath(unit.name, "USEROPT_WEAPONS"))
    if (forceWeapon == null)
      forceWeapon = this.missionRules.getForcedUnitWeapon(unit)

    if (forceWeapon != null) {
      setLastWeapon(unit.name, forceWeapon, isRandomUnit)
      return
    }

    if (!this.missionRules.hasWeaponLimits())
      return

    foreach (weapon in (unit.getWeapons()))
      if (isWeaponVisible(unit, weapon)
        && isWeaponEnabled(unit, weapon)
        && this.missionRules.getUnitWeaponRespawnsLeft(unit, weapon) > 0) { 
          setLastWeapon(unit.name, weapon.name)
          break
      }
  }

  updateHudTypeButtonImg = @(hudType) setRespawnField("hudTypeImage",
    isGroundAndAirMission() ? getZoomIconByUnitType(this.getNextType(hudType)) : null)

  function getRespawnSelectedUnitMapState(isRespWndOpen) {
    let unit = (isRespWndOpen && !this.isSpectate) ? this.getCurSlotUnit() : null
    if (unit == null)
      return { unitName = null, hudType = HUD_TYPE_UNKNOWN, isMapForced = false }

    let cached = getCachedMapHudType(unit.name)
    return {
      unitName = unit.name
      hudType = cached ?? unit.unitType.hudTypeCode
      isMapForced = cached != null
    }
  }

  function getMapBrowseMapState(_isRespWndOpen) {
    let unitName = getActionBarUnitName()
    if (unitName == "")
      return { unitName = null, hudType = HUD_TYPE_UNKNOWN, isMapForced = false }

    let defaultHudType = unitTypeByHudUnitType?[getHudUnitType()].hudTypeCode ?? HUD_TYPE_UNKNOWN
    let cached = getCachedMapHudType(unitName)
    return {
      unitName
      hudType = cached ?? defaultHudType
      isMapForced = cached != null
    }
  }

  function setHumanDefaultMapType(isRespWndOpen, result) {
    if (isRespWndOpen || result.unitName == null || !getAircraftByName(result.unitName)?.isHuman())
      return result
    return { unitName = result.unitName, hudType = HUD_TYPE_INFANTRY, isMapForced = false }
  }

  function updateTacticalMapUnitType(isRespWndOpen = true) {
    let result = this.isRespawn ? this.getRespawnSelectedUnitMapState(isRespWndOpen)
      : this.getMapBrowseMapState(isRespWndOpen)

    let { hudType, isMapForced } = this.setHumanDefaultMapType(isRespWndOpen, result)

    applyMapHudType(hudType, isMapForced)
    this.updateHudTypeButtonImg(hudType)
  }

  function onDestroy() {
    this.onSceneActivate(false)
    removeAllListenersByEnv(this)
    if (this.aircraftCallbackPending)
      set_aircraft_accepted_cb(null, null)
    this.aircraftCallbackPending = false
    this.destroyProgressBox()
    this.holder = null
    if (this.aimMemPointsSelector) {
      this.aimMemPointsSelector.destroy()
      this.aimMemPointsSelector = null
    }
    this.destroySlotbar()
    this.slotbarModel = null
  }

  function getSelSkin() {
    let unit = this.getCurSlotUnit()
    let control = this.getOptionControl("skin")
    if (unit == null || !control.isValid())
      return null
    let skinOptions = getSkinsOption(unit.name, { overridedUnitSkin = this.overridedUnitSkins?[unit.name] })
    return skinOptions.values?[control.getValue()] ?? skinOptions?.autoSkin
  }

  function doSelectAircraftSkipAmmo(requestData = null) {
    if (this.requestInProgress)
      return

    requestData = requestData ?? this.getSelectedRequestData(false)
    if (!requestData)
      return

    if (!this.checkCurUnitSkin(this.doSelectAircraftSkipAmmo))
      return

    this.requestAircraftAndWeapon(requestData)
    if (this.getOptionControl("skin").getValue() > 0)
      reqUnlockByClient("non_standard_skin")

    actionBarInfo.cacheActionDescs(requestData.name)
  }

  function doSelectAircraft() {
    if (this.requestInProgress)
      return

    let requestData = this.getSelectedRequestData(false)
    if (!requestData)
      return

    let wasSpareWndOpened = this.openRespawnSpareWndIfNeeded(requestData)
    if (wasSpareWndOpened)
      return

    if (!this.checkCurAirAmmo(this.doSelectAircraftSkipAmmo))
      return

    this.doSelectAircraftSkipAmmo(requestData)
  }

  function openRespawnSpareWndIfNeeded(requestData) {
    if (requestData.spareUid != "")
      return false

    let crew = this.getCurCrew()
    if (crew == null)
      return false

    let unit = getAircraftByName(requestData.name)
    let canUseOnlyDailySpares = canUseOnlyDailyFreeSpares(crew.idInCountry)
    if (!canUseOnlyDailySpares && !isRespawnWithUniversalSpare(crew, unit))
      return false

    let spares = getRespawnSpares(unit, canUseOnlyDailySpares)
    if (spares.len() == 0)
      return true

    this.spareChoice = { unit, spares, hasTimer = spares.findindex(@(item) item.hasTimer()) != null }
    this.updateSpareChoiceView()
    return true
  }

  function updateSpareChoiceView() {
    setRespawnSlotbarFields({ spareChoice = this.spareChoice == null ? null : mkSpareChoiceView(this.spareChoice.spares) })
  }

  function closeSpareChoice() {
    this.spareChoice = null
    this.updateSpareChoiceView()
  }

  function onSpareUse(idx) {
    let { unit = null, spares = [] } = this.spareChoice ?? {}
    let item = spares?[idx]
    if (item == null || item.isExpired())
      return
    confirmSpare(item, unit, Callback(function() {
      if (this.spareChoice == null)
        return
      this.closeSpareChoice()
      let spareUid = item.uids[0]
      if (spareUid == DAILY_FREE_SPARE_UID && !hasDailyFreeSpares()) {
        showInfoMsgBox(loc("items/dailyUniversalSpare/noLeftSparesMsg"), "no_daily_spares_left")
        return
      }
      this.universalSpareUidForRespawn = spareUid
      this.doSelectAircraft()
    }, this))
  }

  function setSpareNoConfirm(value) {
    setSpareConfirmSkipped(value)
    this.updateSpareChoiceView()
  }

  function getSelectedRequestData(silent = true) {
    let air = this.getCurSlotUnit()
    if (!air) {
      log("getCurSlotUnit() returned null?")
      return null
    }

    if (this.prevAutoChangedUnit && this.prevAutoChangedUnit != air && this.isInAutoChangeDelay()) {
      if (!silent) {
        let msg = this.missionRules.getSpecialCantRespawnMessage(this.prevAutoChangedUnit)
        if (msg)
          addPopup(null, msg)
        this.prevUnitAutoChangeTimeMsec = -1
      }
      return null
    }

    let crew = this.getCurCrew()
    let weapon = getLastWeapon(air.name)
    let skin = getRealSkin(air.name)
    setCurSkinToHangar(air.name)
    if (!weapon || !skin) {
      log("no weapon or skin selected?")
      return null
    }

    let cantSpawnReason = this.getCantSpawnReason(crew, silent)
    if (!needSkipAvailableCrewToSelect && cantSpawnReason) {
      if (!silent)
        showInfoMsgBox(cantSpawnReason.text, cantSpawnReason.id, true)
      return null
    }

    let res = {
      name = air.name
      weapon = weapon
      skin = skin
      respBaseId = this.curRespawnBase?.id ?? -1
      idInCountry = crew.idInCountry
      spareUid = this.universalSpareUidForRespawn
      squadmateRespawnPlayerId = this.curSquadRespawnBase?.id ?? -1
      spawnOnZoneId = this.curZoneRespawnBase?.id ?? -1
    }

    if (air.isHuman()) {
      let locationName = convertLevelNameToLocation(this.missionTable.level)
      let ediff = this.getCurrentEdiff()
      let unitMRank = air.getEconomicRank(ediff)
      let team = this?.mplayerTable.team ?? 1
      let tier = getTierByMrank(locationName, team, unitMRank)
      let skins = getLocationInfantrySkins(locationName, team, tier)
      res.humanSkin <- getReleasedLocationSkin(locationName, team, tier) ?? skins?[0] ?? "default"
    }

    local bulletInd = 0;
    let bulletGroups = this.weaponsSelector?.getBulletsGroups() ?? []
    foreach (_groupIndex, bulGroup in bulletGroups) {
      let { active, bulletsCount, selectedName, maxCntPerPilon = 1 } = bulGroup
      if (!active)
        continue

      let modName = selectedName
      if (!modName)
        continue

      let count = bulletsCount * maxCntPerPilon
      if (bulGroup.canChangeBulletsCount() && count <= 0)
        continue

      if (getModificationByName(air, modName)) 
        res[$"bullets{bulletInd}"] <- modName
      else
        res[$"bullets{bulletInd}"] <- ""
      res[$"bulletCount{bulletInd}"] <- count
      res[$"bulletsWeapon{bulletInd}"] <- bulGroup.getWeaponName()
      bulletInd++;
    }
    while (bulletInd < BULLETS_SETS_QUANTITY) {
      res[$"bullets{bulletInd}"] <- ""
      res[$"bulletCount{bulletInd}"] <- 0
      res[$"bulletsWeapon{bulletInd}"] <- ""
      bulletInd++;
    }

    let editSlotbarBullets = getOverrideBullets(air);
    if (editSlotbarBullets)
      for (local i = 0; i < BULLETS_SETS_QUANTITY; i++) {
        res[$"bullets{i}"] = editSlotbarBullets?[$"bullets{i}"] ?? ""
        res[$"bulletCount{i}"] = editSlotbarBullets?[$"bulletsCount{i}"] ?? 0
        res[$"bulletsWeapon{i}"] <- editSlotbarBullets?[$"bulletsWeapon{i}"] ?? ""
      }

    local beltlessIdx = 0
    let beltlessNames = getBeltlessGunsWeapNames(air)
    for (local i = 0; i < BULLETS_SETS_QUANTITY && beltlessIdx < beltlessNames.len(); i++)
      if (res[$"bulletsWeapon{i}"] == "") {
        res[$"bulletsWeapon{i}"] = beltlessNames[beltlessIdx]
        beltlessIdx++
      }

    let optionsParams = this.getOptionsParams()

    foreach (option in respawnOptions.types) {
      if (!option.needSetToReqData || !option.isVisible(optionsParams))
        continue

      let opt = get_option(option.userOption)
      if (opt.controlType == optionControlType.LIST)
        res[opt.id] <- opt.values?[opt.value]
      else
        res[opt.id] <- opt.value
    }

    return res
  }

  function getInterpolatedSlotDelay(idInCountry, respawnBaseId) {
    let slotDelayData = this.slotDelayDataCached?[$"{idInCountry}_{respawnBaseId}"]
    if (slotDelayData == null || slotDelayData.slotDelay < 0)
      return -1
    return max(0, slotDelayData.slotDelay - ((get_time_msec() - slotDelayData.updateTime) / 1000).tointeger())
  }

  function getCantSpawnReason(crew, silent = true) {
    let unit = getCrewUnit(crew)
    if (unit == null)
      return null

    let ruleMsg = this.missionRules.getSpecialCantRespawnMessage(unit)
    if (!u.isEmpty(ruleMsg))
      return { text = ruleMsg, id = "cant_spawn_by_mission_rules" }

    if (this.isRespawn && !this.missionRules.isUnitEnabledBySessionRank(unit))
      return {
        text = loc("multiplayer/lowVehicleRank",
          { minSessionRank = calcBattleRatingFromRank(this.missionRules.getMinSessionRank()) })
        id = "low_vehicle_rank"
      }

    if (! this.haveRespawnBases)
      return { text = loc("multiplayer/noRespawnBasesLeft"), id = "no_respawn_bases" }

    let selectedSpawn = this.curSquadRespawnBase ?? this.curZoneRespawnBase ?? this.curRespawnBase
    if (!(selectedSpawn?.strongpointsHeld ?? true))
      return { text = loc("multiplayer/strongpointsNotHeldForSpawn"), id = "strongpoints_not_held_for_spawn" }

    if (!(selectedSpawn?.hasEnoughSupplies ?? true))
      return { text = loc("multiplayer/notEnoughSuppliesForSpawn"), id = "not_enough_supplies_for_spawn" }

    if (!(this.curSquadRespawnBase?.isAvailable ?? true))
      return { text = loc("multiplayer/squadRespawnUnavailable"), id = "squad_respawn_unavaliable" }

    if (!(this.curZoneRespawnBase?.isAvailable ?? true))
      return { text = loc("multiplayer/zoneRespawnUnavailable"), id = "zone_respawn_unavailable" }

    if (this.isLowNuclearEscalationStage())
      return { text = loc("multiplayer/lowEscalationStage"), id = "low_escalation_stage" }

    let blockedWeaponText = getWeaponBlockedByGameModeText(unit, getWeaponByName(unit, getLastWeapon(unit.name)))
    if (blockedWeaponText != "")
      return { text = blockedWeaponText, id = "weapon_unavailable_in_mode" }

    let overrideBullets = getOverrideBullets(unit)
    local reqAddMrank = getItemMrankReqAddMrank(unit, getWeaponByName(unit, getLastWeapon(unit.name)))
    if (overrideBullets != null)
      for (local i = 0; i < BULLETS_SETS_QUANTITY; i++) {
        let modName = overrideBullets?[$"bullets{i}"] ?? ""
        if (modName != "")
          reqAddMrank = max(reqAddMrank, getItemMrankReqAddMrank(unit, getModificationByName(unit, modName)))
      }
    else if (unit == this.getCurSlotUnit())
      foreach (bulGroup in (this.weaponsSelector?.getBulletsGroups() ?? [])) {
        let { active, bulletsCount, selectedName, maxCntPerPilon = 1 } = bulGroup
        if (!active || selectedName == "")
          continue
        if (bulGroup.canChangeBulletsCount() && bulletsCount * maxCntPerPilon <= 0)
          continue
        reqAddMrank = max(reqAddMrank, getItemMrankReqAddMrank(unit, getModificationByName(unit, selectedName)))
      }
    if (isMrankAddLocked(unit, reqAddMrank)) {
      let ediff = this.getCurrentEdiff()
      let unlockRank = calcBattleRatingFromRank(unit.getEconomicRank(ediff) + reqAddMrank)
      return { text = loc("multiplayer/mrankLoadoutBlocked", {
        minRank = format("%.1f", unlockRank)
        curRank = format("%.1f", getUnitSelectedBattleRating(unit, ediff))
      }), id = "loadout_unavailable_by_mrank" }
    }

    if (this.missionRules.isWarpointsRespawnEnabled && this.isRespawn) {
      let respawnPrice = this.getRespawnWpTotalCost()
      if (respawnPrice > 0 && respawnPrice > this.sessionWpBalance)
        return { text = loc("msg/not_enought_warpoints_for_respawn"), id = "not_enought_wp" }
    }

    if (this.missionRules.isScoreRespawnEnabled && this.isRespawn &&
      (this.curSpawnScore < shop_get_spawn_score(unit.name, getLastWeapon(unit.name),
          getUnitLastBullets(unit))))
        return { text = loc("multiplayer/noSpawnScore"), id = "not_enought_score" }

    if (this.isRespawn && !this.missionRules.canRespawnOnUnitByRageTokens(unit))
      return { text = loc("multiplayer/noRageTokens"), id = "not_enought_score" }

    if (this.missionRules.isSpawnDelayEnabled && this.isRespawn) {
      let slotDelay = this.getInterpolatedSlotDelay(crew.idInCountry, this.curRespawnBase.id)
      if (slotDelay > 0) {
        let text = loc("multiplayer/slotDelay", { time = time.secondsToString(slotDelay) })
        return { text = text, id = "wait_for_slot_delay" }
      }
    }

    if (!isCrewAvailableInSession(crew, unit, !silent)) {
      local locId = "not_available_aircraft"
      if ((getRoomUnitTypesMask() & (1 << getEsUnitType(unit))) != 0)
        locId = "crew_not_available"
      let ediff = this.getCurrentEdiff()
      return { text = getNotAvailableUnitByBRText(unit, ediff) || loc(locId),
        id = "crew_not_available" }
    }

    if (!silent)
      log($"Try to select aircraft {unit.name}")

    if (!is_crew_slot_was_ready_at_host(crew.idInCountry, unit.name, !silent)) {
      if (!silent)
        log($"is_crew_slot_was_ready_at_host return false for {crew.idInCountry} - {unit.name}")
      return { text = loc("aircraft_not_repaired"), id = "aircraft_not_repaired" }
    }

    return null
  }

  function isLowNuclearEscalationStage() {
    let missionInfo = this.missionRules.missionParams
    if (missionInfo.nuclearEscalationStage1 == 0)
      return false

    let unit = this.getCurSlotUnit()
    let totalNuclearYield = getTotalNuclearYield(unit.name, getLastWeapon(unit.name))
    if (totalNuclearYield == 0)
      return false

    return totalNuclearYield > getAllowedNuclearYield(missionInfo)
  }

  function requestAircraftAndWeapon(requestData) {
    if (this.requestInProgress)
      return

    this.aircraftCallbackPending = true
    set_aircraft_accepted_cb(this, this.aircraftAcceptedCb);
    let _taskId = requestAircraftAndWeaponWithSpare(requestData, requestData.idInCountry,
      requestData.respBaseId, requestData.spareUid)
    if (_taskId < 0) {
      set_aircraft_accepted_cb(null, null)
      this.aircraftCallbackPending = false
    }
    else {
      this.requestInProgress = true
      this.showTaskProgressBox(loc("charServer/purchase0"), function() { this.requestInProgress = false }.bindenv(this))

      this.lastRequestData = requestData
    }
  }

  function requestChangeUnitSilent() {
    let unit = this.getCurSlotUnit()
    if (!unit?.isHuman() || !this.canChangeAircraft || this.isApplyPressed) {
      this.isSilentRequestPending = false
      return
    }
    this.isSilentRequestPending = this.requestInProgress || !canRequestAircraftNow()
    if (this.isSilentRequestPending)
      return

    let requestData = this.getSelectedRequestData(true)
    if (!requestData)
      return

    this.aircraftCallbackPending = true
    set_aircraft_accepted_cb(this, this.silentAircraftAcceptedCb);
    let _taskId = requestAircraftAndWeaponWithSpare(requestData, requestData.idInCountry,
      requestData.respBaseId, requestData.spareUid)
    if (_taskId < 0) {
      set_aircraft_accepted_cb(null, null)
      this.aircraftCallbackPending = false
    }
    else {
      this.requestInProgress = true
      this.lastRequestData = requestData
    }
  }

  function silentAircraftAcceptedCb(result) {
    set_aircraft_accepted_cb(null, null)
    this.aircraftCallbackPending = false
    this.requestInProgress = false

    if (!this.isValid())
      return

    if (result == ERR_ACCEPT) {
      if (this.lastRequestData)
        respawnWndState.lastCaAircraft = this.lastRequestData.name
      this.checkReady()
      return
    }

    if (result == ERR_REJECT_SESSION_FINISHED || result == ERR_REJECT_DISCONNECTED)
      return

    log($"ChangeUnit request Error: silent aircraft accepted cb result = {result}, on request:")
    debugTableData(this.lastRequestData)
    this.lastRequestData = null
  }

  function aircraftAcceptedCb(result) {
    set_aircraft_accepted_cb(null, null)
    this.aircraftCallbackPending = false
    this.destroyProgressBox()
    this.requestInProgress = false

    if (!this.isValid())
      return

    this.reset_mp_autostart_countdown()
    if (result == ERR_ACCEPT) {
      this.onApplyAircraft(this.lastRequestData)
      updateGamercards() 
      return
    }

    if (result == ERR_REJECT_SESSION_FINISHED || result == ERR_REJECT_DISCONNECTED)
      return

    log($"Respawn Erorr: aircraft accepted cb result = {result}, on request:")
    debugTableData(this.lastRequestData)
    this.lastRequestData = null
    if (this.isSceneActive() && !checkObj(this.guiScene["char_connecting_error"]))
      showInfoMsgBox(loc($"changeAircraftResult/{result}"), "char_connecting_error")
  }

  function onApplyAircraft(requestData) {
    if (requestData)
      respawnWndState.lastCaAircraft = requestData.name

    this.checkReady()
    if (this.readyForRespawn)
      this.onApply()
  }

  function checkReady(obj = null) {
    this.onOtherOptionUpdate(obj)

    this.readyForRespawn = this.lastRequestData != null
      && u.isEqual(this.lastRequestData, this.getSelectedRequestData())

    if (!this.readyForRespawn && this.isApplyPressed)
      if (!this.doRespawnCalled)
        this.isApplyPressed = false
      else
        log("Something has changed in the aircraft selection, but too late - do_respawn was called before.")
    this.updateApplyText()
  }

  function updateFuelCustomValueText(value) {
    let customOption = get_option(USEROPT_FUEL_AMOUNT_CUSTOM)
    this.getOptionControl(customOption.id).setValueText(customOption.getValueLocText(value))
  }

  function onLoadFuelChange(obj) {
    if(this.isInUpdateLoadFuelOptions)
      return

    this.isInUpdateLoadFuelOptions = true

    let value = obj.getValue()

    let option = get_option(USEROPT_LOAD_FUEL_AMOUNT)
    let fuelAmount = option.values[value]
    let customOption = get_option(USEROPT_FUEL_AMOUNT_CUSTOM)
    this.getOptionControl(customOption.id).setValue(fuelAmount)
    this.checkReady(obj)

    this.isInUpdateLoadFuelOptions = false
  }

  function onLoadFuelCustomChange(obj) {

    let newFuelAmount = obj.getValue().tointeger()
    this.updateFuelCustomValueText(newFuelAmount)

    if(this.isInUpdateLoadFuelOptions)
      return

    this.isInUpdateLoadFuelOptions = true
    set_option(USEROPT_FUEL_AMOUNT_CUSTOM, newFuelAmount)
    let option = get_option(USEROPT_LOAD_FUEL_AMOUNT)
    let newValue = option.values.len() - 1
    set_option(USEROPT_LOAD_FUEL_AMOUNT, newValue)

    this.getOptionControl(option.id).setValue(newValue)
    this.checkReady(obj)
    this.isInUpdateLoadFuelOptions = false
  }

  function onChangeRadarModeSelectedUnit(obj) {
    set_option_radar_name(unitNameForWeapons.get(), getLastWeapon(unitNameForWeapons.get()), obj.getValue())

    this.updateOption(USEROPT_RADAR_SCAN_PATTERN_SELECTED_UNIT_SELECT, RespawnOptUpdBit.UNIT_WEAPONS)
    this.updateOption(USEROPT_RADAR_SCAN_RANGE_SELECTED_UNIT_SELECT, RespawnOptUpdBit.UNIT_WEAPONS)
  }

  function onChangeRadarScanRangeSelectedUnit(obj) {
    set_option_radar_scan_pattern_name(unitNameForWeapons.get(), getLastWeapon(unitNameForWeapons.get()), obj.getValue())

    this.updateOption(USEROPT_RADAR_SCAN_RANGE_SELECTED_UNIT_SELECT, RespawnOptUpdBit.UNIT_WEAPONS)
  }

  function onSkinSelect(obj = null) {
    this.checkReady(obj)
    this.updateSkinOptionTooltipId()
  }
  function onInfantrySkinSelect(obj = null) {
    this.checkReady(obj)
  }

  function updateApplyText() {
    let unit = this.getCurSlotUnit()
    let crew = this.getCurCrew()
    local isAvailResp = this.haveRespawnBases || this.isGTCooperative
    local tooltipText = ""
    local tooltipEndText = ""
    let infoTextsArr = []
    let costTextArr = []
    local shortCostText = "" 

    if (this.isApplyPressed)
      this.applyText = loc("mainmenu/btnCancel")
    else {
      this.applyText = loc("mainmenu/toBattle")
      tooltipText = loc("mainmenu/selectAircraftTooltip")
      if (isPC)
        tooltipEndText = format(" [%s]", loc("key/Enter"))

      if (this.haveSlotbar) {
        if (crew != null && (isRespawnWithUniversalSpare(crew, unit) || isSpareAircraftInSlot(crew.idInCountry))) {
          shortCostText = loc("icon/universalSpare")
          costTextArr.append(shortCostText)
        }

        if (this.missionRules.isScoreRespawnEnabled && unit) {
          let curScore = shop_get_spawn_score(unit.name, getLastWeapon(unit.name),
            getUnitLastBullets(unit))
          isAvailResp = isAvailResp && (curScore <= this.curSpawnScore)
          if (curScore > 0)
            costTextArr.append(loc("shop/spawnScore", { cost = curScore }))
        }

        if (this.missionRules.isWarpointsRespawnEnabled && unit) {
          let wpToSpawn = this.getRespawnUnitWpTotalCost(unit)
          isAvailResp = isAvailResp && (wpToSpawn <= this.sessionWpBalance)
        }

        let reqUnitSpawnRageTokens = unit != null ? this.missionRules.getUnitSpawnRageTokens(unit) : 0
        if (reqUnitSpawnRageTokens > 0) {
          isAvailResp = isAvailResp && reqUnitSpawnRageTokens <= this.curSpawnRageTokens
          costTextArr.append(loc("shop/spawnScore", { cost = reqUnitSpawnRageTokens }))
        }

        let selectedSpawn = this.curSquadRespawnBase ?? this.curZoneRespawnBase ?? this.curRespawnBase
        if (!(selectedSpawn?.strongpointsHeld ?? true)) {
          isAvailResp = false
          costTextArr.append(loc("respawn/strongpointsNotHeld"))
        }

        if (!(selectedSpawn?.hasEnoughSupplies ?? true)) {
          isAvailResp = false
          costTextArr.append(loc("respawn/notEnoughSupplies"))
        }

        if (!(this.curSquadRespawnBase?.isAvailable ?? true)) {
          isAvailResp = false
          costTextArr.append(loc("respawn/squadSpawnBlocked"))
        }

        if (!(this.curZoneRespawnBase?.isAvailable ?? true)) {
          isAvailResp = false
          costTextArr.append(loc("respawn/zoneRespawnBlocked"))
        }

        if (this.leftRespawns > 0)
          infoTextsArr.append(loc("respawn/leftRespawns", { num = this.leftRespawns.tostring() }))

        infoTextsArr.append(this.missionRules.getRespawnInfoTextForUnit(unit))
        let isRulesRespAvailable = this.missionRules.isRespawnAvailable(unit)
        isAvailResp = isAvailResp && isRulesRespAvailable && !this.isLowNuclearEscalationStage()
          && isSelectedWeaponAllowedByGameModeRestrictions(unit)
      }
    }

    local isCrewDelayed = false
    if (this.missionRules.isSpawnDelayEnabled && unit) {
      let slotDelay = get_slot_delay(unit.name, this.curRespawnBase?.id ?? 0)
      isCrewDelayed = slotDelay > 0
    }

    

    local battleBtnText = this.applyText 

    if (shortCostText.len()) {
      let shortToBattleText = loc("mainmenu/toBattle/short")
      battleBtnText = $"{shortToBattleText} {shortCostText}"
    }

    let comma = loc("ui/comma")

    let costText = comma.join(costTextArr, true)
    if (costText.len())
      this.applyText = "".concat(this.applyText, loc("ui/parentheses/space", { text = costText }))

    let infoText = comma.join(infoTextsArr, true)
    if (infoText.len())
      this.applyText = "".concat(this.applyText, loc("ui/parentheses/space", { text = infoText }))

    let isActive = isAvailResp && !isCrewDelayed
    let style = this.isApplyPressed ? "cancel"
      : shortCostText.len() ? "purchase"
      : null
    this.selectBtnState = {
      isActive
      style
      tooltip = this.isSpectate ? tooltipText : "".concat(tooltipText, tooltipEndText)
      hasEnterKey = !this.isSpectate
    }
    this.selectBtnText = this.applyText
    this.updateSelectButton()
    setRespawnSlotbarFields({ spawnButton = crew == null || !this.canChangeAircraft ? null
      : { text = removeTextareaTags(battleBtnText), isActive, style } })
  }

  canShowSelect = @() this.showButtons && this.isRespawn && !this.isNoRespawns && !this.stayOnRespScreen
    && !this.doRespawnCalled

  function updateSelectButton() {
    setRespawnField("selectButton", !this.canShowSelect() || this.selectBtnState == null ? null
      : this.selectBtnState.__merge({ text = removeTextareaTags(this.selectBtnText) }))
  }

  function setApplyPressed() {
    this.isApplyPressed = !this.isApplyPressed
    this.updateApplyText()
  }

  function onApply() {
    if (this.doRespawnCalled)
      return

    if (!this.haveSlotbar) {
      doRespawnPlayer()
      return
    }

    if (!this.haveSlots || this.leftRespawns == 0) {
      if (this.isNoRespawns)
        addPopup(null, this.noRespText)
      return
    }

    this.reset_mp_autostart_countdown()
    this.checkReady()
    if (this.readyForRespawn) {
      if (this.isApplyPressed && this.universalSpareUidForRespawn != "")
        this.universalSpareUidForRespawn = ""
      this.setApplyPressed()
    }
    else if (this.canChangeAircraft && !this.isApplyPressed && canRequestAircraftNow())
      this.doSelectAircraft()
  }

  function checkCurAirAmmo(applyFunc) {
    if (!this.weaponsSelector)
      return true

    if (this.weaponsSelector.canChangeBulletsCount())
      return this.weaponsSelector.checkChosenBulletsCount(this, Callback(@() applyFunc(), this))

    let air = this.getCurSlotUnit()
    if (!air)
      return true

    let textArr = []
    local zero = false;

    let weapon = getLastWeapon(air.name)
    if (weapon) {
      let weaponText = getAmmoAmountData(air, weapon, AMMO.WEAPON)
      if (weaponText.warning) {
        textArr.append("".concat(getWeaponNameText(air.name, false, -1, loc("ui/comma")), weaponText.text))
        if (!weaponText.amount)
          zero = true
      }
    }

    let bulletGroups = this.weaponsSelector.getBulletsGroups()
    foreach (_groupIndex, bulGroup in bulletGroups) {
      if (!bulGroup.active)
        continue
      let modifName = bulGroup.selectedName
      if (modifName == "")
        continue

      let modificationText = getAmmoAmountData(air, modifName, AMMO.MODIFICATION)
      if (!modificationText.warning)
        continue

      textArr.append("".concat(getModificationName(air, modifName), modificationText.text))
      if (!modificationText.amount)
        zero = true
    }

    if (!zero && !isGameModeWithSpendableWeapons())
      return true

    if (textArr.len() && (zero || !get_gui_option(USEROPT_SKIP_WEAPON_WARNING))) { 
      let controller = this.weakref()
      loadHandler(WeaponWarningHandler,
        {
          parentHandler = this.holder
          message = loc(zero ? "msgbox/zero_ammo_warning" : "controls/no_ammo_left_warning")
          list = "\n".join(textArr)
          ableToStartAndSkip = !zero
          function onStartPressed() {
            let respawn = controller.ref()
            if (respawn?.isSceneActive())
              applyFunc.call(respawn)
          }
        })
      return false
    }
    return true
  }

  function checkCurUnitSkin(applyFunc) {
    let unit = this.getCurSlotUnit()
    if (!unit)
      return true

    let skinId = this.getSelSkin()
    if (!skinId)
      return true

    let diffCode = get_mission_difficulty_int()

    let curPresetId = contentPreset.getCurPresetId(diffCode)
    let newPresetId = contentPreset.getPresetIdBySkin(diffCode, unit.name, skinId)
    if (newPresetId == curPresetId)
      return true

    if (contentPreset.isAgreed(diffCode, newPresetId)) { 
      contentPreset.setPreset(diffCode, newPresetId, false)
      return true
    }

    let controller = this.weakref()
    loadHandler(SkipableMsgBox, {
      parentHandler = this.holder
      function onStartPressed() {
        let respawn = controller.ref()
        if (!respawn?.isSceneActive())
          return
        contentPreset.setPreset(diffCode, newPresetId, true)
        applyFunc.call(respawn)
      }
      message = " ".concat(
        loc("msgbox/optionWillBeChanged/content_allowed_preset"),
        loc("msgbox/optionWillBeChanged", {
          name     = colorize("userlogColoredText", loc("options/content_allowed_preset"))
          oldValue = colorize("userlogColoredText", loc($"content/tag/{curPresetId}"))
          newValue = colorize("userlogColoredText", loc($"content/tag/{newPresetId}"))
        }),
        loc("msgbox/optionWillBeChanged/comment"))
    })
    return false
  }

  function use_autostart() {
    if (!(get_game_type() & GT_AUTO_SPAWN))
      return false;
    let crew = this.getCurCrew()
    if (this.isSpectate || !crew || !respawnWndState.beforeFirstFlightInSession || this.missionRules.isWarpointsRespawnEnabled)
      return false;

    let air = this.getCurSlotUnit()
    if (!air)
      return false

    return !isSpareAircraftInSlot(crew.idInCountry) &&
      is_crew_slot_was_ready_at_host(crew.idInCountry, air.name, false)
  }

  function onUpdate(dt) {
    if (this.needCheckSlotReady)
      this.checkCrewAccessChange()

    this.updateSwitchSpectatorTarget(dt)
    if (this.missionRules.isSpawnDelayEnabled)
      this.updateSlotDelays()
    this.updateRespawnBasesLockState()

    if (this.isSilentRequestPending && canRespawnCaNow())
      this.requestChangeUnitSilent()

    this.updateSpawnScore(false)
    this.updateSpawnRageTokens(false)

    this.autostartTimer += dt;
    this.secondTimer -= dt
    if (this.secondTimer <= 0) {
      this.secondTimer = 1.0
      this.updateRentedSlots()
      this.updateOrder()
    }

    let countdown = get_mp_respawn_countdown()
    this.updateCountdown(countdown)

    this.updateTimeToKick(dt)
    this.updateTables(dt)
    this.setInfo()

    if (this.use_autostart() && this.get_mp_autostart_countdown() <= 0 && !this.isApplyPressed) {
      this.onApply()
      return
    }

    this.updatePoiField()
    this.updateRespawnBaseTimerText()
    this.updateMissionObjectives()
    if (this.spareChoice?.hasTimer)
      this.updateSpareChoiceView()

    if (this.isApplyPressed) {
      if (this.checkSpawnInterrupt())
        return

      if (canRespawnCaNow() && countdown < -100) {
        disableFlightMenu(false)
        if (this.respawnRecallTimer < 0) {
          this.respawnRecallTimer = 3.0
          this.doRespawn()
        }
        else
          this.respawnRecallTimer -= dt
      }
    }

    if (this.isRespawn && this.isSpectate)
      this.updateSpectatorName()

    if (this.isRespawn && get_mission_status() > MISSION_STATUS_RUNNING)
      quit_to_debriefing()
  }

  function onMapUpdate() {
    this.updateTacticalMapHint()
    this.setMapCursor(isPointSettingMode() ? "pointOfInterest" : "normal")
  }

  function updateOrder() {
    this.onOrderTimerUpdate()
    if (!(respawnItems.get()?.btn_activateorder.shown ?? false))
      return
    setRespawnItem("btn_activateorder", "value", getActivateButtonLabel())
    setRespawnItem("btn_activateorder", "enabled", orderCanBeActivated())
  }

  function updateTimeToKickAlert(dt) {
    let timeToKickValue = getMpKickCountdown()
    let isKickAlert = timeToKickValue > 0 && get_time_to_kick_show_alert() >= timeToKickValue && !this.isSpectate
    setRespawnField("isKickAlert", isKickAlert)
    let curTime = get_time_msec()
    if (isKickAlert && ((curTime - 1000 * dt) / 1000).tointeger() != (curTime / 1000).tointeger())
      this.guiScene.playSound("kick_alert")
  }

  function doRespawn() {
    log("doRespawnPlayer called")
    this.doRespawnCalled = doRespawnPlayer()
    if (!this.doRespawnCalled) {
      this.onApply()
      showInfoMsgBox(loc("msg/error_when_try_to_respawn"), "error_when_try_to_respawn", true)
      return
    }

    if (respawnWndState.beforeFirstFlightInSession)
      this.saveFirstSessionUnit()
    respawnWndState.beforeFirstFlightInSession = false
    broadcastEvent("PlayerSpawn", this.lastRequestData)
    if (this.lastRequestData) {
      if (this.lastRequestData.spareUid != "") {
        markUsedItemCount(itemType.UNIVERSAL_SPARE, this.lastRequestData.spareUid)
        this.universalSpareUidForRespawn = ""
      }
      this.lastSpawnUnitName = this.lastRequestData.name
      let requestedWeapon = this.lastRequestData.weapon
      if (!(this.lastSpawnUnitName in usedPlanes))
        usedPlanes[this.lastSpawnUnitName] <- []
      if (!isInArray(requestedWeapon, usedPlanes[this.lastSpawnUnitName]))
        usedPlanes[this.lastSpawnUnitName].append(requestedWeapon)
      this.lastRequestData = null

      if(this.missionRules instanceof AdditionalUnits)
        setUnitUsed(this.lastSpawnUnitName)
    }
    this.updateButtons()
    selectRespawnBase(-1)
  }

  function checkSpawnInterrupt() {
    if (!this.doRespawnCalled || !this.isRespawn)
      return false

    let unit = getAircraftByName(this.lastRequestData?.name ?? this.lastSpawnUnitName)
    if (!unit || this.missionRules.getUnitLeftRespawns(unit) != 0)
      return false

    defer(function() {
      if (!(this?.isSceneActive() ?? false) || !this.doRespawnCalled)
        return

      let msg = loc("multiplayer/noTeamUnitLeft",
                        { unitName = this.lastSpawnUnitName.len() ? getUnitName(this.lastSpawnUnitName) : "" })
      this.reinitScreen()
      addPopup(null, msg)
    }.bindenv(this))
    return true
  }

  function updateSlotDelays(forceUpdate = false) {
    if (!checkObj(this.scene))
      return

    let crews = getCrewsListByCountry(get_local_player_country())
    let currentIdInCountry = this.getCurCrew()?.idInCountry
    let respawnBaseId = this.curRespawnBase?.id ?? 0
    let syncRecvTime = getSpawnDelayTimesRecvTime()
    foreach (crew in crews) {
      let idInCountry = crew.idInCountry
      let cacheKey = $"{idInCountry}_{respawnBaseId}"
      let curSlotDelay = get_slot_delay_by_slot(idInCountry, respawnBaseId)
      local slotDelayChanged = false
      if (!(cacheKey in this.slotDelayDataCached)) {
        this.slotDelayDataCached[cacheKey] <- {
          slotDelay = curSlotDelay
          updateTime = curSlotDelay >= 0 ? syncRecvTime : 0
        }
        slotDelayChanged = curSlotDelay >= 0
      }
      else {
        let slotDelayData = this.slotDelayDataCached[cacheKey]
        if (slotDelayData.slotDelay != curSlotDelay) {
          slotDelayData.slotDelay = curSlotDelay
          slotDelayData.updateTime = syncRecvTime
          slotDelayChanged = true
        }
      }

      let slotDelayData = this.slotDelayDataCached[cacheKey]
      if (slotDelayData.slotDelay < 0 && !slotDelayChanged && !forceUpdate)
        continue

      if (currentIdInCountry == idInCountry)
        this.updateApplyText()
      this.updateCrewSlot(crew)
    }

  }

  function updateRespawnBasesLockState() {
    let crew = this.getCurCrew()
    if (!crew)
      return
    let crewId = crew.idInCountry
    let syncRecvTime = getSpawnDelayTimesRecvTime()
    let prevState = this.lastRespawnBaseLockState
    if (prevState != null && prevState.crewId == crewId && prevState.recvTime == syncRecvTime)
      return

    let unit = getCrewUnit(crew)
    if (!unit)
      return

    let lockedBaseIds = {}
    foreach (baseId, delay in respawnBases.getPerBaseRespawnDelays(this.respawnBasesList, unit.name))
      if (delay > 0)
        lockedBaseIds[baseId] <- true

    let lockStateChanged = prevState == null || prevState.crewId != crewId
      || !u.isEqual(prevState.lockedBaseIds, lockedBaseIds)
    this.lastRespawnBaseLockState = {
      crewId = crewId
      recvTime = syncRecvTime
      lockedBaseIds = lockedBaseIds
    }
    if (!lockStateChanged)
      return

    defer(function() {
      if (this?.isValid()) {
        this.updateOptions(RespawnOptUpdBit.RESPAWN_BASES)
        this.updateRespawnOptionsTooltip()
      }
    }.bindenv(this))
  }

  
  updateCrewSlot = @(crew) this.getSlotbar()?.updateCrew(crew, this.getSlotbarParams())

  updateAirCard = @() setRespawnField("airCard", this.airCardUnit == null ? null : getUnitSlotView(this.airCardUnit, {
    showBR        = hasFeature("SlotbarShowBattleRating")
    getEdiffFunc  = this.getCurrentEdiff.bindenv(this)
  }))

  
  function updateRentedSlots() {
    if (this.airCardUnit?.isRented() ?? false)
      this.updateAirCard()
    foreach (slot in this.getSlotbar()?.getSlotsData() ?? [])
      if (slot.unit.isRented())
        this.updateCrewSlot(slot.crew)
  }

  function updateAllCrewSlots() {
    foreach (crew in getCrewsListByCountry(get_local_player_country()))
      this.updateCrewSlot(crew)

    this.slotsCostSum = this.getSlotsSpawnCostSumNoWeapon()
  }

  function updateCrewSlotsOfUnit(unitName) {
    foreach (slot in this.getSlotbar()?.getSlotsData(unitName) ?? [])
      this.updateCrewSlot(slot.crew)
  }

  function onEventCrewsListChanged(_p) {
    defer(function() {
      if (this?.isValid() && this.getSlotbar()?.isCrewsListChanged())
        this.doWhenActiveOnce("reinitSlotbar")
    }.bindenv(this))
  }

  onEventSlotbarPresetChangedWithoutProfileUpdate = @(_p) this.doWhenActiveOnce("reinitSlotbar")
  onEventCrewsOrderChanged = @(_p) this.doWhenActiveOnce("reinitSlotbar")
  onEventCrewSkillsChanged = @(p) p?.crew == null ? null : this.updateCrewSlot(p.crew)
  onEventQualificationIncreased = @(p) p?.unit == null ? null : this.updateCrewSlotsOfUnit(p.unit.name)
  onEventUniversalSpareActivated = @(p) this.updateCrewSlotsOfUnit(p.unit.name)
  onEventSparePurchased = @(p) this.updateCrewSlotsOfUnit(p.unit.name)
  onEventAllModificationsPurchased = @(p) this.updateCrewSlotsOfUnit(p.unit.name)
  onEventUnitBulletsChanged = @(p) this.updateCrewSlotsOfUnit(p.unit.name)
  onEventUnitRepaired = @(_p) this.getSlotbar()?.refresh()
  onEventUnitMrankSelectionChanged = @(_p) this.getSlotbar()?.refresh()
  onEventMpChatModeChanged = @(_p) this.updateWindowChat()

  function get_mp_autostart_countdown() {
    let countdown = this.autostartTime - this.autostartTimer;
    return ceil(countdown);
  }
  function reset_mp_autostart_countdown() {
    this.autostartTimer = 0;
  }

  function showLoadAnim(show) {
    setRespawnField("isLoadAnim", show)

    if (show)
      this.reset_mp_autostart_countdown();
  }

  function updateButtons(show = null, checkShowChange = false) {
    if ((checkShowChange && show == this.showButtons) || !checkObj(this.scene))
      return

    if (show != null)
      this.showButtons = show

    let canUseUnlocks = (get_game_type() & GT_USE_UNLOCKS) != 0
    let buttons = {
      btn_spectator =       this.showButtons && this.isRespawn && this.isFriendlyUnitsExists && (!this.isSpectate || is_has_multiplayer())
      btn_mpStat =          this.showButtons && this.isRespawn && is_has_multiplayer()
      btn_QuitMission =     this.showButtons && this.isRespawn && this.isNoRespawns && g_mis_loading_state.isReadyToShowRespawn()
      btn_back =            this.showButtons && useTouchscreen && !this.isRespawn
      btn_activateorder =   this.showButtons && this.isRespawn && showActivateOrderButton() && (!this.isSpectate || !showConsoleButtons.get())
      btn_personal_tasks =  this.showButtons && this.isRespawn && canUseUnlocks
    }
    foreach (id, value in buttons)
      setRespawnItem(id, "shown", value)
    this.updateSelectButton()

    setRespawnField("hasAttentionHint", !showConsoleButtons.get() && !this.isRespawn)
    
    setRespawnField("canSetPoi", (this.isSpectate || !this.canShowSelect()) && hasSightStabilization())
    setRespawnField("hasAssistantQr", this.showButtons && this.isRespawn && isAssistantMapEnabled() && isAssistantMapAvailable())

    let presets = getHudIconsPresetsList()
    let isShowIconPresets = is_allow_to_choose_hud_icon_preset() && presets != null && presets.len() > 1
    let iconPresets = !isShowIconPresets ? null : {
      items = presets.map(@(p) { text = loc($"iconPreset/{p}") })
      cur = presets.indexof(getCurHudIconsPreset()) ?? 0
    }
    setRespawnField("iconPresets", iconPresets)

    setRespawnField("showMapTooltips", get_gui_option_in_mode(USEROPT_SHOW_HUD_MAP_TOOLTIP, OPTIONS_MODE_GAMEPLAY, true))
  }

  function updateCountdown(countdown) {
    let isLoadingUnitModel = !this.stayOnRespScreen && !canRequestAircraftNow()
    this.showLoadAnim(!this.isGTCooperative
      && (isLoadingUnitModel || !g_mis_loading_state.isReadyToShowRespawn()))
    this.updateButtons(!isLoadingUnitModel, true)

    if (isLoadingUnitModel || !this.use_autostart())
      this.reset_mp_autostart_countdown();

    if (this.stayOnRespScreen)
      return

    local btnText = this.applyText
    if (countdown > 0 && this.readyForRespawn && this.isApplyPressed)
      btnText = "".concat(btnText, loc("ui/parentheses/space", { text = "".concat(countdown, loc("mainmenu/seconds")) }))
    this.selectBtnText = btnText
    this.updateSelectButton()

    let autostartCountdown = this.get_mp_autostart_countdown()
    local text = ""
    if (this.use_autostart() && autostartCountdown > 0 && autostartCountdown <= this.autostartShowTime)
      text = colorize(autostartCountdown <= this.autostartShowInColorTime ? "@warningTextColor" : "@activeTextColor",
        "".concat(loc("mainmenu/autostartCountdown"), " ", autostartCountdown, loc("mainmenu/seconds")))
    setRespawnField("autostartText", resolveColorTags(text))
  }

  updateWindowChat = @() setWindowChatFields(getWindowChatFields(this.isRespawn)
    .__update({ isInputOnRequest = this.isSpectate }))

  function updateSpectatorRotationForced(isRespawnSceneActive = null) {
    if (isRespawnSceneActive == null)
      isRespawnSceneActive = this.isSceneActive()
    force_spectator_camera_rotation(isRespawnSceneActive && this.isSpectate)
  }

  function setSpectatorMode(is_spectator, forceShowInfo = false) {
    let modeChanged = this.isSpectate != is_spectator
    if (!modeChanged && !forceShowInfo)
      return
    let isSpectatorStart = is_spectator && modeChanged

    updateExtWatched({isInRespawnSpectatorMode = is_spectator})

    this.isSpectate = is_spectator
    setRespawnField("isSpectate", is_spectator)
    
    this.clearTooltipCards(modeChanged)
    this.showSpectatorInfo(is_spectator)
    this.updateSpectatorRotationForced()

    this.shouldBlurSceneBg = !this.isSpectate ? needUseHangarDof() : false
    handlersManager.updateSceneBgBlur()

    this.updateTacticalMapUnitType()

    if (is_spectator) {
      setRespawnItem("btn_spectator", "value", this.canChangeAircraft ? loc("multiplayer/changeAircraft") : loc("multiplayer/backToMap"))
      this.updateSpectatorName()
    }
    else
      setRespawnItem("btn_spectator", "value", loc("multiplayer/spectator"))
    foreach (id in ["btn_spectator_prev", "btn_spectator_next", "btn_spectator_hide_hud"])
      setRespawnItem(id, "shown", is_spectator)
    this.showWeapons()

    
    if (isSpectatorStart)
      setWindowChatFields({ tab = CHAT_TAB })
    this.updateWindowChat()

    onSpectatorMode(is_spectator)

    this.updateApplyText()
    this.updateControlsAllowMask()
  }

  function updateControlsAllowMask() {
    this.switchControlsAllowMask(
      !this.isRespawn ? (
        CtrlsInGui.CTRL_ALLOW_TACTICAL_MAP |
        CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD |
        CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY |
        CtrlsInGui.CTRL_IN_TACTICAL_MAP
        )
      : this.isSpectate ? (this.isChatInputOpen ? CtrlsInGui.CTRL_IN_MP_CHAT : CtrlsInGui.CTRL_ALLOW_SPECTATOR)
      : CtrlsInGui.CTRL_ALLOW_NONE)
  }

  function setChatInputOpen(isOpen) {
    this.isChatInputOpen = isOpen
    this.updateControlsAllowMask()
  }

  function showSpectatorInfo(status) {
    if (!checkObj(this.scene))
      return

    setRespawnField("title", status ? "" : getCurMpTitle())
    this.setSceneMissionEnviroment()
    this.updateButtons()
  }

  getEndTimeObj = @() mkTextFieldObj("timeEnd")
  getScoreLimitObj = @() mkTextFieldObj("scoreLimit")
  getTimeToKickObj = @() mkTextFieldObj("timeToKick")
  getRaceCheckpointsObj = @() mkTextFieldObj("raceCheckpoints")

  function updateSpectatorName() {
    if (!checkObj(this.scene))
      return

    let name = getSpectatorTargetName()
    if (name == this.lastSpectatorTargetName)
      return
    this.lastSpectatorTargetName = name

    let title = getSpectatorTargetTitle()
    let text = $"{name} {title}"

    let targetId = getSpectatorTargetId()
    let player = get_mplayer_by_id(targetId)
    let color = player != null ? get_mplayer_color(player) : "teamBlueColor"

    setRespawnField("spectatorName", resolveColorTags(colorize(color, text)))
  }

  function onEmptyChatEntered() {
    if (!this.isSpectate)
      this.onApply()
  }

  function onGamemenuEsc(obj) {
    if (!this.isChatInputOpen)
      return this.onGamemenu(obj)
    this.setChatInputOpen(false)
    eventbus_send("windowChat.closeInput")
  }

  function onGamemenu(_obj) {
    if (this.openDargModals > 0)
      return
    if (this.showHud())
      return; 

    if (this.spareChoice != null) {
      this.closeSpareChoice()
      return
    }

    if (this.weaponsSelector?.chooser != null) {
      this.weaponsSelector.closeChooser()
      return
    }

    if (!this.isRespawn) {
      if (!get_gui_option(USEROPT_HOLD_BUTTON_FOR_TACTICAL_MAP))
        defer(function() {
          if (this == null)
            return
          this.goBack()
        }.bindenv(this))
      return
    }

    if (!canRequestAircraftNow())
      return

    if (this.isSpectate && this.onSpectator() && hasAvailableSlots())
      return

    defer(function() {
      if (!this.isSceneActive())
        return
      disableFlightMenu(false)
      gui_start_flight_menu()
    }.bindenv(this))
  }

  function onSpectator(_obj = null) {
    if (!canRequestAircraftNow() || !this.isRespawn)
      return false
    this.setSpectatorMode(!this.isSpectate)
    return true
  }

  function setHudVisibility(_obj) {
    if (!this.isSpectate || !checkObj(this.scene))
      return

    show_hud(!respawnScreen.get().isHudShown)
  }

  function showHud() {
    if (!checkObj(this.scene) || respawnScreen.get().isHudShown)
      return false
    show_hud(true)
    return true
  }

  function updateSwitchSpectatorTarget(dt) {
    this.spectator_switch_timer -= dt;

    if (this.spectator_switch_direction == ESwitchSpectatorTarget.E_DO_NOTHING)
      return; 
    if (this.spectator_switch_timer <= 0) {
      switchSpectatorTarget(this.spectator_switch_direction == ESwitchSpectatorTarget.E_NEXT);
      this.updateSpectatorName();

      this.spectator_switch_direction = ESwitchSpectatorTarget.E_DO_NOTHING;
      this.spectator_switch_timer = this.spectator_switch_timer_max;
    }
  }
  function switchSpectatorTargetToNext() {
    if (this.spectator_switch_direction == ESwitchSpectatorTarget.E_NEXT)
      return; 
    if (this.spectator_switch_direction == ESwitchSpectatorTarget.E_PREV) {
      this.spectator_switch_direction = ESwitchSpectatorTarget.E_DO_NOTHING; 
      return;
    }
    this.spectator_switch_direction = ESwitchSpectatorTarget.E_NEXT;
  }
  function switchSpectatorTargetToPrev() {
    if (this.spectator_switch_direction == ESwitchSpectatorTarget.E_PREV)
      return; 
    if (this.spectator_switch_direction == ESwitchSpectatorTarget.E_NEXT) {
      this.spectator_switch_direction = ESwitchSpectatorTarget.E_DO_NOTHING; 
      return;
    }
    this.spectator_switch_direction = ESwitchSpectatorTarget.E_PREV;
  }

  function onHideHUD(_obj) {
    show_hud(false)
  }

  function clearTooltipCards(closeHeld = false) {
    eventbus_send("respawn.hideTooltipCard", { closeHeld })
  }

  function onShowHud(show = true, _needApplyPending = false) { 
    if (!this.isSceneActive())
      return

    if (respawnScreen.get().isHudShown == show)
      return

    this.clearTooltipCards(true)
    setRespawnField("isHudShown", show)
  }

  function onSpectatorNext(_obj) {
    if (!canRequestAircraftNow())
      return
    if (this.isRespawn && this.isSpectate)
      this.switchSpectatorTargetToNext();
  }

  function onSpectatorPrev(_obj) {
    if (!canRequestAircraftNow())
      return
    if (this.isRespawn && this.isSpectate)
      this.switchSpectatorTargetToPrev();
  }

  function onForcedSetHudType() {
    let slotUnit = this.getCurSlotUnit()
    let unitName = this.isRespawn ? (slotUnit?.name ?? getActionBarUnitName()) : getActionBarUnitName()
    if (unitName == null || unitName == "")
      return

    local curHudType = getCachedMapHudType(unitName) ?? getCurHudType()
    if (curHudType == HUD_TYPE_UNKNOWN && slotUnit)
      curHudType = slotUnit.unitType.hudTypeCode

    let nextUnitType = this.getNextType(curHudType)
    setForcedHudType(nextUnitType)
    setCachedMapHudType(unitName, nextUnitType)
    this.updateHudTypeButtonImg(nextUnitType)
  }

  function onSetPointOfInterest() {
    setAllowMoveCenter(false)
    if (isPointOfInterestSet()) {
      resetPointOfInterest()
      this.resetPointOfInterestMode()
      return
    }
    let isPointSettingModeOn = !isPointSettingMode()
    setPointSettingMode(isPointSettingModeOn)
    this.setMapCursor(isPointSettingModeOn ? "pointOfInterest" : "normal")
    this.updatePoiField()
  }

  function onTooltipsVisible(value) {
    set_gui_option_in_mode(USEROPT_SHOW_HUD_MAP_TOOLTIP, value, OPTIONS_MODE_GAMEPLAY)
    setRespawnField("showMapTooltips", value)
  }

  function onHudIconPresetSelect(idx) {
    let presets = getHudIconsPresetsList()
    if (idx < 0 || idx >= presets.len())
      return
    setHudIconsPreset(presets[idx])
    setRespawnField("iconPresets", respawnScreen.get().iconPresets?.__merge({ cur = idx }))
  }

  function onRespawnScreenClick() {
    if (isPointSettingMode())
      this.resetPointOfInterestMode()
  }

  function onMpStatScreen(_obj) {
    if (!canRequestAircraftNow())
      return

    defer(function() {
      if (!this.isSceneActive())
        return
      disableFlightMenu(false)
      guiStartMPStatScreen()
    }.bindenv(this))
  }

  function getCurrentEdiff() {
    return events.getCurBattleEdiff()
  }

  function onQuitMission(_obj) {
    quitMission()
  }

  onPersonalTasksOpen = @() openPersonalTasks(this.holder)
  onAssistantMapQrCode = @() guiStartAssistantMapQrWindow()

  function goBack() {
    if (!this.isRespawn && this.isSceneActive())
      closeIngameGui()
  }

  function onEventUpdateEsFromHost(_p) {
    if (this.isSceneActive())
      this.reinitScreen({})
  }

  function onEventUnitWeaponChanged(p) {
    let { unitName } = p
    this.clearCacheSpawnScore(unitName)
    let crew = this.getCurCrew()
    let unit = getCrewUnit(crew)
    if (!unit)
      return

    this.updateCrewSlotsOfUnit(unitName)
    if (this.missionRules.hasRespawnCost)
      this.updateCrewSlot(crew)

    this.updateSelectedUnitWeight(unit)
    this.updateUnitInfo(unit)
    this.updateOptions(RespawnOptUpdBit.UNIT_WEAPONS)
    this.slotsCostSum = this.getSlotsSpawnCostSumNoWeapon()
    this.checkReady()

    this.requestChangeUnitSilent()
  }

  function onEventBulletsGroupsChanged(p) {
    let { unit } = p
    this.clearCacheSpawnScore(unit.name)
    let crew = this.getCurCrew()
    if (this.missionRules.hasRespawnCost)
      this.updateCrewSlot(crew)
    this.slotsCostSum = this.getSlotsSpawnCostSumNoWeapon()
    this.checkReady()
  }

  function onEventBulletsCountChanged(_p) {
    this.checkReady()
  }

  function onSwitchChatSize() {
    let isChatFullSize = !respawnScreen.get().isChatFullSize
    setRespawnField("isChatFullSize", isChatFullSize)
    saveLocalByScreenSize("isRespawnChatFullSize", isChatFullSize)
  }

  function checkUpdateCustomStateRespawns() {
    if (!this.isSceneActive())
      return 

    let newRespawnMask = this.missionRules.getCurCrewsRespawnMask()
    if (!this.customStateCrewAvailableMask && newRespawnMask) {
      this.reinitScreen({})
      return
    }

    if (this.customStateCrewAvailableMask == newRespawnMask)
      return this.updateApplyText() 

    this.updateLeftRespawns()
    this.reinitSlotbar()
  }

  function onEventMissionCustomStateChanged(_p) {
    this.doWhenActiveOnce("checkUpdateCustomStateRespawns")
    this.doWhenActiveOnce("updateAllCrewSlots")
    this.doWhenActiveOnce("updateUnitsLeft")
  }

  function onEventMyCustomStateChanged(_p) {
    this.doWhenActiveOnce("checkUpdateCustomStateRespawns")
    this.doWhenActiveOnce("updateAllCrewSlots")
    this.doWhenActiveOnce("updateUnitsLeft")
  }

  function onEventHudTypeSwitched(newHudType) {
    let unitName = getActionBarUnitName()
    let defaultHudType = unitName != ""
      ? unitTypeByHudUnitType?[newHudType].hudTypeCode ?? HUD_TYPE_UNKNOWN
      : HUD_TYPE_UNKNOWN
    let cached = unitName != "" ? getCachedMapHudType(unitName) : null
    let hudType = cached ?? defaultHudType
    applyMapHudType(hudType, cached != null)
    this.updateHudTypeButtonImg(hudType)
  }

  function updateSkinOptionTooltipId() {
    let unit = this.getCurSlotUnit()
    if (!unit)
      return
    let skinId = this.getSelSkin()
    if (!skinId)
      return
    setRespawnItem("skin", "tooltipId", getTooltipType("DECORATION").getTooltipId($"{unit.name}/{skinId}", UNLOCKABLE_SKIN, {
      hideDesignedFor = true
      hideUnlockInfo = true
    }))
  }

  function onSelectAdditionalUnit(newUnitName) {
    if(isLockedUnit(newUnitName))
      return
    updateUnitSelection(newUnitName)

    this.getSlotbar().fullUpdate()
    let slotsData = this.getSlotbar().getSlotsData(newUnitName)
    if (slotsData.len() == 0)
      return

    this.getSlotbar().selectCrew(slotsData[0].crew.idInCountry)
  }

  function getFirstSessionUnit(country) {
    return respawnWndState.firstSessionUnits?[country].unit
  }

  function loadFirstSessionUnitSlot(country) {
    if (!this.haveSlotbar)
      return -1

    let unit = this.getFirstSessionUnit(country)
    if (unit == null)
      return -1
    let crewsList = getCrewsListByCountry(country)
    foreach (crew in crewsList)
      if (crew?.aircraft == unit)
        return crew.idInCountry
    return -1
  }

  function saveFirstSessionUnit() {
    if (!this.haveSlotbar)
      return
    let slotbar = this.getSlotbar()
    let country = slotbar?.getForcedCountry()
    if (!slotbar || !country)
      return

    let crewsList = getCrewsListByCountry(country)
    foreach (crew in crewsList)
      if (crew.idInCountry == slotbar.curSlotIdInCountry) {
        respawnWndState.firstSessionUnits[country] <- { unit = crew.aircraft }
        break
      }
  }

  function getSaveSpawnForMissionValue() {
    return get_option(USEROPT_SAVE_AIRCRAFT_SPAWN).value
  }

  function saveAircraftSpawnForMission(_obj = null) {
    if (!this.isRespawn)
      return
    let control = this.getOptionControl("respawn_base")
    let idx = control.isValid() ? control.getValue() : 0
    let spawn = this.respawnBasesList?[idx]
    if (!spawn)
      return

    let save = this.getOptionControl("save_aircraft_spawn").getValue()
    respawnBases.saveSelectedBase(spawn, save)
  }
}
function getBattleHolder() {
  let handler = handlersManager.getActiveBaseHandler()
  return is_gui_handler_instance(handler, "BattleBase") ? handler : null
}

function getActiveRespawn() {
  if (battleHolderRoute.get() != ROUTE)
    return null
  let respawn = getBattleHolder()?.respawnController
  return respawn?.isSceneActive() ? respawn : null
}

function enterRespawn(holder, params) {
  let isNew = holder.respawnController == null
  let respawn = holder.respawnController ?? RespawnController(holder)
  holder.respawnController = respawn
  if (isNew)
    respawn.initScreen()
  else
    respawn.reinitScreen(params)

  respawn.onSceneActivate(true)
}

let hideRespawn = @(holder) holder.respawnController?.onSceneActivate(false)

registerBattleHolderRoute(ROUTE, {
  getWidgets = @(_holder) [{ widgetId = DargWidgets.RESPAWN }, { widgetId = DargWidgets.BATTLE, screen = ROUTE },
    mkMpScoreWidget("1@bh + 0.03@scrn_tgt")]
  getControlsMask = @(holder) holder.respawnController?.wndControlsAllowMask ?? CtrlsInGui.CTRL_ALLOW_NONE
  getShouldBlur = @(holder) holder.respawnController?.shouldBlurSceneBg ?? true
  reuseOnNativeHudStart = true
  shouldCenterInVr = true
  onEnter = enterRespawn
  onShow = @(holder) holder.respawnController?.onSceneActivate(true)
  onHide = hideRespawn
  onExit = hideRespawn
  onHudVisibility = @(holder, show) holder.respawnController?.onShowHud(show)
  closeDaguiModals = true
  closeBattleDargModals = @() broadcastEvent("CloseBattleDargModals")
  goBack = @(holder) holder.respawnController?.goBack()
})

function gui_start_respawn(_) {
  let holder = getBattleHolder()
  if (holder != null)
    holder.setRoute(ROUTE)
  else
    handlersManager.loadHandler(get_gui_handler("BattleBase"), { holderRoute = ROUTE })
}

eventbus_subscribe("gui_start_respawn", gui_start_respawn)
eventbus_subscribe("cant_respawn_anymore", function(_) {
  let respawn = getActiveRespawn()
  if (respawn != null)
    respawn.stayOnRespScreen = true
})

function subscribeRespawnActions(eventName, actions) {
  eventbus_subscribe(eventName, function(p) {
    let respawn = getActiveRespawn()
    if (respawn != null)
      actions?[p.action](respawn, p)
  })
}

function respawnInfoUpdated(data) {
  let { unitName = null } = data
  if (unitName == null)
    return
  let respawn = getBattleHolder()?.respawnController
  if (respawn == null)
    return

  respawn.setRespawnCost()
  respawn.updateApplyText()
  let { crew = null } = respawn.getSlotbar()?.getSlotsData(unitName)[0]
  if (crew == null)
    return

  respawn.updateCrewSlot(crew)
}

eventbus_subscribe("respawnInfoUpdated", respawnInfoUpdated)

let ifActive = @(action) @(h, p) h.isSceneActive() ? action(h, p) : null

let respawnKeyActions = freeze({
  esc = @(h) h.onGamemenuEsc(null)
  menu = @(h) h.onGamemenu(null)
  showHud = @(h) h.showHud()
  toggleHud = @(h) h.setHudVisibility(null)
  prev = @(h) h.onSpectatorPrev(null)
  next = @(h) h.onSpectatorNext(null)
})

subscribeRespawnActions("respawn.action", {
  option = ifActive(@(h, p) h.getOptionControl(p.id).setValue(p.value))
  spawn = ifActive(@(h, _) h.onApply())
  nav = ifActive(@(h, p) navActions?[p.id](h))
  key = whenNoModals(function(h, p) {
    if (!isDargModalOverShell())
      respawnKeyActions?[p.id](h)
  })
  mapClick = ifActive(@(h, _) h.onTacticalmapClick())
  outsideClick = ifActive(@(h, _) h.onRespawnScreenClick())
  poi = ifActive(@(h, _) h.onSetPointOfInterest())
  hudType = ifActive(@(h, _) h.onForcedSetHudType())
  tooltips = ifActive(@(h, p) h.onTooltipsVisible(p.value))
  iconPreset = ifActive(@(h, p) h.onHudIconPresetSelect(p.idx))
  assistantQr = ifActive(@(h, _) h.onAssistantMapQrCode())
  switchChat = ifActive(@(h, _) h.onSwitchChatSize())
  mapBox = @(h, _p) refreshDargPopupAnchor(h.popupAnchor)
  weaponCell = ifActive(@(h, p) h.weaponsSelector?.openChooser(p.id))
  weaponChoose = ifActive(@(h, p) h.weaponsSelector?.choose(p.idx))
  weaponChooserClose = @(h, _) h.weaponsSelector?.closeChooser()
  presetSelect = ifActive(@(h, p) h.weaponsSelector?.presets?.select(p.idx, p.tierIdx))
  presetChoose = ifActive(@(h, _) h.weaponsSelector?.choosePreset())
  presetFavorite = ifActive(@(h, _) h.weaponsSelector?.presets?.toggleFavorite())
  presetBuy = ifActive(@(h, _) h.weaponsSelector?.presets?.buy())
  presetPurchaseAnswer = ifActive(@(h, p) h.weaponsSelector?.presets?.answerPurchase(p.isYes))
  presetFilter = ifActive(@(h, p) h.weaponsSelector?.presets?.setFilter(p.id, p.value))
  presetsClose = @(h, _) h.weaponsSelector?.closePresets()
  weaponBullets = ifActive(@(h, p) h.weaponsSelector?.setBulletsCount(p.id, p.value))
  weaponStep = whenNoModals(@(h, p) p?.isPad ? h.weaponsSelector?.stepBullets(p.id, p.diff)
    : h.weaponsSelector?.changeBulletsCount(p.id, p.diff))
  ammoReset = ifActive(@(h, p) h.weaponsSelector?.resetAmmo(p.gunIdx))
  weaponBoxes = ifActive(@(h, p) h.onWeaponBoxes(p))
  markerFilter = @(_h, p) onTacticalMapMarksFilterChange(p.id, p.typeName, p.value)
  modalOpen = function(h, p) { h.openDargModals = max(0, h.openDargModals + (p.isOpen ? 1 : -1)) }
})

subscribeRespawnActions("respawnSlotbar.action", {
  select = ifActive(@(h, p) h.getSlotbar()?.selectCrew(p.id))
  function spawn(h, p) {
    if (h.isSceneActive() && (p?.id == null || p.id == h.getSlotbar()?.curSlotIdInCountry))
      h.onApply()
  }
  additionalUnit = ifActive(@(h, p) h.onSelectAdditionalUnit(p.unitName))
  spareUse = ifActive(@(h, p) h.onSpareUse(p.idx))
  spareNoConfirm = @(h, p) h.setSpareNoConfirm(p.value)
  spareClose = @(h, _) h.closeSpareChoice()
})

subscribeRespawnActions("windowChat.action", {
  function tab(_h, p) { setWindowChatFields({ tab = p.tab }) }
  playerMenu = ifActive(@(_h, p) showPlayerRClickMenu(p.name))
  emptyEntered = ifActive(@(h, _) h.onEmptyChatEntered())
  mode = ifActive(@(_h, _p) switchChatMode())
  inputOpen = @(h, p) h.setChatInputOpen(p.isOpen)
})

register_command(function() {
  needSkipAvailableCrewToSelect = !needSkipAvailableCrewToSelect
  log($"needSkipAvailableCrewToSelect = {needSkipAvailableCrewToSelect ? "true" : "false"}")
}, "respawn.toggle_to_select_not_available_unit")

register_command(function(universalSpareName) {
  let respawn = getBattleHolder()?.respawnController
  if (!(respawn?.isSceneActive() && respawn.isRespawn)) {
    log("Is no in respawn window")
    return
  }

  let curUnit = respawn.getCurSlotUnit()
  if (curUnit == null) {
    log("No selected unit")
    return
  }
  let unitName = curUnit.name
  let list = getUniversalSparesForUnit(curUnit)
  if (list.len() == 0) {
    log($"Missing universal spares for {unitName}")
    return
  }

  let spare = list.findvalue(@(item) item.id == universalSpareName)
  if (spare == null) {
    log($"Can not found spare for {unitName}")
    log($"Try using one of the {", ".join(list.map(@(item) item.id))}")
    return
  }
  respawn.universalSpareUidForRespawn = spare.uids[0]
  respawn.doSelectAircraft()
  log($"requestAircraftAndWeaponWithSpare for {unitName} with {universalSpareName}")
}, "respawn.try_respawn_on_selected_aircraft_with_universal_spare")

ecs.register_es("squad_spawner_block_", {
  [["onInit", "onChange", "onDestroy"]] = function(_eid, _comp) {
    broadcastEvent("SquadSpawnsChanged")
  }
}, {
  comps_ro = [["dynamic_respawn__playerId", ecs.TYPE_INT]],
  comps_track = [["dynamic_respawn__active", ecs.TYPE_BOOL], ["dynamic_respawn__blocked", ecs.TYPE_BOOL]]
})

function broadcastZoneSpawnsChanged() {
  broadcastEvent("ZoneSpawnsChanged")
}

ecs.register_es("zone_spawner_block_", {
  [["onInit", "onChange"]] = @(_eid, _comp) broadcastZoneSpawnsChanged()
  onDestroy = @(_eid, _comp) deferOnce(broadcastZoneSpawnsChanged)
}, {
  comps_ro = [["infantry_spawn__zoneName", ecs.TYPE_STRING]],
  comps_track = [["infantry_spawn__owningTeam", ecs.TYPE_INT], ["capzone__hasEnemyInside", ecs.TYPE_BOOL], ["infantry_spawn__available", ecs.TYPE_BOOL]]
})

ecs.register_es("supply_node_spawn_block_", {
  [["onChange"]] = function(_eid, _comp) {
    broadcastEvent("ZoneSpawnsChanged")
  }
}, {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT]],
  comps_track = [
    ["supply_node__points", ecs.TYPE_INT],
    ["sectored_capzone__strongpointsHeld", ecs.TYPE_BOOL, true]
  ]
})

ecs.register_es("strongpoint_supply_settlements_", {
  onChange = @(_eid, _comp) broadcastZoneSpawnsChanged()
}, {
  comps_track = [["supply_node__nearestSettlementEids", ecs.TYPE_EID_LIST], ["capzone__owningTeam", ecs.TYPE_INT],
    ["supply_graph__linkedEids", ecs.TYPE_EID_LIST]]
})

ecs.register_es("selected_human_weight_es", {
  [["onInit", "onChange"]] = function(_eid, comp){
    broadcastEvent("SelectedUnitWeightChanged", {weight = comp.human_inventory__currentWeight})
  },
},
{
  comps_track=[["human_inventory__currentWeight", ecs.TYPE_FLOAT]],
  comps_rq = ["hero"],
})

return freeze({ RespawnController })
