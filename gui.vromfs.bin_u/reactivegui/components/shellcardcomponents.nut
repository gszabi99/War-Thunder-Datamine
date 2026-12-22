from "%rGui/globals/ui_library.nut" import *
import "daRg" as darg
from "eventbus" import eventbus_send, eventbus_subscribe
from "%rGui/dagui/units.nut" import px
from "%rGui/components/tooltip.nut" import isTooltipPadMode, mkHoldCard, tooltipComp
from "%rGui/weapons/weaponTooltip.nut" import mkModificationTooltip, mkWeaponTooltip, weaponTooltipFrame
from "%rGui/weapons/bulletsPenetrationGraphPanel.nut" import mkPenetrationGraphContent
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let noAction = @() null
let contains = @[pure](rect, x, y) rect != null && rect.l <= x && x <= rect.r && rect.t <= y && y <= rect.b
let boxOf = @(key) key == null ? null : gui_scene.getCompAABBbyKey(key)
let cursorInTooltip = @(tooltip, x, y) contains(boxOf(tooltip), x, y)

let graphSize = [px("994@sf/@pf"), px("720@sf/@pf")]
let graphHeaderPad = [px("1@bulletTooltipPadding"), px("1/2@bulletTooltipPadding")]
function mkGraphPopup(key, { title, graphParams }) {
  let header = {
    size = [graphSize[0], SIZE_TO_CONTENT]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    font = fontsState.get("normal")
    color = cssColors.commonTextColor
    padding = graphHeaderPad
    text = title
  }
  let height = graphSize[1] - calc_comp_size(header)[1]
  return {
    key
    size = graphSize
    rendObj = ROBJ_BOX
    fillColor = cssColors.frameHeaderBackgroundColor
    borderColor = cssColors.frameDarkMenuBorderColor
    borderWidth = weaponTooltipFrame.contentBorderWidth
    behavior = Behaviors.Button
    skipDirPadNav = true
    stopMouse = true
    onClick = noAction
    flow = FLOW_VERTICAL
    children = [header, mkPenetrationGraphContent(graphParams, [graphSize[0], height])]
  }
}

function mkShellGraph(linkKey, popupKey) {
  let popup = Watched(null)
  let request = Watched(null)
  local graphRequestId = 0
  function keepsHover(x, y) {
    let req = request.get()
    return req != null && (contains(req.rect, x, y) || cursorInTooltip(popup.get(), x, y))
  }

  function close() {
    gui_scene.clearTimer(popupKey)
    request.set(null)
    popup.set(null)
  }

  function closeOnBack() {
    if (request.get() == null)
      return false
    close()
    if (isTooltipPadMode())
      darg.move_mouse_cursor(linkKey, true)
    return true
  }

  function mkLink(tooltipId, isCurrent, ownerIsHold = false) {
    let canOpen = @() isCurrent() && request.get() == null && !hasDaguiModalOverBattle.get()
    function open(isHold) {
      if (!canOpen())
        return false
      let rect = boxOf(linkKey)
      if (rect == null)
        return false
      graphRequestId++
      let key = $"{popupKey}_{graphRequestId}"
      request.set({ key, tooltipId, rect })
      if (ownerIsHold && !isHold)
        gui_scene.setInterval(0.05, function() {
          let { x, y } = darg.get_mouse_cursor_pos()
          if (!hasDaguiModalOverBattle.get() && !keepsHover(x, y))
            close()
        }, popupKey)
      eventbus_send("tooltipCard.request", { key, tooltipId })
      return true
    }
    let { onElemState, onDetach } = mkHoldCard(linkKey, @(on) on && open(true), canOpen)
    return {
      key = linkKey
      behavior = Behaviors.Button
      size = FLEX_H
      skipDirPadNav = true
      onClick = noAction
      onHover = @(on) on && !isTooltipPadMode() ? open(false) : null
      onElemState
      onDetach
    }
  }

  eventbus_subscribe("tooltipCard.view", function(p) {
    let req = request.get()
    if (req == null || req.key != p?.key || req.tooltipId != p?.tooltipId)
      return
    let { view = null } = p
    let series = view?.graphParams
    if (series == null || (series.len() > 0 && !series.findvalue(@(item) item.graphData.len() > 0)))
      return close()
    let content = mkGraphPopup(popupKey, view)
    if (popup.get() != null)
      popup.mutate(@(box) box.content = content)
    else
      popup.set({ rect = req.rect, side = "center", ...weaponTooltipFrame, content })
  })

  let isOpen = Computed(@() request.get() != null)
  let closeKeys = Computed(@() isOpen.get() ? mkBattleCloseKeys(closeOnBack) : null)
  return freeze({
    close, closeOnBack, mkLink
    keepsHover
    component = @() tooltipComp(popup)
    backKeys = @() { watch = closeKeys, children = closeKeys.get() }
  })
}

let mkShellTooltip = @(rect, side, view, mkGraphLink) {
  rect, side, ...weaponTooltipFrame
  content = ("presetsWeapons" in view ? mkWeaponTooltip : mkModificationTooltip)(view, mkGraphLink).__update({
    rendObj = ROBJ_SOLID
    color = cssColors.frameHeaderBackgroundColor
    behavior = Behaviors.Button
    stopMouse = true
    skipDirPadNav = true
    onClick = noAction
  })
}

return freeze({ mkShellGraph, mkShellTooltip, contains, cursorInTooltip })
