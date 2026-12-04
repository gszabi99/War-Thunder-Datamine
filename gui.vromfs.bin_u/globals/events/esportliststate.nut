from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, itemW, setField, setItem, reset } = mkScreenModel("eSportList", @() {
  backSceneName = ""
  header = ""
  dates = ""
  visibleIds = []
  scrollToId = null
  filterView = null
})

return freeze({
  eSportListScreen = screen
  eSportListItemW = itemW
  setESportListField = setField
  setESportListItem = setItem
  resetESportListScreen = reset
})
