import "%rGui/globalState.nut" as globalState
import "%rGui/hudUnitType.nut" as hudUnitType
import "%rGui/shipHud.nut" as shipHud
import "%rGui/hud/shipHudTouch.nut" as shipHudTouch
import "%rGui/tankExHud.nut" as tankExHud
import "%rGui/hud/scoreboard/mkScoreboard.nut" as mkScoreboard
import "%rGui/tankHud.nut" as tankHud
import "%rGui/infantryDroneHud.nut" as infantryDroneHud
import "%rGui/hud/hudRootWarnings.nut" as hudRootWarnings
from "%rGui/hud/airWeaponSelector.nut" import airWeaponSelector
from "%rGui/hud/hudLayers.nut" import hudLayout, hudLayers, hudScreenFade
from "%rGui/hudState.nut" import isPlayingReplay, unitType
from "%rGui/helicopterHud.nut" import helicopterHud
from "%rGui/infantryHud.nut" import infantryHud
from "%rGui/hud/mfm.nut" import mfmComp
from "%rGui/hud/voiceMenu.nut" import voiceMenuComp
from "%rGui/hud/chooseVehicleMenu.nut" import chooseVehicleMenuComp
from "%rGui/hud/actionBarWheel.nut" import actionBarWheelComp
from "%appGlobals/controls/assignShortcutState.nut" import isWaitingInput
from "%appGlobals/clientState/touchScreen.nut" import useTouchscreen
from "%rGui/globals/ui_library.nut" import *

let shipExHud = require("%rGui/shipExHud.nut")
let { aircraftHud } = require("%rGui/aircraftHud.nut")
let garrisonBotMarkers = require("%rGui/hud/garrisonBotMarkers.nut")
let { hudExpo } = require("%rGui/hud/hudExpo.nut")

let wheelMenuComps = [mfmComp, voiceMenuComp, chooseVehicleMenuComp, actionBarWheelComp]

function getUnitHudComps() {
  if (!globalState.isInFlight.get())
    return null
  if (useTouchscreen && hudUnitType.isShip())
    return [shipHudTouch].extend(wheelMenuComps)

  local unitHud = null
  if (hudUnitType.isHelicopter())
    unitHud = helicopterHud
  else if (hudUnitType.isAir())
    unitHud = aircraftHud
  else if (hudUnitType.isTank())
    unitHud = tankHud
  else if (hudUnitType.isShip())
    unitHud = shipHud
  else if (hudUnitType.isSubmarine())
    unitHud = shipExHud
  else if (hudUnitType.isHuman())
    unitHud = infantryHud




  else if (hudUnitType.isHumanAirDrone())
    unitHud = infantryDroneHud
  else if (hudUnitType.isHumanHeliDrone())
    unitHud = infantryDroneHud

  if (unitHud == null)
    return null
  return [garrisonBotMarkers, unitHud, airWeaponSelector].extend(wheelMenuComps)
}

let scoreboard = freeze({
  size = FLEX
  halign = ALIGN_CENTER
  children = mkScoreboard()
})


function getHudParts(layoutType, isWaiting) {
  let res = []
  if (layoutType == "expo")
    return isWaiting ? res : res.append(hudExpo, hudScreenFade)
  if (layoutType != null && layoutType != "cutscene")
    res.append({ size = FLEX, children = getUnitHudComps() }, scoreboard)
  if (isWaiting)
    return res
  if (layoutType != null)
    res.append(hudLayers, hudRootWarnings)
  return res.append(hudScreenFade)
}

let hud = @() {
  watch = [hudLayout, isWaitingInput, globalState.isInFlight, unitType, isPlayingReplay]
  size = FLEX
  children = getHudParts(hudLayout.get()?.type, isWaitingInput.get())
}

return freeze({ hud, getHudParts })
