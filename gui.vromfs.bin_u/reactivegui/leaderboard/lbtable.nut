







from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/user/nickTools.nut" import PSN_ICON
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/teamColors.nut" as teamColors
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let dpPx = cssConst("dp")
let rowH = cssConst("leaderboardTrHeight")
let headerH = cssConst("leaderboardHeaderHeight")
let headerIcoSize = cssConst("leaderboardHeaderIcoSize")
let dotsH = px("0.7@leaderboardTrHeight")
let cellPad = px("0.005@scrn_tgt")
let placeW = px("0.1@sf")
let nameW = px("0.12@sf")
let arrowSize = cssConst("cIco")
let waitIconH = cssConst("waitIconWidth")
let textH = calc_str_box("A", { font })[1]
let trendTints = freeze({ [1] = 0x00031803, [-1] = 0x00190705 })


let textY = @(boxH) roundPx((boxH - textH - 2) / 2.0) + 1

let mkCellText = @(text, color, boxH, ovr = {}) mkText(text, font, color,
  { pos = [0, textY(boxH)], hplace = ALIGN_CENTER }.__update(ovr))

let cellTextW = @(text) calc_str_box(text, { font })[0] + 2 * cellPad


let psnTextOvr = @(text, embed) text.indexof(PSN_ICON) == null ? {}
  : { rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, text = psnIconToEmbed(text), embed }


function getColumnWidths(tableW, catCount, isClanLb, rows) {
  let freeCount = catCount + (isClanLb ? 1 : 0)
  let placeColW = rows.reduce(@(w, row) max(w, cellTextW(row.posText)), placeW)
  let fixedW = isClanLb ? [placeColW] : [placeColW, rows.reduce(@(w, row) max(w, cellTextW(row.name)), nameW)]
  let freeW = freeCount == 0 ? 0 : (tableW - fixedW.reduce(@(a, b) a + b, 0)) / freeCount
  return fixedW.extend(array(freeCount, freeW))
}

let mkCategoryIcon = @(image, isActive) { size = headerIcoSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
  rendObj = ROBJ_IMAGE, image = mkIconPicture(image, headerIcoSize), keepAspect = true,
  color = isActive ? cssColors.activeTextColor : cssColors.imageNotSelectedColor }


let mkHintCell = @(key, text) { key, behavior = Behaviors.Button, eventPassThrough = true, skipDirPadNav = true,
  onHover = withHoverTooltip(key, @() { content = text }), onDetach = @() hideTooltip(key) }

function mkHeaderRow(header, widths, isClanLb, onCategory) {
  let titles = [loc("multiplayer/place"), loc(isClanLb ? "clan/clan_name" : "multiplayer/name")]
  return {
    size = [FLEX, headerH]
    rendObj = ROBJ_SOLID
    color = cssColors.separatorBlockColor
    flow = FLOW_HORIZONTAL
    children = titles.map(@(text, i) { size = [widths[i], FLEX], padding = [0, cellPad],
        children = mkCellText(text, cssColors.commonTextColor, headerH,
          { size = FLEX_H, halign = ALIGN_CENTER, textOverflow = TOVERFLOW_ELLIPSIS }) })
      .extend(header.map(@(h, i) mkHintCell($"lbHeader_{h.id}", h.tooltip).__merge({
        size = [widths[i + 2], FLEX]
        padding = [0, cellPad]
        eventPassThrough = false
        skipDirPadNav = false
        onClick = @() onCategory(h.id)
        children = mkCategoryIcon(h.image, h.active)
      })))
  }
}

function mkRowCells(idx, row, widths, boxH, textColor, pics) {
  let tint = trendTints?[row.trend] ?? 0
  let trendHint = row.trend == 0 ? {}
    : mkHintCell($"lbTrend{idx}", loc(row.trend > 0 ? "leaderboard/bePromoted/tooltip" : "leaderboard/beDemoted/tooltip"))
  let place = trendHint.__merge({
    size = [widths[0], FLEX]
    padding = [0, cellPad]
    rendObj = ROBJ_SOLID
    color = tint
    children = [
      mkCellText(row.posText, textColor, boxH)
      row.trend == 0 ? null
        : { size = arrowSize, hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = pics.arrow,
            color = row.trend > 0 ? cssColors.goodTextColor : cssColors.badTextColor,
            transform = { rotate = row.trend > 0 ? 0 : 180 } }
    ]
  })
  let name = {
    size = [widths[1], FLEX]
    padding = [0, cellPad]
    rendObj = ROBJ_SOLID
    color = tint
    children = mkCellText(row.name, textColor, boxH, { hplace = ALIGN_LEFT }.__update(psnTextOvr(row.name, pics.psnEmbed)))
  }
  return [place, name].extend(row.cells.map(@(cell, i) (cell?.tooltip == null ? {}
    : mkHintCell($"lbCell{idx}_{cell.id}", cell.tooltip)).__merge({
      size = [widths[i + 2], FLEX]
      padding = [0, cellPad]
      rendObj = ROBJ_SOLID
      color = tint
      children = mkCellText(cell.text, cell.active ? cssColors.lbActiveColumnColor : textColor, boxH)
    })))
}


function mkRowStates() {
  let states = {}
  return function(idx) {
    if (idx not in states)
      states[idx] <- Watched(0)
    return states[idx]
  }
}



function mkTableRow(p) {
  let { key, idx, isEven, stateW, selectedW, content, focusFrame, onClick, onDblClick, onConsoleHover } = p
  
  function onElemState(s) {
    if (s == stateW.get())
      return
    let isHoverChange = ((s ^ stateW.get()) & S_HOVER) != 0
    stateW.set(s)
    if (isHoverChange && showConsoleButtons.get())
      onConsoleHover((s & S_HOVER) != 0)
  }
  return function() {
    let isConsole = showConsoleButtons.get()
    let isSelected = !isConsole && selectedW.get() == idx
    let isHover = (stateW.get() & S_HOVER) != 0
    return {
      watch = [stateW, selectedW, showConsoleButtons]
      key
      size = [FLEX, rowH]
      rendObj = ROBJ_BOX
      fillColor = isSelected ? cssColors.rowFocusBackgroundColor
        : isHover ? cssColors.rowHoverBackgroundColor
        : isEven ? cssColors.evenTrColor
        : 0
      borderWidth = isSelected ? [0, 0, dpPx, 0] : 0
      borderColor = cssColors.rowFocusForegroundColor
      behavior = Behaviors.Button
      onElemState
      onDetach = @() stateW.set(0)
      onClick
      onDoubleClick = onDblClick
      children = [content, isConsole && isHover ? focusFrame : null]
    }
  }
}

function mkLbTable(p) {
  let { viewW, selectedW, onSelect, onDblClick, onRClick, onCategory, size, isClanLb = false, scrollOffsY = null,
    onHover = null } = p
  let getRowState = mkRowStates()
  let focusFrame = mkFocusFrame()
  let pics = { arrow = mkIconPicture("#ui/gameuiskin#spinnerListBox_arrow_up.svg", arrowSize),
    psnEmbed = mkPsnIconEmbed(font) }

  let mkRow = @(idx, row, isEven, widths) mkTableRow({ key = $"lbRow{idx}", idx, isEven, stateW = getRowState(idx),
    selectedW, focusFrame, content = @() { watch = teamColors, size = FLEX, flow = FLOW_HORIZONTAL, children = mkRowCells(idx, row,
      widths, rowH, row.isMainPlayer ? teamColors.get().hudColorHero : cssColors.activeTextColor, pics) },
    onClick = @(evt) evt.button == 1 ? onRClick(idx) : onSelect(idx), onDblClick = @() onDblClick(idx),
    
    onConsoleHover = @(isHover) onHover != null ? onHover(idx, isHover)
      : isHover ? onSelect(idx) : selectedW.get() == idx ? onSelect(null) : null })

  let mkFiller = @(isEven) { size = [FLEX, rowH], rendObj = ROBJ_SOLID, color = isEven ? cssColors.evenTrColor : 0 }
  let dotsRow = { size = [FLEX, dotsH], children = { size = [placeW, FLEX],
    children = mkCellText("...", cssColors.commonTextColor, dotsH) } }
  let spinner = { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, children = mkSpinner({ height = waitIconH }) }
  let noDataText = mkCellText(loc("mainmenu/no_leaderboards"), cssColors.activeTextColor, size[1],
    { size = FLEX_H, halign = ALIGN_CENTER })
  let contentHeight = Computed(function() {
    let { hasTable = false, rowsInPage = 0, selfRow = null } = viewW.get()
    return !hasTable ? 0 : headerH + rowsInPage * rowH + (selfRow == null ? 0 : dotsH + rowH)
  })

  let table = scrollBox({ size, contentHeight, scrollOffsY }, @(innerW, _offset, _viewH) function() {
    let { header = [], rows = [], selfRow = null, rowsInPage = 0 } = viewW.get()
    let widths = getColumnWidths(innerW, header.len(), isClanLb, selfRow == null ? rows : (clone rows).append(selfRow))
    let children = [mkHeaderRow(header, widths, isClanLb, onCategory)]
    for (local idx = 0; idx < rowsInPage; idx++)
      children.append(idx < rows.len() ? mkRow(idx, rows[idx], idx % 2 == 0, widths) : mkFiller(idx % 2 == 0))
    if (selfRow != null)
      children.append(dotsRow, mkRow(-1, selfRow, (rowsInPage + 1) % 2 == 0, widths))
    return { watch = viewW, size = [innerW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children }
  })

  return function() {
    let { hasHeader = false, hasTable = false } = viewW.get()
    return {
      watch = viewW
      size
      children = hasTable ? table
        : hasHeader ? noDataText
        : spinner
    }
  }
}

return freeze({ mkLbTable, mkHintCell, mkRowStates, mkTableRow, textY, psnTextOvr })
