from "%scripts/dagui_library.nut" import *
from "%scripts/utils/genericTooltip.nut" import openGenericTooltip, closeGenericTooltip, closeGenericTooltipObject
from "%scripts/modalInfo/modalInfo.nut" import destroyModalInfo, destroyModalInfoForInitiator, isCursorInModalInfo
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "dagor.workcycle" import deferOnce


const TOOLTIP_ID = "darg_generic_tooltip"

local pendingTooltip = null
let getTooltipObj = @(handler) handler.scene.findObject(TOOLTIP_ID)


function showDargTooltip(handler, tooltipId, rect) {
  pendingTooltip = null
  let obj = getTooltipObj(handler)
  if (!obj?.isValid())
    return
  if (isCursorInModalInfo()) {
    pendingTooltip = { handler = handler.weakref(), tooltipId, rect }
    return
  }
  closeGenericTooltip(obj, handler)
  destroyModalInfo()
  
  if (!handler.isSceneActiveNoModals())
    return
  
  handler.guiScene.replaceContentFromText(obj, "", 0, handler)
  let { l, t, r, b } = rect
  
  let anchor = obj.getParent()
  anchor.pos = $"{l}, {t}"
  anchor.size = $"{r - l}, {b - t}"
  handler.guiScene.applyPendingChanges(false)
  obj.tooltipId = tooltipId
  openGenericTooltip(obj, handler, handler.scene.findObject("modal_tooltip_parent"))
  if (!obj.isValid() || obj.childrenCount() == 0)
    return
  obj.show(true)
  handler.guiScene.applyPendingChanges(false)
  let [w, h] = obj.getSize()
  let [sw, sh] = [to_pixels("sw"), to_pixels("sh")]
  let x = r + w <= sw ? r : max(l - w, 0)
  obj.pos = $"{x}, {clamp(t, 0, max(sh - h, 0))}"
}

function hideDargTooltip(handler, closeImmediately = false) {
  if (pendingTooltip?.handler == handler)
    pendingTooltip = null
  let obj = getTooltipObj(handler)
  if (!obj?.isValid())
    return
  if (closeImmediately) {
    destroyModalInfoForInitiator(obj.getParent())
    closeGenericTooltipObject(obj, handler)
  }
  else
    closeGenericTooltip(obj, handler)
}

function showPendingTooltip() {
  if (pendingTooltip == null)
    return
  let { handler, tooltipId, rect } = pendingTooltip
  let [x, y] = get_dagui_mouse_cursor_pos()
  let { l, t, r, b } = rect
  if (handler?.isValid() && x >= l && x <= r && y >= t && y <= b)
    showDargTooltip(handler, tooltipId, rect)
  else
    pendingTooltip = null
}

addListenersWithoutEnv({
  RemoveOpenedModalInfo = @(_) deferOnce(showPendingTooltip)
})

return freeze({ showDargTooltip, hideDargTooltip })
