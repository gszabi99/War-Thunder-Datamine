from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let { screen, setField, reset } = mkScreenModel("shipHitIcons", @() {
  items = []
  mask = 0
  anchorKey = ""
  needPadCursor = false
})

return freeze({
  shipHitIconsScreen = screen
  setShipHitIconsField = setField
  resetShipHitIconsScreen = reset
})
