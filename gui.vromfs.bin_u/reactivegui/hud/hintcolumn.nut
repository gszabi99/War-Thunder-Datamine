import "%rGui/hud/hintMessages.nut" as hintMessages
import "%rGui/hud/hudHintNest.nut" as mkHudHintNest
import "%rGui/hud/hintTimersRow.nut" as hintTimersRow
import "%rGui/shipDeathTimer.nut" as shipDeathTimer
from "%appGlobals/hud/hudHintsState.nut" import isLowQualityModelWarning, hasShipObstacle
from "%appGlobals/hud/hudMessageStacks.nut" import zoneCaptures
from "%rGui/hud/hudMessageStack.nut" import mkHudMessageStack, mkLineStyle
from "%appGlobals/style/cssColors.nut" import warningTextColor
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade
from "%rGui/hud/spectator/targetInfo.nut" import targetInfoHeight
from "%rGui/globals/ui_library.nut" import *

let hintMessagesIndent = [0, 0, 0, shHud(20)]

let lowQualityModelWarningText = {
  key = "lowQualityModelWarning"
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  font = Fonts.small_text_hud
  color = warningTextColor
  text = loc("low_quality_model_in_hangar")
}

let lowQualityModelWarning = @() {
  watch = isLowQualityModelWarning
  size = FLEX_H
  children = isLowQualityModelWarning.get() ? lowQualityModelWarningText : null
}

let mkZoneCaptureText = @(entry) {
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  
  margin = const [1, 0]
  lineSpacing = 2
  parSpacing = 2
  font = Fonts.medium_text_hud
  color = 0xFFFFFFFF
  text = entry.text
  ...hudHeaderShade
}


let zoneCaptureList = mkHudMessageStack(zoneCaptures, mkZoneCaptureText,
  { ...mkLineStyle(zoneCaptures, null), isNewestFirst = true })

let shipObstacleHeight = shHud(4)

let shipObstacle = @() {
  watch = hasShipObstacle
  size = [FLEX, hasShipObstacle.get() ? shipObstacleHeight : 0]
  halign = ALIGN_CENTER
  children = hasShipObstacle.get() ? shipDeathTimer : null
}

return freeze({
  size = FLEX
  children = {
    size = FLEX_H
    vplace = ALIGN_BOTTOM
    flow = FLOW_VERTICAL
    children = [
      shipObstacle
      mkHudHintNest("common_priority_hints")
      mkHudHintNest("mission_hints")
      mkHudHintNest("mission_action_hints")
      zoneCaptureList
      hintTimersRow
      {
        hplace = ALIGN_CENTER
        children = mkHudHintNest("actionbar_hints", { width = shHud(100) })
      }
      {
        size = FLEX_H
        padding = hintMessagesIndent
        children = hintMessages
      }
      lowQualityModelWarning
      @() { watch = targetInfoHeight, size = [0, targetInfoHeight.get()] }
    ]
  }
})
