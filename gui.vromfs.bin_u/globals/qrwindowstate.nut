from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let { screen, setField, reset } = mkScreenModel("qrWindow", @() {
  title = ""
  infoText = ""
  codes = []
  qrSize = 0
  buttons = []
  needPadCursor = false
})

return freeze({
  qrWindowScreen = screen
  setQrWindowField = setField
  resetQrWindowScreen = reset
})
