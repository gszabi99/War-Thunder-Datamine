from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let campaignStatRows = freeze([["wins", "multiplayer/BattlesWon"], ["sectors", "multiplayer/sectors"],
  ["bombers", "multiplayer/bombers"], ["fighters", "multiplayer/fighters"], ["infantry", "multiplayer/infantry"],
  ["tanks", "multiplayer/tanks"], ["artillery", "multiplayer/artillery"], ["ships", "multiplayer/ships"]])
let { screen, itemW, setField, setItem, reset } = mkScreenModel("campaignPreview", @() {
  title = ""
  date = ""
  flag = ""
  stats = {}
  logLines = []
  isMapShown = false
  isLogShown = false
})

return freeze({
  campaignPreviewScreen = screen
  campaignPreviewItemW = itemW
  setCampaignPreviewField = setField
  setCampaignPreviewItem = setItem
  resetCampaignPreviewScreen = reset
  campaignStatRows
})
