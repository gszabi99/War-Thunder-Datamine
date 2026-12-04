from "%appGlobals/dargScreenModel.nut" import mkScreenModel






let { screen, setField, reset } = mkScreenModel("saveData", @() {
  isOpen = false
  hasMsgBox = false
  sortItems = []
  sortIdx = 0
  rows = []
  
  listings = 0
  focusSeq = 0
  lastButtonId = null
  canLoad = false
  canDelete = false
  needPadCursor = false
  selectedIdx = 0
  fileName = ""
  hoveredIdx = null
  isEditFocused = false
})

return freeze({
  saveDataScreen = screen
  setSaveDataField = setField
  resetSaveDataScreen = reset
})
