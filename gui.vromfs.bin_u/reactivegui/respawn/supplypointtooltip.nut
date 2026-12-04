

import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/fontsState.nut" as fontsState
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/components/text.nut" import mkText, textArea

const TOOLTIP_KEY = "supplyPointTooltip"

let font = fontsState.get("small")
let headerFont = fontsState.get("tiny")
let columnGap = px("16@sf/@pf")
let dotSize = px("6@sf/@pf")
let dotGap = px("5@sf/@pf")
let separatorGap = px("4@sf/@pf")
let cellPadH = px("8@sf/@pf")
let cellPadV = px("3@sf/@pf")
let minWrapW = px("0.25@sf")
let borderW = cssConst("dp")
let lineColor = cssColors.frameDarkMenuBorderColor

let mkLine = @(left, leftColor, right = null, rightColor = 0, hasDot = false)
  { left, leftColor, right, rightColor, hasDot, wrap = null }
let mkWrapLine = @(text, color) { wrap = text, leftColor = color }
let mkValue = @(text, color) { text, color }

let mkColumn = @(header, values) { header, values }

let mkTableLine = @(columns) { table = columns.filter(@(c) c != null), wrap = null }

let textW = @(text) calc_str_box(text, { font })[0]
let getLineH = @(lineFont) calc_str_box("A", { font = lineFont })[1]

let getColumnW = @(column) 2 * cellPadH
  + column.values.reduce(@(w, v) max(w, textW(v.text)), calc_str_box(column.header, { font = headerFont })[0])

function getLineW(line) {
  let { table = null } = line
  if (table != null)
    return table.len() * table.reduce(@(w, c) max(w, getColumnW(c)), 0)
  let { left, right, hasDot } = line
  return textW(left) + (right == null ? 0 : columnGap + (hasDot ? dotSize + dotGap : 0) + textW(right))
}

function mkDepotValues(depot) {
  let { isBase = false, name = "", points = 0, maxPoints = 0, perMinute = null } = depot
  if (isBase)
    return [mkValue(loc("supply/map/mainBase"), cssColors.activeTextColor),
      mkValue(loc("supply/map/depotNoLimit"), cssColors.commonTextColor)]
  let values = [mkValue(name, cssColors.activeTextColor),
    mkValue(loc("supply/map/depotStock", { points, max = maxPoints }), cssColors.commonTextColor)]
  if (perMinute != null)
    values.append(mkValue(loc("supply/map/perMinute", { count = perMinute }), cssColors.goodTextColor))
  return values
}

function mkLines(data) {
  let { mobileSpawn = null } = data
  if (mobileSpawn != null) {
    let { spawnsLeft, limit, reasonLocId } = mobileSpawn
    let lines = [mkLine(loc("supply/map/mobileSpawnsLeft", { count = spawnsLeft, limit }), cssColors.activeTextColor)]
    if (reasonLocId != null)
      lines.append(mkWrapLine(loc(reasonLocId), cssColors.commonTextColor))
    return [lines]
  }

  let { isBase, zoneName = "", hasBaseLink = null, stock = null, respawn = null, showDeliveryReward = false,
    attackedZoneNames = [] } = data
  let mkUnderAttackText = @(zone) loc("supply/map/underAttack", { zone })
  let isUnderAttack = !isBase && attackedZoneNames.contains(zoneName)
  let title = isBase ? loc("supply/map/mainBase")
    : isUnderAttack ? mkUnderAttackText(zoneName)
    : zoneName
  let titleColor = isUnderAttack ? cssColors.badTextColor : cssColors.activeTextColor
  let titleLines = []
  if (hasBaseLink == null)
    titleLines.append(mkLine(title, titleColor))
  else {
    let linkColor = hasBaseLink ? cssColors.goodTextColor : cssColors.warningTextColor
    titleLines.append(mkLine(title, titleColor,
      loc(hasBaseLink ? "supply/map/hqLink" : "supply/map/hqLinkLost"), linkColor, true))
  }
  foreach (name in attackedZoneNames)
    if (name != zoneName)
      titleLines.append(mkLine(mkUnderAttackText(name), cssColors.badTextColor))
  let blocks = [titleLines]
  if (stock != null) {
    let { points, maxPoints, perMinute } = stock
    blocks.append([mkLine(loc("supply/map/stock", { points, max = maxPoints }), cssColors.commonTextColor,
      perMinute == null ? null : loc("supply/map/perMinute", { count = perMinute }), cssColors.goodTextColor)])
  }
  if (respawn != null) {
    let { cost, reasonLocId, isFree = false, depot = null } = respawn
    let lines = [mkLine(loc(reasonLocId == null ? "supply/map/respawnAvailable" : "supply/map/respawnUnavailable"),
      cssColors.activeTextColor)]
    let costText = isFree ? loc("supply/map/spawnFree")
      : cost > 0 ? $"{cost}"
      : null
    if (costText != null || depot != null)
      lines.append(mkTableLine([
        costText == null ? null : mkColumn(loc("supply/map/spawnCost"), [mkValue(costText, cssColors.activeTextColor)])
        depot == null ? null : mkColumn(loc("supply/map/activeDepot"), mkDepotValues(depot))
      ]))
    if (reasonLocId != null)
      lines.append(mkWrapLine(loc(reasonLocId), cssColors.commonTextColor))
    blocks.append(lines)
  }
  if (showDeliveryReward)
    blocks.append([mkWrapLine(loc("supply/map/deliveryReward"), cssColors.commonTextColor)])
  return blocks
}

let mkDot = @(color) {
  size = dotSize
  margin = [0, dotGap, 0, 0]
  rendObj = ROBJ_BOX
  fillColor = color
  borderRadius = dotSize / 2
}

let mkSeparator = @(width) {
  size = [width, borderW]
  margin = [separatorGap, 0]
  rendObj = ROBJ_SOLID
  color = lineColor
}


let mkTableCell = @(width, height, hasRightBorder, children) {
  size = [width, height]
  rendObj = ROBJ_BOX
  borderColor = lineColor
  borderWidth = hasRightBorder ? [0, borderW, 0, 0] : 0
  flow = FLOW_VERTICAL
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children
}


function mkTableComp(columns, width) {
  let count = columns.len()
  let cellW = width / count
  let headerH = getLineH(headerFont) + 2 * cellPadV
  let valuesH = columns.reduce(@(n, c) max(n, c.values.len()), 0) * getLineH(font) + 2 * cellPadV
  let mkRow = @(cells) { size = [width, SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = cells }
  return {
    size = [width, SIZE_TO_CONTENT]
    margin = [separatorGap, 0]
    rendObj = ROBJ_BOX
    borderColor = lineColor
    borderWidth = [borderW, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      mkRow(columns.map(@(c, i) mkTableCell(cellW, headerH, i < count - 1,
        mkText(c.header, headerFont, cssColors.commonTextColor))))
      { size = [width, borderW], rendObj = ROBJ_SOLID, color = lineColor }
      mkRow(columns.map(@(c, i) mkTableCell(cellW, valuesH, i < count - 1,
        c.values.map(@(v) mkText(v.text, font, v.color)))))
    ]
  }
}

function mkLineComp(line, width) {
  let { table = null } = line
  if (table != null)
    return mkTableComp(table, width)
  if (line.wrap != null)
    return { size = [width, SIZE_TO_CONTENT], children = textArea(line.wrap, font, line.leftColor) }
  let { left, leftColor, right, rightColor, hasDot } = line
  let hasRightDot = hasDot && right != null
  return {
    size = [width, SIZE_TO_CONTENT]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      mkText(left, font, leftColor)
      right == null ? null : { size = [FLEX, 0] }
      hasRightDot ? mkDot(rightColor) : null
      right == null ? null : mkText(right, font, rightColor)
    ]
  }
}

function mkContent(data) {
  let blocks = mkLines(data)
  local width = 0
  local hasWrap = false
  foreach (lines in blocks)
    foreach (line in lines)
      if (line.wrap != null)
        hasWrap = true
      else
        width = max(width, getLineW(line))
  if (hasWrap)
    width = max(width, minWrapW)

  let children = []
  foreach (i, lines in blocks) {
    if (i > 0)
      children.append(mkSeparator(width))
    foreach (line in lines)
      children.append(mkLineComp(line, width))
  }
  return { flow = FLOW_VERTICAL, children }
}

function showSupplyPointTooltip(data) {
  if (data == null)
    hideTooltip(TOOLTIP_KEY)
  else
    showTooltip({ key = TOOLTIP_KEY, content = mkContent(data) })
}

return freeze({ showSupplyPointTooltip })
