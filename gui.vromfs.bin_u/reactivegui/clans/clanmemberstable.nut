







from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/leaderboard/lbTable.nut" import mkHintCell, mkRowStates, mkTableRow, textY, psnTextOvr
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/components/psnIconEmbed.nut" import mkPsnIconEmbed
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/teamColors.nut" as teamColors
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt

let font = fontsState.get("normal")
let rowH = cssConst("leaderboardTrHeight")
let headerH = cssConst("leaderboardHeaderHeight")
let topPad = cssConst("blockInterval")
let statusSize = cssConst("sIco")
let cellPad = px("0.005@scrn_tgt")
let numberW = px("0.1@sf")

let iconW = px("0.06@sf")

let mkCellText = @(text, color, boxH, align) mkText(text, font, color,
  { pos = [0, textY(boxH)], hplace = align == "left" ? ALIGN_LEFT : ALIGN_CENTER })


function getColumnWidths(tableW, header, rows) {
  let numberColW = rows.reduce(@(w, row) max(w, calc_str_box(row.posText, { font })[0] + 2 * cellPad), numberW)
  let freeCount = header.filter(@(h) !h.isIcon).len()
  let fixedW = numberColW + iconW * (header.len() - freeCount)
  let freeW = freeCount == 0 ? 0 : (tableW - fixedW) / freeCount
  let widths = [numberColW].extend(header.map(@(h) h.isIcon ? iconW : freeW))
  
  widths[widths.len() - 1] += tableW - widths.reduce(@(a, b) a + b, 0)
  return widths
}

function mkHeaderRow(header, widths, onAction) {
  let numberCell = { size = [widths[0], FLEX], padding = [0, cellPad],
    children = mkCellText(loc("clan/number"), cssColors.commonTextColor, headerH, "center") }
  return {
    size = [FLEX, headerH]
    rendObj = ROBJ_SOLID
    color = cssColors.separatorBlockColor
    flow = FLOW_HORIZONTAL
    children = [numberCell].extend(header.map(@(h, i) mkHintCell($"clanMembersHeader_{h.id}", h.tooltip).__merge({
      size = [widths[i + 1], FLEX]
      padding = [0, cellPad]
      eventPassThrough = false
      skipDirPadNav = false
      onClick = @() onAction("sort", { id = h.id })
      children = h.text == "" ? null
        : mkCellText(h.text, h.active ? cssColors.lbActiveColumnColor : cssColors.commonTextColor, headerH, h.align)
    })))
  }
}

function mkClanMembersTable(p) {
  let { viewW, selectedW, onAction, size, scrollOffsY = null } = p
  let psnEmbed = mkPsnIconEmbed(font)
  let focusFrame = mkFocusFrame()
  
  let getRowState = mkRowStates()

  function mkCell(idx, cellIdx, width, tooltip, children) {
    let key = $"clanMember_{idx}_{cellIdx}"
    return ((tooltip ?? "") == "" ? { key } : mkHintCell(key, tooltip)).__merge({ size = [width, FLEX],
      padding = [0, cellPad], children })
  }

  function mkStatusIcon(status) {
    if (status == null)
      return null
    return { size = statusSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
      image = mkIconPicture(status.image, statusSize), color = status.color == "" ? 0 : cssColorToInt(status.color) }
  }

  function mkRow(idx, row, header, widths) {
    let textColor = row.isMainPlayer ? teamColors.get().hudColorHero : cssColors.activeTextColor
    let cells = [mkCell(idx, 0, widths[0], null, mkCellText(row.posText, textColor, rowH, "center"))]
    foreach (i, cell in row.cells) {
      let isIcon = header[i].isIcon
      let content = isIcon ? mkStatusIcon(row?.status)
        : mkCellText(cell.text, textColor, rowH, cell.align).__update(psnTextOvr(cell.text, psnEmbed))
      cells.append(mkCell(idx, i + 1, widths[i + 1], isIcon ? row?.status?.tooltip : cell.tooltip, content))
    }
    return mkTableRow({ key = $"clanMemberRow{idx}", idx, isEven = idx % 2 != 0, stateW = getRowState(idx), selectedW,
      focusFrame,
      content = { size = FLEX, flow = FLOW_HORIZONTAL, children = cells },
      onClick = @(evt) onAction(evt.button == 1 ? "menu" : "select", { idx }),
      onDblClick = @() onAction("userCard", { idx }),
      onConsoleHover = @(isHover) onAction("hover", { idx, isHover }) })
  }

  let contentHeight = Computed(@() topPad + headerH + (viewW.get()?.rows.len() ?? 0) * rowH)
  return scrollBox({ size, contentHeight, scrollOffsY }, @(innerW, _offset, _viewH) function() {
    let { header = [], rows = [] } = viewW.get() ?? {}
    let widths = getColumnWidths(innerW, header, rows)
    return {
      watch = [viewW, teamColors]
      size = [innerW, SIZE_TO_CONTENT]
      padding = [topPad, 0, 0, 0]
      flow = FLOW_VERTICAL
      children = [mkHeaderRow(header, widths, onAction)].extend(rows.map(@(row, idx) mkRow(idx, row, header, widths)))
    }
  })
}

return freeze({ mkClanMembersTable })
