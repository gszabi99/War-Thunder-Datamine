from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/slotbar/slotbarPresets/slotbarPresetsUtils.nut" import getPresetsSettings, setPresetsSetting, placePresetsWndOverButton
from "dagor.localize" import doesLocTextExist
from "%scripts/dagui_library.nut" import *
from "%scripts/viewUtils/daguiFonts.nut" import getStringWidthPx

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

function getDependedSettings() {
  return getPresetsSettings().reduce(function(res, value) {
    if (value?.depended == true)
      res.append(value.id)
    return res
  }, [])
}

let SlotbarPresetSettings = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/slotbar/slotbarPresets/slotbarPresetsSettings.blk"

  initialBox = null
  settingsListObj = null

  function initScreen() {
    this.settingsListObj = this.scene.findObject("settingsList")
    this.fillSettings()
    placePresetsWndOverButton(this.scene, this.initialBox)
  }

  function fillSettings() {
    let checkbox = getPresetsSettings().map(function(value) {
      let { id, selected = false } = value
      let tooltipLocKey = $"presets/filter/{id}/tooltip"
      return {
        id
        text = loc($"presets/filter/{id}")
        tooltip = doesLocTextExist(tooltipLocKey) ? loc(tooltipLocKey) : ""
        value = selected
        funcName = "onSettingsSwitch"
        specialParams = "rightToLeft:t='yes'"
      }
    })

    this.updateWndWidth(checkbox.map(@(v) v.text))

    let data = handyman.renderCached("%gui/commonParts/checkbox.tpl", { checkbox })
    this.guiScene.replaceContentFromText(this.settingsListObj, data, data.len(), this)
    this.updateEnabledSettings()
  }

  function updateWndWidth(texts) {
    let textWidth = getStringWidthPx(texts, "fontSmall", this.guiScene)
    let wndWidth = textWidth + to_pixels("1@checkboxSize + 6@blockInterval") 
    this.scene.findObject("wndFrame")["width"] = wndWidth.tostring()
  }

  function getCheckbox(id) {
    return this.settingsListObj.findObject(id)
  }

  function isCheckboxSelected(id) {
    return this.getCheckbox(id).getValue()
  }

  function updateEnabledSettings() {
    let isAutoAbbreviationOn = this.isCheckboxSelected("enable_auto_abbreviation")
    this.getCheckbox("modes_abbreviation").enable(!isAutoAbbreviationOn && this.isCheckboxSelected("show_modes"))
    this.getCheckbox("show_modes").enable(!isAutoAbbreviationOn)
    this.getCheckbox("show_ratings").enable(!isAutoAbbreviationOn)
    this.getCheckbox("show_titles").enable(!isAutoAbbreviationOn)

    if (isAutoAbbreviationOn)
      return

    let dependedSettings = getDependedSettings()
    local countSelected = 0
    local selectedObjId = -1
    for (local i = 0; i < dependedSettings.len(); i++) {
      let settingId = dependedSettings[i]
      this.getCheckbox(settingId).enable(true)
      if (this.isCheckboxSelected(settingId)) {
        countSelected++
        selectedObjId = settingId
      }
    }
    if (countSelected == 1)
      this.getCheckbox(selectedObjId).enable(false)
  }

  function onSettingsSwitch(obj) {
    setPresetsSetting(obj.id, obj.getValue())
    this.updateEnabledSettings()
  }
}
register_gui_handler("SlotbarPresetSettings", SlotbarPresetSettings)

return freeze({
  openSlotbarPresetSettings = @(initialBox, _owner = null)
    handlersManager.loadHandler(SlotbarPresetSettings, { initialBox })
})
