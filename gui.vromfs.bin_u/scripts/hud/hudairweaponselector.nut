import "%scripts/global/updateExtWatched.nut" as updateExtWatched
from "%scripts/weaponry/weaponryPresetsParams.nut" import getWeaponryByPresetInfo
from "%scripts/weaponry/weaponryTooltipPkg.nut" import getTierDescTbl
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/hud/unitHudController.nut" import getCurrentHud
from "%appGlobals/hud/wheelMenuState.nut" import mfmView
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/controls/controlsCompatibility.nut" import getShortcuts
from "%scripts/respawn/weaponSelectorUtils.nut" import updateTierStats, preparePresetData, updateTierStatsNoSlots
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, subscribe_handler, removeAllListenersByEnv
from "%appGlobals/hud/airWeaponSelectorState.nut" import isAirWeaponSelectorOpened, isAirWeaponSelectorOpenedAndPinned,
  isAirWeaponSelectorAttachedToActionBar, airWeaponSelectorBox, airWeaponSelectorView
import "%scripts/g_listener_priority.nut" as g_listener_priority
from "controlsMask" import setAllowedControlsMaskDagui
from "weaponSelector" import get_all_weapons, set_secondary_weapon, get_countermeasures_data, COUNTER_MEASURE_MODE_FLARE_CHAFF, get_current_weapon_preset, COUNTER_MEASURE_MODE_FLARE, COUNTER_MEASURE_MODE_CHAFF
  , has_secondary_weapons, set_countermeasures_mode, set_secondary_weapons_selector, get_periodic_countermeasure_enabled, get_secondary_weapons_selector_enabled
from "eventbus" import eventbus_subscribe
from "controls" import isXInputDevice, emulateShortcut
from "dagor.workcycle" import deferOnce, setInterval, clearTimer
from "json" import parse_json
from "%globalScripts/inputDeviceConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/dagui_natives.nut" import is_cursor_visible_in_gui
from "%scripts/controls/shortcutsUtils.nut" import isShortcutMapped
from "%scripts/hud/actionBarItemsView.nut" import getShortcutView

let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const UPDATE_WEAPONS_DELAY = 0.5
const SELECTOR_PIN_STATE_SAVE_ID = "airWeaponSelectorState"

enum SelectorState {
  NONE = 0x0
  PINNED = 0x1
  OPENED = 0x2
  OPENED_AND_PINNED = 0x3
}

local cachedSelectorState = SelectorState.NONE

let counterMeasuresViews = [
  { mode = COUNTER_MEASURE_MODE_FLARE_CHAFF, isFlareChaff = true,
    label = @() "".concat(loc("HUD/FLARES_SHORT"), "/", loc("HUD/CHAFFS_SHORT")),
    getAmount = @(data) max(data.flares, data.chaffs),
    getText = @(data) $"{data.flares}/{data.chaffs}"
  },
  { mode = COUNTER_MEASURE_MODE_FLARE, icon = "ui/gameuiskin#bullet_flare", label = @() loc("HUD/FLARES_SHORT"),
    getAmount = @(data) data.flares, getText = @(data) $"{data.flares}"
  },
  { mode = COUNTER_MEASURE_MODE_CHAFF, icon = "ui/gameuiskin#bullet_chaff", label = @() loc("HUD/CHAFFS_SHORT"),
    getAmount = @(data) data.chaffs, getText = @(data) $"{data.chaffs}"
  }
]

function getCurrentHandler() {
  let airHandler = getCurrentHud()?.airWeaponSelector
  return !airHandler?.isValid() ? null : airHandler
}

function saveSelectorState(newState) {
  if (newState == cachedSelectorState)
    return
  cachedSelectorState = newState
  isAirWeaponSelectorOpenedAndPinned.set((newState & SelectorState.OPENED_AND_PINNED) == SelectorState.OPENED_AND_PINNED)
  saveLocalAccountSettings(SELECTOR_PIN_STATE_SAVE_ID, newState)
}

function isShortcutMappedForGamepad(shortcutId) {
  let scInput = g_shortcut_type.getShortcutTypeByShortcutId(shortcutId).getFirstInput(shortcutId)
  return scInput.hasImage() && scInput.getDeviceId() != STD_KEYBOARD_DEVICE_ID
}

let isShortcutIdMapped = @(shortcutId) isShortcutMapped(getShortcuts([shortcutId])[0])

let getShortcutText = @(shortcutId)
  g_shortcut_type.getShortcutTypeByShortcutId(shortcutId).getFirstInput(shortcutId).getTextShort()

function getCloseMode() {
  let isMapped = isShortcutIdMapped("ID_OPEN_VISUAL_WEAPON_SELECTOR")
  if (!isXInputDevice() || (isMapped && !isShortcutMappedForGamepad("ID_OPEN_VISUAL_WEAPON_SELECTOR")))
    return "button"
  return isMapped ? "gamepadHint" : "gamepadB"
}

let updateDataByTimer = @() getCurrentHandler()?.updateDataByTimer()

class HudAirWeaponSelector {
  unit = null
  chosenPreset = null
  cachedPresets = null
  slotIdToTiersId = {}
  weaponSlotToTiersId = null
  gunsInPresetCount = 0
  tooltipDescs = {}
  lastTiersStats = {}
  selectedTiers = []
  nextWeaponsTiers = []
  cachedWeaponsData = null
  cachedCounterMeasuresData = null
  isPinned = false
  isAttachedToActionBar = false
  beforeAttachedToActionBarState = null
  isReinitDelayed = false
  isDestroyed = false
  countermeasuresShortcutId = "ID_FLARES"
  switchWeaponShortcutId = "ID_SWITCH_SHOOTING_CYCLE_SECONDARY"

  constructor(unit) {
    this.selectUnit(unit)
    broadcastEvent("WeaponSelectorInit")
    if (this.chosenPreset == null)
      return

    cachedSelectorState = loadLocalAccountSettings(SELECTOR_PIN_STATE_SAVE_ID, SelectorState.NONE)
    isAirWeaponSelectorOpenedAndPinned.set((cachedSelectorState & SelectorState.OPENED_AND_PINNED) == SelectorState.OPENED_AND_PINNED)
    this.isPinned = (cachedSelectorState & SelectorState.PINNED) != 0
    subscribe_handler(this, g_listener_priority.DEFAULT_HANDLER)
    if (isAirWeaponSelectorOpenedAndPinned.get())
      deferOnce(@() getCurrentHandler()?.open())
    
    if (isAirWeaponSelectorAttachedToActionBar.get())
      deferOnce(@() isAirWeaponSelectorAttachedToActionBar.trigger())
  }

  isValid = @() !this.isDestroyed
  isOpened = @() this.isValid() && isAirWeaponSelectorOpened.get()
  isSelectorPinned = @() this.isPinned || isXInputDevice()

  function selectUnit(unit) {
    this.unit = unit
    if (unit == null || !has_secondary_weapons()) {
      this.close()
      return
    }
    this.countermeasuresShortcutId = unit.isHelicopter() ? "ID_FLARES_HELICOPTER" : "ID_FLARES"
    this.switchWeaponShortcutId = unit.isHelicopter()
      ? "ID_SWITCH_SHOOTING_CYCLE_SECONDARY_HELICOPTER"
      : "ID_SWITCH_SHOOTING_CYCLE_SECONDARY"
    this.cachedPresets = getWeaponryByPresetInfo(unit, null, false).presets
    this.selectPresetByName(get_current_weapon_preset()?.presetName ?? "")
  }

  function selectPresetByName(presetName) {
    if ((this.cachedPresets?.len() ?? 0) == 0) {
      this.chosenPreset = null
      this.close()
      return
    }
    let chosenPresetIdx = this.cachedPresets.findindex(@(w) w.name == presetName) ?? 0
    let preset = clone this.cachedPresets[chosenPresetIdx]
    preset.tiersView = (clone preset.tiersView).reverse()
    this.selectPreset(preset)
  }

  function selectPreset(preset) {
    this.isReinitDelayed = false
    this.chosenPreset = preset
    let { slotIdToTiersId, weaponSlotToTiersId, gunsInPresetCount } = preparePresetData(preset, this.unit)
    this.slotIdToTiersId = slotIdToTiersId
    this.weaponSlotToTiersId = weaponSlotToTiersId
    this.gunsInPresetCount = gunsInPresetCount
    let unit = this.unit
    this.tooltipDescs = showConsoleButtons.get() ? {}
      : preset.tiersView.reduce(function(res, t) {
          if (t?.tierTooltipId != null)
            res[t.tierId] <- getTierDescTbl(unit,
              { ...parse_json(t.tierTooltipId), canAddNestedTooltips = false })
          return res
        }, {})
    this.updatePresetData()
  }

  function updateUnitAndPreset() {
    let hudUnit = getPlayerCurUnit()
    if (hudUnit?.name != this.unit?.name) {
      this.selectUnit(hudUnit)
      return
    }
    let presetName = get_current_weapon_preset()?.presetName ?? ""
    let isAlreadySelected = this.chosenPreset?.name == presetName
      || (this.chosenPreset != null && presetName == "" && this.chosenPreset.name == this.cachedPresets?[0].name)
    if (this.isReinitDelayed || !isAlreadySelected)
      this.selectPresetByName(presetName)
  }

  function updatePresetData(data = null) {
    data = data ?? get_all_weapons()
    if (data == null)
      return
    let hudUnit = getPlayerCurUnit()
    if (hudUnit == null)
      return
    if (hudUnit.name != this.unit?.name) {
      this.selectUnit(hudUnit)
      return
    }

    this.cachedWeaponsData = data
    let stats = this.unit.hasWeaponSlots ? updateTierStats(data, this.slotIdToTiersId)
      : updateTierStatsNoSlots(data, this.weaponSlotToTiersId, this.gunsInPresetCount, this.chosenPreset, this.unit)
    this.lastTiersStats = stats?.lastTiersStats ?? {}
    this.selectedTiers = stats?.selectedTiers ?? []
    this.nextWeaponsTiers = stats?.nextWeaponsTiers ?? []
    this.updateView()
  }

  function getTiersView() {
    let isSelectorEnabled = get_secondary_weapons_selector_enabled()
    return this.chosenPreset.tiersView.map(function(t) {
      let { weaponIdx = -1, count = 0, maxCount = 0 } = this.lastTiersStats?[t.tierId]
      let isChosen = this.selectedTiers.contains(t.tierId)
      return {
        tierId = t.tierId
        img = t?.img ?? ""
        isActive = t?.img != null || t?.weaponry != null
        isGun = t?.weaponry.isGun ?? false
        weaponName = t?.weaponry.name
        weaponIdx
        count
        maxCount
        isChosen
        isSelected = isSelectorEnabled && isChosen
        isNextWeapon = isSelectorEnabled && this.nextWeaponsTiers.contains(t.tierId)
        tooltip = this.tooltipDescs?[t.tierId]
      }
    }.bindenv(this))
  }

  function getCounterMeasuresView() {
    let data = get_countermeasures_data()
    this.cachedCounterMeasuresData = data
    return counterMeasuresViews.map(function(cmView) {
      let { mode } = cmView
      return cmView.getAmount(data) <= 0 ? null
        : { mode, label = cmView.label(), icon = cmView?.icon, isFlareChaff = cmView?.isFlareChaff ?? false,
            amountText = cmView.getText(data), isSelected = data.mode == mode }
    }).filter(@(v) v != null)
  }

  function updateView() {
    if (!this.isOpened() || this.chosenPreset == null)
      return
    let isXInput = isXInputDevice()
    airWeaponSelectorView.set({
      tiers = this.getTiersView()
      counterMeasures = this.getCounterMeasuresView()
      isPeriodicFlaresOn = get_periodic_countermeasure_enabled()
      isPinned = this.isSelectorPinned()
      hasPinBtn = !showConsoleButtons.get()
      hasControls = !this.isAttachedToActionBar
      closeMode = getCloseMode()
      closeShortcutText = getShortcutText("ID_OPEN_VISUAL_WEAPON_SELECTOR")
      counterMeasuresShortcut = getShortcutView(this.countermeasuresShortcutId)
      switchWeaponShortcutId = isXInput && isShortcutMappedForGamepad(this.switchWeaponShortcutId)
        ? this.switchWeaponShortcutId : null
    })
  }

  function open() {
    if (this.isOpened() || !this.isValid() || !has_secondary_weapons() || mfmView.get() != null)
      return
    this.updateUnitAndPreset()
    if (this.unit == null || this.chosenPreset == null
      || (!this.unit.hasWeaponSlots && ((this.weaponSlotToTiersId.len() - this.gunsInPresetCount) <= 0)))
      return

    isAirWeaponSelectorOpened.set(true)
    updateExtWatched({ isVisualWeaponSelectorVisible = true })
    if (!this.isSelectorPinned())
      this.setBlockControlMask()
    this.updatePresetData()
    setInterval(UPDATE_WEAPONS_DELAY, updateDataByTimer)
    broadcastEvent("ChangedShowActionBar")
  }

  function close() {
    if (!this.isOpened())
      return
    isAirWeaponSelectorOpened.set(false)
    this.detachFromActionBar()
    
    isAirWeaponSelectorAttachedToActionBar.set(false)
    clearTimer(updateDataByTimer)
    handlersManager.restoreAllowControlMask()
    airWeaponSelectorView.set(null)
    airWeaponSelectorBox.set(null)
    updateExtWatched({ isVisualWeaponSelectorVisible = false })
    broadcastEvent("ChangedShowActionBar")
  }

  function attachToActionBar() {
    if (this.isAttachedToActionBar)
      return
    this.beforeAttachedToActionBarState = { isPinned = this.isPinned, isOpened = this.isOpened() }
    this.isAttachedToActionBar = true
    this.pinToScreen(true)
  }

  function detachFromActionBar() {
    if (!this.isAttachedToActionBar)
      return
    this.isAttachedToActionBar = false
    this.pinToScreen(this.beforeAttachedToActionBarState.isPinned)
  }

  function checkAndSaveCachedState() {
    saveSelectorState((isAirWeaponSelectorOpened.get() ? SelectorState.OPENED : SelectorState.NONE)
      | (this.isPinned ? SelectorState.PINNED : SelectorState.NONE))
  }

  function onCancel() {
    this.close()
    this.checkAndSaveCachedState()
  }

  function onDestroy() {
    this.close()
    this.isDestroyed = true
    removeAllListenersByEnv(this)
    
    isAirWeaponSelectorAttachedToActionBar.set(false)
  }

  function selectWeapon(weaponIdx) {
    let tier = this.lastTiersStats.findvalue(@(s) s.weaponIdx == weaponIdx)
    if (!this.isOpened() || tier == null || tier.count <= 0 || (!is_cursor_visible_in_gui() && !isXInputDevice()))
      return
    if (!get_secondary_weapons_selector_enabled())
      set_secondary_weapons_selector(true)
    set_secondary_weapon(weaponIdx)
    this.updatePresetData()
    this.notifyActionBarAboutInteraction()
    if (!this.isSelectorPinned())
      this.close()
  }

  function selectCounterMeasure(mode) {
    if (!is_cursor_visible_in_gui())
      return
    this.notifyActionBarAboutInteraction()
    set_countermeasures_mode(mode)
    this.updateView()
  }

  notifyActionBarAboutInteraction = @() this.isAttachedToActionBar
    ? broadcastEvent("WeaponSelectorUserInteraction") : null

  function pinToScreen(needPin) {
    if (this.isPinned != needPin) {
      let wasPinned = this.isSelectorPinned()
      this.isPinned = needPin
      if (this.isOpened() && wasPinned != this.isSelectorPinned()) {
        if (this.isSelectorPinned())
          handlersManager.restoreAllowControlMask()
        else
          this.setBlockControlMask()
      }
    }
    this.updateView()
  }

  function setBlockControlMask() {
    setAllowedControlsMaskDagui(CtrlsInGui.CTRL_ALLOW_WHEEL_MENU | CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
      | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS)
  }

  function togglePin() {
    this.pinToScreen(!this.isPinned)
    this.checkAndSaveCachedState()
  }

  function togglePeriodicFlares() {
    emulateShortcut(this.unit.isHelicopter() ? "ID_TOGGLE_PERIODIC_FLARES_HELICOPTER" : "ID_TOGGLE_PERIODIC_FLARES")
    this.updateView()
  }

  function isWeaponsDataChanged(old, current) {
    if (old?.weapons.len() != current.weapons.len() || old?.nextWeapon != current?.nextWeapon)
      return true
    foreach (idx, val in old.weapons)
      if (current.weapons[idx] != val)
        return true
    foreach (idx, val in old.selected)
      if (current.selected?[idx] != val)
        return true
    return false
  }

  function updateDataByTimer() {
    if (!this.isOpened())
      return
    let data = get_all_weapons()
    if (data == null)
      return
    let cm = get_countermeasures_data()
    let old = this.cachedCounterMeasuresData
    if (this.isWeaponsDataChanged(this.cachedWeaponsData, data))
      this.updatePresetData(data)
    else if (old?.flares != cm.flares || old?.chaffs != cm.chaffs || old?.mode != cm.mode
        || airWeaponSelectorView.get()?.isPeriodicFlaresOn != get_periodic_countermeasure_enabled())
      this.updateView()
  }

  onEventControlsChangedShortcuts = @(_) this.updateView()

  function onEventControlsPresetChanged(_v) {
    this.isReinitDelayed = true
  }

  function reinitScreen() {
    if (!this.isValid())
      return
    if (!this.isSelectorPinned()) {
      this.close()
      return
    }
    if (this.isOpened()) {
      this.updateUnitAndPreset()
      this.updateView()
      return
    }
    if (isAirWeaponSelectorOpenedAndPinned.get())
      this.open()
  }
}

let openHudAirWeaponSelector = @() getCurrentHandler()?.open()

function setAttachedToActionBar(isAttached) {
  let selectorHandler = getCurrentHandler()
  if (selectorHandler == null || isAttached == selectorHandler.isAttachedToActionBar)
    return

  if (isAttached) {
    selectorHandler.attachToActionBar()
    if (!selectorHandler.isOpened())
      selectorHandler.open()
    return
  }
  selectorHandler.detachFromActionBar()
  if (selectorHandler.beforeAttachedToActionBarState.isOpened)
    openHudAirWeaponSelector()
  else
    selectorHandler.close()
}


isAirWeaponSelectorOpened.set(false)
airWeaponSelectorView.set(null)
airWeaponSelectorBox.set(null)
isAirWeaponSelectorAttachedToActionBar.set(false)
isAirWeaponSelectorAttachedToActionBar.subscribe(@(v) setAttachedToActionBar(v))

airWeaponSelectorBox.subscribe(@(v) v == null ? null : deferOnce(@() broadcastEvent("ChangedShowActionBar")))

function onCloseMultifuncMenu() {
  if (isAirWeaponSelectorOpenedAndPinned.get())
    deferOnce(openHudAirWeaponSelector)
}

eventbus_subscribe("toggleAirWeaponVisualSelector", function(_) {
  let selectorHandler = getCurrentHandler()
  if (selectorHandler == null || selectorHandler.isAttachedToActionBar)
    return
  if (selectorHandler.isOpened())
    selectorHandler.close()
  else
    selectorHandler.open()
  selectorHandler.checkAndSaveCachedState()
})

eventbus_subscribe("on_multifunc_menu_request", function(evt) {
  if (getCurrentHandler()?.isAttachedToActionBar)
    return
  if (evt.show)
    getCurrentHandler()?.close()
  else
    onCloseMultifuncMenu()
})

eventbus_subscribe("onMultifuncMenuClosed", @(_) onCloseMultifuncMenu())

foreach (evt in ["onLaunchShell", "onSwitchSecondaryWeaponCycle", "onLaunchCountermeasure"])
  eventbus_subscribe(evt, @(_) isAirWeaponSelectorOpened.get() ? deferOnce(updateDataByTimer) : null)

eventbus_subscribe("airWeaponSelector.selectWeapon", @(p) getCurrentHandler()?.selectWeapon(p.weaponIdx))
eventbus_subscribe("airWeaponSelector.selectCounterMeasure", @(p) getCurrentHandler()?.selectCounterMeasure(p.mode))
eventbus_subscribe("airWeaponSelector.togglePin", @(_) getCurrentHandler()?.togglePin())
eventbus_subscribe("airWeaponSelector.togglePeriodicFlares", @(_) getCurrentHandler()?.togglePeriodicFlares())
eventbus_subscribe("airWeaponSelector.close", @(_) getCurrentHandler()?.onCancel())

return freeze({
  HudAirWeaponSelector
})
