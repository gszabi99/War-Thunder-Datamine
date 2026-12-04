from "%scripts/hud/unitHudController.nut" import UnitHudController
from "%scripts/hud/hudActionBar.nut" import ActionBar
from "%scripts/hud/hudDisplayTimers.nut" import hudDisplayTimersInit, hudDisplayTimersReInit
from "%scripts/hud/hudState.nut" import isInKillerCamera
from "%appGlobals/hud/hudState.nut" import isCarrierMenuActive
from "hudState" import hud_request_hud_ship_debuffs_state, shouldShowSubmarineMinimap
from "%scripts/dagui_library.nut" import *
from "%appGlobals/hud/hudMapColumnState.nut" import isHudMapVisible
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/hud/hudConsts.nut" import HUD_VIS_PART

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")

let HudShip = class (UnitHudController) {
  layoutType = "ship"
  mapColumn = { killFeed = { height = "0.2@shHud", gap = "0.02@shHud" }, map = "right" }

  isTacticalMapVisibleBySubmarineDepth = true
  onCarrierMenuActiveChange = null

  function init() {
    this.isTacticalMapVisibleBySubmarineDepth = shouldShowSubmarineMinimap()
    hudDisplayTimersInit(ES_UNIT_TYPE_SHIP)
    hud_request_hud_ship_debuffs_state()
    this.actionBar = ActionBar()
    g_hud_event_manager.subscribe("tacticalMapVisibility:bySubmarineDepth",
      @(eventData) this.updateTacticalMapVisibilityByDepth(eventData.shouldShow), this)
    this.onCarrierMenuActiveChange = (@(_) this?.updateTacticalMapVisibility()).bindenv(this)
    isCarrierMenuActive.subscribe(this.onCarrierMenuActiveChange)
  }

  function onDestroy() {
    UnitHudController.onDestroy.call(this)
    isCarrierMenuActive.unsubscribe(this.onCarrierMenuActiveChange)
  }

  function reinitScreen(_params = {}) {
    this.actionBar?.reinit()
    this.isTacticalMapVisibleBySubmarineDepth = shouldShowSubmarineMinimap()
    hudDisplayTimersReInit()
    hud_request_hud_ship_debuffs_state()
  }

  function updateTacticalMapVisibilityByDepth(shouldShow) {
    this.isTacticalMapVisibleBySubmarineDepth = shouldShow
    this.updateTacticalMapVisibility()
  }

  function updateTacticalMapVisibility() {
    let isTacticalMapVisible = this.isTacticalMapVisibleBySubmarineDepth
      && !isInKillerCamera.get()
      && !isCarrierMenuActive.get()
      && g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.MAP)

    isHudMapVisible.set(isTacticalMapVisible)
  }
}

return freeze({
  HudShip
})
