from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "%sqstd/frp.nut" import Watched
from "%sqstd/underscore.nut" import isEqual

let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("contacts", @() {
  groups = []
  curGroup = ""
  rows = []
  hasMore = false
  totalText = ""
  selectedIdx = -1
  search = ""
  searchTitle = ""
  searchState = ""
  wndSizes = null
})


let setChangedField = @(field, value) isEqual(screen.get()?[field], value) ? null : setField(field, value)
let battleContactsId = Watched(null)

return freeze({
  contactsScreen = screen
  contactItems = items
  contactItemW = itemW
  setContactsField = setChangedField
  setContactsItem = setItem
  resetContactsScreen = reset
  battleContactsId
})
