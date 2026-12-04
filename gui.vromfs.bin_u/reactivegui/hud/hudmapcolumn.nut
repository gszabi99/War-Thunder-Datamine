from "%rGui/hud/killFeed.nut" import mkKillFeed
import "%rGui/hints/hints.nut" as getHintContent
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapColumn, isHudMapVisible, hudMapSize, hudMapBgColor
from "hudTankStates" import canEnableUavCamera as canEnableHudUavCamera, uavCameraEnabled as isHudUavCameraEnabled
from "%rGui/hudState.nut" import tacticalMapStates
from "%rGui/components/commonBg.nut" import commonBg, toColor
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "%globalScripts/controls/shortcutActions.nut" import toggleShortcut
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu
from "eventbus" import eventbus_send
from "%sqstd/underscore.nut" import isEqual
from "%rGui/hud/scoreboard/confrontationScore.ui.nut" import mkConfrontationScorePlace
from "%rGui/style/screenState.nut" import safeAreaSizeHud
from "%rGui/globals/ui_library.nut" import *

const killFeedWidth = shHud(50)
const BTN_COLOR = 0xFF808080
const BTN_ACTIVE_COLOR = 0xFFFFFFFF

const barGap = shHud(0.5)
const barIconSize = shHud(2)
let barHintStyle = freeze({ place = "hudMessage" })

function onMapLayout(_initial, elem) {
  let box = {
    pos = [elem.getScreenPosX().tointeger(), elem.getScreenPosY().tointeger()]
    size = [elem.getWidth().tointeger(), elem.getHeight().tointeger()]
  }
  if (!isEqual(box, tacticalMapStates.get()))
    tacticalMapStates.set(box)
  let visible = box.size[0] > 0 && box.size[1] > 0
  eventbus_send("update_hud_map_aabb_state", box.__merge({ partName = "map", visible }))
}

let onMapDetach = @() eventbus_send("update_hud_map_aabb_state", { partName = "map", visible = false })

let mapView = freeze({
  size = FLEX
  rendObj = ROBJ_TACTICAL_MAP
  behavior = [TacticalMap, Behaviors.RecalcHandler]
  mapMenu = MapForMenu.HUD
  onRecalcLayout = onMapLayout
  onDetach = onMapDetach
})

let hudMap = @() {
  watch = [isHudMapVisible, hudMapSize, hudMapBgColor]
  children = !isHudMapVisible.get() ? null : {
    size = hudMapSize.get()
    rendObj = hudMapBgColor.get() == null ? null : ROBJ_SOLID
    color = toColor(hudMapBgColor.get() ?? 0)
    children = mapView
  }
}

let mkViewButton = @(locId, isUavView) watchElemState(@(sf) {
  watch = isHudUavCameraEnabled
  behavior = Behaviors.Button
  onClick = @() isHudUavCameraEnabled.get() == isUavView ? null : toggleShortcut("ID_TOGGLE_UAV_CAMERA")
  padding = const [0, barGap]
  rendObj = ROBJ_TEXT
  text = loc(locId)
  font = Fonts.small_text_hud
  color = isHudUavCameraEnabled.get() == isUavView || (sf & S_HOVER) != 0 ? BTN_ACTIVE_COLOR : BTN_COLOR
})

let mapViewButton = mkViewButton("tactical_map_switching/map", false)
let uavViewButton = mkViewButton("tactical_map_switching/uav", true)

function mkUavBar(shortcut) {
  let barBg = commonBg({ image = "#ui/gameuiskin#block_bg_rounded_gray", repeat = "expand",
    position = "4, 4, 4, 4", bgcolor = "#C0FFFFFF" })
  let bar = {
    margin = const [0, 0, barGap, 0]
    children = [...barBg, {
      padding = const [0, barGap]
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      gap = barGap
      children = [
        getHintContent("".concat("{{", shortcut, "}}"), barHintStyle)
        { 
          size = barIconSize
          rendObj = ROBJ_IMAGE
          image = Picture($"!ui/gameuiskin#icon_repeatable.svg:{barIconSize}:{barIconSize}")
        }
        mapViewButton
        uavViewButton
      ]
    }]
  }
  return @() {
    watch = [canEnableHudUavCamera, isHudMapVisible]
    children = canEnableHudUavCamera.get() && isHudMapVisible.get() ? bar : null
  }
}

let mkKillFeedPlace = @(place) {
  size = [killFeedWidth, place.height]
  margin = [0, 0, place.gap, 0]
  children = mkKillFeed(place.height)
}

let rightMapScore = mkConfrontationScorePlace({ placement = @() { margin = [0, 0, barGap, 0] } })
let leftMapScore = mkConfrontationScorePlace({
  placement = @() { margin = [0, 0, safeAreaSizeHud.get().borders[0], 0] }
  watch = [safeAreaSizeHud]
})

let leftMap = freeze({
  vplace = ALIGN_BOTTOM
  flow = FLOW_VERTICAL
  children = [leftMapScore, hudMap]
})

function hudMapColumnView() {
  let column = hudMapColumn.get()
  let res = { watch = hudMapColumn }
  if (column == null)
    return res
  let { map = null, uavShortcut = null } = column
  let feedPlace = column?.killFeed
  return res.__update({
    size = FLEX
    children = [
      {
        hplace = ALIGN_RIGHT
        vplace = ALIGN_BOTTOM
        flow = FLOW_VERTICAL
        halign = ALIGN_RIGHT
        children = [
          feedPlace == null ? null : mkKillFeedPlace(feedPlace)
          map == "right" ? rightMapScore : null
          uavShortcut == null ? null : mkUavBar(uavShortcut)
          map == "right" ? hudMap : null
        ]
      }
      map == "left" ? leftMap : null
    ]
  })
}

return freeze({
  size = FLEX
  children = hudMapColumnView
})
