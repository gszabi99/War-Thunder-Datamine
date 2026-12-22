from "%rGui/globals/ui_library.nut" import *
import "daRg" as darg
from "eventbus" import eventbus_send, eventbus_subscribe
from "json" import parse_json
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow, hasModalWindows
from "%rGui/components/tooltip.nut" import tooltipComp
from "%rGui/components/tooltipCard.nut" import mkUnitCardTooltip
from "%rGui/components/unitCardLinks.nut" import mkUnitCardLinks
from "%rGui/components/shellCardComponents.nut" import cursorInTooltip
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys

const WND_KEY = "respawnUnitHold"
const TIMERS_TIMER = "respawnUnitHoldTimers"
const HOVER_POLL_SEC = 0.05

let viewW = Watched(null)
let timersW = Watched(null)
let links = mkUnitCardLinks({ isOwnerShown = @(owner) owner == viewW.get()?.key, cardKey = "respawnUnitHoldChild",
  graphLinkKey = "respawnUnitPenetrationLink", graphKey = "respawnUnitPenetrationGraph" })
let modalOwner = keepref(Computed(@() viewW.get()?.key))
let sendModalOpen = @(isOpen) eventbus_send("respawn.action", { action = "modalOpen", isOpen })

local request = null
local nextId = 0

function closeUnitHold(initiatorKey = null) {
  if (initiatorKey != null && request?.params.key != initiatorKey)
    return
  request = null
  links.close()
  gui_scene.clearTimer(TIMERS_TIMER)
  viewW.set(null)
}

let requestView = @(r) eventbus_send("tooltipCard.request", { key = r.key, tooltipId = r.params.tooltipId, hasUnitCardLinks = true })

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
  return cursorInTooltip(viewW.get(), x, y) || links.isCursorOn(x, y)
}

function isCursorOnUnitHoldOrInitiator() {
  let { x, y } = darg.get_mouse_cursor_pos()
  return cursorInTooltip(viewW.get(), x, y)
    || links.isCursorOn(x, y)
    || cursorInTooltip(request?.params.key, x, y)
}



function releaseUnitHold(keepInitiator = true, initiatorKey = null) {
  if (initiatorKey != null && request?.params.key != initiatorKey)
    return
  if (keepInitiator ? isCursorOnUnitHoldOrInitiator() : isCursorOnUnitHold())
    return
  closeUnitHold()
}

let matches = @(p) request != null && p?.key == request.key && p?.tooltipId == request.params.tooltipId

modalOwner.subscribe(function(key) {
  if (key == null)
    return removeModalWindow(WND_KEY)
  if (request?.key != key)
    return
  let anchor = request.params.key
  let scrollOffset = request.scrollOffset
  let onScroll = @(_) request?.key == key ? links.close() : null
  let isHoldCard = request.params.isHold
  let closeKeys = isHoldCard
    ? mkBattleCloseKeys(function() {
        if (request?.key != key || links.closeOnBack())
          return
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
      ...links.cards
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
  let tooltip = mkUnitCardTooltip(view, timersW, rect, side, request.scrollOffset, links.mkTooltipInput(key))
  links.close()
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

eventbus_subscribe("tooltipCard.timersView", @(p) matches(p) ? timersW.set(p?.timers) : null)
eventbus_subscribe("tooltipCard.refillUnit", @(unitName) unitName != null && unitName == request?.unitName
  ? requestView(request) : null)

return freeze({ openUnitHold, releaseUnitHold, closeUnitHold, isCursorOnUnitHold })
