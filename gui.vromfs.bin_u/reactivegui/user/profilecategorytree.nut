from "%rGui/globals/ui_library.nut" import *
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let rowH = px("40@sf/@pf")
let rowGap = px("8@sf/@pf")
let groupPad = px("0.02@scrn_tgt")
let childPad = px("10@sf/@pf")
let treePadBottom = px("3@sf/@pf")
let unseenIcon = @() { size = cssConst("cIco"), hplace = ALIGN_RIGHT,
  image = mkIconPicture("#ui/gameuiskin#new_icon.svg", cssConst("cIco")), rendObj = ROBJ_IMAGE }
let collapseSignW = px("2%@sf")

function mkTreeRow(prefix, row, rowW, selectedRowW, onSelect, sf) {
  let { id, text, isTop, isCollapsable, isCollapsed } = row
  let collapseSign = !isCollapsable ? null : mkText(isCollapsed ? "+" : "-", fontNormal, cssColors.activeTextColor,
    { pos = [0, 0], vplace = ALIGN_CENTER, size = [collapseSignW, SIZE_TO_CONTENT], halign = ALIGN_CENTER })
  let onClick = @() onSelect(id)
  return function() {
    let isSelected = selectedRowW.get() == id
    let isHover = (sf.get() & S_HOVER) != 0
    let textColor = isSelected || isHover || (isTop && !isCollapsed) ? 0xFFFFFFFF : 0xFF908F8F
    return {
      watch = [sf, selectedRowW]
      key = $"{prefix}_row_{id}"
      size = [rowW, rowH]
      margin = [0, 0, rowGap, 0]
      rendObj = ROBJ_SOLID
      color = isSelected ? cssColors.listboxSelOptionColor : isHover ? cssColors.listboxHoverOptionColor : 0
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      onClick
      children = [
        { pos = [groupPad, 0], children = mkOverflowText({ text, width = rowW - groupPad, height = rowH,
          font = fontNormal, color = textColor, padLeft = isTop ? 0 : childPad,
          isActive = isSelected || isHover }) }
        row?.unseen ? unseenIcon : null
        collapseSign
      ]
    }
  }
}

return function(prefix, width, height, rows, selected, onSelect, scrollOffset = null) {
  let stateFor = cacheByKey(@(_) Watched(0))
  let contentHeight = Computed(@() rows.get().len() * (rowH + rowGap) + treePadBottom)
  return scrollBox({ size = [width, height], contentHeight, scrollOffsY = scrollOffset ?? Watched(0) },
    @(innerW, _offset, _viewH) @() {
      watch = rows, size = [innerW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
      children = rows.get().map(@(row) mkTreeRow(prefix, row, innerW, selected, onSelect, stateFor(row.id)))
    })
}
