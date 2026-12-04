from "%scripts/hud/unitHudController.nut" import UnitHudController
from "%scripts/hud/hudActionBar.nut" import ActionBar
from "%scripts/hud/hudDisplayTimers.nut" import hudDisplayTimersInit, hudDisplayTimersReInit
from "%scripts/hud/hudState.nut" import isInKillerCamera
from "%appGlobals/hud/hudState.nut" import isAAComplexMenuActive
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapColumn, isHudMapVisible
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/hud/hudConsts.nut" import HUD_VIS_PART

let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")
let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")

function getShortcutIdForSwitchTacticalMap() {
  let isBound = g_shortcut_type.getShortcutTypeByShortcutId("ID_TOGGLE_UAV_CAMERA").isAssigned("ID_TOGGLE_UAV_CAMERA")
  if (isBound)
    return "ID_TOGGLE_UAV_CAMERA"

  return "ID_SHOW_MULTIFUNC_WHEEL_MENU"
}

let HudTank = class (UnitHudController) {
  layoutType = "tank"
  mapColumn = { killFeed = { height = "0.2@shHud", gap = "0.01@shHud" }, map = "right" }

  function init() {
    hudDisplayTimersInit(ES_UNIT_TYPE_TANK)
    this.actionBar = ActionBar()
    this.updateTacticalMapVisibility()
    this.updateTacticalMapSwitching()
  }

  function reinitScreen(_params = {}) {
    this.actionBar?.reinit()
    hudDisplayTimersReInit()
    this.updateTacticalMapVisibility()
    this.updateTacticalMapSwitching()
  }

  function updateTacticalMapVisibility() {
    let isTacticalMapVisible = !isInKillerCamera.get()
      && !isAAComplexMenuActive.get()
      && g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.MAP)

    isHudMapVisible.set(isTacticalMapVisible)
  }

  function updateTacticalMapSwitching() {
    hudMapColumn.set(hudMapColumn.get()?.__merge({ uavShortcut = getShortcutIdForSwitchTacticalMap() }))
  }

  function onControlsChanged() {
    UnitHudController.onControlsChanged.call(this)
    this.updateTacticalMapSwitching()
  }
}

return freeze({
  HudTank
})
