from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("chatModifyThread", @() {
  uid = null
  createdBy = ""
  titleLimits = ""
  title = ""
  langIcons = null
  categories = null
  categoryIdx = 0
  isHidden = false
  isPinned = false
  timeHeader = ""
  newTimeText = ""
  time = { text = "", version = 0 }
  isValid = false
})

return freeze({
  modifyThreadScreen = screen
  setModifyThreadField = setField
  resetModifyThreadScreen = reset
})
