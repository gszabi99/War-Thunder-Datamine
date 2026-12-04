from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, setField, reset } = mkScreenModel("graphCompareBullets", @() {
  pages = []
  pageIdx = 0
  subPages = []
  subPageIdx = 0
  options = []
  canAddBullet = false
  shotSettings = []
  player = null
  isRequesting = false
  bullets = []
})

return freeze({
  graphCompareBulletsScreen = screen
  setGraphCompareBulletsField = setField
  resetGraphCompareBulletsScreen = reset
})
