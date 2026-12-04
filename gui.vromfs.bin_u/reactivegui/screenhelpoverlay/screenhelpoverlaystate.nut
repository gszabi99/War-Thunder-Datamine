from "%rGui/hud/actionBarState.nut" import getActionBarItemRectByType, actionBarRect
from "%rGui/globals/ui_library.nut" import *



let screenHelpItems = Watched(null)
let screenHelpSafeArea = Watched(null)
let screenHelpStyle = Watched(null)

function resolveActionBarItem(item) {
  let barRect = actionBarRect.get()
  if (barRect == null)
    return null
  let actionItemRect = getActionBarItemRectByType(item.actionType)
  if (actionItemRect == null)
    return null

  
  let extraObstacles = [
    { x = actionItemRect.x, y = barRect.y, w = 1, h = barRect.h }
    { x = actionItemRect.x + actionItemRect.w, y = barRect.y, w = 1, h = barRect.h }
  ]

  return item.__merge({ targetRect = actionItemRect, extraObstacles })
}

function resolveItem(item) {
  if (item?.actionType != null)
    return resolveActionBarItem(item)

  let keys = type(item.targetKey) == "array" ? item.targetKey : [item.targetKey]
  let boxes = keys.map(@(key) gui_scene.getCompAABBbyKey(key)).filter(@(b) b != null)
  if (boxes.len() == 0)
    return null
  let aabb = boxes.reduce(@(a, n) { l = min(a.l, n.l), t = min(a.t, n.t), r = max(a.r, n.r), b = max(a.b, n.b) })
  let targetRect = { x = aabb.l, y = aabb.t, w = aabb.r - aabb.l, h = aabb.b - aabb.t }
  return item.__merge({ targetRect })
}

let safeAreaToRect = @(sa) {
  x = sa.borders[1]
  y = sa.borders[0]
  w = sa.size[0]
  h = sa.size[1]
}














function openScreenHelp(items, safeArea, style = null) {
  let resolved = []
  foreach (it in items) {
    let r = resolveItem(it)
    if (r != null)
      resolved.append(r)
  }

  if (resolved.len() == 0)
    return
  screenHelpSafeArea.set(safeAreaToRect(safeArea))
  screenHelpStyle.set(style)
  screenHelpItems.set(resolved)
}

function closeScreenHelp() {
  screenHelpItems.set(null)
  screenHelpSafeArea.set(null)
}

return freeze({
  screenHelpItems
  screenHelpSafeArea
  screenHelpStyle
  openScreenHelp
  closeScreenHelp
})