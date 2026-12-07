






from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/popupMenu.nut" import popupMenuFrame, mkPopupMenuArrow
from "%rGui/components/weaponryCell.nut" import mkWeaponryCell, getWeaponryCellBox, modCellX, modCellY
import "%rGui/components/modalPopupWnd.nut" as modalPopupWnd
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB

let framePadding = cssConst("framePadding")
let screenBorderH = cssConst("bh")

let gridHeight = @(p) modCellY(p.rows * p.sizeMultiplier)
let cellKey = @(uid, idx) $"{uid}_cell{idx}"

function mkGrid(p) {
  let { uid, items, rows, columns, sizeMultiplier, mkCellProps } = p
  return {
    size = [modCellX(columns * sizeMultiplier), gridHeight(p)]
    children = items.map(function(model, idx) {
      let key = cellKey(uid, idx)
      let { pos, size } = getWeaponryCellBox(idx / rows, idx % rows, 1, sizeMultiplier, true)
      return {
        pos
        children = mkWeaponryCell(model, { key, size }.__update(model.isEnabled ? mkCellProps(model, idx, key) : {}))
      }
    })
  }
}

function mkWeaponryChooser(p, isAbove) {
  let { uid, selIdx, movesCursor, onClose, closesOnEscape = false } = p
  return {
    ...popupMenuFrame
    uid
    popupValign = isAbove ? ALIGN_BOTTOM : ALIGN_TOP
    hotkeys = [[closesOnEscape ? $"^{JB.B} | Esc" : $"^{JB.B}", onClose]]
    popupBg = { onClick = onClose, hotkeys = null }
    onAttach = movesCursor ? @() moveCursorToKey(cellKey(uid, selIdx)) : null
    
    transform = { pivot = [0.5, isAbove ? 1 : 0] }
    animations = [{ prop = AnimProp.scale, from = [1, 0], to = [1, 1], duration = 0.3, easing = OutQuad, play = true }]
    
    children = [{ padding = framePadding, children = mkGrid(p) }, mkPopupMenuArrow(isAbove)]
  }
}

function openWeaponryChooser(rect, p) {
  let menuH = gridHeight(p) + 2 * framePadding
  let isAbove = rect.b + menuH > sh(100) - screenBorderH && rect.t - menuH >= screenBorderH
  modalPopupWnd.add(rect, mkWeaponryChooser(p, isAbove))
}

return freeze({
  openWeaponryChooser
  removeWeaponryChooser = modalPopupWnd.remove
})
