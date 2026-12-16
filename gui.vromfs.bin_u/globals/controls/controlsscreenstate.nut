from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("controls", @() {
  backSceneName = ""
  groupTabs = []
  curGroupIdx = -1
  helpersFilter = []
  helpersFilterIdx = -1
  isHelpersFilterShown = true
  navItems = []
  curNavIdx = 0
  searchText = ""
  rows = []
  selectedRowId = null
})
let scrollOffsY = Watched(0)
let scrollToSectionId = Watched(null)

function resetControlsScreen() {
  reset()
  scrollOffsY.set(0)
  scrollToSectionId.set(null)
}

return freeze({
  controlsScreen = screen
  controlsItems = items
  controlsItemW = itemW
  controlsScrollOffsY = scrollOffsY
  controlsScrollToSectionId = scrollToSectionId
  setControlsScreenField = setField
  setControlsItem = setItem
  resetControlsScreen
})
