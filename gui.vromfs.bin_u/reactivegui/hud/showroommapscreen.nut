
from "%rGui/globals/ui_library.nut" import *
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu, setTacticalMapIconsHidden
from "eventbus" import eventbus_send





import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/style/screenState.nut" import safeAreaSizeHud
import "%rGui/hud/hudExpo.nut" as expoHud
import "%sqstd/ecs.nut" as ecs

let sendAction = @(action) eventbus_send("tacticalMap.action", { action })

let hoveredTeleportQuery = ecs.SqQuery("showroomMapHoveredTeleportQuery", {
  comps_ro = [["expo_model_tracer__hoveredTeleport", ecs.TYPE_EID]]
})






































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
      


    }
    function onDetach() {
      


      setTacticalMapIconsHidden(false)
    }
    children = [showroomMap,



    ]
  }
})
