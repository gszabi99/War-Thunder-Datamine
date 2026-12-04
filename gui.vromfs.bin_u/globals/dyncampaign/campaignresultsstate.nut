from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let campaignResultsStatRows = freeze([["wins", "multiplayer/BattlesWon"], ["bombers", "debriefing_dyn/bombers"],
  ["fighters", "debriefing_dyn/fighters"], ["infantry", "debriefing_dyn/infantry"], ["tanks", "debriefing_dyn/tanks"],
  ["artillery", "debriefing_dyn/artillery"], ["ships", "debriefing_dyn/ships"]])
let { screen, setField, reset } = mkScreenModel("campaignResults", @() {
  status = ""
  result = ""
  dcWp = ""
  stats = {}
})

return freeze({
  campaignResultsScreen = screen
  setCampaignResultsField = setField
  resetCampaignResultsScreen = reset
  campaignResultsStatRows
})
