import "%scripts/time.nut" as time
import "%scripts/worldWar/inOperation/wwActionsWithUnitsList.nut" as wwActionsWithUnitsList
from "%scripts/worldWar/inOperation/model/wwAirfieldFormation.nut" import WwAirfieldFormation
from "worldwar" import wwGetOperationTimeMillisec
from "%scripts/dagui_library.nut" import *

let WwAirfieldCooldownFormation = class (WwAirfieldFormation) {
  cooldownFinishedMillis = 0

  constructor(blk, airfield) {
    this.units = []
    this.update(blk, airfield)
  }

  function update(blk, airfield) {
    this.units = wwActionsWithUnitsList.loadUnitsFromBlk(blk.getBlockByName("units"))
    this.morale = airfield.createArmyMorale
    if ("cooldownFinishedMillis" in blk)
      this.cooldownFinishedMillis = blk.getInt("cooldownFinishedMillis", 0)
  }

  function clear() {
    WwAirfieldFormation.clear.call(this)
    this.cooldownFinishedMillis = 0
  }

  function getCooldownTime() {
    return max(0, (this.cooldownFinishedMillis - wwGetOperationTimeMillisec()))
  }

  function getCooldownText() {
    let cooldownTime = this.getCooldownTime()
    if (cooldownTime == 0)
      return loc("worldwar/state/ready")

    return time.secondsToString(time.millisecondsToSeconds(cooldownTime), false)
  }
}

return freeze({WwAirfieldCooldownFormation})