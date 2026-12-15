











from "%rGui/globals/ui_library.nut" import *
import "daRg" as darg
from "eventbus" import eventbus_send, eventbus_subscribe
from "json" import parse_json
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%rGui/components/tooltip.nut" import tooltipComp, isPadLastUsed, mkHoldCard
from "%rGui/components/tooltipCard.nut" import nestedUnitCardBuilders
from "%rGui/components/shellCardComponents.nut" import mkShellGraph, mkShellTooltip, contains, cursorInTooltip
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle

function mkUnitCardLinks(params) {
  let { isOwnerShown, cardKey, graphLinkKey, graphKey } = params
  let cardW = Watched(null)
  let canCloseOnBack = Watched(false)
  let graph = mkShellGraph(graphLinkKey, graphKey)
  local openLink = null
  local nextLinkId = 0

  function close() {
    if (openLink != null)
      gui_scene.clearTimer(openLink.requestKey)
    openLink = null
    graph.close()
    cardW.set(null)
    canCloseOnBack.set(false)
  }

  let requestLinkCard = @(link, revealTier = false) eventbus_send("tooltipCard.request", {
    key = link.requestKey, tooltipId = link.tooltipId, hasUnitCardLinks = true, revealTier })

  function updateHover(link) {
    if (openLink != link || hasDaguiModalOverBattle.get())
      return
    let { x, y } = darg.get_mouse_cursor_pos()
    if (graph.keepsHover(x, y))
      return
    graph.close()
    if (!contains(link.rect, x, y) && !cursorInTooltip(cardW.get(), x, y))
      close()
  }

  function mkInput(owner, anchorKey, tooltipId) {
    let canOpen = @() isOwnerShown(owner) && !hasDaguiModalOverBattle.get()
    function open(isHold, rect) {
      if (!canOpen() || rect == null)
        return false
      close()
      nextLinkId++
      openLink = { owner, anchorKey, tooltipId, rect, isHold, requestKey = $"{cardKey}_{nextLinkId}",
        isReleased = false, graphId = null }
      requestLinkCard(openLink)
      return true
    }

    let isOpen = @() openLink?.owner == owner && openLink.anchorKey == anchorKey && openLink.tooltipId == tooltipId
    let { onElemState, onDetach } = mkHoldCard(anchorKey, function(on) {
      if (on)
        return open(true, gui_scene.getCompAABBbyKey(anchorKey))
      if (isOpen()) {
        if (openLink.isHold && cardW.get() == null)
          openLink.isReleased = true
        else if (!openLink.isHold || openLink.graphId == null)
          close()
      }
      return false
    }, canOpen)

    return {
      behavior = Behaviors.Button
      skipDirPadNav = true
      onClick = @() null
      onElemState
      onDetach
      function onHover(on, evt) {
        if (on && !isPadLastUsed())
          open(false, evt.targetRect)
        else if (!on && isOpen() && !openLink.isHold && openLink.graphId == null)
          close()
      }
    }
  }

  eventbus_subscribe("tooltipCard.view", function(p) {
    let link = openLink
    if (link == null || p?.key != link.requestKey || p?.tooltipId != link.tooltipId)
      return
    if (p?.view == null)
      return close()
    let isShellTooltipType = p.ttype == "SINGLE_BULLET" || p.ttype == "MODIFICATION"
    let graphId = isShellTooltipType ? p.view?.bulletPenetrationData?.kineticPenetration?.tooltipId : null
    if (link.isReleased && graphId == null)
      return close()
    if (link.graphId != graphId) {
      graph.close()
      gui_scene.clearTimer(link.requestKey)
      link.graphId = graphId
      canCloseOnBack.set(graphId != null)
      if (graphId != null && !link.isHold)
        gui_scene.setInterval(0.05, @() updateHover(link), link.requestKey)
    }
    let side = p?.side ?? "right"
    let tooltip = graphId == null ? nestedUnitCardBuilders[p.ttype](link.rect, side, p.view)
      : mkShellTooltip(link.rect, side, p.view,
        @(id) graph.mkLink(id, @() openLink == link && link.graphId == graphId, link.isHold))
    cardW.set(tooltip.__update({
      content = tooltip.content.__update({ key = cardKey })
      bgOvr = tooltip.bgOvr.__merge({
        behavior = Behaviors.Button
        stopMouse = true
        skipDirPadNav = true
      })
    }))
    if (p?.tierRevealDelay != null)
      gui_scene.resetTimeout(p.tierRevealDelay, @() openLink == link ? requestLinkCard(link, true) : null,
        link.requestKey)
  })

  function closeOnBack() {
    if (graph.closeOnBack())
      return true
    if (openLink?.graphId == null)
      return false
    let { anchorKey } = openLink
    close()
    if (isPadLastUsed())
      darg.move_mouse_cursor(anchorKey, true)
    return true
  }

  let closeKeys = Computed(@() canCloseOnBack.get() ? mkBattleCloseKeys(closeOnBack) : null)

  return freeze({
    mkTooltipInput = @(owner) @(anchorKey, tooltipId)
      parse_json(tooltipId)?.ttype in nestedUnitCardBuilders ? mkInput(owner, anchorKey, tooltipId) : {}
    close
    closeOnBack
    backKeys = @() { watch = closeKeys, children = closeKeys.get() }
    isCursorOn = @(x, y) cursorInTooltip(cardW.get(), x, y) || graph.keepsHover(x, y)
    cards = [@() tooltipComp(cardW), graph.component]
  })
}

return freeze({ mkUnitCardLinks })
