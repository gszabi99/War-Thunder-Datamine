from "%appGlobals/dargScreenModel.nut" import mkScreenModel







let { screen, setField, reset } = mkScreenModel("fileDialog", @() {
  isOpen = false
  title = ""
  openText = ""
  canBack = false
  canForward = false
  isNavVisible = false
  canToggleNav = false
  navItems = []
  pathParts = []
  dirPath = ""
  isPathEditing = false
  pathText = ""
  isNameEditing = false
  header = []
  rows = []
  selectedIdx = null
  fileName = ""
  filters = []
  filterIdx = 0
  needPadCursor = false
  hasMsgBox = false
  focusSeq = 0
})

return freeze({
  fileDialogScreen = screen
  setFileDialogField = setField
  resetFileDialogScreen = reset
})
