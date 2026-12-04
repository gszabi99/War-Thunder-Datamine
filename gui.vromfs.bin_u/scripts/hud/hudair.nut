from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/hud/hudActionBar.nut" import mkActionBarAir
from "%scripts/hud/hudWithWeaponSelector.nut" import HudWithWeaponSelector
from "%scripts/hud/hudDisplayTimers.nut" import hudDisplayTimersInit, hudDisplayTimersReInit
from "hudActionBar" import getOwnerUnitName
from "replays" import is_replay_playing
from "mission" import get_game_type
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%appGlobals/hud/hudMapColumnState.nut" import isHudMapVisible
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/hud/hudConsts.nut" import HUD_VIS_PART

let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")

let HudAir = class (HudWithWeaponSelector) {
  layoutType = "air"
  mapColumn = { killFeed = { height = "0.2@shHud", gap = "0.02@shHud" }, map = "right" }
  function init() {
    hudDisplayTimersInit(ES_UNIT_TYPE_AIRCRAFT)
    this.actionBar = mkActionBarAir()

    this.updateTacticalMapVisibility()
    this.createAirWeaponSelector(getPlayerCurUnit())
  }

  function reinitScreen(_params = null) {
    HudWithWeaponSelector.reinitScreen.call(this)
    hudDisplayTimersReInit()
    this.updateTacticalMapVisibility()
    this.actionBar?.reinit()
  }

  function updateTacticalMapVisibility() {
    let ownerUnit = getAircraftByName(getOwnerUnitName())
    let shouldShowMapForAircraft = (get_game_type() & GT_RACE) != 0 
      || (getPlayerCurUnit()?.tags ?? []).contains("type_strike_ucav") 
      || ( 
        hasFeature("uavMiniMap") && ((ownerUnit?.isTank() ?? false)
        || (ownerUnit?.isShip() ?? false))
      )
    let isVisible = shouldShowMapForAircraft && !is_replay_playing()
      && g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.MAP)
    isHudMapVisible.set(isVisible)
  }
}

return freeze({
  HudAir
})
