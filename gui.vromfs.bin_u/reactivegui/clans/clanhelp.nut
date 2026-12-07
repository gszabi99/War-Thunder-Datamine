from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_unsubscribe
from "%rGui/screenHelpOverlay/screenHelpOverlayState.nut" import openScreenHelp, closeScreenHelp, screenHelpItems
from "%rGui/screenHelpOverlay/screenHelpOverlay.nut" import screenHelpOverlay, daguiHelpStyle
from "%rGui/style/screenState.nut" import safeAreaSizeMenu
import "%rGui/control/gui_buttons.nut" as JB

let helpOwner = Watched(null)

function mkClanHelp(screenId, getItems, requestOpen, getFocusedKey = @() null) {
  let owner = {}
  let opened = Computed(@() helpOwner.get() == owner && screenHelpItems.get() != null)
  local savedFocus = null
  function close(restoreFocus = true) {
    if (helpOwner.get() == owner) {
      closeScreenHelp()
      helpOwner.set(null)
      if (restoreFocus && savedFocus != null)
        set_kb_focus(savedFocus)
      savedFocus = null
    }
  }
  function toggle() {
    if (opened.get())
      return close()
    if (screenHelpItems.get() != null)
      return
    let safeArea = safeAreaSizeMenu.get()
    let textMaxWidth = sw(18)
    let margin = safeArea.borders[1] + textMaxWidth / 2
    let items = getItems().map(function(item, index) {
      let box = gui_scene.getCompAABBbyKey(item.targetKey)
      if (box == null)
        return null
      let x = clamp((box.l + box.r) / 2, margin, sw(100) - margin)
      let y = box.b + sh(2 + 7 * (index % 3))
      return item.__merge({ hintPos = [x, y], halign = ALIGN_CENTER, textMaxWidth })
    }).filter(@(item) item != null)
    openScreenHelp(items, safeArea, daguiHelpStyle)
    if (screenHelpItems.get() != null) {
      helpOwner.set(owner)
      savedFocus = getFocusedKey()
      if (savedFocus != null)
        set_kb_focus(null)
    }
  }
  let onHelp = @(p) p.screenId == screenId ? toggle() : null
  let dismiss = @() close()
  let openHotkeys = [["F1", requestOpen]]
  let closeHotkeys = [["F1", dismiss], [$"^Esc | {JB.B}", dismiss]]
  let overlay = { key = "clanHelpOverlay", size = FLEX,
    children = @() screenHelpOverlay().__update({ onClick = dismiss }) }
  return {
    size = FLEX
    onAttach = @() eventbus_subscribe("clanHelp.open", onHelp)
    function onDetach() {
      eventbus_unsubscribe("clanHelp.open", onHelp)
      close(false)
    }
    children = @() {
      watch = opened
      size = FLEX
      stopHotkeys = opened.get()
      hotkeys = opened.get() ? closeHotkeys : openHotkeys
      children = opened.get() ? overlay : null
    }
  }
}

return mkClanHelp
