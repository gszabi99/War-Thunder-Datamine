










from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText
import "%rGui/components/button.nut" as button
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/slider.nut" as slider
from "%rGui/utils/cacheByKey.nut" import cacheByKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let [fontSmall, fontNormal] = ["small", "normal"].map(@(f) fontsState.get(f))
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let labelH = cssConst("optionsHeaderRowHeight")
let rowH = cssConst("baseTrHeight")
let editH = cssConst("buttonHeight")
let sliderW = cssConst("sliderWidth")

let filterNestH = editH + px("8@sf/@pf")
let stepBtnSize = cssConst("sliderButtonSquareHeight")
let trackH = px("23@sf/@pf")

let labelPos = [0, 4 * dpPx + 1]
let valueY = roundPx((labelH - calc_str_box("A", { font = fontNormal })[1]) / 2.0)
const FILTER_DELAY = 0.5

let labelRow = @(w, label, value = null) {
  size = [w, labelH]
  children = [
    mkText(label, fontSmall, cssColors.silver, { pos = labelPos })
    value == null ? null : mkText(value, fontNormal, cssColors.commonTextColor, { hplace = ALIGN_RIGHT, pos = [0, valueY] })
  ]
}

function stepSlider(w, rowW, onValue, keyPrefix = "") {
  let id = $"{keyPrefix}{rowW.get().id}"
  let valueW = Computed(@() rowW.get()?.value ?? 0)
  let rangeW = Computed(@() { minVal = rowW.get()?.minValue ?? 0, maxVal = rowW.get()?.maxValue ?? 0,
    step = rowW.get()?.step ?? 1 })
  let stepBtn = @(text, dir, sign, isOn) button({ id = $"{id}_{dir.tolower()}", text,
    tooltip = @() loc($"hotkeys/range{dir}"), size = [stepBtnSize, stepBtnSize], minWidth = stepBtnSize, margin = 0,
    isEnabled = isOn }, @() onValue(valueW.get() + sign * rangeW.get().step))
  let track = @() { watch = rangeW, size = [w - 2 * stepBtnSize - 4 * blockInterval, SIZE_TO_CONTENT],
    hplace = ALIGN_CENTER, children = slider({ id, hasThumb = true }.__update(rangeW.get()), valueW,
      @(_, v) onValue(v), [FLEX, trackH]) }
  return {
    size = [w, stepBtnSize]
    valign = ALIGN_CENTER
    children = [
      stepBtn("-", "Dec", -1, Computed(@() valueW.get() > rangeW.get().minVal))
      track
      { hplace = ALIGN_RIGHT, children = stepBtn("+", "Inc", 1, Computed(@() valueW.get() < rangeW.get().maxVal)) }
    ]
  }
}


let infoH = calc_str_box("A", { font = fontNormal })[1] + 2
function infoRow(w, info) {
  let half = (w - blockInterval) / 2
  return {
    size = [w, infoH]
    children = [
      mkText(info.label, fontNormal, cssColors.commonTextColor, { pos = [0, 1] })
      { pos = [half + blockInterval + 1, 1], size = [half, SIZE_TO_CONTENT], halign = ALIGN_RIGHT,
        children = mkText(info.text, fontNormal, cssColors.commonTextColor) }
    ]
  }
}

function sliderOptionRow(w, rowW, onValue, keyPrefix) {
  let header = @() { watch = rowW, children = labelRow(w, rowW.get()?.label) }
  let valueText = @() { watch = rowW, hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, pos = const [1, 0],
    children = mkText(rowW.get()?.valueText, fontNormal, cssColors.commonTextColor) }
  let infoRows = @() { watch = rowW, flow = FLOW_VERTICAL, children = (rowW.get()?.infoRows ?? []).map(@(i) infoRow(w, i)) }
  return {
    key = $"{keyPrefix}tr_{rowW.get().id}"
    flow = FLOW_VERTICAL
    children = [
      header
      { size = [w, rowH], valign = ALIGN_CENTER, children = [stepSlider(sliderW, rowW, onValue, keyPrefix), valueText] }
      infoRows
    ]
  }
}


let mkSliderRowCache = @(optionsW, width, onSlider, keyPrefix) cacheByKey(@(id) sliderOptionRow(width,
  Computed(@() optionsW.get().findvalue(@(r) r.id == id)), @(v) onSlider?(id, v), keyPrefix))

function shellSelectOptions(p) {
  let { optionsW, width, filterText, onSelect, onFilter, onTooltip, onBack, onSlider = null, keyPrefix = "",
    listBottomMargin = null, onClose = null } = p
  let sliderRowOf = mkSliderRowCache(optionsW, width, onSlider, keyPrefix)
  let applyFilter = @() onFilter(filterText.get())
  function setFilter(_, text) {
    filterText.set(text)
    gui_scene.resetTimeout(FILTER_DELAY, applyFilter)
  }
  function onCancel(_) {
    if (filterText.get() == "") {
      onBack()
      return
    }
    filterText.set("")
    gui_scene.clearTimer(applyFilter)
    applyFilter()
  }
  let filter = { size = [width, filterNestH], onDetach = @() gui_scene.clearTimer(applyFilter),
    children = { key = $"{keyPrefix}filter_edit_box", children = editBox({ id = $"{keyPrefix}shell_filter",
      editHint = loc("contacts/search_placeholder"), font = fontSmall, onCancel }, filterText, setFilter,
      [width, editH]) } }

  function mkRow(row) {
    if (row?.kind == "slider")
      return sliderRowOf(row.id)
    let { id, label, idx, items } = row
    let key = $"{keyPrefix}{id}"
    let options = items.len() == 0 ? [{ text = loc("shop/search/global/notFound") }]
      : items.map(@(it, i) { text = it.text, images = it.image == null ? null : [{ image = it.image, iconType = it.iconType }],
          selected = i == idx })
    let onHover = @(i, rect) onTooltip(items?[i]?.tooltipId, rect)
    return {
      key = $"{keyPrefix}tr_{id}"
      flow = FLOW_VERTICAL
      children = [
        label == null ? null : labelRow(width, label)
        { size = [width, rowH], valign = ALIGN_CENTER, children = comboBox({ id = key, options, onHover,
          onUnhover = @() onTooltip(null, null), onClose, hoverSingleOption = true, listBottomMargin }, null, @(_, i) onSelect(id, i),
          [width, rowH - 4 * dpPx]) }
      ]
    }
  }

  return @() { watch = optionsW, flow = FLOW_VERTICAL, children = [filter].extend(optionsW.get().map(mkRow)) }
}

return freeze({ shellSelectOptions, labelRow, stepSlider, mkSliderRowCache })
