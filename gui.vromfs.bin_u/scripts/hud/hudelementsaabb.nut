import "hudState" as hudState
from "%appGlobals/hud/hitCameraState.nut" import hitCameraBox
from "%appGlobals/hud/actionBarViewState.nut" import actionBarBoxes
from "%appGlobals/hud/hudState.nut" import mpScoreBox
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *

let { g_hud_action_bar_type } = require("%scripts/hud/hudActionBarType.nut")

let hardPersist = mkHardPersist("hud.hudElementsAabb")

let dmPanelStatesAabb = mkHardPersistWatched("hud.hudElementsAabb")("dmPanelStatesAabb", {})
let twsPanelStateAabb = hardPersist("twsPanelStateAabb", {})
let hudPartsAabb = hardPersist("hudPartsAabb", {})

let prevHashAabbParams = {}

function getHashAabbParams(params) {
  let { pos = [0, 0], size = [0, 0], visible = false } = params
  return ";".concat(pos[0], pos[1], size[0], size[1], visible)
}

function update_damage_panel_state(params) {
  let hashAabbParams = getHashAabbParams(params)
  if (prevHashAabbParams?["damage_panel"] == hashAabbParams)
    return
  prevHashAabbParams["damage_panel"] <- hashAabbParams
  dmPanelStatesAabb.set(params)
}

function updateTwsPanelState(params) {
  let hashAabbParams = getHashAabbParams(params)
  if (prevHashAabbParams?["tws_panel"] == hashAabbParams)
    return
  prevHashAabbParams["tws_panel"] <- hashAabbParams

  let { pos = [0, 0], size = [0, 0], visible = false } = params
  twsPanelStateAabb.pos <- pos
  twsPanelStateAabb.size <- size
  twsPanelStateAabb.visible <- visible
}

function updateHudPartAabbState(params) {
  let { partName = "", pos = [0, 0], size = [0, 0], visible = false } = params

  if (partName == "")
    return
  let hashAabbParams = getHashAabbParams(params)
  if (prevHashAabbParams?[partName] == hashAabbParams)
    return

  prevHashAabbParams[partName] <- hashAabbParams
  hudPartsAabb[partName] <- { pos, size, visible }
}

function getHudPartAabb(partName) {
  return hudPartsAabb?[partName].visible ? hudPartsAabb[partName] : null
}

function getTwsRadarAabb() {
  return twsPanelStateAabb?.visible ? twsPanelStateAabb : null
}

function getDamagePannelAabb() {
  let aabbState = dmPanelStatesAabb.get()
  return aabbState?.visible ? aabbState : null
}

function getAircraftInstrumentsAabb() {
  let bbox = hudState.getHudAircraftInstrumentsBbox()
  if (bbox == null || bbox.x2 == 0 || bbox.y2 == 0)
    return null
  return {
    pos  = [ bbox.x1, bbox.y1 ]
    size = [ bbox.x2 - bbox.x1, bbox.y2 - bbox.y1 ]
    visible = true
  }
}

function getActionBarItemAabb(actionTypeName = null) {
  let { bar = null, items = [] } = actionBarBoxes.get()
  if (actionTypeName == null)
    return bar
  let actionTypeCode = g_hud_action_bar_type?[actionTypeName].code ?? -1
  return actionTypeCode == -1 ? null : items.findvalue(@(box) box.actionType == actionTypeCode)
}

let aabbList = {
  map = @() getHudPartAabb("map")
  rwr = getTwsRadarAabb
  hitCamera = @() hitCameraBox.get()
  multiplayerScore = @() mpScoreBox.get()
  dmPanel = getDamagePannelAabb
  tankDebuffs = getDamagePannelAabb
  aircraftInstruments = getAircraftInstrumentsAabb
  actionBarItem = getActionBarItemAabb
  verticalSpeed = @() getHudPartAabb("verticalSpeed")
  velocityVector = @() getHudPartAabb("velocityVector")
  altimeter = @() getHudPartAabb("altimeter")
  attitudeIndicator = @() getHudPartAabb("attitudeIndicator")
  rotorPitch0 = @() getHudPartAabb("rotorPitch0")
  rotorRpm = @() getHudPartAabb("rotorRpm")
  speed = @() getHudPartAabb("speed")
  radarModeName = @() getHudPartAabb("radarModeName")
}

function getHudElementAabb(elemId) {
  let [name = null, params = null] = elemId?.split("|")
  return params == null
    ? aabbList?[name]()
    : aabbList?[name](params)
}

registerForNativeCall("get_ingame_map_aabb", @() aabbList.map())
registerForNativeCall("get_hit_camera_aabb", @() aabbList.hitCamera())

eventbus_subscribe("update_damage_panel_state", @(value) update_damage_panel_state(value))


registerForNativeCall("get_rwr_radar_aabb", @() aabbList.rwr())
eventbus_subscribe("update_tws_panel_state", @(value) updateTwsPanelState(value))

registerForNativeCall("get_radar_mode_name_aabb", @() aabbList.radarModeName())
eventbus_subscribe("update_radar_part_aabb_state", @(params) updateHudPartAabbState(params))

eventbus_subscribe("update_helicopter_hud_aabb_state", @(params) updateHudPartAabbState(params))
eventbus_subscribe("update_hud_map_aabb_state", @(params) updateHudPartAabbState(params))

return freeze({
  getHudElementAabb
  dmPanelStatesAabb
})