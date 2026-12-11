from "%rGui/globals/ui_library.nut" import *
from "%appGlobals/wndLib/dargModalState.nut" import hasDargModalWindows

let WND_PARAMS = {
  key = null 
  children = null
  onClick = null 

  size = FLEX
  behavior = Behaviors.Button
  stopMouse = true
  stopHotkeys = true
  skipDirPadNav = true
  
  hotkeys = [["^Esc"]]
}

let modalWindows = []
let modalWindowsGeneration = Watched(0)

let hasControlsModal = Computed(@() modalWindowsGeneration.get() >= 0
  && modalWindows.findvalue(@(w) w?.blockControls ?? false) != null)
let hasFullScreenModal = Computed(@() modalWindowsGeneration.get() >= 0
  && modalWindows.findvalue(@(w) w?.hideWidgets ?? false) != null)

modalWindowsGeneration.subscribe(@(_) gui_scene.requestHoverUpdate())

function onModalWindowsChange() {
  modalWindowsGeneration.set(modalWindowsGeneration.get() + 1)
  hasDargModalWindows.set(modalWindows.findvalue(@(w) w?.passive != true) != null)
}

function removeModalWindow(key) {
  let idx = modalWindows.findindex(@(w) w.key == key)
  if (idx == null)
    return false
  modalWindows.remove(idx)
  onModalWindowsChange()
  return true
}

local lastWndIdx = 0
function addModalWindow(wnd = WND_PARAMS) {
  wnd = WND_PARAMS.__merge(wnd)
  if (wnd.key != null)
    removeModalWindow(wnd.key)
  else {
    lastWndIdx++
    wnd.key = $"modal_wnd_{lastWndIdx}"
  }
  wnd.onClick = wnd.onClick ?? @() removeModalWindow(wnd.key)
  modalWindows.append(wnd)
  onModalWindowsChange()
}

function hideAllModalWindows() {
  if (modalWindows.len() == 0)
    return
  modalWindows.clear()
  onModalWindowsChange()
}

let modalWindowsComponent = @() {
  watch = modalWindowsGeneration
  zOrder = Layers.Upper
  size = FLEX
  children = modalWindows
}

return freeze({
  addModalWindow
  removeModalWindow
  hideAllModalWindows
  modalWindowsComponent
  hasModalWindows = hasDargModalWindows
  isTopModalWindow = @(key) modalWindows.len() > 0 && modalWindows.top().key == key
  hasControlsModal
  hasFullScreenModal
})
