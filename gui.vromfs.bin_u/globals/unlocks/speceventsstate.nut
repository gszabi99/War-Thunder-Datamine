from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, setField, reset } = mkScreenModel("specEvents", @() {
  backSceneName = ""
  events = []
  scrollTo = null
  filterView = null
  rewards = []
  orders = null
})

return freeze({
  specEventsScreen = screen
  setSpecEventsField = setField
  resetSpecEventsScreen = reset
})
