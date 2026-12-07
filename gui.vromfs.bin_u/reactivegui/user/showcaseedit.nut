



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/user/showcase.nut" import mkTitle
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
import "%rGui/components/comboBox.nut" as comboBox
import "%appGlobals/style/cssColors.nut" as cssColors

const TYPE_HINT_KEY = "showcaseTypeHint"
let dpPx = cssConst("dp")


let mkBordered = @(combo, size) {
  size
  hplace = ALIGN_CENTER
  children = [
    combo
    { size = size.map(@(v) v + 2 * dpPx), pos = [-dpPx, -dpPx], rendObj = ROBJ_BOX, fillColor = 0,
      borderWidth = dpPx, borderColor = cssColors.showcaseBoxBorder }
  ]
}

function onTypeHover(types, idx, rect) {
  let option = types?[idx]
  let hint = option?.isDisabled ? option?.hintForDisabled ?? "" : ""
  if (hint == "")
    hideTooltipCard(TYPE_HINT_KEY)
  else
    requestTooltipCard(TYPE_HINT_KEY, hint, rect)
}

function mkShowcaseEditTitle(p) {
  let { scale = 1, isSmallSize = false, types, typeIdx, gameModes, gameModeIdx, titleView, onSelectType,
    onSelectGameMode } = p
  let comboSize = [roundPx(scale * cssConst("accountHeaderWidth") - scale * px("50@sf/@pf")),
    isSmallSize ? px("25@sf/@pf") : cssConst("baseTrHeight") - 4 * dpPx]
  let optionFont = isSmallSize ? { fontSize = roundPx(scale * cssConst("comboboxSmallFontPixHt")) } : {}
  function typeRow() {
    let items = types.get() ?? []
    let combo = comboBox({ id = "showcaseType", options = items.map(@(t) optionFont.__merge({ text = t.text })),
      onHover = @(idx, rect) onTypeHover(items, idx, rect), onUnhover = @() hideTooltipCard(TYPE_HINT_KEY) },
      typeIdx, @(_id, idx) onSelectType(idx), comboSize)
    return mkBordered(combo, comboSize).__update({ watch = types })
  }
  let rowSize = [FLEX, comboSize[1]]
  let rowMargin = [roundPx(scale * px("20@sf/@pf")), 0, 0, 0]
  let gameModeRow = @() {
    watch = gameModes
    size = rowSize
    margin = rowMargin
    children = gameModes.get() == null ? null
      : mkBordered(comboBox({ id = "showcaseGameMode", options = gameModes.get().map(@(m) optionFont.__merge({ text = m.text })) }, 
          gameModeIdx, @(_id, idx) onSelectGameMode(idx), comboSize), comboSize)
  }
  let title = @() {
    watch = titleView
    size = FLEX_H
    vplace = ALIGN_CENTER
    children = mkTitle(titleView.get().__merge({ scale, title = " ",
      secondTitle = titleView.get().secondTitle == "" ? null : titleView.get().secondTitle }))
  }
  return {
    size = FLEX_H
    children = [
      { size = FLEX_H, flow = FLOW_VERTICAL, children = [typeRow, gameModeRow] }
      title
    ]
  }
}

return freeze({ mkShowcaseEditTitle })
