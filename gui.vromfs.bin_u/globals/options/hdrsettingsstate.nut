from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, itemW, setField, setItem, reset } = mkScreenModel("hdrSettings", @() {
  title = ""
  rows = []
})

return freeze({
  hdrSettingsScreen = screen
  hdrSettingsItemW = itemW
  setHdrSettingsField = setField
  setHdrSettingsItem = setItem
  resetHdrSettingsScreen = reset
})
