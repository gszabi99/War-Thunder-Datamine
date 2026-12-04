from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "frp" import Watched


let { screen, setField, reset } = mkScreenModel("wishlist", @() {
  title = ""
  countText = null
  maxCountText = ""
  filterView = null
  hasFilter = false
  rows = []
  selected = null
  emptyText = null
  unitInfo = null
  unitTimers = null
})

return freeze({
  addWishView = Watched(null)
  wishlistScreen = screen
  setWishlistField = setField
  resetWishlistScreen = reset
})
