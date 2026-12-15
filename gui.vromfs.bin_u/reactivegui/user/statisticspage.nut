



from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/components/popupFilter.nut" import mkPopupFilter
from "%rGui/components/paginator.nut" import mkPaginator
from "%rGui/leaderboard/lbTable.nut" import mkHintCell, mkRowStates, mkTableRow, textY
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
import "%rGui/components/editBox.nut" as editBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

const WHITE = 0xFFFFFFFF

const FILTER_DELAY = 0.8

let font = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let topBarH = 8 * blockInterval
let tabPad = cssConst("listboxHPadding")
let tabsPad = px("1@listboxPad-1@listboxItemsInterval")
let tabLineH = px("3@sf/@pf")
let filterBoxW = px("450@sf/@pf")
let btnH = cssConst("buttonHeight")
let rowH = cssConst("leaderboardTrHeight")
let headerH = cssConst("leaderboardHeaderHeight")
let headerIcoSize = cssConst("leaderboardHeaderIcoSize")
let iconSize = cssConst("cIco")
let flagSize = [iconSize, px("0.66@cIco")]

let cellPad = px("0.005@scrn_tgt")
let splitPad = px("0.0025@scrn_tgt")
let splitLeftPad = [0, cellPad, 0, splitPad]
let splitRightPad = [0, splitPad, 0, cellPad]
let iconRightPad = px("2@sf/@pf")

let fixedColumns = [{ title = "#", width = "0.06@sf" }, { id = "country", title = "options/country", width = "0.08@scrn_tgt" },
  { id = "rank", title = "sm_rank", width = "70@sf/@pf" }, { title = "", width = "0.05@scrn_tgt" },
  { id = "locName", title = "options/unit", width = "0.2@scrn_tgt" }]
let fixedWidths = fixedColumns.map(@(c) px(c.width))
let fixedW = fixedWidths.reduce(@(a, b) a + b, 0)

let statsView = Watched(null)
let filterText = Watched("")
let modeStates = mkRowStates()
local pageInputBlocked = hasDaguiModalOverBattle
local pageOpenId = null
local query = {}


function request(change = {}, oneShot = {}) {
  if (pageInputBlocked.get())
    return
  query = query.__merge(change)
  eventbus_send("userCardWnd.stats", { openId = pageOpenId,
    query = query.__merge(oneShot, { nameFilter = filterText.get() }) })
}

eventbus_subscribe("userCardWnd.statsView", function(p) {
  if (p?.openId == pageOpenId)
    statsView.set(p.stats)
})


function requestFilter() {
  if (pageInputBlocked.get())
    return gui_scene.resetTimeout(FILTER_DELAY, requestFilter)
  request()
}

function closeStatisticsPage(openId) {
  if (pageOpenId == openId)
    gui_scene.clearTimer(requestFilter)
}

function onFilterText(text) {
  
  if (pageInputBlocked.get())
    return filterText.trigger()
  filterText.set(text)
  if (text == "") {
    gui_scene.clearTimer(requestFilter)
    request()
  }
  else
    gui_scene.resetTimeout(FILTER_DELAY, requestFilter)
}


function sortBy(id) {
  let isReverse = statsView.get()?.sortBy == id && !(query?.isReverse ?? false)
  request({ sortBy = id, isReverse })
}

function mkModeTab(m, idx) {
  let sf = modeStates(idx)
  return function() {
    let isSelected = statsView.get()?.curMode == m.id
    let isHover = (sf.get() & S_HOVER) != 0
    return {
      watch = [sf, statsView]
      size = [SIZE_TO_CONTENT, btnH]
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      function onClick() {
        if (isSelected)
          return
        soundWt?.playSound("choose")
        request({}, { mode = m.id })
      }
      children = [
        
        mkText(m.text, font, isSelected ? WHITE
            : isHover ? cssColors.headerOptionSelectedTextColor : cssColors.headerOptionTextColor,
          { size = [calc_str_box(m.text, { font })[0].tointeger(), SIZE_TO_CONTENT], margin = [0, tabPad],
            pos = [0, textY(btnH)] })
        !isSelected && !isHover ? null : {
          size = [FLEX, tabLineH]
          vplace = ALIGN_BOTTOM
          rendObj = ROBJ_SOLID
          color = isSelected ? cssColors.headerOptionSelectedColor : cssColors.headerOptionHoverColor
        }
      ]
    }
  }
}

let modeTabs = @() {
  watch = statsView
  padding = tabsPad
  flow = FLOW_HORIZONTAL
  children = (statsView.get()?.modes ?? []).map(mkModeTab)
}

let cellText = @(text, color, boxH, ovr = {}) mkText(text, font, color,
  { pos = [0, textY(boxH)], hplace = ALIGN_CENTER }.__update(ovr))

function headerCell(id, width, child, tooltip = null) {
  let cell = { size = [width, FLEX], padding = [0, cellPad], children = child }
  if (id == null)
    return cell
  return (tooltip == null ? { behavior = Behaviors.Button } : mkHintCell($"statsHeader_{id}", tooltip)).__merge(cell, {
    key = $"statsHeader_{id}"
    eventPassThrough = false
    skipDirPadNav = false
    onClick = @() sortBy(id)
  })
}

function mkHeaderRow(view, widths) {
  let sortedId = view.sortBy
  return {
    size = [FLEX, headerH]
    flow = FLOW_HORIZONTAL
    children = fixedColumns.map(@(c, i) headerCell(c?.id, widths[i], cellText(c?.id == null ? c.title : loc(c.title),
        c?.id != null && c.id == sortedId ? cssColors.lbActiveColumnColor : cssColors.commonTextColor, headerH)))
      .extend(view.header.map(@(h, i) headerCell(h.id, widths[i + fixedWidths.len()],
        { size = headerIcoSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, keepAspect = true,
          image = mkIconPicture(h.image, headerIcoSize),
          color = h.id == sortedId ? cssColors.activeTextColor : cssColors.imageNotSelectedColor },
        h.tooltip)))
  }
}

let unitHover = @(key, tooltipId) { key, behavior = Behaviors.Button, eventPassThrough = true, skipDirPadNav = true,
  onHover = @(on, evt = null) on ? requestTooltipCard(key, tooltipId, evt?.targetRect) : hideTooltipCard(key)
  onDetach = @() hideTooltipCard(key) }

function mkRowCells(row, widths, sortedId) {
  let { pos, countryIcon, rank, unitIcon, name, tooltipId, cells } = row
  let color = @(id) id != null && id == sortedId ? cssColors.lbActiveColumnColor : cssColors.activeTextColor
  return [
    { size = [widths[0], FLEX], padding = [0, cellPad], children = cellText(pos.tostring(), color(null), rowH) }
    { size = [widths[1], FLEX], padding = splitLeftPad, children = { size = flagSize, hplace = ALIGN_CENTER,
      vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = mkIconPicture(countryIcon, flagSize[0], flagSize[1]) } }
    { size = [widths[2], FLEX], padding = splitRightPad, children = cellText(rank.tostring(), color("rank"), rowH) }
    unitHover($"statsUnitIcon{pos}_{tooltipId}", tooltipId).__merge({ size = [widths[3], FLEX], padding = splitRightPad,
      children = { size = iconSize, hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, pos = [-iconRightPad, 0],
        rendObj = ROBJ_IMAGE, image = mkIconPicture(unitIcon, iconSize), keepAspect = true } })
    unitHover($"statsUnitName{pos}_{tooltipId}", tooltipId).__merge({ size = [widths[4], FLEX], padding = splitLeftPad,
      children = cellText(name, color(null), rowH, { hplace = ALIGN_LEFT }) })
  ].extend(cells.map(@(c, i) (c?.tooltip == null ? {} : mkHintCell($"statsCell{pos}_{c.id}", c.tooltip)).__merge({
    size = [widths[i + fixedWidths.len()], FLEX]
    padding = [0, cellPad]
    children = cellText(c.text, color(c.id), rowH)
  })))
}


function mkStatisticsPage(pageW, pageH, closeCard, openId, inputBlocked = hasDaguiModalOverBattle) {
  gui_scene.clearTimer(requestFilter)
  pageInputBlocked = inputBlocked
  pageOpenId = openId
  query = {}
  statsView.set(null)
  filterText.set("")
  let tableH = pageH - 2 * blockInterval - topBarH - 2 * blockInterval
  let perPage = max(1, ((tableH - headerH) / rowH).tointeger())
  let rowStates = mkRowStates()
  let noSelection = Watched(null)
  let focusFrame = mkFocusFrame()

  let filterButton = mkPopupFilter({ id = "stats_filter", columnsW = Computed(@() statsView.get()?.filters),
    hotkey = "J:Y", popupHalign = ALIGN_CENTER,
    onChange = @(id, typeName, value) request({}, { filterChange = { id, typeName, value } }) })
  let filterBox = editBox({ id = "filter_edit_box", editHint = loc("contacts/search_placeholder"),
    
    onCancel = @(_) filterText.get() != "" ? onFilterText("") : closeCard() },
    filterText, @(_id, text) onFilterText(text), [FLEX, btnH])
  let topBar = {
    size = [FLEX, topBarH]
    margin = [0, 0, 2 * blockInterval, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.evenTrColor
    children = [
      modeTabs
      {
        size = [filterBoxW, FLEX]
        hplace = ALIGN_RIGHT
        pos = [-blockInterval, 0]
        flow = FLOW_HORIZONTAL
        gap = blockInterval
        valign = ALIGN_CENTER
        children = [filterButton, filterBox]
      }
    ]
  }

  let mkRow = @(idx, row, widths, sortedId) mkTableRow({ key = $"statsRow{idx}", idx, isEven = row.pos % 2 == 1,
    stateW = rowStates(idx), selectedW = noSelection, focusFrame, onClick = @(_) null, onDblClick = @() null,
    onConsoleHover = @(_) null, content = { size = FLEX, flow = FLOW_HORIZONTAL,
      children = mkRowCells(row, widths, sortedId) } })

  function table() {
    let view = statsView.get()
    if (view == null)
      return { watch = statsView }
    let columnW = (pageW - fixedW) / max(1, view.header.len())
    let widths = (clone fixedWidths).extend(array(view.header.len(), columnW))
    return {
      watch = statsView
      size = [pageW, tableH]
      flow = FLOW_VERTICAL
      children = [mkHeaderRow(view, widths)].extend(view.rows.map(@(row, idx) mkRow(idx, row, widths, view.sortBy)))
    }
  }

  return {
    page = {
      size = [pageW, pageH]
      hplace = ALIGN_CENTER
      padding = [2 * blockInterval, 0, 0, 0]
      flow = FLOW_VERTICAL
      onAttach = @() statsView.get() == null ? request({ perPage }) : null
      children = [topBar, table]
    }
    hasPrevPage = Computed(@() (statsView.get()?.page?.cur ?? 0) > 0)
    paginator = mkPaginator(Computed(@() statsView.get()?.page), @(page) request({}, { page }))
  }
}

return freeze({ mkStatisticsPage, closeStatisticsPage })
