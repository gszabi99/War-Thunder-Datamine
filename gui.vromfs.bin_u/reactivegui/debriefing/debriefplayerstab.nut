from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/scrollbarBase.nut" import makeVertScroll
from "%rGui/components/scrollbar.nut" import styling as scrollbarStyle
from "%rGui/components/tooltip.nut" import hideTooltip, isPadLastUsed, mkHoldCard, withHoverTooltip
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "daRg" import get_mouse_cursor_pos
from "%rGui/mpStatistics/mpStatTableVisuals.nut" import cellPad, cellSize, dpPx, headerMinH, mkCellContent,
  mkHeaderCell, mkTeamInfo, rowH
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/teamColors.nut" as teamColors

let barW = cssConst("scrollBarSize")
let barGap = cssConst("contAreaScrlOffset")
let leftInset = -px("-@tablePad")
let headerIconSize = cssConst("mIco")
let headerGap = px("0.0025@scrn_tgt")
let tabPadding = px("0.5@debrPad")
let empty = freeze([])
let rowKey = @(slot, row) $"debriefPlayersRow{slot}_{row}"
let cellKey = @(row, id) $"{row}_{id}"

function getRect(key) {
  let box = gui_scene.getCompAABBbyKey(key)
  if (box == null || box.l == box.r || box.t == box.b)
    return null
  let { l, t, r, b } = box
  return { l = min(l, r), t = min(t, b), r = max(l, r), b = max(t, b) }
}

let getDebriefPlayerRect = @(slot, row) getRect(rowKey(slot, row))
let inOrder = @(values, invert) invert ? (clone values).reverse() : values

let barStyle = @(shown) {
  _width = barW - barGap
  rendObj = shown ? ROBJ_SOLID : null
  color = cssColors.scrollbarBgColor
}

function fitColumns(columns, order, width) {
  if (width <= 0 || order.len() == 0)
    return columns
  local space = width
  local weight = 0
  foreach (col in columns)
    if (col.width != null)
      space -= col.width
    else
      weight += col.weight
  let result = clone columns
  foreach (idx in order) {
    let col = columns[idx]
    if (col.width != null || col.weight <= 0)
      continue
    let w = max(0, (space * col.weight / weight).tointeger())
    result[idx] = col.__merge({ width = w })
    space -= w
    weight -= col.weight
  }
  return result
}

function mkDebriefHeaderCell(col, key) {
  let header = mkHeaderCell(col, key)
  if (col.icon != "")
    header.children = {
      size = headerIconSize
      hplace = ALIGN_CENTER
      pos = [0.5, (headerMinH - rowH) * 0.5 + 0.5]
      children = header.children.__update({
        pos = [0.5, 0.5], fontFx = FFT_SHADOW, fontFxFactor = min(64, 24 * dpPx), fontFxColor = 0x80000000,
        fontFxOffsX = 0, fontFxOffsY = 0
      })
    }
  return header.__update({ onDetach = @() hideTooltip(key) })
}

function mkCell(col, cell, invert, key, colors, onTooltip) {
  let { tooltipId = null } = cell
  let tooltip = cell?.squadIcon?.tooltip ?? cell?.tooltip ?? ""
  let onHover = tooltipId != null ? @(on) onTooltip(col.id, tooltipId, on)
    : tooltip != "" ? withHoverTooltip(key, @() { content = tooltip }) : null
  let content = mkCellContent(col.id, cell, invert, key, colors)
  if (content?.rendObj == ROBJ_TEXTAREA) {
    content.__update({ size = FLEX_H, vplace = ALIGN_CENTER, pos = [0, 0.5] })
    if (content.halign == ALIGN_RIGHT && content.embed != null)
      content.__update({ size = SIZE_TO_CONTENT, maxWidth = pw(100), hplace = ALIGN_RIGHT, halign = ALIGN_LEFT })
  }
  return {
    key
    size = cellSize(col)
    behavior = onHover == null ? null : Behaviors.Button
    skipDirPadNav = true
    eventPassThrough = true
    onHover
    onDetach = onHover == null ? null
      : tooltipId != null ? @() onTooltip(col.id, tooltipId, false) : @() hideTooltip(key)
    children = content
  }
}

function mkTeam(slot, playersW, selectedW, onAction, openTooltip, closeTooltip) {
  let isLeft = slot == 0
  let teamW = Computed(@() playersW.get()?.teams?[slot])
  let invertW = Computed(@() teamW.get()?.invert ?? false)
  let widthW = Watched(0)
  let columnsW = Computed(@() inOrder(fitColumns(teamW.get()?.columns ?? empty,
    teamW.get()?.widthOrder ?? empty, widthW.get()), invertW.get()))
  let rowCountW = Computed(@() teamW.get()?.rows.len() ?? 0)
  let rowIndexes = Computed(@() array(rowCountW.get()).map(@(_, idx) idx))
  let scrollHandler = ScrollHandler()

  function mkRow(row) {
    let key = rowKey(slot, row)
    let cellsW = Computed(@() teamW.get()?.rows?[row])
    let selected = Computed(@() selectedW.get()?.slot == slot && selectedW.get()?.row == row)

    let stateFlags = Watched(0)
    let isLive = @() (teamW.get()?.isVisible ?? false) && cellsW.get() != null

    function findCellAt(x, y) {
      if (x == null || !isLive())
        return null
      let columns = columnsW.get()
      foreach (idx, col in columns) {
        let rect = getRect(cellKey(key, col.id))
        if (rect != null && x >= rect.l && x < rect.r && (y == null || (y >= rect.t && y < rect.b))) {
          let tooltipId = inOrder(cellsW.get(), invertW.get())?[idx]?.tooltipId
          return { id = col.id, tooltipId, rect }
        }
      }
      return null
    }

    function hover(columnId, tooltipId, on) {
      let hoverKey = cellKey(key, columnId)
      if (!on) {
        closeTooltip(hoverKey, tooltipId)
        return
      }
      if (!isLive() || (showConsoleButtons.get() && isPadLastUsed()))
        return
      let rect = getRect(hoverKey)
      if (rect != null)
        openTooltip({ key = hoverKey, slot, row, columnId, tooltipId, rect, isHold = false })
    }

    function getPointedCell() {
      let { x, y } = get_mouse_cursor_pos()
      return findCellAt(x, y)
    }

    let holdCard = mkHoldCard(key, function(on) {
      if (!on) {
        closeTooltip(key)
        return false
      }
      let cell = getPointedCell()
      if (cell?.tooltipId == null)
        return false
      return openTooltip({ key, slot, row, columnId = cell.id, tooltipId = cell.tooltipId, rect = cell.rect,
        isHold = true })
    }, @() getPointedCell()?.tooltipId != null)

    function click(event) {
      if (holdCard.isClickOfHold() || !isLive())
        return
      if ((event?.button ?? 0) != 1) {
        onAction({ action = "select", slot, row })
        return
      }
      let rect = getDebriefPlayerRect(slot, row)
      let cell = findCellAt(event?.screenX, event?.screenY)
      if (rect != null)
        onAction({ action = "context", slot, row, rect, columnId = cell?.id,
          cellRect = cell?.rect, tooltipId = cell?.tooltipId })
    }

    let content = function() {
      let invert = invertW.get()
      let cells = inOrder(cellsW.get() ?? empty, invert)
      let colors = teamColors.get()
      return {
        watch = [invertW, cellsW, columnsW, teamColors]
        size = FLEX
        flow = FLOW_HORIZONTAL
        children = columnsW.get().map(@(col, idx) mkCell(col, cells?[idx] ?? {}, invert, cellKey(key, col.id), colors, hover))
      }
    }

    return @() {
      watch = [stateFlags, selected]
      key
      size = [FLEX, rowH]
      rendObj = ROBJ_BOX
      fillColor = (stateFlags.get() & S_HOVER) != 0 ? cssColors.rowHoverBackgroundColor
        : selected.get() ? cssColors.rowFocusBackgroundColor
        : row % 2 == 0 ? cssColors.evenTrColor : 0
      borderWidth = selected.get() ? [0, 0, dpPx, 0] : 0
      borderColor = cssColors.rowFocusForegroundColor
      behavior = Behaviors.Button
      function onElemState(sf) {
        stateFlags.set(sf)
        holdCard.onElemState(sf)
      }
      function onDetach() {
        holdCard.onDetach()
        stateFlags.set(0)
      }
      onClick = click
      onDoubleClick = @() isLive() ? onAction({ action = "card", slot, row }) : null
      children = content
    }
  }

  function revealSelected(selection) {
    let view = scrollHandler.elem
    if (selection?.slot != slot || view == null || selection.row >= rowCountW.get())
      return
    let top = 1 + selection.row * rowH
    let offset = view.getScrollOffsY()
    let next = clamp(offset, min(top, max(0, top + rowH - view.getHeight())), top)
    if (next != offset)
      scrollHandler.scrollToY(next)
  }

  let rows = mkKeyedList({
    source = rowIndexes
    keyOf = @(row) row
    mkItem = mkRow
    containerProps = { size = FLEX_H, flow = FLOW_VERTICAL, padding = [1, 0, 0, 0] }
  })
  let scroll = makeVertScroll(rows, { scrollHandler, barStyle, styling = scrollbarStyle,
    scrollAlign = isLeft ? ALIGN_LEFT : ALIGN_RIGHT }).__update({ gap = barGap })
  let inset = isLeft ? leftInset : cellPad
  let headerPadding = isLeft ? [0, inset, 0, barW] : [0, barW, 0, inset]
  let scrollPadding = isLeft ? [0, inset, 0, 0] : [0, 0, 0, inset]
  let header = @() {
    watch = columnsW
    size = [FLEX, headerMinH]
    padding = headerPadding
    margin = [0, 0, headerGap, 0]
    flow = FLOW_HORIZONTAL
    children = columnsW.get().map(function(col) {
      let key = $"debriefPlayersHeader{slot}_{col.id}"
      return mkDebriefHeaderCell(col, key)
    })
  }
  let table = {
    size = FLEX
    behavior = Behaviors.RecalcHandler
    onAttach = @() selectedW.subscribe(revealSelected)
    onDetach = @() selectedW.unsubscribe(revealSelected)
    function onRecalcLayout(initial, elem) {
      widthW.set((elem.getWidth() - barW - inset).tointeger())
      if (initial)
        revealSelected(selectedW.get())
      if (isLeft && (playersW.get()?.measureRows ?? false)) {
        let height = elem.getHeight() - scrollPadding[0] - scrollPadding[2]
        if (height > 0)
          onAction({ action = "viewport", rows = max(1, ((height - 1) / max(rowH, 1)).tointeger()) })
      }
    }
    padding = scrollPadding
    children = scroll
  }
  return @() {
    watch = [teamW, teamColors]
    size = FLEX
    flow = FLOW_VERTICAL
    children = !(teamW.get()?.isVisible ?? false) ? null : [
      teamW.get()?.hasTeamInfo ? mkTeamInfo(teamW.get(), isLeft, teamColors.get(),
        $"debriefPlayersFlag{slot}_", $"debriefPlayersOverrideFlag{slot}")
          .__update({ margin = isLeft ? [0, inset, 0, 0] : [0, 0, 0, inset] }) : null
      teamW.get()?.hasHeader ? header : null
      table
    ]
  }
}

function mkDebriefPlayersTab(playersW, onAction) {
  let selectedW = Computed(@() playersW.get()?.selected)
  let centerSingleColumn = Computed(@() playersW.get()?.centerSingleColumn ?? false)
  local activeTooltip = null

  function closeTooltip(key = null, tooltipId = null) {
    let active = activeTooltip
    if (active == null || (key != null && active.key != key && rowKey(active.slot, active.row) != key)
        || (tooltipId != null && active.tooltipId != tooltipId))
      return
    activeTooltip = null
    onAction({ action = "tooltip", key = active.key })
  }

  function isLiveTooltip(view, params) {
    let team = view?.teams?[params.slot]
    let index = team?.columns.findindex(@(col) col.id == params.columnId)
    return (team?.isVisible ?? false) && index != null
      && team.rows?[params.row]?[index]?.tooltipId == params.tooltipId
  }

  function openTooltip(params) {
    if (!isLiveTooltip(playersW.get(), params))
      return false
    activeTooltip = params
    onAction({ ...params, action = "tooltip" })
    return true
  }

  function clearStaleTooltip(view) {
    if (activeTooltip != null && !isLiveTooltip(view, activeTooltip))
      closeTooltip()
  }

  let columns = [
    mkTeam(0, playersW, selectedW, onAction, openTooltip, closeTooltip)
    mkTeam(1, playersW, selectedW, onAction, openTooltip, closeTooltip)
  ]
  let centeredColumn = { size = [pw(50), flex()], children = columns[0] }
  return {
    size = FLEX
    padding = tabPadding
    onAttach = @() playersW.subscribe(clearStaleTooltip)
    function onDetach() {
      playersW.unsubscribe(clearStaleTooltip)
      closeTooltip()
    }
    children = @() {
      watch = centerSingleColumn
      size = FLEX
      flow = FLOW_HORIZONTAL
      halign = ALIGN_CENTER
      children = centerSingleColumn.get() ? centeredColumn : columns
    }
  }
}

return freeze({ mkDebriefPlayersTab, getDebriefPlayerRect })
