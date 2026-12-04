from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("platformLogin", @() {
  hasAuthButton = false
  eulaHint = ""
  userTag = ""
  warningText = ""
  notifyText = ""
})

return freeze({
  platformLogin = screen
  setPlatformLoginField = setField
  resetPlatformLogin = reset
})
