import "%rGui/widgetsState.nut" as widgetsState
import "%rGui/respawn/respawnBackdrop.nut" as respawnBackdrop
import "%rGui/wwMap/wwMap.nut" as wwMap
import "%rGui/dargScreens.nut" as dargScreens
import "%rGui/battle/battleScene.nut" as battleScene
from "%rGui/weapons/bulletsPenetrationGraphPanel.nut" import bulletsPenetrationGraphWidget
from "%rGui/ctrlsState.nut" import cursorVisible
from "%rGui/components/gamepadFocusFrame.nut" import focusFrameAnimLayer
from "%rGui/components/modalWindowsMngr.nut" import hasFullScreenModal
from "%appGlobals/controls/assignShortcutState.nut" import isWaitingInput
from "%rGui/globals/ui_library.nut" import *

let changelog = require("%rGui/changelog/changelog.ui.nut")
let tankSightPreview = require("%rGui/tankSightPreview.nut")

let widgetsMap = {
  [DargWidgets.CHANGE_LOG] = @() {
    size = FLEX
    children = changelog
  },

  [DargWidgets.RESPAWN] = @() respawnBackdrop,

  [DargWidgets.TANK_SIGHT_SETTINGS] = @() tankSightPreview,
  [DargWidgets.WORLDWAR_MAP] = wwMap,
  [DargWidgets.BULLETS_PENETRATION] = @() bulletsPenetrationGraphWidget,
}


let stubInteractiveCursorForDaGUI = Cursor({})

let cursor = @() {
  watch = cursorVisible
  size = FLEX
  cursor = cursorVisible.get() ? stubInteractiveCursorForDaGUI : null
}

let visibleWidgets = Computed(@() hasFullScreenModal.get() ? const [] : widgetsState.get())

let widgets = @() {
  watch = [visibleWidgets, isWaitingInput]
  size = FLEX
  children = visibleWidgets.get().map(@(widget) {
    size = widget?.transform.size ?? const [sw(100), sh(100)]
    pos = widget?.transform.pos ?? const [0, 0]
    children = widget.widgetId == DargWidgets.BATTLE ? battleScene(widget?.screen, isWaitingInput.get())
      : widget.widgetId != DargWidgets.SCREEN ? widgetsMap?[widget.widgetId]()
      : isWaitingInput.get() ? null
      : dargScreens?[widget?.screen]
  })
    
    .append({ key = "|".join(visibleWidgets.get().map(@(w) w?.screen ?? w.widgetId)), size = FLEX,
      children = focusFrameAnimLayer }, cursor)
}


return widgets
