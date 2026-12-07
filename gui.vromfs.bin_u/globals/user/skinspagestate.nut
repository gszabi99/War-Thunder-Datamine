from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("skinsPage", @() {
  openId = null
  totalText = ""
  filterView = null
  isEmpty = false
  rows = []
  category = ""
  skins = []
  skin = ""
  desc = null
})

return freeze({
  skinsPageScreen = screen
  setSkinsPageField = setField
  resetSkinsPageScreen = reset
})
