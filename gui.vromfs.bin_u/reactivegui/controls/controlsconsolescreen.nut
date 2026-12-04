

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/wndFrame.nut" import wndFrame, frameInnerW, frameContentH
from "%rGui/components/optionRows.nut" import rowPitch, mkRowsList
from "%appGlobals/controls/controlsConsoleState.nut" import controlsConsoleScreen, controlsConsoleItems,
  controlsConsoleItemW
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
from "%rGui/gamercard/gamercard.nut" import mkGamercardBottom


let listPad = freeze([(0.2 * frameContentH()).tointeger(), 0])
let rightCellMaxW = cssConst("optContainerRightCellWidth")

let sendAction = @(action, params = {}) eventbus_send("controlsConsole.action", params.__merge({ action }))
let sendButton = @(id) sendAction("button", { id })

let rowsW = Computed(@() controlsConsoleScreen.get().rows)
let shownRowsW = Computed(@() rowsW.get().filter(@(row) controlsConsoleItems.get()?[row.itemId]?.shown ?? true))
let contentHeightW = Computed(@() shownRowsW.get().len() * rowPitch)
let backSceneNameW = Computed(@() controlsConsoleScreen.get().backSceneName)
let activeRowIdW = Watched(null)
rowsW.subscribe(@(_) activeRowIdW.set(null))

let rowCtx = {
  itemW = controlsConsoleItemW
  activeRowIdW
  leftW = @(w) w / 2
  isLabelLeft = false
  rightMaxW = rightCellMaxW
  onChange = @(id, value) sendAction("changeValue", { id, value })
  onButton = @(_) null
  onHover = @(row) activeRowIdW.set(row.id)
}

function mkControlsConsoleScreen() {
  let { textButton, imageButton } = mkNavButtons(controlsConsoleItemW, sendButton,
    ["btn_calibrate", "btn_controlsWizard", "btn_controlsHelp"])
  let frame = wndFrame({
    title = loc("mainmenu/btnControls")
    backSceneName = backSceneNameW
    onBack = @() sendButton("btn_back")
    closeHotkey = "^Esc"
    contentPad = listPad
    content = scrollBox({ size = [frameInnerW, frameContentH(listPad)], contentHeight = contentHeightW },
      mkRowsList(shownRowsW, rowCtx))
    navLeft = [
      textButton("btn_switchMode", loc("mainmenu/switchToAdvancedControls"), "J:X")
      imageButton("btn_controlsHelp", "btn_current_assigned_buttons.svg", "J:LT", loc("options/help"))
      
      textButton("btn_calibrate", loc("mainmenu/btnCalibrateHeadTrack"), "J:RB", { canClickDisabled = true })
      textButton("btn_controlsWizard", loc("mainmenu/btnControlsWizard"), "J:Y")
    ]
    navRight = [textButton("btn_apply", loc("mainmenu/btnClose"), JB.B)]
  })
  return { size = FLEX, children = [frame, @() mkGamercardBottom()] }
}

return mkControlsConsoleScreen
