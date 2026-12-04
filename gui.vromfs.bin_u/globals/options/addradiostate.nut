from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("addRadio", @() {
  title = ""
  name = ""
  url = ""
})

return freeze({
  addRadioScreen = screen
  setAddRadioField = setField
  resetAddRadioScreen = reset
})
