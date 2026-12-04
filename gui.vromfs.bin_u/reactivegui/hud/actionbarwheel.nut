from "%appGlobals/hud/wheelMenuState.nut" import actionBarWheelView
from "%appGlobals/style/cssColors.nut" import streakTextColor
from "%rGui/components/wheelMenu.nut" import mkWheelMenu, mkItemText, rowHeight
from "%rGui/hud/actionBarItem.nut" import mkActionBarItem
from "eventbus" import eventbus_send
from "%rGui/globals/ui_library.nut" import *

let itemSize = rowHeight - shHud(2)
let itemMargin = freeze([0, 0, 0, itemSize / 5])
let textPadding = shHud(1)

let mkItemContent = @(item, color) {
  flow = FLOW_HORIZONTAL
  vplace = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = [
    { margin = itemMargin, children = mkActionBarItem(item.actionView, "unit", itemSize) }
    { padding = textPadding, children = mkItemText(item, color) }
  ]
}

let wheel = mkWheelMenu(actionBarWheelView,
  @(index) eventbus_send("actionBarWheelApply", { index, sectionId = actionBarWheelView.get()?.sectionId }),
  @() null, Watched(streakTextColor), null, mkItemContent)

return freeze({ actionBarWheelComp = wheel.comp })
