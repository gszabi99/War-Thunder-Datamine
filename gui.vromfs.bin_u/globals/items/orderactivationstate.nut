from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let { screen, setField, reset } = mkScreenModel("orderActivation", @() {
  isOpen = false
  items = []
  selectedIdx = null
  desc = null
  mainAction = null
  warningText = ""
})

return freeze({
  orderActivationScreen = screen
  setOrderActivationField = setField
  resetOrderActivationScreen = reset
})
