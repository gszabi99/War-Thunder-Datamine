from "%scripts/hud/hudActionBar.nut" import mkActionBarAir
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/hud/hudWithWeaponSelector.nut" import HudWithWeaponSelector
from "gameplayBinding" import isShowTankMinimap
from "replays" import is_replay_playing
from "%scripts/dagui_library.nut" import *
from "%appGlobals/hud/hudMapColumnState.nut" import isHudMapVisible
from "%scripts/hud/hudConsts.nut" import HUD_VIS_PART

let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")

let HudHeli = class (HudWithWeaponSelector) {
  layoutType = "heli"
  mapColumn = { killFeed = { height = "0.15@shHud", gap = "0.02@shHud" }, map = "right" }

  function init() {
    this.actionBar = mkActionBarAir()
    this.updateTacticalMapVisibility()
    this.createAirWeaponSelector(getPlayerCurUnit())
  }

  function reinitScreen(_params = null) {
    HudWithWeaponSelector.reinitScreen.call(this)
    this.actionBar?.reinit()
    this.updateTacticalMapVisibility()
  }

  function updateTacticalMapVisibility() {
    let shouldShowMapForHelicopter = isShowTankMinimap()
    let isVisible = shouldShowMapForHelicopter && !is_replay_playing()
      && g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.MAP)
    isHudMapVisible.set(isVisible)
  }
}

return freeze({
  HudHeli
})