from "%scripts/hud/hudAirWeaponSelector.nut" import HudAirWeaponSelector
from "%scripts/hud/unitHudController.nut" import UnitHudController

let HudWithWeaponSelector = class (UnitHudController) {
  airWeaponSelector = null

  function onDestroy() {
    UnitHudController.onDestroy.call(this)
    this.airWeaponSelector?.onDestroy()
    this.airWeaponSelector = null
  }

  function reinitScreen(_params = null) {
    this.airWeaponSelector?.reinitScreen()
  }

  function createAirWeaponSelector(unit) {
    this.airWeaponSelector = HudAirWeaponSelector(unit)
  }
}

return freeze({
  HudWithWeaponSelector
})
