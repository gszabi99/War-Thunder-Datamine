from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField } = mkScreenModel("updater", @() {
  text = ""
  subText = ""
  percent = 0.0
  canCancel = false
})

return freeze({
  updaterScreen = screen
  setUpdaterField = setField
})
