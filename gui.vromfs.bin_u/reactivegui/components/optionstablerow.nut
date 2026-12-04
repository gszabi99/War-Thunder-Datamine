



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/optionRows.nut" import valueNav
import "%rGui/components/slider.nut" as slider
import "%appGlobals/style/cssColors.nut" as cssColors

let cellPad = cssConst("tablePad")
let rowSize = freeze([FLEX, cssConst("baseTrHeight")])
let labelSize = freeze([pw(45), FLEX])

let labelPadding = freeze([0, cellPad + px("1*@scrn_tgt/100.0"), 0, cellPad])
let controlGap = cellPad + 1

let mkValueText = @(id, textW, font) @() {
  watch = textW
  key = $"value_{id}"
  rendObj = ROBJ_TEXT
  font
  color = cssColors.commonTextColor
  text = textW.get()
}

function mkSliderControls(id, font, sliderParams) {
  let { value, onChange, step, size = null, valueText = null } = sliderParams
  let sliderComp = slider({ id, minVal = sliderParams.min, maxVal = sliderParams.max, step }, value, onChange, size)
  return valueText == null ? [sliderComp] : [sliderComp, mkValueText(id, valueText, font)]
}

function mkOptionsTableRow(p) {
  let { id, label, font, controls = null, sliderParams = null, controlPadLeft = cellPad } = p
  let sf = Watched(0)
  let isHovered = Computed(@() (sf.get() & S_HOVER) != 0)
  let cells = [
    { size = labelSize, padding = labelPadding, halign = ALIGN_RIGHT, valign = ALIGN_CENTER,
      children = mkText(label, font, cssColors.commonTextColor, { key = $"label_{id}" }) }
    { size = FLEX_H, padding = [0, cellPad, 0, controlPadLeft], flow = FLOW_HORIZONTAL, gap = controlGap,
      valign = ALIGN_CENTER, children = sliderParams == null ? controls : mkSliderControls(id, font, sliderParams) }
    sliderParams == null ? null : valueNav(sliderParams.__merge({ id, navActive = isHovered }))
  ]
  return @() {
    watch = isHovered
    key = $"tr_{id}"
    size = rowSize
    rendObj = ROBJ_SOLID
    color = isHovered.get() ? cssColors.rowHoverBackgroundColor : 0
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = cells
  }
}

return freeze({ mkOptionsTableRow })
