from "frp" import Watched







let mkFields = @() {
  slots = []
  hasMissionBlock = false
  selectedId = -1
  countryIcon = ""
  spawnButton = null
  additionalUnits = []
  hintText = ""
  spareChoice = null
}

let respawnSlotbar = Watched(mkFields())

let setRespawnSlotbarFields = @(fields) respawnSlotbar.mutate(@(s) s.__update(fields))
let resetRespawnSlotbar = @() respawnSlotbar.set(mkFields())

return freeze({
  respawnSlotbar
  setRespawnSlotbarFields
  resetRespawnSlotbar
})
