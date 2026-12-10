
from "%rGui/globals/ui_library.nut" import *
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu, setTacticalMapIconsHidden
from "eventbus" import eventbus_send, eventbus_subscribe
from "dasevents" import EventExpoTeleport
from "%appGlobals/controlledHeroEid.nut" import controlledHeroEid
from "%rGui/components/tooltip.nut" import tooltipComp
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/style/screenState.nut" import safeAreaSizeHud
import "%rGui/hud/hudExpo.nut" as expoHud
import "%sqstd/ecs.nut" as ecs

let sendAction = @(action) eventbus_send("tacticalMap.action", { action })

let hoveredTeleportQuery = ecs.SqQuery("showroomMapHoveredTeleportQuery", {
  comps_ro = [["expo_model_tracer__hoveredTeleport", ecs.TYPE_EID]]
})

let teleportQuery = ecs.SqQuery("showroomMapTeleportQuery", {
  comps_ro = [["transform", ecs.TYPE_MATRIX]]
})

let mapFlagsQuery = ecs.SqQuery("showroomMapFlagsQuery", {
  comps_rw = [
    ["expo_model_tracer__mapHover", ecs.TYPE_BOOL],
    ["expo_model_tracer__mapPointerInside", ecs.TYPE_BOOL],
    ["expo_model_tracer__outlineModel", ecs.TYPE_EID],
    ["expo_model_tracer__hoveredTeleport", ecs.TYPE_EID],
  ]
})

local isAppExiting = false
eventbus_subscribe("app.shutdown", @(_) isAppExiting = true)

function setShowroomMapFlags(hover, pointer) {
  if (isAppExiting)
    return
  mapFlagsQuery(function(_eid, comp) {
    if (comp.expo_model_tracer__mapHover != hover) {
      comp.expo_model_tracer__outlineModel = ecs.INVALID_ENTITY_ID
      comp.expo_model_tracer__hoveredTeleport = ecs.INVALID_ENTITY_ID
    }
    comp.expo_model_tracer__mapHover = hover
    comp.expo_model_tracer__mapPointerInside = pointer
  })
}


function onMapClick(evt) {
  if (evt.button != 0)
    return
  local hoveredEid = ecs.INVALID_ENTITY_ID
  hoveredTeleportQuery(function(_eid, comp) {
    hoveredEid = comp.expo_model_tracer__hoveredTeleport
  })
  if (hoveredEid == ecs.INVALID_ENTITY_ID)
    return
  teleportQuery(hoveredEid, function(_eid, comp) {
    ecs.g_entity_mgr.sendEvent(controlledHeroEid.get(),
      EventExpoTeleport({ pos = comp.transform.getcol(3), dir = comp.transform.getcol(0) }))
  })
}

let hudExpoTeleportHoverEid = Watched(ecs.INVALID_ENTITY_ID)

ecs.register_es("expo_model_tracer_teleport_hover_ui_es", {
  [["onInit", "onChange"]] = function(_eid, comp) {
    hudExpoTeleportHoverEid.set(comp.expo_model_tracer__hoveredTeleport)
  }
}, { comps_track = [
  ["expo_model_tracer__hoveredTeleport", ecs.TYPE_EID],
] })

let teleportHintState = Computed(@() hudExpoTeleportHoverEid.get() == ecs.INVALID_ENTITY_ID ? null
  : { content = loc("hints/showroom_map_teleport") })

function teleportHint() {
  return tooltipComp(teleportHintState)
}

function isExpoActive() {
  local active = false
  hoveredTeleportQuery.perform(@(_eid, _comp) active = true)
  return active
}

function showroomMap() {
  let safeArea = safeAreaSizeHud.get()
  let rw = safeArea.size[0]
  let rh = safeArea.size[1]
  let borders = safeArea.borders
  let vertMargin = (0.03 * rh).tointeger()
  let horizMargin = (0.02 * rw).tointeger()
  let size = min(rh - 2 * vertMargin, rw - 2 * horizMargin)
  return {
    watch = safeAreaSizeHud
    size = size
    pos = [borders[1] + ((rw - size) / 2).tointeger(), borders[0] + ((rh - size) / 2).tointeger()]
    key = "showroomMapView"
    rendObj = ROBJ_TACTICAL_MAP
    behavior = [Behaviors.Button, TacticalMap]
    mapMenu = MapForMenu.SHOWROOM_MENU
    onClick = onMapClick
    onElemState = @(sf) setShowroomMapFlags(true, (sf & S_HOVER) != 0)
    skipDirPadNav = true
  }
}

let backHotkeys = freeze([["^Esc", { action = @() sendAction("back") }]])

return freeze({
  isExpoActive
  showroomMapScreen = {
    size = flex()
    rendObj = ROBJ_SOLID
    color = cssColors.shadeBackgroundColor
    behavior = Behaviors.Button
    hotkeys = backHotkeys
    onClick = @() sendAction("outsideClick")
    function onAttach() {
      setTacticalMapIconsHidden(true)
      setShowroomMapFlags(true, false)
    }
    function onDetach() {
      setShowroomMapFlags(false, false)
      hudExpoTeleportHoverEid.set(ecs.INVALID_ENTITY_ID)
      setTacticalMapIconsHidden(false)
    }
    children = [showroomMap,
      expoHud.showroomMapCard,
      teleportHint,
    ]
  }
})
