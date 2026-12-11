from "%rGui/globals/ui_library.nut" import *
import "daRg" as darg
from "eventbus" import eventbus_send, eventbus_subscribe
from "json" import parse_json
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow, hasModalWindows
from "%rGui/components/tooltip.nut" import tooltipComp, isPadLastUsed, mkHoldCard
from "%rGui/components/tooltipCard.nut" import mkUnitHoldTooltip, nestedUnitCardBuilders
from "%rGui/respawn/respawnShellCardComponents.nut" import mkShellGraph, mkShellTooltip, contains, cursorInTooltip
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys

const WND_KEY = "respawnUnitHold"
const TIMERS_TIMER = "respawnUnitHoldTimers"
const HOVER_POLL_SEC = 0.05

let viewW = Watched(null)
let childW = Watched(null)
let timersW = Watched(null)
let graph = mkShellGraph("respawnUnitPenetrationLink", "respawnUnitPenetrationGraph")
let modalOwner = keepref(Computed(@() viewW.get()?.key))
let sendModalOpen = @(isOpen) eventbus_send("respawn.action", { action = "modalOpen", isOpen })

local request = null
local nextId = 0
local child = null
local nextChildId = 0

function closeChild() {
  if (child != null)
    gui_scene.clearTimer(child.childKey)
  child = null
  graph.close()
  childW.set(null)
}

function closeUnitHold() {
  request = null
  closeChild()
  gui_scene.clearTimer(TIMERS_TIMER)
  viewW.set(null)
}

let requestView = @(r) eventbus_send("tooltipCard.request", { key = r.key, tooltipId = r.params.tooltipId, respawnUnitHold = true })

function openUnitHold(params) {
  
  
  if (request?.params.key == params?.key && request?.params.tooltipId == params?.tooltipId
      && request?.params.isHold == params?.isHold)
    return
  closeUnitHold()
  if (parse_json(params.tooltipId)?.ttype != "UNIT")
    return
  nextId++
  request = { key = $"{WND_KEY}_{nextId}", params, unitName = null, scrollOffset = null }
  requestView(request)
}

function isCursorOnCard() {
  let { x, y } = darg.get_mouse_cursor_pos()
  return cursorInTooltip(viewW.get(), x, y)
}

function isCursorOnUnitHold() {
  let { x, y } = darg.get_mouse_cursor_pos()
  return cursorInTooltip(viewW.get(), x, y) || cursorInTooltip(childW.get(), x, y) || graph.keepsHover(x, y)
}

function isCursorOnUnitHoldOrInitiator() {
  let { x, y } = darg.get_mouse_cursor_pos()
  return cursorInTooltip(viewW.get(), x, y)
    || cursorInTooltip(childW.get(), x, y)
    || graph.keepsHover(x, y)
    || cursorInTooltip(request?.params.key, x, y)
}



function releaseUnitHold(keepInitiator = true) {
  if (keepInitiator ? isCursorOnUnitHoldOrInitiator() : isCursorOnUnitHold())
    return
  closeUnitHold()
}

let matches = @(p) request != null && p?.key == request.key && p?.tooltipId == request.params.tooltipId

let requestChild = @(current, revealTier = false) eventbus_send("tooltipCard.request", {
  key = current.childKey, tooltipId = current.tooltipId, respawnUnitHold = true, revealTier })

function updateChildHover(current) {
  if (child != current || hasDaguiModalOverBattle.get())
    return
  let { x, y } = darg.get_mouse_cursor_pos()
  if (graph.keepsHover(x, y))
    return
  graph.close()
  if (!contains(current.rect, x, y) && !cursorInTooltip(childW.get(), x, y))
    closeChild()
}

function mkChildInput(owner, anchorKey, tooltipId) {
  let canOpen = @() owner == viewW.get()?.key && !hasDaguiModalOverBattle.get()
  function openChild(isHold, rect) {
    if (!canOpen() || rect == null)
      return false
    closeChild()
    nextChildId++
    let childKey = $"{owner}_child_{nextChildId}"
    child = { owner, anchorKey, childKey, tooltipId, rect, isHold, isReleased = false, graphId = null }
    requestChild(child)
    return true
  }

  let isCurrentChild = @() child?.owner == owner && child.anchorKey == anchorKey && child.tooltipId == tooltipId
  let { onElemState, onDetach } = mkHoldCard(anchorKey, function(on) {
    if (on)
      return openChild(true, gui_scene.getCompAABBbyKey(anchorKey))
    if (isCurrentChild()) {
      if (child.isHold && childW.get() == null)
        child.isReleased = true
      else if (!child.isHold || child.graphId == null)
        closeChild()
    }
    return false
  }, canOpen)

  return {
    behavior = Behaviors.Button
    skipDirPadNav = true
    onClick = @() null
    onElemState
    onDetach
    onHover = function(on, evt) {
      if (on && !isPadLastUsed())
        openChild(false, evt.targetRect)
      else if (!on && isCurrentChild() && !child.isHold && child.graphId == null)
        closeChild()
    }
  }
}

modalOwner.subscribe(function(key) {
  if (key == null)
    return removeModalWindow(WND_KEY)
  if (request?.key != key)
    return
  let anchor = request.params.key
  let scrollOffset = request.scrollOffset
  let onScroll = @(_) request?.key == key ? closeChild() : null
  let isHoldCard = request.params.isHold
  let closeKeys = isHoldCard
    ? mkBattleCloseKeys(function() {
        if (request?.key != key || graph.closeOnBack())
          return
        if (child?.graphId != null) {
          let childAnchor = child.anchorKey
          closeChild()
          if (isPadLastUsed())
            darg.move_mouse_cursor(childAnchor, true)
          return
        }
        closeUnitHold()
        darg.move_mouse_cursor(anchor, false)
      })
      : null
  let pollHover = @() request?.key == key ? releaseUnitHold() : gui_scene.clearTimer(key)
  addModalWindow({
    key = WND_KEY
    blockControls = isHoldCard
    
    passive = !isHoldCard
    behavior = isHoldCard ? Behaviors.Button : null
    stopMouse = isHoldCard
    stopHotkeys = isHoldCard
    function onAttach() {
      scrollOffset.subscribe(onScroll)
      if (isHoldCard)
        sendModalOpen(true)
      else
        
        
        gui_scene.setInterval(HOVER_POLL_SEC, pollHover, key)
    }
    onClick = @() request?.key == key && !hasDaguiModalOverBattle.get() && isCursorOnCard() ? closeUnitHold() : null
    hotkeys = null
    function onDetach() {
      scrollOffset.unsubscribe(onScroll)
      gui_scene.clearTimer(key)
      if (isHoldCard)
        sendModalOpen(false)
      if (request?.key == key && viewW.get()?.key == key)
        closeUnitHold()
    }
    children = [
      @() tooltipComp(viewW)
      @() tooltipComp(childW)
      graph.component
      closeKeys
    ]
  })
})

eventbus_subscribe("tooltipCard.view", function(p) {
  if (!matches(p))
    return
  let rect = gui_scene.getCompAABBbyKey(request.params.key)
  if (rect == null || (viewW.get() == null && hasModalWindows.get()))
    return closeUnitHold()
  let { view = null, unitName = null, side = "right", timers = null } = p
  if (view == null || (view?.canOpenUnitWindows ?? false))
    return closeUnitHold()
  timersW.set(timers)
  request.scrollOffset = request.scrollOffset ?? Watched(0)
  let { key, params } = request
  let tooltip = mkUnitHoldTooltip(view, timersW, rect, side, request.scrollOffset,
    @(childKey, tooltipId) mkChildInput(key, childKey, tooltipId))
  closeChild()
  request.unitName = unitName
  gui_scene.clearTimer(TIMERS_TIMER)
  if (view?.timers != null)
    gui_scene.setInterval(1.0, @() eventbus_send("tooltipCard.timers",
      { key, tooltipId = params.tooltipId, unitName, viewTimers = view.timers }), TIMERS_TIMER)

  let bgOvr = params.isHold ? tooltip.bgOvr : tooltip.bgOvr.__merge({
    behavior = Behaviors.Button
    stopMouse = true
    skipDirPadNav = true
    function onHover(on) {
      if (!on)
        releaseUnitHold()
    }
    function onClick(_evt = null) {
      closeUnitHold()
    }
  })
  viewW.set(tooltip.__update({ key, bgOvr }))
})

eventbus_subscribe("tooltipCard.view", function(p) {
  if (child == null || p?.key != child.childKey || p?.tooltipId != child.tooltipId)
    return
  let build = nestedUnitCardBuilders?[p.ttype]
  if (p?.view == null || build == null)
    return closeChild()
  let isShellTooltipType = p.ttype == "SINGLE_BULLET" || p.ttype == "MODIFICATION"
  let current = child
  let graphId = isShellTooltipType ? p.view?.bulletPenetrationData?.kineticPenetration?.tooltipId : null
  if (current.isReleased && graphId == null)
    return closeChild()
  if (current.graphId != graphId) {
    graph.close()
    gui_scene.clearTimer(current.childKey)
    current.graphId = graphId
    if (graphId != null && !current.isHold)
      gui_scene.setInterval(0.05, @() updateChildHover(current), current.childKey)
  }
  let side = p?.side ?? "right"
  let tooltip = graphId == null ? build(current.rect, side, p.view)
    : mkShellTooltip(current.rect, side, p.view,
      @(id) graph.mkLink(id, @() child == current && current.graphId == graphId, current.isHold))
  childW.set(tooltip.__update({
    content = tooltip.content.__update({ key = "respawnUnitHoldChild" })
    bgOvr = tooltip.bgOvr.__merge({
      behavior = Behaviors.Button
      stopMouse = true
      skipDirPadNav = true
    })
  }))
  if (p?.tierRevealDelay != null)
    gui_scene.resetTimeout(p.tierRevealDelay, @() child == current ? requestChild(current, true) : null, current.childKey)
})

eventbus_subscribe("tooltipCard.timersView", @(p) matches(p) ? timersW.set(p?.timers) : null)
eventbus_subscribe("tooltipCard.refillUnit", @(unitName) unitName != null && unitName == request?.unitName
  ? requestView(request) : null)

return freeze({ openUnitHold, releaseUnitHold, closeUnitHold, isCursorOnUnitHold })
