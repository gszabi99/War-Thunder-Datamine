from "%rGui/wwMap/wwConfigurableValues.nut" import getArtilleryParams
from "%rGui/wwMap/wwArmyStates.nut" import armiesData
from "%appGlobals/worldWar/wwArtilleryStatus.nut" import artilleryReadyState
from "worldwar" import wwGetSpeedupFactor, wwGetOperationTimeMillisec
from "dagor.workcycle" import setTimeout, clearTimer
from "%rGui/globals/ui_library.nut" import *

let hasArtilleryAbility = @(armyData) armyData?.specs.canArtilleryFire ?? false

let artilleryTimers = {}

function getCooldownAfterMoveMillisec(params) {
  return (params.cooldownAfterMoveSec * 1000 / wwGetSpeedupFactor()).tointeger()
}

function updateReadyStatus(armyData, value) {
  if (armyData.name in artilleryTimers) {
    clearTimer(artilleryTimers[armyData.name])
    artilleryTimers.$rawdelete(armyData.name)
  }

  if (artilleryReadyState.get()?[armyData.name] == value)
    return
  artilleryReadyState.mutate(@(v) v[armyData.name] <- value)
}

function updateArtilleryReadyStatus(armyData) {
  let artillery = getArtilleryParams(armyData)
  if (artillery == null)
    return

  let stoppedAtMillisec = armyData.getInt("stoppedAtMillisec", 0)
  if (stoppedAtMillisec <= 0 || armyData.artilleryAmmo.ammo == 0) {
    updateReadyStatus(armyData, false)
    return
  }

  let coolDownMillisec = getCooldownAfterMoveMillisec(artillery)
  let leftToFireEnableTime = max(stoppedAtMillisec + coolDownMillisec - wwGetOperationTimeMillisec(), 0)
  if (leftToFireEnableTime > 0) {
    updateReadyStatus(armyData, false)
    artilleryTimers[armyData.name] <- setTimeout(leftToFireEnableTime / 1000, @() updateReadyStatus(armyData, true))
    return
  }

  updateReadyStatus(armyData, true)
}

armiesData.subscribe(function(_p) {
  armiesData.get().each(function(army) {
  if (hasArtilleryAbility(army))
    updateArtilleryReadyStatus(army)
  })
})

return freeze({
  artilleryReadyState
  getArtilleryParams
  isSAM = @(armyData) armyData?.iconOverride == "sam_site"
})