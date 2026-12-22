from "%rGui/globals/ui_library.nut" import *
import "daRg" as darg
from "eventbus" import eventbus_send
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/tooltip.nut" import isTooltipPadMode, tooltipComp
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
from "%rGui/components/shellCardComponents.nut" import mkShellGraph, mkShellTooltip, contains, cursorInTooltip

const WINDOW = "respawnShellGraphCard"
const LINK = "respawnPenetrationLink"
const CHILD = "respawnPenetrationGraph"
const HOVER_TIMER = "respawnShellGraphHover"
const BACK_TIMER = "respawnShellGraphBack"
const BACK_SEC = 0.7
const HOVER_SEC = 0.25

let parentW = Watched(null)
let showHover = Watched(false)
local owner = null
local dismissedHoverKey = null

let sendModalOpen = @(isOpen) eventbus_send("respawn.action", { action = "modalOpen", isOpen })
let parentComp = @() tooltipComp(parentW)

function isCursorOver(key) {
  let { x, y } = darg.get_mouse_cursor_pos()
  return contains(gui_scene.getCompAABBbyKey(key), x, y)
}

function isShellHoverBlocked(key) {
  if (dismissedHoverKey != null && !isCursorOver(dismissedHoverKey))
    dismissedHoverKey = null
  return dismissedHoverKey == key
}

function clearShellHoverBlock(key = null) {
  if (key == null || key == dismissedHoverKey)
    dismissedHoverKey = null
}

let graph = mkShellGraph(LINK, CHILD)
function closeShellGraphCard() {
  if (owner == null)
    return
  owner = null
  graph.close()
  showHover.set(false)
  parentW.set(null)
  gui_scene.clearTimer(HOVER_TIMER)
  gui_scene.clearTimer(BACK_TIMER)
  removeModalWindow(WINDOW)
}

function updateHover() {
  if (owner == null)
    return
  let { x, y } = darg.get_mouse_cursor_pos()
  if (graph.keepsHover(x, y))
    return
  graph.close()
  if (!contains(owner.rect, x, y) && !cursorInTooltip(parentW.get(), x, y))
    closeShellGraphCard()
}

function openHold(current) {
  local backPressed = false
  function onBack() {
    if (owner != current)
      return
    if (graph.closeOnBack())
      return
    let isPad = isTooltipPadMode()
    dismissedHoverKey = (!isPad && isCursorOver(current.key)) ? current.key : null
    closeShellGraphCard()
    if (isPad)
      moveCursorToKey(current.key)
  }
  function onBackState(isPressed) {
    if (backPressed == isPressed)
      return
    backPressed = isPressed
    gui_scene.clearTimer(BACK_TIMER)
    if (isPressed)
      gui_scene.resetTimeout(BACK_SEC, function() {
        if (owner != current || hasDaguiModalOverBattle.get())
          return
        graph.close()
        parentW.set(null)
      }, BACK_TIMER)
  }
  addModalWindow({
    key = WINDOW
    blockControls = true
    hotkeys = null
    onClick = @() null
    onAttach = @() sendModalOpen(true)
    function onDetach() {
      sendModalOpen(false)
      if (owner == current)
        closeShellGraphCard()
    }
    children = [parentComp, graph.component, mkBattleCloseKeys(onBack, hasDaguiModalOverBattle, onBackState)]
  })
}

function openShellGraphCard(key, tooltipId, rect, side, view, isHold) {
  closeShellGraphCard()
  dismissedHoverKey = null
  let current = { key, tooltipId, rect, isHold }
  owner = current
  let tooltip = mkShellTooltip(rect, side, view,
    @(id) graph.mkLink(id, @() owner == current && parentW.get() != null, isHold))
  if (isHold) {
    if (hasDaguiModalOverBattle.get())
      return closeShellGraphCard()
    parentW.set(tooltip)
    return openHold(current)
  }
  gui_scene.resetTimeout(HOVER_SEC, function() {
    if (owner != current)
      return
    updateHover()
    if (owner != current)
      return
    parentW.set(tooltip)
    showHover.set(true)
    gui_scene.setInterval(0.05, updateHover, HOVER_TIMER)
  }, HOVER_TIMER)
}

let hoverCards = [parentComp, graph.component, graph.backKeys]

return freeze({
  openShellGraphCard
  closeShellGraphCard
  clearShellHoverBlock
  isShellHoverBlocked
  getShellGraphCard = @() owner
  shellGraphHover = @() { watch = showHover, children = showHover.get() ? hoverCards : null }
})
