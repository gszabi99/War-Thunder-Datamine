from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapColumn, isHudMapVisible
from "%scripts/dagui_library.nut" import *

const infantryMapColumn = {
  killFeed = {
    height = "0.2@shHud"
    gap = "1@hudInfantryActionBarHeight + 0.04@shHud + 1@hudInfantryWeaponryMargin + 0.19@shHud + 0.03@shHud"
  }
  map = "left"
}


let UnitHudController = class {
  layoutType      = null
  hintAnchors     = ["unitColumn", "hintBlock", "hintNest"]
  isAlive         = true
  actionBar       = null
  isReinitDelayed = false
  
  mapColumn       = null

  constructor() {
    let killFeed = this.mapColumn?.killFeed
    hudMapColumn.set(this.mapColumn?.__merge({
      killFeed = killFeed == null ? null : { height = to_pixels(killFeed.height), gap = to_pixels(killFeed.gap) }
    }))
    isHudMapVisible.set(true)
    subscribe_handler(this)
    this.init()
  }

  init = @() null
  isValid = @() this.isAlive

  function onDestroy() {
    this.isAlive = false
    this.actionBar?.destroy()
    this.actionBar = null
  }

  function onEventControlsPresetChanged(_p) {
    this.isReinitDelayed = true
  }
  function onEventControlsChangedShortcuts(_p) {
    this.isReinitDelayed = true
  }
  function onEventControlsChangedAxes(_p) {
    this.isReinitDelayed = true
  }

  function onEventShowHud(_p) {
    if (this.isReinitDelayed) {
      this.actionBar?.reinit()
      this.onControlsChanged()
      this.isReinitDelayed = false
    }
  }

  onControlsChanged = @() null
}

local currentHud = null

let getCurrentHud = @() get_cur_gui_scene().isEqual(get_main_gui_scene()) ? currentHud : null

return freeze({
  UnitHudController
  infantryMapColumn
  getCurrentHud
  getHostedHudController = @() currentHud
  setCurrentHud = @(hud) currentHud = hud
})
