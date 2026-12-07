from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "string" import format
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea
from "%rGui/components/tooltip.nut" import hoverHint
from "%rGui/components/unitSlot.nut" import mkUnitSlot, unitSlotSize
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%appGlobals/convertExp/convertExpState.nut" import convertExpView, convertExpGoldView
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/filterTabs.nut" as filterTabs
import "%rGui/components/slider.nut" as slider
import "%rGui/components/button.nut" as button
import "%rGui/components/discountMark.nut" as mkDiscountMark
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let sendAction = @(action, params = {}) eventbus_send("convertExp.action", { ...params, action })
let close = @() sendAction("close")
let hideTooltip = @() sendAction("tooltip")
let mkSlotHover = @(tooltipId) (tooltipId ?? "") == "" ? null
  : @(on, evt) on ? sendAction("tooltip", { tooltipId, rect = evt.targetRect }) : hideTooltip()

let font = fontsState.get("normal")
let frameW = px("0.92@scrn_tgt")
let pad = px("0.01@sf")
let blockPad = px("4@sf/@pf")
let listW = frameW - 2 * (cssConst("framePadding") + pad + blockPad)
let gap = cssConst("blockInterval")
let dpPx = cssConst("dp")
let tabH = cssConst("buttonHeight")
let cIco = cssConst("cIco")
let flagSize = freeze([cIco, roundPx(0.66 * cIco)])
let countriesTop = px("0.02@scrn_tgt")
let typesTop = px("0.03@scrn_tgt")
let slotGap = px("2@slot_interval")
let slotVertPad = px("1@slot_vert_pad")
let unitListMaxH = px("0.3@scrn_tgt")
let infoBlockH = px("0.155@sf")
let sliderH = px("0.02@scrn_tgt")
let sliderParentW = frameW - 2 * (cssConst("framePadding") + 2 * pad)
let sliderBoxW = objPx("pw - 0.02@sf", { pw = sliderParentW })
let sliderInset = sliderParentW - sliderBoxW
let sliderLeftInset = roundPx(0.5 * sliderInset)
let sliderTopGap = px("0.03@sf")
let sliderRowH = px("0.08@sf") - sliderTopGap
let thumbInset = px("0.5@sliderThumbWidth")
let stepSize = cssConst("sliderButtonSquareHeight")
let trackLeft = pad + stepSize + gap + thumbInset
let minLabelX = cssConst("sliderThumbWidth") / 2 - trackLeft
let thumbTextBottom = (sliderH + cssConst("sliderThumbHeight")) / 2
let progressH = cssConst("progressHeight")
let frameChromeH = cssConst("frameTopPadding") + cssConst("frameFooterHeight")

let countryIdx = Computed(@() convertExpView.get()?.countryIdx ?? -1)
let unitTypeIdx = Computed(@() convertExpView.get()?.unitTypeIdx ?? -1)
let curGold = Computed(@() convertExpGoldView.get()?.curGold ?? 0)
let canDec = Computed(@() !(convertExpGoldView.get()?.isMin ?? true))
let canInc = Computed(@() !(convertExpGoldView.get()?.isMax ?? true))
let sliderW = Watched(0)
let unitListOffs = Watched(0)

let [slotW, slotH] = unitSlotSize
let columnsFor = @(width) max(1, ((width + slotGap) / (slotW + slotGap)).tointeger())
let fullColumns = columnsFor(listW)
let scrollColumns = columnsFor(listW - 2 * cssConst("scrollBarSize"))
let rowStep = slotH + 2 * slotVertPad
let maxVisibleSlots = fullColumns * ((unitListMaxH - slotVertPad) / rowStep).tointeger()

function showSelectedRow(unitIdx) {
  let top = unitIdx / scrollColumns * rowStep
  unitListOffs.set(clamp(unitListOffs.get(), top + rowStep + slotVertPad - unitListMaxH, top))
}

let frameBlock = @(ovr) {
  size = FLEX_H
  rendObj = ROBJ_BOX
  fillColor = cssColors.frameBackgroundColor
  borderColor = cssColors.frameBorderColor
  borderWidth = dpPx
}.__update(ovr)

let mkListSlot = @(unit, isSelected) mkUnitSlot(unit.slot, { key = $"convertExp_{unit.unitName}", isSelected,
  onClick = @(_) sendAction("selectUnit", { unitName = unit.unitName }), onHover = mkSlotHover(unit.slot?.tooltipId),
  onDetach = hideTooltip })

function mkUnitList(view) {
  let { units, unitIdx } = view
  if (units.len() == 0)
    return null
  let slots = units.map(@(u, idx) mkListSlot(u, idx == unitIdx))
  let perRow = slots.len() > maxVisibleSlots ? scrollColumns : fullColumns
  let rows = array((slots.len() + perRow - 1) / perRow).map(@(_, r) slots.slice(r * perRow, (r + 1) * perRow))
  let listH = rows.len() * rowStep + slotVertPad
  let list = {
    size = [listW, listH]
    flow = FLOW_VERTICAL
    gap = rowStep - slotH
    padding = [rowStep - slotH, 0, slotVertPad, 0]
    children = rows.map(@(children) { hplace = ALIGN_CENTER, flow = FLOW_HORIZONTAL, gap = slotGap, children })
  }
  return {
    h = min(listH, unitListMaxH)
    comp = listH <= unitListMaxH ? list : {
      key = $"convertExpUnits_{view.countryIdx}_{view.unitTypeIdx}_{unitIdx}"
      onAttach = @() showSelectedRow(unitIdx)
      children = scrollBox({ size = [listW, unitListMaxH], contentHeight = listH, scrollOffsY = unitListOffs },
        @(_, _offset, _h) list)
    }
  }
}

let currencyLine = @(label, value, sign, signColor) {
  padding = [1, 0, 1, gap]
  flow = FLOW_HORIZONTAL
  gap
  children = [
    mkText(loc(label), font, cssColors.commonTextColor)
    { flow = FLOW_HORIZONTAL, children = [
      mkText(value, font, cssColors.activeTextColor)
      mkText(loc(sign), font, signColor)
    ] }
  ]
}

let costLine = @() {
  watch = convertExpGoldView
  children = currencyLine("exp/convert/cost", convertExpGoldView.get()?.costText ?? "", "gold/short",
    cssColors.currencyGoldColor)
}

function thumbText() {
  let { maxGoldForUnit = 0 } = convertExpView.get()
  let text = fitTextArea(convertExpGoldView.get()?.sliderText ?? "", font, cssColors.commonTextColor)
  let textW = calc_comp_size(text)[0]
  let part = maxGoldForUnit == 0 ? 0 : curGold.get().tofloat() / maxGoldForUnit
  let x = (part * sliderW.get()).tointeger() - (textW / 2).tointeger()
  let labelX = clamp(x, minLabelX, max(minLabelX, sliderBoxW - trackLeft - textW))
  return text.__update({
    key = "convert_slider_text"
    watch = [convertExpView, convertExpGoldView, curGold, sliderW]
    vplace = ALIGN_BOTTOM
    pos = [labelX, -thumbTextBottom]
  })
}

let mkTrack = @(minPart) @(fill) {
  size = [FLEX, progressH]
  vplace = ALIGN_CENTER
  rendObj = ROBJ_SOLID
  color = cssColors.cardProgressBGColor
  children = [
    { size = [fill, FLEX], rendObj = ROBJ_SOLID, color = cssColors.cardProgressChangeColor }
    { size = [pw(100 * minPart), FLEX], rendObj = ROBJ_SOLID, color = cssColors.cardProgressFGColor }
  ]
}

let mkStepButton = @(id, text, tooltip, isEnabled, action) button({ id, text, size = [stepSize, stepSize],
  minWidth = stepSize, margin = 0, centerText = true, isEnabled, tooltip = @() loc(tooltip) }, @() sendAction(action))

function mkSliderRow(view) {
  let { maxGoldForUnit, minGold } = view
  let minPart = maxGoldForUnit == 0 ? 0 : minGold.tofloat() / maxGoldForUnit
  return {
    size = [flex(), sliderRowH]
    margin = [sliderTopGap, pad + sliderInset - sliderLeftInset, 0, pad + sliderLeftInset]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap
    children = [
      mkStepButton("convert_dec", "-", "weaponry/descreaseValue", canDec, "dec")
      {
        size = [flex(), sliderH]
        vplace = ALIGN_TOP
        pos = [0, roundPx(0.5 * (sliderRowH - sliderH))]
        margin = [0, thumbInset]
        behavior = Behaviors.RecalcHandler
        onRecalcLayout = @(_initial, elem) sliderW.set(elem.getWidth())
        children = [
          slider({ id = "convert_slider", maxVal = maxGoldForUnit, step = 1, hasThumb = true, track = mkTrack(minPart) },
            curGold, @(_id, value) sendAction("setGold", { value }), [FLEX, sliderH])
          thumbText
        ]
      }
      mkStepButton("convert_inc", "+", "weaponry/increaseValue", canInc, "inc")
      button({ id = "convert_max", text = loc("profile/maximumExp"), hotkey = "J:Y", isEnabled = canInc, margin = 0 },
        @() sendAction("max"))
    ]
  }
}

let centerText = @(text) textArea(text, font, cssColors.commonTextColor, { halign = ALIGN_CENTER })

function mkInfoBlock(view) {
  let { isResearch, canBuy, unitView } = view
  return frameBlock({
    size = [FLEX, infoBlockH]
    padding = pad
    children = [
      unitView == null ? null : {
        hplace = ALIGN_RIGHT
        children = mkUnitSlot(unitView, { key = "convertExpUnit", onHover = mkSlotHover(unitView?.tooltipId),
          onDetach = hideTooltip })
      }
      isResearch ? {
        size = FLEX
        flow = FLOW_VERTICAL
        children = [
          currencyLine("exp/available", view.freeExpText, "currency/freeResearchPoints/sign",
            cssColors.currencyFreeRpColor).__update(hoverHint("convertExpFreeRp", loc("exp/available/tooltip")))
          costLine
          view.hasSlider ? mkSliderRow(view) : null
        ]
      }
      : canBuy ? {
        size = FLEX_H
        vplace = ALIGN_BOTTOM
        flow = FLOW_VERTICAL
        children = [centerText(loc("pr_conversion/unit_researched")), centerText(view.buyCostText)]
      }
      : { size = FLEX_H, vplace = ALIGN_CENTER, children = centerText(view.noUnitText) }
    ]
  })
}

function mkRateMark(rate) {
  return rate <= 0 ? null : mkDiscountMark($"-{rate}%", {
    ...hoverHint("convertDiscount", format(loc("discount/exp_to_gold_rate/tooltip"), rate.tostring()))
    eventPassThrough = true
  })
}

function mkNavContent(view) {
  if (view.canBuy)
    return button({ id = "convert_buy_unit", text = loc("mainmenu/btnBuy"), visualStyle = "purchase", hasGlance = true,
      hotkey = "J:X" }, @() sendAction("buyUnit"))
  if (!view.isResearch)
    return null
  let applyBtn = {
    children = [
      button({ id = "convert_apply", text = loc("mainmenu/btnConvert"), visualStyle = "purchase", hasGlance = true,
        hotkey = "J:X", margin = 0, isEnabled = canDec, canClickDisabled = true }, @() sendAction("apply"))
      mkRateMark(view.discount)
    ]
  }
  let getGoldBtn = button({ id = "convert_get_gold", text = loc("exp/convert/getMoreGold"), visualStyle = "purchase",
    hasGlance = true, hotkey = "J:X" }, @() sendAction("getGold"))
  return function() {
    let { hasApply = false, notEnoughGoldText = null } = convertExpGoldView.get()
    return {
      watch = convertExpGoldView
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      gap
      children = [
        notEnoughGoldText == null ? null : fitTextArea(notEnoughGoldText, font, cssColors.badTextColor)
        notEnoughGoldText == null ? null : getGoldBtn
        hasApply ? applyBtn : null
      ]
    }
  }
}

function mkUnitTypeTabs(unitTypes) {
  let items = unitTypes.map(@(t) t.__merge({ id = $"convertExp_{t.id}" }))
  let mkRow = @(tabs, itemSize = null) filterTabs({ width = FLEX, items = tabs, itemSize }, unitTypeIdx,
    @(idx) sendAction("selectUnitType", { id = unitTypes[idx].id }))
  let row = mkRow(items)
  if (calc_comp_size(row.children)[0] + 4 * gap <= listW + 2 * blockPad)
    return row
  let iconTabW = cIco + 2 * cssConst("listboxHPadding") + gap
  let icons = items.map(@(t) t.__merge({ text = "", tooltip = "\n".join([t.text, t.tooltip], true) }))
  return mkRow(icons, [iconTabW, tabH])
}

function mkWindow(view) {
  let { countries, unitTypes } = view
  let unitList = mkUnitList(view)
  let tabsBlockH = 2 * blockPad + countriesTop + typesTop + 2 * tabH + (unitList?.h ?? 0)
  let frameH = frameChromeH + 3 * pad + tabsBlockH + infoBlockH
  let content = {
    key = "convert_window"
    size = FLEX_H
    flow = FLOW_VERTICAL
    padding = pad
    gap = pad
    children = [
      frameBlock({
        flow = FLOW_VERTICAL
        padding = blockPad
        children = [
          filterTabs({ width = FLEX, imageSize = flagSize, items = countries },
            countryIdx, @(idx) sendAction("selectCountry", { idx })).__update({ margin = [blockPad + countriesTop, 0, 0, 0] })
          mkUnitTypeTabs(unitTypes).__update({ margin = [typesTop, 0, 0, 0] })
          unitList?.comp
        ]
      })
      mkInfoBlock(view)
    ]
  }
  return wndNavFrame({
    title = loc("mainmenu/btnConvertExp")
    width = frameW
    pos = [roundPx(0.5 * (sw(100) - frameW)), objPx("1@centeredWndTopPosUnderLogo", { h = frameH })]
    onClose = close
    closeHotkey = $"^Esc | {JB.B}"
    content
    navRight = [mkNavContent(view)]
  })
}

return @() {
  watch = convertExpView
  size = FLEX
  children = convertExpView.get() == null ? null : [
    mkWindow(convertExpView.get())
    @() mkGamercardTop({ onBack = close })
    @() mkGamercardBottom()
  ]
}
