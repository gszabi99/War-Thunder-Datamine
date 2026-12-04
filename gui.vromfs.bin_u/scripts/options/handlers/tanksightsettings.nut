import "%scripts/global/updateExtWatched.nut" as updateExtWatched
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/options/tankSightOptions.nut" import getSightOptionValueIdx, initTankSightOptions, updateTankSightCrosshairOpts
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "tankSightSettings" import set_tank_sight_setting, set_tank_sight_highlight_obj, load_tank_sight_settings, get_tank_sight_settings, save_tank_sight_settings, get_tank_sight_presets, apply_tank_sight_preset
  , switch_tank_sight_settings_mode, TSM_SIMPLE, TSM_LIGHT, TSM_NIGHT_VISION, TSM_THERMAL, TSI_CROSSHAIR, on_exit_from_tank_sight_settings
  , reset_tank_sight_settings, save_user_tank_sight_preset, get_tank_alt_crosshair, delete_user_tank_sight_preset
from "dagor.localize" import doesLocTextExist
from "eventbus" import eventbus_subscribe
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals, mkComboItems, locText
from "%appGlobals/options/tankSightSettingsState.nut" import tankSightSettingsScreen, tankSightSettingsItems,
  setTankSightSettingsField, setTankSightSettingsItem, resetTankSightSettingsScreen
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { tankSightOptionsMap, tankSightOptionsSections } = require("%scripts/options/tankSightOptions.nut")
let unitOptions = require("%scripts/options/tankSightUnitOptions.nut")

const SELECT_PRESET_COMBOBOX_ID = "select_preset_combobox"

let getOptionControlObjId = @(sightOptionType) $"sight_option_{sightOptionType}"

let modeToBgImageModePostfix = {
  [TSM_SIMPLE] = "day",
  [TSM_NIGHT_VISION] = "nightvision",
  [TSM_LIGHT] = "night",
  [TSM_THERMAL] = "thermal"
}

let customPresetOption = { value = "", text = "#tankSight/customPreset", isPredefinedPreset = true }
let getPresetsOptions = @() [customPresetOption]
  .extend(
    get_tank_sight_presets()
      .reduce(function(presets, isPredefinedPreset, presetName) {
        let text =  isPredefinedPreset && doesLocTextExist($"tankSight/{presetName}")
          ? loc($"tankSight/{presetName}")
          : presetName
        return presets.append({
          text
          isPredefinedPreset
          value = presetName
          sortId = text.tolower()
        })
      }, [])
      .sort(@(p1, p2) p1.isPredefinedPreset <=> p2.isPredefinedPreset
        || p1.sortId <=> p2.sortId)
  )

let publishSightOption = @(optType, idx) setTankSightSettingsItem(getOptionControlObjId(optType), "value", idx)
let publishSightOptionItems = @(optType)
  setTankSightSettingsItem(getOptionControlObjId(optType), "items", mkComboItems(tankSightOptionsMap[optType].options))

let buttonCalls = freeze({
  btn_save = @(h) h.onSave()
  btn_reset = @(h) h.onReset()
  btn_save_preset = @(h) h.openPresetNameWnd()
  btn_delete_preset = @(h) h.onDeleteUserPreset()
  btn_toggle_preview = @(h) h.onToggleSightPreviewMode()
  btn_toggle_lighting = @(h) h.toggleSightMode(TSM_LIGHT)
  btn_toggle_nv = @(h) h.toggleSightMode(TSM_NIGHT_VISION)
  btn_toggle_thermal = @(h) h.toggleSightMode(TSM_THERMAL)
  btn_back = @(h) h.goBack()
})


let TankSightPresetNameWnd = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/empty.blk"
  onSave = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "tankSightPresetName" }]

  function onPresetName(name) {
    this.goBack()
    this.onSave(name)
  }
}
register_gui_handler("TankSightPresetNameWnd", TankSightPresetNameWnd)

subscribeScreenActions("tankSightPresetName.action", TankSightPresetNameWnd, {
  save = @(h, p) h.onPresetName(p.name)
  close = @(h, _) h.goBack()
}.map(whenNoModals))


local class TankSightSettings (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/options/tankSightSettingsShell.blk"

  sightMode = mkHardPersist("options.handlers.tankSightSettings")("tankSightSettingsMode", { value = TSM_SIMPLE })
  tankSightPresets = []
  isDargListOpen = false

  getWidgetsList = @() [{ widgetId = DargWidgets.TANK_SIGHT_SETTINGS },
    { widgetId = DargWidgets.SCREEN, screen = "tankSightSettings" }]

  
  onShellBack = @(_) this.isDargListOpen ? null : this.goBack()

  updateIsPreviewExtWatched = @()
    updateExtWatched({ tankSightIsPreviewMode = tankSightSettingsScreen.get().isPreviewMode })

  function initScreen() {
    resetTankSightSettingsScreen()
    setTankSightSettingsField("unitPickers", unitOptions.types.map(@(t) t.id))
    setTankSightSettingsField("sections", tankSightOptionsSections.map(@(section) {
      id = section.id
      title = locText(section.title)
      options = section.options.map(getOptionControlObjId)
    }))
    foreach (section in tankSightOptionsSections)
      foreach (optType in section.options) {
        publishSightOptionItems(optType)
        publishSightOption(optType, tankSightOptionsMap[optType].idx)
      }
    this.expandSection(tankSightOptionsSections[0].id)
    unitOptions.init()
    this.updateSightMode()
    this.updateCrosshairOptions()
    this.updatePresetsOptions()
    this.applySettingsForSelectedUnit()
    this.updateIsPreviewExtWatched()
  }

  function onDestroy() {
    on_exit_from_tank_sight_settings()
  }

  function openPresetNameWnd() {
    setTankSightSettingsField("presetName", "")
    handlersManager.loadHandler(TankSightPresetNameWnd,
      { onSave = Callback(@(name) this.onSaveCustomPreset(name), this) })
  }

  function onChangeUnitOption(id, idx) {
    unitOptions?[id].onChange(idx)
    this.updateCrosshairOptions()
    this.applySettingsForSelectedUnit()
    this.selectPreset(0)
  }

  function selectPreset(idx) {
    setTankSightSettingsItem(SELECT_PRESET_COMBOBOX_ID, "value", idx)
    setTankSightSettingsField("canDeletePreset", !(this.tankSightPresets?[idx].isPredefinedPreset ?? true))
  }

  function onChangePreset(idx) {
    this.selectPreset(idx)
    let { value = "" } = this.tankSightPresets?[idx]
    if (value == "")
      return

    apply_tank_sight_preset(value)
    this.updateTankSightsOptions(get_tank_sight_settings())
  }

  function onSaveCustomPreset(presetName) {
    save_user_tank_sight_preset(presetName)
    this.updatePresetsOptions(presetName)
  }

  function updatePresetsOptions(presetToSet = customPresetOption.value) {
    this.tankSightPresets = getPresetsOptions()
    setTankSightSettingsField("presetNames", this.tankSightPresets.map(@(p) p.value))
    setTankSightSettingsItem(SELECT_PRESET_COMBOBOX_ID, "items", mkComboItems(this.tankSightPresets))
    this.selectPreset(this.tankSightPresets.findindex(@(p) p.value == presetToSet) ?? 0)
  }

  function updateCrosshairOptions() {
    updateTankSightCrosshairOpts()
    publishSightOptionItems(TSI_CROSSHAIR)
    publishSightOption(TSI_CROSSHAIR, tankSightOptionsMap[TSI_CROSSHAIR].idx)
  }

  function applySettingsForSelectedUnit() {
    let settings
      = load_tank_sight_settings(unitOptions.UNIT.value, unitOptions.COUNTRY.value, unitOptions.RANK.value)
    this.updateTankSightsOptions(settings)
  }

  function updateTankSightsOptions(settings) {
    foreach (optType, optValue in settings) {
      if (optType not in tankSightOptionsMap)
        continue
      let valueIdx = getSightOptionValueIdx(optType, optValue)
      if (valueIdx == null)
        this.trySetUnknownSightOption(optType, optValue)
      else
        publishSightOption(optType, valueIdx)
    }
  }

  function trySetUnknownSightOption(optType, optValue) {
    let { handleUnknownValue = null } = tankSightOptionsMap[optType]
    if (!handleUnknownValue)
      return
    let { shouldUpdateView = false, newIdx } = handleUnknownValue(optValue)
    if (shouldUpdateView)
      publishSightOptionItems(optType)
    publishSightOption(optType, newIdx)
  }

  function onSave() {
    save_tank_sight_settings(unitOptions.UNIT.value, unitOptions.COUNTRY.value, unitOptions.RANK.value)

    if (unitOptions.UNIT.value != "")
      return

    let nonDefaultSightUnits = unitOptions.UNIT.options
      .map(@(opt) opt.value)
      .filter(@(uName) get_tank_alt_crosshair(uName) != "")
      .map(@(uName) getUnitName(uName))

    if (nonDefaultSightUnits.len() > 0)
      scene_msg_box(
        "non_default_sight_notification", null,
        loc("tankSight/nonDefaultSightNotification", { nonDefUnits = ", ".join(nonDefaultSightUnits) }),
        [["ok", @() null ]], "ok"
      )
  }

  function onReset() {
    reset_tank_sight_settings()
    this.selectPreset(0)
    this.updateTankSightsOptions(get_tank_sight_settings())
  }

  function expandSection(sectionId) {
    setTankSightSettingsField("expandedSection", sectionId)
    set_tank_sight_highlight_obj(sectionId)
  }

  function onSectionClick(sectionId) {
    if (tankSightSettingsScreen.get().expandedSection == sectionId)
      setTankSightSettingsField("expandedSection", null)
    else
      this.expandSection(sectionId)
  }

  function onChangeSightOption(optType, idx) {
    let { value = null } = tankSightOptionsMap?[optType].options[idx]
    if (value == null)
      return
    publishSightOption(optType, idx)
    set_tank_sight_setting({ param = optType, value })
    this.selectPreset(0)
  }

  function onToggleSightPreviewMode() {
    setTankSightSettingsField("isPreviewMode", !tankSightSettingsScreen.get().isPreviewMode)
    this.updateIsPreviewExtWatched()
  }

  function toggleSightMode(mode) {
    this.sightMode.value = this.sightMode.value == mode ? TSM_SIMPLE : mode
    this.updateSightMode()
  }

  function onDeleteUserPreset() {
    let curPresetIdx = tankSightSettingsItems.get()?[SELECT_PRESET_COMBOBOX_ID].value ?? 0
    let curPresetName = this.tankSightPresets?[curPresetIdx].value ?? ""
    let okCb = Callback(function() {
      delete_user_tank_sight_preset(curPresetName)
      this.updatePresetsOptions()
    }, this)
    scene_msg_box(
      "delete_user_sight_preset", null,
      loc("tankSight/confirmUserPresetDeletion", { name = curPresetName }),
      [ ["ok", okCb ], ["cancel" @() null] ],
      "cancel"
    )
  }

  function updateSightMode() {
    let mode = this.sightMode.value
    let dayText = loc("tankSight/dayVisionPreview")
    switch_tank_sight_settings_mode(mode)
    updateExtWatched({ tankSightBgImageModePostfix = modeToBgImageModePostfix[mode] })
    setTankSightSettingsField("toggleTexts", {
      btn_toggle_lighting = mode == TSM_LIGHT ? dayText : loc("hotkeys/ID_TOGGLE_GM_CROSSHAIR_LIGHTING")
      btn_toggle_nv = mode == TSM_NIGHT_VISION ? dayText : loc("hotkeys/ID_TANK_NIGHT_VISION")
      btn_toggle_thermal = mode == TSM_THERMAL ? dayText : loc("hotkeys/thermalVersionPreview")
    })
  }

  onEventTankSightObjectClick = @(tso) this.expandSection(tso)
}

eventbus_subscribe("TankSightObjectClick", @(tso) broadcastEvent("TankSightObjectClick", tso))

register_gui_handler("TankSightSettings", TankSightSettings)

subscribeScreenActions("tankSightSettings.action", TankSightSettings, {
  unitOption = @(h, p) h.onChangeUnitOption(p.id, p.idx)
  preset = @(h, p) h.onChangePreset(p.idx)
  sightOption = @(h, p) h.onChangeSightOption(p.id.split("_").top().tointeger(), p.idx)
  section = @(h, p) h.onSectionClick(p.id)
  button = @(h, p) buttonCalls?[p.id](h)
}.map(whenNoModals).__update({
  listOpen = function(h, p) { h.isDargListOpen = p.isOpen }
}))

return function() {
  initTankSightOptions()
  handlersManager.loadHandler(TankSightSettings)
}
