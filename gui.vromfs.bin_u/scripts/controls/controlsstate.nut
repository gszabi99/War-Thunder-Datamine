import "DataBlock" as DataBlock
from "controls" import getCurrentPreset
from "%scripts/controls/controlsPresets.nut" import getControlsPresetFilename
from "%sqstd/string.nut" import startsWith
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *

let ControlsPreset = require("%scripts/controls/controlsPreset.nut")

let isPresetChanged = Watched(false)
let curPreset = persist("curPreset", @() { value = null })
local previewPreset = null

function getCurControlsPreset() {
  return curPreset.value
}

function setCurControlsPreset(preset) {
  curPreset.value = preset
}

function getPreviewControlsPreset() {
  return previewPreset ?? curPreset.value
}

function setPreviewControlsPresetByName(presetName) {
  if (presetName == "") {
    previewPreset = null
    return
  }

  let selectedPreset = ControlsPreset(getControlsPresetFilename(presetName))
  let currentPreset = getCurControlsPreset()
  previewPreset = selectedPreset.basePresetPaths?["default"] == currentPreset.basePresetPaths?["default"]
    ? currentPreset : selectedPreset
}

function clearControlsPresetGuiOptions(preset) {
  const prefix = "USEROPT_"
  let userOptTypes = []
  foreach (oType, _value in preset.params)
    if (startsWith(oType, prefix))
      userOptTypes.append(oType)
  foreach (oType in userOptTypes)
    preset.params.$rawdelete(oType)
}

function getLoadedPresetBlk() {
  let presetBlk = DataBlock()
  getCurrentPreset(presetBlk)
  return presetBlk
}

function restoreCurControlPreset() {
  let preset = ControlsPreset(getLoadedPresetBlk())
  clearControlsPresetGuiOptions(preset)
  setCurControlsPreset(preset)
}
if (curPreset.value == null)
  restoreCurControlPreset()

eventbus_subscribe("before_gui_vrom_unload", @(_) setCurControlsPreset(null))

return freeze({
  getCurControlsPreset
  setCurControlsPreset
  getPreviewControlsPreset
  setPreviewControlsPresetByName
  isPresetChanged
  clearControlsPresetGuiOptions
})
