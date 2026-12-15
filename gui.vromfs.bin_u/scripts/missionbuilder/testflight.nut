from "dagor.workcycle" import defer
from "eventbus" import eventbus_send
import "%scripts/hud/hudActionBarInfo.nut" as actionBarInfo
import "DataBlock" as DataBlock
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/respawn/respawnWeapons.nut" import RespawnWeapons
import "%scripts/weaponry/guiStartWeaponryPresets.nut" as guiStartWeaponryPresets
from "%scripts/weaponry/shipWeaponsTutor.nut" import checkShowShipWeaponsTutor
from "%scripts/missionBuilder/changeAircraftForBuilder.nut" import changeAircraftForBuilder
from "%scripts/options/dargOptionsModal.nut" import DargOptionsModal
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals, isDargModalOverShell
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%appGlobals/options/testFlightScreenState.nut" import testFlightModel, getTestFlightOptionsWidth,
  TEST_FLIGHT_SLOTBAR_OWNER
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, getTorpedoAutoUpdateDepthByDiff
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/unit/unitWeaponryInfo.nut" import getCurrentPreset, bombNbr, hasCountermeasures, hasBombDelayExplosion
from "%scripts/options/optionsManager.nut" import isTripleColorSmokeAvailable
from "%scripts/slotbar/playerCurUnit.nut" import showedUnit
from "%scripts/customization/skins.nut" import setCurSkinToHangar, isAutoSkinOn, getAutoSkin
from "%scripts/slotbar/mainSlotbarModel.nut" import MainSlotbarModel
from "%scripts/user/playerCountry.nut" import switchProfileCountry
from "%scripts/crew/crewInfo.nut" import getCrewByAir
from "%scripts/options/optionsExt.nut" import set_option, get_option
from "%scripts/missionBuilder/testFlightBQInfo.nut" import sendStartTestFlightToBq
from "%scripts/unit/unitInfo.nut" import getUnitName, getBattleTypeByUnit
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom
from "%scripts/langUtils/language.nut" import getLanguageName
from "%scripts/unit/unitInSlotbarStatus.nut" import isUnitAvailableForGM
from "%scripts/missions/startMissionsList.nut" import guiStartBuilder, guiStartCdOptions
from "%scripts/missions/missionsStates.nut" import currentCampaignMission
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/wishlist/addWishWnd.nut" import tryAddToWishlist
from "%scripts/wishlist/wishlistManager.nut" import canAddUnitToWishlist, isWishlistFull
from "%scripts/weaponry/unitForWeapons.nut" import unitNameForWeapons
from "%scripts/weaponry/weaponryActions.nut" import enable_current_modifications, updateBulletCountOptions
from "%scripts/queue/queueManager.nut" import checkQueueAndStart
from "%scripts/missions/missionsUtils.nut" import getMaxPlayersForGamemode
from "%scripts/clientState/contentPacks.nut" import checkDiffPkg
from "%scripts/squads/squadUtils.nut" import canJoinFlightMsgBox
from "%scripts/unit/unitStatus.nut" import isTestFlightAvailable
from "%scripts/unit/unitInfoTexts.nut" import getUnitTooltipImage
from "%appGlobals/ranks_common_shared.nut" import isUnitSpecial
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "gameplayBinding" import isInFlight
from "guiOptions" import getCdBaseDifficulty, set_gui_option, get_gui_option
from "hudActionBar" import getActionBarUnitName
from "guiMission" import select_training_mission, get_meta_mission_info_by_name
from "blkGetters" import get_game_settings_blk, get_unittags_blk
from "%scripts/dagui_natives.nut" import enable_bullets_modifications, is_mouse_last_time_used
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/options/optionsExtNames.nut" import *
from "radarOptions" import get_radar_mode_names, get_radar_scan_pattern_names, get_radar_range_values
from "%scripts/options/optionsConsts.nut" import AIR_SPAWN_POINT

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { g_difficulty } = require("%scripts/difficulty.nut")
let { missionBuilderVehicleConfigForBlk } = require("%scripts/missionBuilder/testFlightState.nut")

function mergeToBlk(sourceTable, blk) {
  foreach (idx, val in sourceTable)
    blk[idx] = val
}

let TF_LEVEL_VARIANTS = freeze({
  ["levels/firing_range.bin"] = {
    summer = "levels/firing_range.bin"
    winter = "levels/firing_range_snow.bin"
  }
})

let TestFlight = class (DargOptionsModal) {
  wndType = handlerType.BASE
  sceneBlkName = "%gui/options/dargOptionsModal.blk"
  sceneNavBlkName = null
  screenModel = testFlightModel
  needVoiceChat = false
  wndGameMode = GM_TEST_FLIGHT
  wndOptionsMode = OPTIONS_MODE_TRAINING
  shouldSkipUnitCheck = false

  unitId = null
  unit = null
  isLiveSkinPreview = false
  source = ""
  weaponsSelector = null
  hasStarted = false
  needWeaponsTutor = true
  slotbarActions = ["sec_weapons", "weapons", "crew", "info", "repair"]

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "testFlight" }]

  function initScreen() {
    this.unit = this.unitId != null ? getAircraftByName(this.unitId) : showedUnit.get()
    if (this.unit == null)
      return this.goBack()

    this.initSlotbar()
    this.setupUnit()
  }

  function initSlotbar() {
    let crew = getCrewByAir(this.unit)
    if (isInFlight() || crew == null || this.isLiveSkinPreview)
      return
    switchProfileCountry(this.unit.shopCountry)
    this.slotbarWeak = MainSlotbarModel(this, TEST_FLIGHT_SLOTBAR_OWNER, {
      crewId = crew.id
      showEmptySlot = false
      showNewSlot = false
      needPresetsPanel = false
      modalPreferredSide = "center"
      canOpenOtherWindows = true
      afterSlotbarSelect = this.onSlotbarSelect
    }).weakref()
  }

  onSlotbarSelect = @() this.getSlotbar() == null ? null : this.doWhenActiveOnce("setUnitFromSlotbar")

  function setUnitFromSlotbar() {
    let crewUnit = this.getCurSlotUnit()
    if (crewUnit == null || crewUnit == this.unit)
      return
    this.doApply()
    this.unit = crewUnit
    this.unitId = crewUnit.name
    this.storeUnitInStartParams()
    this.setupUnit()
  }

  function storeUnitInStartParams() {
    let params = handlersManager.getLastBaseHandlerStartParams()?.params
    if (params != null)
      handlersManager.setLastBaseHandlerStartParamsByHandler(this.getclass(), params.__merge({ unitId = this.unitId }))
  }

  function setupUnit() {
    this.weaponsSelector?.detach()
    this.weaponsSelector = null
    testFlightModel.reset()
    this.optionsContainers = []
    let unit = this.unit
    let available = this.isTestFlightAvailableImpl()
    let fields = {
      title = " ".concat(unit.unitType.getTestFlightText(), loc("ui/mdash"), getUnitName(unit.name))
      art = getUnitTooltipImage(unit)
      available
      canUseBuilder = this.isBuilderAvailable()
      reason = available ? "" : this.getCantFlyText(unit)
      needPadCursor = !is_mouse_last_time_used()
      hasSlotbar = this.getSlotbar() != null
      unitTooltipId = getTooltipType("UNIT").getTooltipId(unit.name)
    }
    testFlightModel.screen.mutate(@(s) s.__update(fields))
    this.updateWishlist()
    if (!available)
      return

    unitNameForWeapons.set(this.unit.name)
    set_gui_option(USEROPT_AIRCRAFT, this.unit.name)
    let diff = get_option(USEROPT_DIFFICULTY)
    let variant = this.getSceneOptValue(USEROPT_TEST_FLIGHT_LOCATION_VARIANT)
    let levels = this.getTestFlightLevelVariants()
    this.optionsConfig = {
      diffCode = diff.diffCode[diff.value]
      isTestFlightOptions = true
      isWinterLocation = levels != null && variant == "winter"
      skinLevelPath = levels?[variant]
    }
    this.publishOptions(this.getTestFlightOptions(levels != null))
    this.setDifficultyOption()

    let isUsable = this.unit.isUsable()
    let isSpecial = isUnitSpecial(this.unit)
    let optionsWidth = getTestFlightOptionsWidth(to_pixels("1@rw"), to_pixels("1@framePadding"))
    this.weaponsSelector = RespawnWeapons(this.unit, true, Callback(this.getCurrentEdiff, this),
      @(weapons) testFlightModel.setField("weapons", weapons),
      @(chooser) testFlightModel.setField("chooser", chooser), null, {
        fixedSizeForItem = true
        canShowPrice = false
        modsInRow = max(1, optionsWidth / to_pixels("1@modCellWidth")).tointeger()
        isForcedAvailable = isSpecial && !isUsable
        forceShowDefaultTorpedoes = !isSpecial && !isUsable
        openPresets = guiStartWeaponryPresets
      })
    this.updateSmokeOptions()
    this.updateWeaponOptions()
  }

  function onSceneActivate(show) {
    let { mainGameMode, mainOptionsMode } = this
    DargOptionsModal.onSceneActivate.call(this, show)
    this.mainGameMode = mainGameMode
    this.mainOptionsMode = mainOptionsMode
  }

  onChangeTorpedoDiveDepth = @(obj) this.setOptionValueByControlObj(obj)

  function onChangeRadarModeSelectedUnit(obj) {
    this.setOptionValueByControlObj(obj)
    this.updateOption(USEROPT_RADAR_SCAN_PATTERN_SELECTED_UNIT_SELECT)
    this.updateOption(USEROPT_RADAR_SCAN_RANGE_SELECTED_UNIT_SELECT)
  }

  function onChangeRadarScanRangeSelectedUnit(obj) {
    this.setOptionValueByControlObj(obj)
    this.updateOption(USEROPT_RADAR_SCAN_RANGE_SELECTED_UNIT_SELECT)
  }

  function onWeaponsLayout(p) {
    let config = this.weaponsSelector?.columnsConfig
    if (!this.needWeaponsTutor || config == null || p.grid == null)
      return
    this.needWeaponsTutor = false
    checkShowShipWeaponsTutor(this.unit, config,
      @(steps) eventbus_send("testFlight.showTutor", { steps = steps.map(@(s) { text = s.text, boxes = s.obj }) }),
      p.grid, @(id) p.cells?[id])
  }

  function getCantFlyText(checkUnit) {
    return !checkUnit.unitType.isAvailable() ?
      loc("mainmenu/unitTypeLocked") : checkUnit.unitType.getTestFlightUnavailableText()
  }

  function getTestFlightLevelVariants() {
    if (this.unit == null || this.unit.testFlight == "")
      return null
    let misName = this.getTestFlightMisName(this.unit.testFlight)
    let level = get_meta_mission_info_by_name(misName)?.level
    return TF_LEVEL_VARIANTS?[level]
  }

  getTestFlightLocationLevel = @() this.getTestFlightLevelVariants()?[this.getSceneOptValue(USEROPT_TEST_FLIGHT_LOCATION_VARIANT)]

  function getTestFlightOptions(hasLevelVariants) {
    let isAir = this.unit.isAir()
    let flies = isAir || this.unit.isHelicopter()
    let universal = flies && this.unit.testFlight == ""
    let hasDepthCharges = isAir || this.unit.isShipOrBoat()
    let unitName = this.unit.name
    let weapon = getLastWeapon(unitName)
    let radarModes = hasFeature("allowRadarModeOptions") ? get_radar_mode_names(unitName, weapon).len() : 0
    let showRadar = radarModes > 0
      && (radarModes > 1 || get_radar_scan_pattern_names(unitName, weapon).len() > 1
        || get_radar_range_values(unitName, weapon).len() > 1)
    return [
      [USEROPT_DIFFICULTY, "spinner"],
      [USEROPT_TEST_FLIGHT_LOCATION_VARIANT, "spinner", hasLevelVariants],
      [USEROPT_TEST_FLIGHT_NAME, "spinner", universal],
      [USEROPT_AIR_SPAWN_POINT, "spinner", universal],
      [USEROPT_TARGET_RANK, "spinner", isAir && universal],
      [USEROPT_LIMITED_FUEL, "spinner", flies],
      [USEROPT_LIMITED_AMMO, "spinner", flies],
      [USEROPT_SKIN, "spinner"],
      [USEROPT_USER_SKIN, "spinner", hasFeature("UserSkins")],
      [USEROPT_AEROBATICS_SMOKE_TYPE, "spinner", isAir],
      [USEROPT_AEROBATICS_SMOKE_LEFT_COLOR, "spinner", isAir],
      [USEROPT_AEROBATICS_SMOKE_RIGHT_COLOR, "spinner", isAir],
      [USEROPT_AEROBATICS_SMOKE_TAIL_COLOR, "spinner", isAir],
      [USEROPT_GUN_TARGET_DISTANCE, "spinner", flies],
      [USEROPT_GUN_VERTICAL_TARGETING, "spinner", flies],
      [USEROPT_BOMB_ACTIVATION_TIME, "spinner", flies],
      [USEROPT_BOMB_SERIES, "spinner", flies],
      [USEROPT_ROCKET_FUSE_DIST, "spinner", flies || hasDepthCharges],
      [USEROPT_LOAD_FUEL_AMOUNT, "spinner", flies],
      [USEROPT_FUEL_AMOUNT_CUSTOM, "slider", flies],
      [USEROPT_COUNTERMEASURES_SERIES_PERIODS, "spinner", flies],
      [USEROPT_COUNTERMEASURES_PERIODS, "spinner", flies],
      [USEROPT_COUNTERMEASURES_SERIES, "spinner", flies],
      [USEROPT_DEPTHCHARGE_ACTIVATION_TIME, "spinner", hasDepthCharges],
      [USEROPT_TORPEDO_DIVE_DEPTH, "spinner", hasDepthCharges],
      [USEROPT_RADAR_MODE_SELECTED_UNIT_SELECT, "spinner", showRadar],
      [USEROPT_RADAR_SCAN_PATTERN_SELECTED_UNIT_SELECT, "spinner", showRadar],
      [USEROPT_RADAR_SCAN_RANGE_SELECTED_UNIT_SELECT, "spinner", showRadar],
      [USEROPT_MODIFICATIONS, "spinner"],
      [USEROPT_TIME, "spinner"],
      [USEROPT_CLIME, "spinner"],
    ]
  }

  function getSceneOptValue(optionType) {
    let option = this.findOptionInContainers(optionType) ?? get_option(optionType, this.optionsConfig)
    return option.values?[this.getControlValue(option.id)] ?? option.values?[option.value]
  }

  isBuilderAvailable = @() isUnitAvailableForGM(this.unit, GM_BUILDER)
  isTestFlightAvailableImpl = @() isTestFlightAvailable(this.unit, this.shouldSkipUnitCheck)

  function onMissionBuilder() {
    if (!canJoinFlightMsgBox({ maxSquadSize = getMaxPlayersForGamemode(GM_BUILDER) }))
      return
    let hasBuilderUnit = this.isBuilderAvailable()
    if (hasBuilderUnit && !this.doApply())
      return
    this.saveAircraftOptions()
    if (hasBuilderUnit)
      guiStartBuilder({ unitId = this.unit.name, needSlotbar = false })
    else
      loadHandler(changeAircraftForBuilder, { shopAir = showedUnit.get() })
  }

  function onApply(_obj) {
    if (this.hasStarted || this.weaponsSelector?.checkChosenBulletsCount(this, null) == false)
      return

    if (g_squad_manager.isNotAloneOnline())
      return this.onMissionBuilder()

    if (!this.isTestFlightAvailableImpl())
      return this.msgBox("not_available", this.getCantFlyText(this.unit), [["ok", function() {} ]], "ok", { cancel_fn = function() {} })

    let diff = this.getSceneOptValue(USEROPT_DIFFICULTY)
    if ((diff == "hardcore" || diff == "custom") && !checkDiffPkg(g_difficulty.SIMULATOR.diffCode))
      return

    set_gui_option(USEROPT_WEAPONS, getLastWeapon(this.unit.name))
    if (isInSessionRoom.get())
      return this.goBack()

    checkQueueAndStart(Callback(this.applyFlightOptions, this), null, "isCanNewflight")
  }

  function applyFlightOptions() {
    if (this.hasStarted || !this.doApply())
      return
    if (get_gui_option(USEROPT_DIFFICULTY) == "custom")
      guiStartCdOptions(this.startTestFlight, this)
    else
      this.startTestFlight()
  }

  function startTestFlight() {
    if (this.hasStarted)
      return
    local testFlightName = this.unit.testFlight
    let isAir = this.unit.isAir()
    let isHelicopter = this.unit.isHelicopter()
    let isUniversalTestFlight = (isAir || isHelicopter) && testFlightName == ""
    if (isUniversalTestFlight) {
      let testFlightNameOpt = get_option(USEROPT_TEST_FLIGHT_NAME)
      testFlightName = testFlightNameOpt.values[testFlightNameOpt.value]
    }
    let misName = this.getTestFlightMisName(testFlightName)
    let misBlkBase = get_meta_mission_info_by_name(misName)
    if (!misBlkBase)
      return assert(false,$"Error: wrong testflight mission {misName}")

    this.hasStarted = true
    currentCampaignMission.set(misName)

    this.saveAircraftOptions()
    setCurSkinToHangar(this.unit.name)

    let misBlk = DataBlock()
    misBlk.setFrom(misBlkBase)
    mergeToBlk({
        _gameMode = GM_TEST_FLIGHT
        name      = misName
        chapter   = "training"
        takeOffOnStart = false
        weather     = this.getSceneOptValue(USEROPT_CLIME)
        environment = this.getSceneOptValue(USEROPT_TIME)
      }, misBlk)

    if (isUniversalTestFlight) {
      let airSpawnOpt = get_option(USEROPT_AIR_SPAWN_POINT)
      let airSpawnValue = airSpawnOpt.values[airSpawnOpt.value]
      misBlk.is_airfield_spawn = airSpawnValue == AIR_SPAWN_POINT.AIRFIELD
      misBlk.is_ship_spawn = airSpawnValue == AIR_SPAWN_POINT.CARRIER
      misBlk.is_water_spawn = airSpawnValue == AIR_SPAWN_POINT.ON_WATER
      misBlk.air_spawn_point = airSpawnValue

      if (isAir) {
        let targetRankIndex = get_gui_option(USEROPT_TARGET_RANK)
        misBlk.target_rank_index = targetRankIndex + 1
      }
      let testFlightShip = get_unittags_blk()?[this.unit.name].testFlightShip ?? ""
      if (testFlightShip != "")
        misBlk.aircraft_ship_name = testFlightShip
    }

    mergeToBlk(missionBuilderVehicleConfigForBlk, misBlk)

    let locationLevel = this.getTestFlightLocationLevel()
    if (locationLevel != null) {
      misBlk.level = locationLevel
      if (isAutoSkinOn(this.unit.name))
        set_gui_option(USEROPT_SKIN, getAutoSkin(this.unit.name, locationLevel))
    }

    select_training_mission(misBlk)
    actionBarInfo.cacheActionDescs(getActionBarUnitName())
    sendStartTestFlightToBq(this.unit.name, this.source)
  }

  getTestFlightMisName = @(name) get_game_settings_blk()?.testFlight_override?[getLanguageName()]?[name] ?? name

  function saveAircraftOptions() {
    let diff = get_option(USEROPT_DIFFICULTY)
    let skin = get_option(USEROPT_SKIN)
    let flies = this.unit.isAir() || this.unit.isHelicopter()
    let fuelValue = flies ? this.getSceneOptValue(USEROPT_LOAD_FUEL_AMOUNT) : 0
    let isLimitedFuel = flies && get_option(USEROPT_LIMITED_FUEL).value
    let isLimitedAmmo = flies && get_option(USEROPT_LIMITED_AMMO).value

    let unitName = this.unit.name
    unitNameForWeapons.set(unitName)

    let bulletGroups = this.weaponsSelector?.getBulletsGroups() ?? []
    updateBulletCountOptions(this.unit, bulletGroups)

    enable_bullets_modifications(unitName)
    enable_current_modifications(unitName)

    missionBuilderVehicleConfigForBlk.__update({
        selectedSkin = skin.values[skin.value]
        difficulty = diff.values[diff.value]
        isLimitedFuel
        isLimitedAmmo
        fuelAmount = (fuelValue.tofloat() / 1000000.0)
    })
  }

  function updateFuelAmount() {
    this.updateOption(USEROPT_LOAD_FUEL_AMOUNT)
    this.updateOption(USEROPT_FUEL_AMOUNT_CUSTOM)
  }

  function onLoadFuelChange(_obj) {
    if (this.isOptionInUpdate)
      return
    let option = this.findOptionInContainers(USEROPT_FUEL_AMOUNT_CUSTOM)
    if (option != null) {
      let value = this.getSceneOptValue(USEROPT_LOAD_FUEL_AMOUNT)
      this.setSceneItemValue(option.id, value)
      this.updateOptionValueText(option, value)
    }
  }

  function onLoadFuelCustomChange(obj) {
    let slider = this.get_option_by_id(obj.id)
    this.updateOptionValueText(slider, obj.getValue())
    if (this.isOptionInUpdate)
      return
    let fuel = this.findOptionInContainers(USEROPT_LOAD_FUEL_AMOUNT)
    let idx = fuel.values.len() - 1
    fuel.values[idx] = obj.getValue()
    this.setSceneItemValue(fuel.id, idx)
  }

  function setDifficultyOption() {
    let option = this.findOptionInContainers(USEROPT_DIFFICULTY)
    let value = this.getControlValue(option.id)
    set_option(option.type, value, option)
    this.optionsConfig.diffCode = option.diffCode[value]
  }

  function onDifficultyChange(_obj) {
    this.setDifficultyOption()
    this.getSlotbar()?.updateRow()
    this.showLinkedOption(USEROPT_GUN_VERTICAL_TARGETING, this.optionsConfig.diffCode != g_difficulty.ARCADE.diffCode)
    this.updateOption(USEROPT_TORPEDO_DIVE_DEPTH)
    this.updateFuelAmount()
    this.updateOption(USEROPT_BOMB_ACTIVATION_TIME)
    this.weaponsSelector?.setUnit(this.unit, true)
    this.updateWeaponOptions()
  }

  function getCurrentEdiff() {
    let diff = this.getSceneOptValue(USEROPT_DIFFICULTY)
    let difficulty = diff == "custom" ? g_difficulty.getDifficultyByDiffCode(getCdBaseDifficulty())
      : g_difficulty.getDifficultyByName(diff)
    return difficulty.diffCode == -1 ? getCurrentGameModeEdiff() : difficulty.getEdiff(getBattleTypeByUnit(this.unit))
  }

  function onUserModificationsUpdate(obj) {
    let option = this.get_option_by_id(obj.id)
    let value = obj.getValue()
    if (option.value == value)
      return
    defer(function() {
      if (!(this?.isValid() ?? false) || this.getControlValue(obj.id) != value)
        return
      set_option(option.type, value)
      this.updateOption(option.type)
      enable_bullets_modifications(this.unit.name)
      enable_current_modifications(this.unit.name)
      broadcastEvent("UnitWeaponChanged", { unitName = this.unit.name })
      broadcastEvent("ModificationChanged")
    }.bindenv(this))
  }

  function onTripleAerobaticsSmokeSelected(obj) {
    this.setOptionValueByControlObj(obj)
    this.updateSmokeOptions()
  }

  function onTestFlightNameChange(obj) {
    this.setOptionValueByControlObj(obj)
    this.updateOption(USEROPT_AIR_SPAWN_POINT)
  }

  function onTestFlightLocationVariantChange(obj) {
    this.setOptionValueByControlObj(obj)
    this.optionsConfig.isWinterLocation = this.getSceneOptValue(USEROPT_TEST_FLIGHT_LOCATION_VARIANT) == "winter"
    this.optionsConfig.skinLevelPath = this.getTestFlightLocationLevel()
    foreach (typeId in [USEROPT_CLIME, USEROPT_SKIN]) {
      let option = this.findOptionInContainers(typeId)
      if (option != null)
        set_option(typeId, this.getOptionControlValue(option), option)
      this.updateOption(typeId)
    }
  }

  function showLinkedOption(typeId, show) {
    let option = this.findOptionInContainers(typeId)
    if (option != null)
      this.showOptionRow(option, show)
  }

  function updateSmokeOptions() {
    let show = isTripleColorSmokeAvailable()
    foreach (typeId in [USEROPT_AEROBATICS_SMOKE_LEFT_COLOR, USEROPT_AEROBATICS_SMOKE_RIGHT_COLOR, USEROPT_AEROBATICS_SMOKE_TAIL_COLOR])
      this.showLinkedOption(typeId, show)
  }

  function updateCountermeasureOptions() {
    let show = hasCountermeasures(this.unit)
    foreach (typeId in [USEROPT_COUNTERMEASURES_PERIODS, USEROPT_COUNTERMEASURES_SERIES, USEROPT_COUNTERMEASURES_SERIES_PERIODS])
      this.showLinkedOption(typeId, show)
  }

  function updateWeaponOptions() {
    let preset = getCurrentPreset(this.unit)
    this.showLinkedOption(USEROPT_ROCKET_FUSE_DIST, preset?.hasRocketDistanceFuse ?? false)
    this.showLinkedOption(USEROPT_BOMB_ACTIVATION_TIME, hasBombDelayExplosion(this.unit))
    this.showLinkedOption(USEROPT_BOMB_SERIES, bombNbr(this.unit) > 1)
    this.showLinkedOption(USEROPT_DEPTHCHARGE_ACTIVATION_TIME, this.unit.isDepthChargeAvailable?() && (preset?.hasDepthCharge ?? false))
    this.updateOption(USEROPT_BOMB_SERIES)
    this.updateCountermeasureOptions()

    let depth = this.findOptionInContainers(USEROPT_TORPEDO_DIVE_DEPTH)
    if (depth == null)
      return
    this.showOptionRow(depth, !getTorpedoAutoUpdateDepthByDiff(this.getCurrentEdiff()) && (preset?.torpedo ?? false))
    let idx = this.optionsConfig.diffCode == g_difficulty.ARCADE.diffCode
      ? (depth.values.indexof(depth.defaultValue) ?? 0)
      : depth.value
    set_option(depth.type, idx, depth)
  }

  function onEventUnitWeaponChanged(p) {
    if (this.weaponsSelector == null || (p?.unitName != null && p.unitName != this.unit.name))
      return
    this.updateWeaponOptions()
    this.updateFuelAmount()
  }

  function onEventModificationChanged(_p) {
    if (this.weaponsSelector != null)
      this.doWhenActiveOnce("updateCountermeasureOptions")
  }

  onEventModificationPurchased = @(p) this.onEventModificationChanged(p)

  function updateWishlist() {
    testFlightModel.setField("canWish", canAddUnitToWishlist(this.unit))
    testFlightModel.setField("wishlistFull", isWishlistFull())
  }

  onEventAddedToWishlist = @(_p) this.updateWishlist()

  function onSceneDetach() {
    DargOptionsModal.onSceneDetach.call(this)
    this.weaponsSelector?.detach()
    this.weaponsSelector = null
    this.destroySlotbar()
  }

  function onEventBeforeOpenWeaponryPresetsWnd(_) {
    this.doApply()
    if (!isInFlight())
      this.restoreMainOptions()
  }
}
register_gui_handler("TestFlight", TestFlight)

subscribeScreenActions("testFlight.action", TestFlight, {
  changeValue = @(h, p) h.setControlValue(p.id, p.value)
  start = @(h, _) h.onApply(null)
  builder = @(h, _) h.onMissionBuilder()
  wishlist = @(h, _) tryAddToWishlist(h.unit)
  back = @(h, _) !isDargModalOverShell() ? h.goBack() : null
  weaponCell = @(h, p) h.weaponsSelector?.openChooser(p.id)
  weaponBullets = @(h, p) h.weaponsSelector?.setBulletsCount(p.id, p.value)
  weaponStep = @(h, p) p?.isPad ? h.weaponsSelector?.stepBullets(p.id, p.diff)
    : h.weaponsSelector?.changeBulletsCount(p.id, p.diff)
  ammoReset = @(h, p) h.weaponsSelector?.resetAmmo(p.gunIdx)
  weaponBoxes = @(h, p) h.onWeaponsLayout(p)
}.map(whenNoModals).__update({
  weaponChoose = @(h, p) h.weaponsSelector?.choose(p.idx)
  weaponChooserClose = @(h, _) h.weaponsSelector?.closeChooser()
}))
