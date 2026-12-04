from "%scripts/dagui_library.nut" import to_pixels
from "%scripts/dargScreenBridge.nut" import locText, resolveColorTags

let mkColumnView = @(id, col) {
  id
  icon = locText(col?.fontIcon)
  tooltip = col?.tooltip ?? ""
  width = col?.width == null || col.width == "fw" ? null : to_pixels(col.width)
  weight = col?.width == "fw" ? 1 : (col?.relWidth ?? 0)
}

let mkCellView = @(cell, side, bonusTooltip) cell.__update({
  bonusTooltip
  text = resolveColorTags(cell?.text ?? "")
  tooltip = cell?.tooltip ?? ""
  squadIcon = cell?.squadIcon.__update({ team = cell?.team ?? side })
})

return freeze({ mkColumnView, mkCellView })
