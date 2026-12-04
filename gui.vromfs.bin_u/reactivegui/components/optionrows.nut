



















from "%rGui/globals/ui_library.nut" import *
from "dagor.workcycle" import defer
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mulAlpha
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
import "%rGui/components/button.nut" as button
import "%rGui/components/switchBox.nut" as switchBox
import "%rGui/components/slider.nut" as slider
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/optionsBar.nut" as optionsBar
import "%rGui/components/editBox.nut" as editBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")

const ROW_ALPHA = 170
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let rowH = cssConst("optContainerHeight")
let rowPitch = rowH + blockInterval
let edgePad = cssConst("optContainerCellEdgePadding")
let sepMargin = cssConst("optCellSeparatorMargin")

let labelRightPad = sepMargin + px("1*@scrn_tgt/100.0")
let tablePad = cssConst("tablePad")
let comboH = cssConst("comboOptContainerHeight")
let bottomPanelH = cssConst("bottomMenuPanelHeight")
let iconSize = cssConst("cIco")
let lockIconSize = cssConst("sIco")
let miniIconSize = px("8@sf/@pf")
let sliderH = px("@sliderHeight + 2@sliderIncHeight")
let defValueTextW = px("32@sf/@pf")
let warningIconGap = px("6@sf/@pf")
let rowButtonH = rowH - 4 * dpPx
let controlX = dpPx + sepMargin
let controlW = @(cellW) cellW - tablePad - edgePad - sepMargin
let navAnchorPad = blockInterval
let disabledLabelColor = mulAlpha(cssColors.commonTextColor, 85)

let headerCells = @(title) [
  {
    rendObj = ROBJ_TEXT
    font = fontMedium
    color = cssColors.activeTextColor
    text = title
    vplace = ALIGN_CENTER
  }
  {
    size = [FLEX, 2 * dpPx]
    vplace = ALIGN_BOTTOM
    rendObj = ROBJ_SOLID
    color = cssColors.separatorBlockColor
  }
]

let rowLabel = @(text, color, ovr = {}) mkText(text, fontNormal, color, { vplace = ALIGN_CENTER }.__update(ovr))

let separator = @(alpha, height) @() {
  watch = alpha
  size = [dpPx, height]
  vplace = ALIGN_CENTER
  rendObj = ROBJ_SOLID
  color = mulAlpha(cssColors.separatorBlockColor, alpha.get())
}

let atX = @(x, comp) { pos = [x, 0], vplace = ALIGN_CENTER, children = comp }

function mkValueStep(p) {
  let { id, value, onChange } = p
  let lo = p?.min ?? 0
  let hi = p?.max ?? ((p?.items?.len() ?? 1) - 1)
  let stepV = p?.step ?? 1
  return function(dir) {
    let next = clamp((value.get() ?? lo) + dir * stepV, lo, hi)
    if (next == value.get())
      return
    p?.onNavStep()
    onChange(id, next)
  }
}

function valueNav(p) {
  let step = mkValueStep(p)
  let { navActive, isEnabled = null } = p
  let onStep = @(dir) (isEnabled?.get() ?? true) ? step(dir) : null
  let navHotkeys = [["Left | J:D.Left", @() onStep(-1)], ["Right | J:D.Right", @() onStep(1)]]
  return @() { watch = navActive, hotkeys = navActive.get() ? navHotkeys : null }
}

let sliderWidth = @(p) controlW(p.width) - (p?.valueText == null ? 0 : p.valueTextW)


function controlComps(p) {
  let { id, kind, value, onChange, alpha, width, isEnabled = null, highlight = null, items = [] } = p
  let w = controlW(width)
  let skipDirPadNav = true
  if (kind == "combobox")
    return [atX(controlX, comboBox({ id, options = items, alpha, highlight, isEnabled, skipDirPadNav,
      listBottomMargin = bottomPanelH, onHover = p?.onHover }, value, onChange, [w, comboH]))]
  if (kind == "switchbox")
    return [atX(controlX, switchBox({ id, textChecked = p?.textChecked, textUnchecked = p?.textUnchecked, alpha,
      isEnabled, skipDirPadNav }, value, onChange))]
  if (kind == "options_bar")
    return [
      { pos = [controlX, 0], children = optionsBar({ id, items, isEnabled, highlight, skipDirPadNav },
        value, onChange, [w, rowH], p?.onHover) }
      valueNav(p)
    ]
  if (kind == "editbox")
    return [atX(controlX, editBox({ id, maxLen = p?.maxLength, skipDirPadNav }, value, onChange, [w, comboH]))]
  if (kind == "slider") {
    let { valueText = null } = p
    let sliderW = sliderWidth(p)
    let sliderComp = atX(controlX, slider({ id, minVal = p.min, maxVal = p.max, step = p.step, alpha, isEnabled,
      skipDirPadNav }, value, onChange, [sliderW, sliderH]))
    let valueNavComp = valueNav(p)
    return valueText == null ? [sliderComp, valueNavComp] : [
      sliderComp
      atX(controlX + sliderW + blockInterval, @() {
        watch = [valueText, alpha]
        rendObj = ROBJ_TEXT
        font = fontNormal
        color = mulAlpha(cssColors.commonTextColor, alpha.get())
        text = valueText.get() ?? ""
      })
      valueNavComp
    ]
  }
  if (kind == "button")
    return [atX(controlX, button({ id, alpha, text = p.text, size = [SIZE_TO_CONTENT, rowButtonH], minWidth = w,
      margin = 0, isEnabled, skipDirPadNav, hotkey = p?.hotkey }, p.onClick))]
  return []
}

let hasFixedCursorAnchor = @[pure, nodiscard] (kind) kind != "options_bar"



const CONTROL_CURSOR_POS = 0.10


let controlAnchorX = @(kind, width) (kind == "slider") || (kind == "combobox")
  ? controlX + (controlW(width) * CONTROL_CURSOR_POS).tointeger()
  : controlX + navAnchorPad

function optionsBarValuePosX(p, items, value) {
  let count = max(items.len(), 1)
  return controlX + ((clamp(value ?? 0, 0, count - 1) + 0.5) * controlW(p.width) / count).tointeger()
}

function scrollToRow(offset, viewH, idx, pitch = rowPitch) {
  let top = idx * pitch
  let off = offset.get()
  let next = top < off ? top : top + pitch > off + viewH ? top + pitch - viewH : off
  if (next != off)
    offset.set(next)
}


let mkListXmb = @() XmbContainer({ wrap = false, isViewport = true })

let mkRowNav = @(anchorX, keepInView, h) {
  size = FLEX
  behavior = Behaviors.ProcessPointingInput
  xmbNode = XmbNode({ onFocus = keepInView })
  cursorNavAnchor = [anchorX, h / 2]
}

function mkOptionsBarRowNav(valueXPos, keepInView, cursorFollow, h) {
  let navBase = mkRowNav(0, keepInView, h) 
  let key = {}
  
  let moveCursorToValue = @() move_mouse_cursor(key, false)
  function onChangeValue(_) {
    if (!cursorFollow.isPending)
      return
    cursorFollow.isPending = false
    defer(moveCursorToValue)
  }
  let onAttach = @() valueXPos.subscribe(onChangeValue)
  let onDetach = @() valueXPos.unsubscribe(onChangeValue)
  return @() navBase.__merge({ watch = valueXPos, key, onAttach, onDetach, cursorNavAnchor = [valueXPos.get(), h / 2] })
}

let rowBox = @(tableW, isLit, isHeader, ovr) {
  size = [tableW, rowH]
  margin = [blockInterval, 0, 0, 0]
  rendObj = ROBJ_SOLID
  color = !isHeader && isLit ? cssColors.rowHoverBackgroundColor : 0
  behavior = isHeader ? null : Behaviors.Button
  eventPassThrough = true
}.__update(ovr)

let changedRow = freeze({
  size = FLEX
  margin = [blockInterval, 0]
  rendObj = ROBJ_SOLID
  color = cssColors.rowHoverBackgroundColor
})

let changedMarker = @() {
  size = miniIconSize
  margin = miniIconSize
  image = Picture($"ui/gameuiskin#controls_help_point.svg:{miniIconSize}:{miniIconSize}:K")
  rendObj = ROBJ_IMAGE
  color = cssColors.activeTextColor
}

function rowLabelBox(row, labelColor, width, isLabelLeft) {
  let warningIcon = !(row?.hasWarningIcon ?? false) ? null : { size = iconSize, margin = [0, warningIconGap, 0, 0],
    rendObj = ROBJ_IMAGE, image = Picture($"ui/gameuiskin#urgent_warning.svg:{iconSize}:{iconSize}:K") }
  return @() {
    watch = labelColor
    pos = [edgePad, 0]
    size = [width - edgePad - (isLabelLeft ? 0 : labelRightPad), FLEX]
    halign = isLabelLeft ? ALIGN_LEFT : ALIGN_RIGHT
    valign = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    clipChildren = true
    children = [warningIcon, rowLabel(row.label, labelColor.get())]
  }
}


function optionRow(ctx, row, tableW) {
  let { id, isHeader = false, control = null } = row
  let itemId = row?.itemId ?? id
  let item = ctx.itemW(itemId)
  let shownW = Computed(@() item.get()?.shown ?? true)
  let h = ctx?.rowH ?? rowH
  if (isHeader) {
    let header = rowBox(tableW, false, true, { size = [tableW, h], children = headerCells(row.label) })
    return @() { watch = shownW, children = shownW.get() ? header : null }
  }
  let { activeRowIdW } = ctx
  let sf = Watched(0)
  let navActive = Computed(@() (sf.get() & S_HOVER) != 0)
  let isActive = Computed(@() activeRowIdW.get() == id)
  let isLit = Computed(@() isActive.get() || navActive.get())
  let alpha = Computed(@() isActive.get() ? 255 : ROW_ALPHA)
  let isEnabled = Computed(@() (item.get()?.enabled ?? true) && !(item.get()?.isLocked ?? false))
  let labelColor = Computed(@() !isEnabled.get() ? disabledLabelColor
    : isLit.get() ? cssColors.hoverTextColor
    : cssColors.commonTextColor)
  let hasStateMarks = ctx?.hasStateMarks ?? false
  let leftW = ctx.leftW(tableW)
  let cellW = tableW - leftW
  let cellControlW = controlW(cellW)
  let customCell = control == null ? null : ctx?.mkCell?(row, cellControlW, alpha)
  let cursorFollow = { isPending = false }
  let controlP = (control == null || customCell != null) ? null : control.__merge({
    id = itemId
    value = Computed(@() item.get()?.value)
    valueText = (control?.hasValueText ?? false) ? Computed(@() item.get()?.valueText) : null
    valueTextW = ctx?.valueTextW ?? defValueTextW
    onChange = ctx.onChange
    alpha
    highlight = isActive
    isEnabled
    navActive
    width = min(cellW, ctx?.rightMaxW ?? cellW)
    text = Computed(@() control?.text ?? item.get()?.value)
    onClick = @() ctx.onButton(row)
    onHover = ctx?.onValueHover == null ? null : @(idx, _rect = null) ctx.onValueHover(row, idx)
    onNavStep = function() { cursorFollow.isPending = true }
  })
  
  let shape = Computed(@() { items = item.get()?.items ?? control?.items ?? const [], isLocked = item.get()?.isLocked ?? false })
  let sep = separator(alpha, roundPx(0.75 * h))
  let lockSign = !hasStateMarks ? null
    : {
        size = lockIconSize
        hplace = ALIGN_RIGHT
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#locked.svg:{lockIconSize}:{lockIconSize}:K")
        color = cssColors.commonTextColor
      }
  let controls = @() {
    watch = shape
    pos = [leftW, 0]
    size = [cellW, FLEX]
    children = [sep]
      .extend(customCell ?? (controlP == null ? [] : controlComps(controlP.__merge({ items = shape.get().items }))))
      .append(shape.get().isLocked ? lockSign : null)
  }
  let blockerSf = Watched(0)
  let blockerKey = $"{id}_disabled"
  let onBlockerState = withHint(blockerSf, blockerKey, @() item.get()?.disabledTooltip, S_HOVER)
  let onBlockerDetach = tooltipDetach(blockerSf, blockerKey, S_HOVER)
  let blocker = @() {
    watch = isEnabled
    key = blockerKey
    size = FLEX
    behavior = isEnabled.get() ? null : Behaviors.Button
    onElemState = onBlockerState
    onDetach = onBlockerDetach
  }
  let keepInView = @() ctx.keepInView(id)
  let nav = control == null
    ? null
    : hasFixedCursorAnchor(control.kind)
      ? mkRowNav(leftW + controlAnchorX(control.kind, controlP?.width ?? cellW), keepInView, h)
      : mkOptionsBarRowNav(Computed(@() leftW + optionsBarValuePosX(controlP, shape.get().items, item.get()?.value)),
        keepInView, cursorFollow, h)
  let hasRowChanged = !hasStateMarks ? null : Computed(@() item.get()?.hasChangedRow ?? false)
  let marker = hasRowChanged == null ? null
    : @() {
        watch = hasRowChanged
        size = const [pw(50), FLEX]
        children = hasRowChanged.get() ? changedRow : null
      }
  let labelBox = rowLabelBox(row, labelColor, leftW, ctx.isLabelLeft)

  let hint = row?.hint ?? ""
  let hintSf = Watched(0)
  let showHint = hint == "" ? null : withHint(hintSf, id, @() hint, S_HOVER)
  let hideHint = hint == "" ? null : tooltipDetach(hintSf, id, S_HOVER)
  let rowElem = @() rowBox(tableW, isLit.get(), false, {
    watch = isLit
    key = id
    size = [tableW, h]
    function onElemState(s) {
      let wasHover = navActive.get()
      sf.set(s)
      showHint?(s)
      if (!wasHover && (s & S_HOVER) != 0)
        ctx?.onHover?(row)
    }
    function onDetach() {
      hideHint?()
      hintSf.set(0)
      sf.set(0)
    }
    onClick = @() ctx?.onClick?(row)
    children = [
      marker
      labelBox
      controls
      blocker
      nav
    ]
  })
  return @() {
    watch = shownW
    children = shownW.get() ? rowElem : null
  }
}


const NAV_ROWS_AROUND_VIEW = 2

let mkRowsList = @(rowsW, ctx) function(innerW, offset, viewH) {
  let xmbNode = mkListXmb()
  let pitch = (ctx?.rowH ?? rowH) + blockInterval
  let rowCtx = ctx.__merge({ keepInView = @(rowId)
    scrollToRow(offset, viewH, rowsW.get().findindex(@(r) r.id == rowId) ?? 0, pitch) })
  let firstIdxW = Computed(@() max(0,
    (min(offset.get(), rowsW.get().len() * pitch - viewH) / pitch).tointeger() - NAV_ROWS_AROUND_VIEW))
  let builtCount = viewH / pitch + 2 + 2 * NAV_ROWS_AROUND_VIEW
  
  local builtFor = null
  local built = {}
  function getRow(row) {
    if (row.id not in built)
      built[row.id] <- optionRow(rowCtx, row, innerW)
    return built[row.id]
  }
  return function() {
    if (builtFor != rowsW.get()) {
      builtFor = rowsW.get()
      built = {}
    }
    let first = firstIdxW.get()
    return {
      watch = [rowsW, firstIdxW]
      size = [innerW, SIZE_TO_CONTENT]
      flow = FLOW_VERTICAL
      xmbNode
      children = [{ size = [innerW, first * pitch] }]
        .extend(rowsW.get().slice(first, first + builtCount).map(getRow)) 
    }
  }
}

return freeze({
  ROW_ALPHA
  rowH
  rowButtonH
  rowPitch
  edgePad
  controlX
  controlW
  headerCells
  rowLabel
  separator
  valueNav
  scrollToRow
  mkListXmb
  rowBox
  changedMarker
  optionRow
  mkRowsList
})
