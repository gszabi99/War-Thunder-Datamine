from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("invites", @() {
  rows = []
  hasMore = false
  hasInvites = false
  isAutoClose = true
  search = ""
})

return freeze({
  battleInvitesId = Watched(null)
  invitesScreen = screen
  setInvitesField = setField
  resetInvitesScreen = reset
})
