




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
import "%rGui/style/cssColor.nut" as cssColor

let rowH = cssConst("baseTrHeight")
let dpPx = cssConst("dp")
let [hoverColor, selectedColor, evenColor, focusLineColor] =
  ["rowHoverBackgroundColor", "rowFocusBackgroundColor", "evenTrColor", "rowFocusForegroundColor"].map(cssColor)

function keepInView(offset, viewH, idx) {
  let top = idx * rowH
  offset.set(clamp(offset.get(), top + rowH - viewH, top))
}

function mkRow(p, idx, offset, viewH, focus) {
  let { rowsW, idOf, selectedIdW, cells, onSelect, onDblClick } = p
  let rowW = Computed(@() rowsW.get()?[idx])
  let isSelectedW = Computed(@() rowW.get() != null && idOf(rowW.get()) == selectedIdW.get())
  let sf = Watched(0)
  function onFocus() {
    focus.idx = idx
    keepInView(offset, viewH, idx)
    if (rowW.get() != null && !isSelectedW.get())
      onSelect(idOf(rowW.get()))
  }
  function onBlur() {
    if (focus.idx == idx)
      focus.idx = -1
  }
  let xmbNode = XmbNode({ onFocus, onBlur })
  
  function followSelection(isSelected) {
    if (isSelected && focus.idx >= 0 && focus.idx != idx)
      gui_scene.setXmbFocus(xmbNode)
  }
  function onAttach() {
    isSelectedW.subscribe(followSelection)
    followSelection(isSelectedW.get())
  }
  function onDetach() {
    isSelectedW.unsubscribe(followSelection)
    sf.set(0)
    onBlur()
  }
  return function() {
    let row = rowW.get()
    if (row == null)
      return { watch = rowW }
    let isSelected = isSelectedW.get()
    let isHover = (sf.get() & S_HOVER) != 0
    return { watch = [rowW, isSelectedW, sf], size = [FLEX, rowH], rendObj = ROBJ_BOX, flow = FLOW_HORIZONTAL,
      fillColor = isSelected ? selectedColor : isHover ? hoverColor : idx % 2 == 0 ? evenColor : 0,
      borderWidth = isSelected ? [0, 0, dpPx, 0] : 0, borderColor = focusLineColor, behavior = Behaviors.Button,
      xmbNode, onElemState = @(s) sf.set(s), onAttach, onDetach, onDoubleClick = onDblClick,
      onClick = @() isSelected ? null : onSelect(idOf(row)), children = cells(row, isSelected) }
  }
}

function mkMpTableRows(p) {
  let { rowsW } = p
  let countW = Computed(@() rowsW.get().len())
  local list = null
  
  return function(_innerW, offset, viewH) {
    if (list != null)
      return list
    let rows = []
    let focus = { idx = -1 }
    let xmbNode = XmbContainer({ wrap = false, isViewport = true })
    list = function() {
      let count = countW.get()
      for (local idx = rows.len(); idx < count; idx++)
        rows.append(mkRow(p, idx, offset, viewH, focus)) 
      return { watch = countW, size = [FLEX, count * rowH], flow = FLOW_VERTICAL, xmbNode,
        children = rows.slice(0, count) }
    }
    return list
  }
}

return freeze({ mkMpTableRows, rowH })
