from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let model = mkScreenModel("controlsConsole", @() {
  backSceneName = ""
  rows = []
})

return freeze({
  controlsConsoleScreenModel = freeze({ screen = model.screen, items = model.items, setItem = model.setItem })
  controlsConsoleScreen = model.screen
  controlsConsoleItems = model.items
  controlsConsoleItemW = model.itemW
  setControlsConsoleField = model.setField
  resetControlsConsoleScreen = model.reset
})
