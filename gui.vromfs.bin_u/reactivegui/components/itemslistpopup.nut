






from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/itemCard.nut" import mkItemCard
from "%rGui/components/popupMenu.nut" import popupMenuFrame, mkPopupMenuArrow
from "%sqstd/math.nut" import calc_golden_ratio_columns
import "%rGui/components/modalPopupWnd.nut" as modalPopupWnd
import "%rGui/components/closeBtn.nut" as closeBtn
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

let framePadding = cssConst("framePadding")
let itemSpacing = cssConst("itemSpacing")
let itemW = cssConst("itemWidth")
let minFrameW = px("@sliderWidth + 2@buttonHeight + 4@blockInterval")
let closeSize = cssConst("smallButtonCloseHeight")
let fontNormal = fontsState.get("normal")

let cardKey = @(uid, idx) $"{uid}_item{idx}"

function mkHeader(items, selectedIdx) {
  return @() {
    watch = [items, selectedIdx]
    size = FLEX_H
    
    padding = const [1, 0]
    children = {
      size = FLEX_H
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      halign = ALIGN_CENTER
      font = fontNormal
      color = cssColors.activeTextColor
      colorTable = cssColorTable
      text = items.get()?[selectedIdx.get()].name ?? ""
    }
  }
}

function mkCards(uid, items, selectedIdx, columns, onTooltip) {
  return @() {
    watch = [items, selectedIdx]
    hplace = ALIGN_CENTER
    padding = itemSpacing
    flow = FLOW_VERTICAL
    gap = itemSpacing
    children = array((items.get().len() + columns - 1) / columns).map(@(_, row) {
      flow = FLOW_HORIZONTAL
      gap = itemSpacing
      children = items.get().slice(row * columns, (row + 1) * columns).map(function(item, col) {
        let idx = row * columns + col
        let key = cardKey(uid, idx)
        return mkItemCard(item.view, {
          key
          isSelected = idx == selectedIdx.get()
          onClick = @(_) selectedIdx.set(idx)
          onTooltip = onTooltip == null ? null : @(p) onTooltip(p, key)
        })
      })
    })
  }
}


function mkItemsListPopup(p, isAbove = true) {
  let { uid, items, selectedIdx, onClose, onTooltip = null, footer = null, movesCursor = false } = p
  let columns = calc_golden_ratio_columns(items.get().len())
  let listW = columns * (itemW + itemSpacing) + itemSpacing
  return {
    ...popupMenuFrame
    uid
    popupValign = isAbove ? ALIGN_BOTTOM : ALIGN_TOP
    size = [max(minFrameW, listW + 2 * framePadding), SIZE_TO_CONTENT]
    hotkeys = []
    popupBg = { onClick = onClose, hotkeys = null }
    onAttach = movesCursor ? @() moveCursorToKey(cardKey(uid, selectedIdx.get())) : null
    children = [
      {
        size = FLEX_H
        padding = [framePadding, framePadding, 0, framePadding]
        flow = FLOW_VERTICAL
        children = [mkHeader(items, selectedIdx), mkCards(uid, items, selectedIdx, columns, onTooltip), footer]
      }
      closeBtn({ key = $"{uid}_close", size = closeSize, onClick = onClose, hotkeys = [[JB.B]] })
      mkPopupMenuArrow(isAbove)
    ]
  }
}


let openItemsListPopup = @(rect, p) modalPopupWnd.add(rect ?? [sw(50), sh(50)],
  mkItemsListPopup(p, rect == null || rect.t > sh(100) - rect.b))

return freeze({
  mkItemsListPopup
  openItemsListPopup
  removeItemsListPopup = modalPopupWnd.remove
})
