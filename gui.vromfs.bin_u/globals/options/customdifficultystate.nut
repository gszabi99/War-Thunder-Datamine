from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("customDifficulty", @() {
  rows = []
  infoText = ""
  
  presets = null
  needPadCursor = false
})

return freeze({
  customDifficultyScreenModel = freeze({ screen, items, setItem })
  customDifficultyScreen = screen
  customDifficultyItems = items
  customDifficultyItemW = itemW
  setCustomDifficultyField = setField
  resetCustomDifficultyScreen = reset
})
