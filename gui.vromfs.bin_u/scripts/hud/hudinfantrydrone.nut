from "%scripts/hud/unitHudController.nut" import UnitHudController, infantryMapColumn
from "%scripts/hud/hudActionBar.nut" import mkActionBarAir
from "%scripts/hud/hudDisplayTimers.nut" import hudDisplayTimersInit, hudDisplayTimersReInit
from "replays" import is_replay_playing
from "hudActionBar" import getActionBarUnitName
from "%scripts/respawn/tacticalMapHudTypeState.nut" import getCachedMapHudType, setCachedMapHudType
from "%scripts/dagui_library.nut" import *
from "%appGlobals/hud/hudMapColumnState.nut" import isHudMapVisible
from "%globalScripts/unitTypeConsts.nut" import *
from "%globalScripts/hudNativeConsts.nut" import *
from "%scripts/hud/hudConsts.nut" import HUD_VIS_PART

let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")

let HudInfantryDrone = class(UnitHudController) {
  layoutType = "drone"
  mapColumn = infantryMapColumn

  function init() {
    hudDisplayTimersInit(ES_UNIT_TYPE_AIRCRAFT)
    this.actionBar = mkActionBarAir()

    this.updateTacticalMapVisibility()
  }

  function reinitScreen(_params = null) {
    hudDisplayTimersReInit()
    this.updateTacticalMapVisibility()
    this.actionBar?.reinit()
  }

  function updateTacticalMapVisibility() {
    let isVisible = !is_replay_playing() && g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.MAP)
    isHudMapVisible.set(isVisible)

    let unitName = getActionBarUnitName()
    if (unitName != "" && getCachedMapHudType(unitName) == null)
      setCachedMapHudType(unitName, HUD_TYPE_TANK)
  }
}

return freeze({
  HudInfantryDrone
})
