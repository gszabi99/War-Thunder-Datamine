from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let mkFields = @() {
  countries = []
  countryIdx = -1
  slots = []
  selectedId = -1
  isShaded = false
  hasTopBar = true
  hasPresetsPanel = false
  showRepairBox = true
  autoRefill = [false, false]
  
  actions = null
}


let models = {}

function getMainSlotbarModel(owner) {
  if (owner not in models)
    models[owner] <- mkScreenModel($"mainSlotbar.{owner}", mkFields)
  return models[owner]
}

return freeze({
  getMainSlotbarModel
  
  
  
  
  MAIN_SLOTBAR_ACTION = "mainSlotbar.action"
})
