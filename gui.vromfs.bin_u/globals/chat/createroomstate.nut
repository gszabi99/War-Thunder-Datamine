from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("chatCreateRoom", @() {
  uid = null
  tabs = []
  curTabIdx = 0
  nameLimits = ""
  nameMaxLen = 0
  titleLimits = ""
  nameCorrection = { text = "", version = 0 }
  categories = null
  categoryIdx = 0
  isValid = false
})

return freeze({
  createRoomScreen = screen
  setCreateRoomField = setField
  resetCreateRoomScreen = reset
})
