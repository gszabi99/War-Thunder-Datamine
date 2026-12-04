from "dagor.workcycle" import defer
from "eventbus" import eventbus_send
import "%scripts/protectionAnalysis/protectionAnalysisHint.nut" as protectionAnalysisHint
import "controllerState" as controllerState
import "DataBlock" as DataBlock
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%appGlobals/protectionAnalysis/protectionAnalysisState.nut" import protectionAnalysisScreen, setProtectionAnalysisField,
  resetProtectionAnalysisScreen, protectionAnalysisUiBoxes
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/hud/hitCameraSettings.nut" import updateHitCameraSettings
from "%scripts/controls/controlsVisual.nut" import getAxisTextOrAxisName
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/slotbar/playerCurUnit.nut" import setShowUnit, getShowedUnit
from "%scripts/weaponry/weaponryActions.nut" import open_weapons_for_unit
from "%scripts/matchingRooms/sessionLobbyState.nut" import hasSessionInLobby
from "%scripts/weaponry/graphCompareBullets/bulletsBallisticParametersWnd.nut" import openBulletsBallisticParametersWnd
from "%sqstd/platform.nut" import isPC
from "hangar" import hangar_focus_model, hangar_set_dm_viewer_mode, DM_VIEWER_NONE, DM_VIEWER_PROTECTION
from "hangarEventCommand" import hangar_protection_map_update, hangar_crew_map_update, set_protection_analysis_editing, set_protection_map_y_nulling, get_protection_map_progress, set_explosion_test, set_test_projectile_props,
  set_protection_turret_pose, release_protection_turret_pose, set_detachable_parts_removed
from "replays" import get_replay_hits_dir, repeat_shot_from_file, set_replay_hits_mode, on_update_loaded_model, restore_loaded_model, get_last_shot_blk, is_last_shot_valid, invalidate_last_shot
from "%scripts/dagui_library.nut" import *
from "%scripts/dagui_natives.nut" import allowCuttingInHangar, repairUnit, allowDamageSimulationInHangar

let { FileDialog } = require("%scripts/fileDialog/fileDialog.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let dmViewer = require("%scripts/dmViewer/dmViewer.nut")
let options = require("%scripts/protectionAnalysis/protectionAnalysisOptions.nut")

const CB_VERTICAL_ANGLE = "protectionAnalysis/cbVerticalAngleValue"
const CB_TEST_PROJECTILE = "protectionAnalysis/cbTestProjectileValue"

function isValidHitData(hitData) {
  if ("ammo" not in hitData || "distance" not in hitData)
    return false
  if (getAircraftByName(hitData?.object ?? "") == null || getAircraftByName(hitData?.offenderObject ?? "") == null)
    return false
  return true
}

function mergeModelField(field, part) {
  let cur = protectionAnalysisScreen.get()[field]
  if (part.findindex(@(v, k) cur?[k] != v) != null)
    setProtectionAnalysisField(field, { ...cur, ...part })
}

function getShotKeysText() {
  let shortcuts = []
  if (showConsoleButtons.get())
    shortcuts.append(getAxisTextOrAxisName("fire"))
  if (controllerState?.is_mouse_connected())
    shortcuts.append(loc("key/LMB"))
  return loc("ui/comma").join(shortcuts, true)
}

let ProtectionAnalysis = class (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  sceneBlkName = "%gui/protectionAnalysis/protectionAnalysisDargShell.blk"

  protectionAnalysisMode = DM_VIEWER_PROTECTION
  hintHandler = null
  unit = null
  hitFilePath = null
  hitDataRaw = null
  hitData = null
  isAllowResetHitAnalysis = false
  onUiBoxes = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "protectionAnalysis" }]
  
  onHelp = @() eventbus_send("protectionAnalysis.help", {})

  function initScreen() {
    resetProtectionAnalysisScreen()
    dmViewer.init(this)
    hangar_focus_model(true)
    defer(function() {
      if (this == null)
        return
      hangar_set_dm_viewer_mode(this.protectionAnalysisMode)
    }.bindenv(this))
    this.setSceneTitle(" ".concat(loc("mainmenu/btnProtectionAnalysis"),
      loc("ui/mdash"), getUnitName(this.unit.name)))

    if (getShowedUnit()?.name != this.unit.name)
      setShowUnit(getAircraftByName(this.unit.name))

    if (hasFeature("HangarHitcamera"))
      setProtectionAnalysisField("shotKeys", getShotKeysText())

    
    set_explosion_test(false)
    options.setParams(this.unit)
    options.init()
    this.updateOptions()
    setProtectionAnalysisField("saveChoice", options.isSaved)

    updateHitCameraSettings()
    
    let scene = this.scene
    this.onUiBoxes = @(boxes) showObjById("gamercard_div", "help" not in boxes, scene)
    protectionAnalysisUiBoxes.subscribe(this.onUiBoxes)
    this.hintHandler = protectionAnalysisHint.open(this.scene.findObject("hint_scene"))
    this.registerSubHandler(this.hintHandler)

    let hasMapOptions = hasFeature("ProtectionMap") && this.unit.isTank()
    let mapKind = hasMapOptions ? "protection"
      : hasFeature("CrewMap") && this.unit.isShip() ? "crew"
      : null
    setProtectionAnalysisField("map", mapKind == null ? null : { kind = mapKind, progress = null })
    if (hasMapOptions) {
      let value = loadLocalAccountSettings(CB_VERTICAL_ANGLE, true)
      setProtectionAnalysisField("verticalAngle", value)
      if (!value) 
        set_protection_map_y_nulling(!value)
    }

    







    let isSimulationEnabled = this.unit?.unitType.canShowVisualEffectInProtectionAnalysis() ?? false
    if (isSimulationEnabled)
      allowDamageSimulationInHangar(false)
    allowCuttingInHangar(false)
    setProtectionAnalysisField("damage", isSimulationEnabled ? { isOn = false, isCutOn = false } : null)
    setProtectionAnalysisField("hitFile", { canOpen = hasFeature("HitsAnalysis") && isPC, canSave = false, canReplay = false })

    this.scene.findObject("validate_last_shot_timer").setUserData(this)
  }

  updateOptions = @() setProtectionAnalysisField("options", options.getView())
  function onDestroy() {
    hideDargTooltip(this)
    protectionAnalysisUiBoxes.unsubscribe(this.onUiBoxes)
    release_protection_turret_pose()
    set_detachable_parts_removed(false)
  }

  function onSelectOption(id, idx) {
    options.setValueIdx(id, idx)
    this.resetRepeatHit()
    this.updateOptions()
  }

  function onSlider(id, value) {
    let { minValue, maxValue } = options.get(id)
    options.setValue(id, clamp(value, minValue, maxValue))
    this.resetRepeatHit()
    this.applyTurretPose()
    this.updateOptions()
  }

  function applyNameFilter(text) {
    options.applyNameFilter(text)
    this.applyTurretPose()
    if (text != "")
      this.resetRepeatHit()
    this.updateOptions()
  }

  function onWeaponsInfo() {
    open_weapons_for_unit(this.unit, { needHideSlotbar = true })
  }

  function goBack() {
    hangar_focus_model(false)
    hangar_set_dm_viewer_mode(DM_VIEWER_NONE)
    repairUnit()
    set_protection_analysis_editing(false)
    restore_loaded_model()
    invalidate_last_shot()
    set_replay_hits_mode(false)
    BaseGuiHandlerWT.goBack.call(this)
  }

  function onExplosionTest(value) {
    set_explosion_test(value)
    mergeModelField("devChecks", { explosionTest = value })
    this.resetRepeatHit()
  }

  function onTurretPose(value) {
    mergeModelField("devChecks", { turretPose = value })
    this.resetRepeatHit()
    this.applyTurretPose()
  }

  function applyTurretPose() {
    
    if (this.hitData != null)
      return
    if (protectionAnalysisScreen.get().devChecks?.turretPose ?? false)
      set_protection_turret_pose(options.TURRET_YAW.value, options.GUN_PITCH.value)
    else
      release_protection_turret_pose()
  }

  function onRemoveDetachableParts(value) {
    mergeModelField("devChecks", { detachablePartsRemoved = value })
    this.resetRepeatHit()
    this.applyDetachableParts()
  }

  applyDetachableParts = @()
    set_detachable_parts_removed(protectionAnalysisScreen.get().devChecks?.detachablePartsRemoved ?? false)

  function onTestProjectileProps(value) {
    set_test_projectile_props(value)
    saveLocalAccountSettings(CB_TEST_PROJECTILE, value)
    mergeModelField("devChecks", { testProjectileProps = value })
    this.resetRepeatHit()
  }

  function onAllowSimulation(value) {
    allowDamageSimulationInHangar(value)
    mergeModelField("damage", { isOn = value })
  }

  function onAllowCutting(value) {
    allowCuttingInHangar(value)
    mergeModelField("damage", { isCutOn = value })
  }

  function onMapProgressTimer(obj, _) {
    let progress = get_protection_map_progress()
    if (progress >= 100)
      obj.setUserData(null)
    mergeModelField("map", { progress = progress < 100 ? progress : null })
  }

  function buildProtectionMap() {
    hangar_protection_map_update()
    let timer = this.scene.findObject("map_progress_timer")
    timer.setUserData(this)
    this.onMapProgressTimer(timer, null)
  }

  function onConsiderVerticalAngle(value) {
    saveLocalAccountSettings(CB_VERTICAL_ANGLE, value)
    set_protection_map_y_nulling(!value)
    setProtectionAnalysisField("verticalAngle", value)
    this.resetRepeatHit()
  }

  function getHandlerRestoreData() {
    return {
      openData = {
        backSceneParams = this.backSceneParams
      }
    }
  }

  function onEventBeforeOpenWeaponryPresetsWnd(_) {
    handlersManager.requestHandlerRestore(this, this.getclass())
  }

  function onSaveHitFile() {
    handlersManager.loadHandler(FileDialog, {
      isSaveFile = true
      dirPath = get_replay_hits_dir()
      pathTag = "replay_hits"
      onSelectCallback = Callback(this.onSaveSelectCallback, this)
      extension = "blk"
      currentFilter = "blk"
    })
  }

  function onSaveSelectCallback(path) {
    if (!is_last_shot_valid())
      return false
    let lastShotBlk = DataBlock()
    get_last_shot_blk(lastShotBlk)
    lastShotBlk.saveToTextFile(path)
    return true
  }

  function onOpenHitFile() {
    handlersManager.loadHandler(FileDialog, {
      isSaveFile = false
      dirPath = get_replay_hits_dir()
      pathTag = "replay_hits"
      onSelectCallback = Callback(this.onSelectCallback, this)
      extension = "blk"
      currentFilter = "blk"
    })
  }

  function onSelectCallback(path) {
    restore_loaded_model()
    invalidate_last_shot()
    this.hitFilePath = path
    this.hitDataRaw = DataBlock()
    let res = this.hitDataRaw.tryLoad(this.hitFilePath)
    if (res) {
      if (isValidHitData(this.hitDataRaw))
        this.hitData = this.hitDataRaw
      else {
        this.hitData = this.hitDataRaw.getBlockByName("context")
        if (!this.hitData || !isValidHitData(this.hitData))
          this.hitData = null
      }
    }
    if (!this.hitData) {
      showInfoMsgBox(loc("hitsAnalisys/openHitFile/error"))
      this.hitData = null
      set_replay_hits_mode(false)
      this.applyTurretPose()
      return false
    }

    this.isAllowResetHitAnalysis = false
    setProtectionAnalysisField("filterResetId", protectionAnalysisScreen.get().filterResetId + 1)
    this.updateOptionsByHitData(this.hitData)
    set_replay_hits_mode(true)

    if (getShowedUnit()?.name == this.hitData.object) {
      mergeModelField("hitFile", { canReplay = true })
      on_update_loaded_model(this.hitData)
      return true
    }
    setShowUnit(getAircraftByName(this.hitData.object))
    return true
  }

  function onSimulateHit() {
    if (this.hitFilePath == null)
      return
    repeat_shot_from_file(this.hitFilePath)
  }

  function onEventHangarModelLoaded(_) {
    this.applyDetachableParts()
    if (this.hitData == null) {
      this.applyTurretPose()
      return
    }
    mergeModelField("hitFile", { canReplay = true })
    on_update_loaded_model(this.hitData)
  }

  function resetRepeatHit() {
    if (!this.isAllowResetHitAnalysis || this.hitData == null)
      return

    options.setParams(getAircraftByName(this.hitData.offenderObject))
    options.DISTANCE.updateParams()
    this.updateOptions()

    this.hitFilePath = null
    this.hitData = null
    mergeModelField("hitFile", { canReplay = false })
    set_replay_hits_mode(false)
    restore_loaded_model()
    this.applyTurretPose()
  }

  function updateOptionsByHitData(hitData) {
    options.setParams(getAircraftByName(hitData.offenderObject), hitData.ammo, hitData.distance)
    options.init()
    this.updateOptions()
    this.isAllowResetHitAnalysis = true
  }

  function onValidateLastShot(_, __) {
    mergeModelField("hitFile", { canSave = protectionAnalysisScreen.get().hitFile.canOpen && is_last_shot_valid() })
  }

  onOpenBulletsBallisticParametersWnd = @() openBulletsBallisticParametersWnd({
    unit = options.UNIT.value ?? this.unit
    ammoName = options.BULLET.value?.bulletName
  })
}
register_gui_handler("ProtectionAnalysis", ProtectionAnalysis)

subscribeScreenActions("protectionAnalysis.action", ProtectionAnalysis, {
  option = @(h, p) h.onSelectOption(p.id, p.idx)
  slider = @(h, p) h.onSlider(p.id, p.value)
  filter = @(h, p) h.applyNameFilter(p.text)
  function saveChoice(_, p) {
    options.isSaved = p.value
    setProtectionAnalysisField("saveChoice", p.value)
  }
  explosionTest = @(h, p) h.onExplosionTest(p.value)
  turretPose = @(h, p) h.onTurretPose(p.value)
  testProjectile = @(h, p) h.onTestProjectileProps(p.value)
  removeDetachableParts = @(h, p) h.onRemoveDetachableParts(p.value)
  compare = @(h, _) h.onOpenBulletsBallisticParametersWnd()
  protectionMap = @(h, _) h.buildProtectionMap()
  crewMap = @(_, __) hangar_crew_map_update()
  verticalAngle = @(h, p) h.onConsiderVerticalAngle(p.value)
  openHitFile = @(h, _) h.onOpenHitFile()
  saveHitFile = @(h, _) h.onSaveHitFile()
  replayHit = @(h, _) h.onSimulateHit()
  damage = @(h, p) h.onAllowSimulation(p.value)
  cut = @(h, p) h.onAllowCutting(p.value)
  weapons = @(h, _) h.onWeaponsInfo()
  repair = @(_, __) repairUnit()
  back = @(h, _) h.goBack()
}.map(whenNoModals).__update({
  tooltip = @(h, p) p?.tooltipId == null ? hideDargTooltip(h) : showDargTooltip(h, p.tooltipId, p?.rect)
}))

return freeze({
  canOpen = function(unit) {
    return hasFeature("DmViewerProtectionAnalysis")
      && isInMenu.get()
      && !hasSessionInLobby()
      && unit?.unitType.canShowProtectionAnalysis() == true
  }

  open = function (unit) {
    if (!this.canOpen(unit))
        return
    handlersManager.loadHandler(ProtectionAnalysis, { unit = unit })
  }
})
