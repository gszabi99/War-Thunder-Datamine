from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("twoStep", @() {
  statusText = ""
  authImage = ""
  hasRestoreLink = false
  code = ""
  isRememberDevice = false
  isWrongCode = false
  curTime = ""
})

return freeze({
  twoStepScreen = screen
  setTwoStepField = setField
  resetTwoStepScreen = reset
})
