from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import fitTextArea, mkIconPicture
from "%sqstd/platform.nut" import isPC
import "%rGui/components/rewardSources.nut" as mkRewardSources
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let normalFont = fontsState.get("normal")
let smallFont = fontsState.get("small")
let compactHeaderWidth = px("150@sf/@pf")
let inset = 2 * cssConst("blockInterval")
let separatorW = cssConst("dp")
let iconSize = cssConst("sIco")
let label = @(value, color = cssColors.commonTextColor) fitTextArea(value.tostring(), normalFont, color)

function rewardCell(cell, mkLabel) {
  if (cell?.hasFormula)
    return { hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, children = mkRewardSources(cell, mkLabel, const [0.5, 1]) }
  let children = []
  if ((cell?.text ?? "") != "")
    children.append(mkLabel(cell.text, cssColors.activeTextColor))
  if (cell?.image != null) {
    let size = cell.image?.size == null ? [iconSize, iconSize] : cell.image.size.split(",").map(@(s) px(s.strip()))
    children.append({ size, margin = [0, 0, 0, px("1@sf/@pf")], rendObj = ROBJ_IMAGE,
      image = mkIconPicture(cell.image.src, size[0], size[1]) })
  }
  return { flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children,
    hplace = (cell?.isAlignCenter || cell?.cellType == "tdCenter") ? ALIGN_CENTER
      : cell?.cellType == "tdRight" ? ALIGN_RIGHT : ALIGN_LEFT }
}

function buildTable(view, rowCount, compact = false) {
  let mkLabel = compact ? @(value, color = cssColors.commonTextColor) fitTextArea(value.tostring(), smallFont, color)
    : label
  let columnPad = compact ? 0 : inset
  let header = view.columns.map(@(col) compact
    ? fitTextArea(loc(col.titleLocId), smallFont, cssColors.commonTextColor, { maxWidth = compactHeaderWidth })
    : label(loc(col.titleLocId)))
  let headerWidths = header.map(@(cell) calc_comp_size(cell)[0])
  let widths = clone headerWidths
  let rows = [header]
  foreach (row in view.rows.slice(0, rowCount))
    rows.append(row.cells.map(function(entry, i) {
      let cell = rewardCell(entry.cell, mkLabel)
      widths[i] = max(widths[i], calc_comp_size(cell)[0])
      return cell
    }))
  foreach (i, cell in header)
    cell.pos <- [(widths[i] - headerWidths[i] + 1).tointeger() / 2, 0]
  return {
    flow = FLOW_VERTICAL
    children = rows.map(@(cells, rowIdx) {
      flow = FLOW_HORIZONTAL
      rendObj = ROBJ_SOLID
      color = rowIdx > 0 && view.rows[rowIdx-1].isEven ? cssColors.evenTrColor : 0
      children = cells.map(@(cell, i) {
        size = [widths[i] + 2 * columnPad, SIZE_TO_CONTENT]
        padding = [0, columnPad]
        valign = ALIGN_CENTER
        children = [cell, i == 0 ? null : { size = [separatorW, ph(100)], pos = [-columnPad-separatorW, 0],
          rendObj = ROBJ_SOLID, color = cssColors.frameDarkMenuBorderColor }]
      })
    })
  }
}

function mkUserLogRewardTooltip(view) {
  local table = buildTable(view, view.rows.len())
  let [width, initialHeight] = calc_comp_size(table)
  let compact = (view?.canMinimize ?? false) && width >= sw(95)
  if (compact)
    table = buildTable(view, view.rows.len(), true)
  let height = compact ? calc_comp_size(table)[1] : initialHeight
  let maxH = cssConst("rh")
  if (height <= maxH)
    return table
  let count = max(0, (view.rows.len() * maxH / height).tointeger() - 3)
  let footer = @(text) { padding = [0, 0, 0, inset], children = label(text) }
  return { flow = FLOW_VERTICAL, children = [buildTable(view, count, compact), footer("..."),
    (view?.allowToCopy ?? isPC) ? footer(loc("userlog/copyToClipboardFullInfo")) : null] }
}

return mkUserLogRewardTooltip
