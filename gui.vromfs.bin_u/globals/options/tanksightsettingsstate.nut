from "%appGlobals/dargScreenModel.nut" import mkScreenModel




let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("tankSightSettings", @() {
  sections = []
  unitPickers = []
  expandedSection = null
  canDeletePreset = false
  toggleTexts = {}
  isPreviewMode = false
  presetNames = []
  presetName = ""
})

return freeze({
  tankSightSettingsScreen = screen
  tankSightSettingsItems = items
  tankSightSettingsItemW = itemW
  setTankSightSettingsField = setField
  setTankSightSettingsItem = setItem
  resetTankSightSettingsScreen = reset
})
