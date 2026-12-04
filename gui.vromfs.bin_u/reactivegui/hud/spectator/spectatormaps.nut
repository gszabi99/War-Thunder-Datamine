import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/hud/spectator/sideToggleButton.nut" as sideToggleButton
import "%rGui/components/closeBtn.nut" as closeBtn
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/commonBg.nut" import commonBg, toColor
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu
from "eventbus" import eventbus_subscribe
from "%appGlobals/hud/spectatorState.nut" import spectatorMapSide
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapBgColor
from "%rGui/hud/scoreboard/confrontationScore.ui.nut" import mkConfrontationScorePlace

const MAP_BORDER_COLOR = 0xCC606060

let dpPx = cssConst("dp")
let framePadding = cssConst("framePadding")
let smallMapSize = cssConst("spectatorTableWidth")
let largeMapFrameSize = px("1@rh $min (1@rw -2@spectatorTableWidth -16@sf/@pf)")
let sideOffset = 4 * dpPx
let toggleBottom = smallMapSize + px("16@sf/@pf")
let closeBtnSize = cssConst("buttonCloseHeight")
let toggleBtnSize = cssConst("mIco")

let isSmallMapOpen = Watched(true)
let isLargeMapOpen = Watched(false)

let toggleLargeMap = @() isLargeMapOpen.set(!isLargeMapOpen.get())
eventbus_subscribe("on_spectator_tactical_map_request", @(_) toggleLargeMap())

let onLeftClick = @(evt) (evt?.button ?? 0) == 0 ? toggleLargeMap() : null


function resetMaps() {
  isSmallMapOpen.set(true)
  isLargeMapOpen.set(false)
}

let tacticalMap = freeze({
  size = FLEX
  rendObj = ROBJ_TACTICAL_MAP
  
  behavior = [Behaviors.Button, TacticalMap]
  mapMenu = MapForMenu.HUD
  skipDirPadNav = true
  onClick = onLeftClick
})


let mapView = @() {
  watch = hudMapBgColor
  size = FLEX
  padding = 1
  rendObj = ROBJ_BOX
  borderWidth = 1
  borderColor = MAP_BORDER_COLOR
  fillColor = toColor(hudMapBgColor.get() ?? 0)
  children = tacticalMap
}


let frameBg = commonBg({ bgcolor = cssColors.frameSpectatorBackgroundColor, border = true,
  borderColor = cssColors.frameSpectatorBorderColor })

let mkFrame = @(ovr, closeButton = null) {
  children = [...frameBg, { size = FLEX, padding = framePadding - 1, children = [mapView, closeButton] }]
}.__update(ovr)

let smallMap = mkFrame({ key = "spectatorSmallMap", size = smallMapSize + 2 * framePadding })


let mkLargeMap = @() mkFrame({
    key = "spectatorLargeMap"
    size = largeMapFrameSize
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    behavior = Behaviors.Button
    skipDirPadNav = true
    onClick = onLeftClick
  },
  closeBtn({ size = closeBtnSize, pos = [-1, 1], hotkeys = null, onClick = onLeftClick }))

function toggleButtonPlace() {
  let side = spectatorMapSide.get()
  let isLeft = side == "left"
  return {
    watch = spectatorMapSide
    hplace = isLeft ? ALIGN_LEFT : ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    pos = [isLeft ? -sideOffset : sideOffset, -toggleBottom]
    children = sideToggleButton({ id = isLeft ? "spectatorMapToggleLeft" : "spectatorMapToggleRight",
      attachSide = side, isOpen = isSmallMapOpen })
  }
}

let confrontationScorePlace = mkConfrontationScorePlace({
  watch = [spectatorMapSide]
  placement = function() {
    let isLeft = spectatorMapSide.get() == "left"
    return {
      hplace = isLeft ? ALIGN_LEFT : ALIGN_RIGHT
      vplace = ALIGN_BOTTOM
      pos = [isLeft ? toggleBtnSize : -toggleBtnSize, -toggleBottom]
    }
  }
})

let smallMapWatch = [spectatorMapSide, isSmallMapOpen]
function smallMapPlace() {
  let isLeft = spectatorMapSide.get() == "left"
  return {
    watch = smallMapWatch
    hplace = isLeft ? ALIGN_LEFT : ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    pos = [isLeft ? -sideOffset : sideOffset, 0]
    children = isSmallMapOpen.get() ? smallMap : null
  }
}

let largeMapPlace = @() {
  watch = isLargeMapOpen
  size = FLEX
  children = isLargeMapOpen.get() ? mkLargeMap() : null 
}

return freeze({
  size = FLEX
  onDetach = resetMaps
  children = [toggleButtonPlace, smallMapPlace, confrontationScorePlace, largeMapPlace]
})
