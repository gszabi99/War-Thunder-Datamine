from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip, mkHoldCard, isTooltipPadMode, isTooltipShown
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, showTooltipCard, hideTooltipCard,
  showUnitPickerCard, leaveTooltipCard
from "%rGui/components/unitCardLinks.nut" import mkUnitCardLinks
from "%rGui/respawn/respawnUnitHoldWnd.nut" import openUnitHold, releaseUnitHold, closeUnitHold
from "json" import parse_json
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/style/screenState.nut" import isInVr
from "%rGui/hud/missionResult.nut" import mkResultText, resultBoxHeight
from "%rGui/hud/mpScore/mpScore.nut" import mpScoreLine
from "%appGlobals/mpStatistics/mpStatScreenState.nut" import mpStatScreen, mpStatItemW
from "%rGui/components/missionInfo.nut" import mkMissionInfo, mkRightInfoLine
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "eventbus" import eventbus_send
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/teamColors.nut" as teamColors
from "%rGui/items/orderActivationWnd.nut" import mkOrderActivationLayer
from "%rGui/mpStatistics/mpStatTableVisuals.nut" import rowH, cellPad, dpPx, headerMinH, teamIcoSize,
  cellSize, mkCellContent, mkHeaderCell, mkTeamInfo

let barW = cssConst("scrollBarSize")
let headerGap = px("0.0025@scrn_tgt")
let boxW = px("1@rw")
let boxH = px("(66*@scrn_tgt/100.0) $min (sh -2(1@bh + 1@titleLogoPlateHeight + 0.02@scrn_tgt + 1@multiplayerScoreHeight))")
let tablesW = px("1@rw $min 2@rh")
let boxPad = px("0.01*@scrn_tgt")
let resultY = px("1@bh + 1@titleLogoPlateHeight + 1@multiplayerScoreHeight + 0.03@scrn_tgt")
let tablesResultY = px("1@bh + 1@titleLogoPlateHeight + 1@multiplayerScoreHeight") + resultBoxHeight
let navBarSize = [boxW, px("2*@buttonHeight+4*@sf/@pf_outdated")]
let navBarY = px("sh - 1@bh - 0.15@rh")
let navBarResultSize = [px("1@maxWindowWidth - 2@framePadding"), cssConst("frameFooterHeight")]
let navBarResultY = px("1@minYposWindow + 1@maxWindowHeight - 1@frameFooterHeight")
let btnMargin = cssConst("buttonMargin")
let tableW = tablesW / 2
let rowsW = tableW - barW - cellPad
let rowsAreaNoInfoH = boxH - 2 * boxPad - headerMinH - headerGap - dpPx
let rowsAreaH = rowsAreaNoInfoH - teamIcoSize
let getRowsAreaH = @(team) (team?.hasTeamInfo ?? true) ? rowsAreaH : rowsAreaNoInfoH
let countRows = @(areaH) ((areaH + rowH - 1) / rowH).tointeger()

let sendAction = @(action, params = {}) eventbus_send("mpStatScreen.action", { ...params, action })

let teamsW = Computed(@() mpStatScreen.get().teams)
let selectedW = Computed(@() mpStatScreen.get().selected)
let focusSeqW = keepref(Computed(@() mpStatScreen.get().focusSeq))
let isKickAlertW = Computed(@() mpStatScreen.get().isKickAlert)
let missionResultW = Computed(@() mpStatScreen.get().missionResult)
let isResultScreenW = Computed(@() mpStatScreen.get().isResultScreen)

let { textButton } = mkNavButtons(mpStatItemW, @(id) sendAction("nav", { id }),
  ["btn_user_options", "btn_personal_tasks", "btn_activateorder"])

let rowKey = @(slot, row) $"mpStatRow{slot}_{row}"

let tableOffsets = [Watched(0), Watched(0)]

selectedW.subscribe(function(selected) {
  let { slot = null, row = 0 } = selected
  if (slot == null)
    return
  let offset = tableOffsets[slot]
  offset.set(clamp(offset.get(), (row + 1) * rowH - getRowsAreaH(teamsW.get()?[slot]), row * rowH))
})

focusSeqW.subscribe(function(_) {
  let { slot = null, row = null } = selectedW.get()
  if (slot != null)
    moveCursorToKey($"{rowKey(slot, row)}_name")
})

local hovered = null
local requestId = 0
local cardKey = null

local cardCell = null
let unitLinks = mkUnitCardLinks({
  isOwnerShown = isTooltipShown
  cardKey = "mpStatUnitChild"
  graphLinkKey = "mpStatPenetrationLink"
  graphKey = "mpStatPenetrationGraph"
})

function closeCard() {
  if (cardKey != null)
    hideTooltipCard(cardKey)
  else if (cardCell != null)
    closeUnitHold(cardCell.key)
  cardKey = null
  cardCell = null
}


function leaveCell(key) {
  if (hovered?.key != key)
    return
  hovered = null
  if (cardCell == null)
    closeCard()
  else if (cardKey != null)
    leaveTooltipCard(cardKey)
}

function detachCell(key) {
  if (hovered?.key != key && cardCell?.key != key)
    return
  hovered = null
  closeCard()
}

function getCurrentTooltipId(teams, cell) {
  let team = teams?[cell.slot]
  let idx = team?.columns.findindex(@(col) col.id == cell.column)
  return idx == null ? null : team?.rows?[cell.row]?[idx]?.tooltipId
}

teamsW.subscribe(function(teams) {
  
  if (cardCell != null && getCurrentTooltipId(teams, cardCell) != cardCell.tooltipId)
    closeCard()
  if (hovered == null)
    return
  let id = getCurrentTooltipId(teams, hovered)
  if (id != hovered.tooltipId) {
    closeCard()
    hovered = id == null ? null : hovered.__merge({ tooltipId = id })
  }
})

function openCellCard(isHold) {
  if (hovered == null || getCurrentTooltipId(teamsW.get(), hovered) != hovered.tooltipId)
    return false
  let { key, tooltipId, rect } = hovered
  let isUnit = parse_json(tooltipId)?.ttype == "UNIT"
  if (isUnit && isHold && isTooltipPadMode()) {
    closeCard()
    openUnitHold({ key, tooltipId, isHold })
    cardCell = hovered
    return true
  }
  
  let newKey = isUnit ? $"mpStatUnitCard_{key}" : $"mpStatCard{++requestId}"
  if (newKey != cardKey)
    closeCard()
  cardKey = newKey
  cardCell = isUnit ? hovered : null
  if (isUnit)
    showUnitPickerCard(cardKey, tooltipId, rect, unitLinks)
  else if (isHold)
    requestTooltipCard(cardKey, tooltipId, rect)
  else
    showTooltipCard(cardKey, tooltipId, rect)
  return true
}

function mkTooltipHover(cell, key, slot, row, column) {
  let { tooltipId = null, tooltip = "", squadIcon = null } = cell
  if (tooltipId != null)
    return function(on, evt) {
      if (!on)
        return leaveCell(key)
      hovered = { key, slot, row, column, tooltipId, rect = evt.targetRect }
      openCellCard(false)
    }
  let content = squadIcon?.tooltip ?? tooltip
  return content == "" ? null : withHoverTooltip(key, @() { content })
}

function mkCell(col, cell, slot, row, invert, colors) {
  let key = $"{rowKey(slot, row)}_{col.id}"
  let onHover = mkTooltipHover(cell, key, slot, row, col.id)
  return {
    key
    size = cellSize(col)
    behavior = onHover == null ? null : Behaviors.Button
    onHover
    onDetach = onHover == null ? null : cell?.tooltipId == null ? @() hideTooltip(key) : @() detachCell(key)
    
    skipDirPadNav = col.id != "name"
    eventPassThrough = true
    children = mkCellContent(col.id, cell, invert, key, colors)
  }
}

let rowBg = @(sf, isSelected, isEven) (sf & S_HOVER) != 0 ? cssColors.rowHoverBackgroundColor
  : isSelected ? cssColors.rowFocusBackgroundColor
  : isEven ? cssColors.evenTrColor
  : 0

function findColumnIdxAt(slot, row, columns, screenX) {
  if (screenX == null)
    return null
  return columns.findindex(function(c) {
    let box = gui_scene.getCompAABBbyKey($"{rowKey(slot, row)}_{c.id}")
    return box != null && box.l <= screenX && screenX <= box.r
  })
}

function onRowClick(slot, row, cells, columns, evt) {
  let selected = { slot, row }
  if ((evt?.button ?? 0) != 1) {
    sendAction("select", { selected })
    return
  }
  let columnIdx = findColumnIdxAt(slot, row, columns, evt?.screenX)
  let columnId = columnIdx == null || cells[columnIdx]?.tooltipId == null ? null : columns[columnIdx].id
  sendAction("rowMenu", { selected, columnId })
}

let inOrder = @(list, invert) invert ? (clone list).reverse() : list

function mkRow(slot, row, cells, columns, invert, sf, colors) {
  let key = rowKey(slot, row)
  let rowCells = inOrder(cells, invert)
  let cellComps = columns.map(@(col, idx) mkCell(col, rowCells[idx], slot, row, invert, colors))
  let isSelected = @() selectedW.get()?.slot == slot && selectedW.get()?.row == row
  let inRow = @(cell) cell?.slot == slot && cell.row == row
  let canHold = @() inRow(hovered)
  let holdCard = mkHoldCard(key, function(on) {
    if (on)
      return canHold() && openCellCard(true)
    if (cardKey == null && inRow(cardCell))
      releaseUnitHold(true, cardCell.key)
    else if (canHold() && (cardCell == null || (sf.get() & S_ACTIVE) != 0))
      closeCard()
    return false
  }, canHold)
  return @() {
    watch = [sf, selectedW]
    key
    size = [FLEX, rowH]
    rendObj = ROBJ_BOX
    fillColor = rowBg(sf.get(), isSelected(), row % 2 == 0)
    borderWidth = isSelected() ? [0, 0, dpPx, 0] : 0
    borderColor = cssColors.rowFocusForegroundColor
    behavior = Behaviors.Button
    skipDirPadNav = true
    function onElemState(s) {
      sf.set(s)
      holdCard.onElemState(s)
    }
    function onDetach() {
      holdCard.onDetach()
      sf.set(0)
    }
    onClick = @(evt) holdCard.isClickOfHold() ? null : onRowClick(slot, row, rowCells, columns, evt)
    onDoubleClick = @() sendAction("userCard", { selected = { slot, row } })
    flow = FLOW_HORIZONTAL
    children = cellComps
  }
}

function mkTable(slot) {
  let isLeft = slot == 0
  let teamW = Computed(@() teamsW.get()?[slot])
  let columnsW = Computed(@() inOrder(teamW.get()?.columns ?? [], teamW.get()?.invert ?? false))
  let rowsH = Computed(@() (teamW.get()?.rows.len() ?? 0) * rowH)
  
  let rowSf = []
  function getRowSf(row) {
    while (rowSf.len() <= row)
      rowSf.append(Watched(0))
    return rowSf[row]
  }
  let mkRows = @(w) function() {
    let colors = teamColors.get()
    return {
      watch = [teamW, columnsW, teamColors]
      size = [w, SIZE_TO_CONTENT]
      flow = FLOW_VERTICAL
      children = (teamW.get()?.rows ?? []).map(@(cells, row)
        mkRow(slot, row, cells, columnsW.get(), teamW.get().invert, getRowSf(row), colors)) 
    }
  }
  let areaHW = Computed(@() getRowsAreaH(teamW.get()))
  let mkRowsBox = @(areaH) scrollBox({ size = [rowsW, areaH], contentHeight = rowsH, scrollOffsY = tableOffsets[slot],
    isBarLeft = isLeft }, @(w, _o, _h) mkRows(w))
  let rowsBoxes = { [rowsAreaH] = mkRowsBox(rowsAreaH), [rowsAreaNoInfoH] = mkRowsBox(rowsAreaNoInfoH) }
  let rowsWrap = @() {
    watch = areaHW
    padding = isLeft ? [dpPx, 0, 0, barW] : [dpPx, 0, 0, cellPad]
    children = rowsBoxes[areaHW.get()]
  }
  function header() {
    
    let barShift = rowsH.get() > areaHW.get() ? barW : 0
    return {
      watch = [columnsW, rowsH, areaHW]
      size = [rowsW - barShift, headerMinH]
      margin = isLeft ? [0, 0, headerGap, barW + barShift] : [0, barW, headerGap, cellPad]
      flow = FLOW_HORIZONTAL
      children = columnsW.get().map(@(col) mkHeaderCell(col, $"mpStatHeader{slot}_{col.id}"))
    }
  }
  return @() {
    watch = [teamW, teamColors]
    size = [tableW, FLEX]
    flow = FLOW_VERTICAL
    onAttach = isLeft ? @() sendAction("layout", { numRows = countRows(rowsAreaH), numRowsNoInfo = countRows(rowsAreaNoInfoH) }) : null
    children = !(teamW.get()?.isVisible ?? false) ? null : [
      mkTeamInfo(teamW.get(), isLeft, teamColors.get(), $"mpStatFlag{slot}_", $"mpStatOverrideFlag{slot}")
      teamW.get().hasHeader ? header : null
      rowsWrap
    ]
  }
}

let tablesRow = {
  size = [tablesW, FLEX]
  hplace = ALIGN_CENTER
  padding = [boxPad, 0]
  flow = FLOW_HORIZONTAL
  children = [mkTable(0), mkTable(1)]
}
let tablesBox = @() {
  watch = isResultScreenW
  size = [boxW, boxH]
  hplace = ALIGN_CENTER
  vplace = isResultScreenW.get() ? ALIGN_TOP : ALIGN_CENTER
  pos = isResultScreenW.get() ? [0, tablesResultY] : null
  children = [
    ...commonBg(const { image = "#ui/gameuiskin#option_select_odd", repeat = "expand", position = "1, 5" }) 
    tablesRow
  ]
}

let kickAlertFont = fontsState.get("bigBold")
const kickAlertAnim = [{ prop = AnimProp.scale, from = [1, 1], to = [1.25, 1.25], duration = 0.2, loop = true,
  easing = CosineFull, play = true }]
let kickAlert = @() {
  watch = isKickAlertW
  hplace = ALIGN_CENTER
  children = !isKickAlertW.get() ? null
    : mkText(loc("respawn/timeToKickAlert"), kickAlertFont, cssColors.warningTextColor, 
        { transform = {}, animations = kickAlertAnim })
}

let navContent = @() {
  size = FLEX
  children = [
    { hplace = ALIGN_LEFT, children = textButton("btn_user_options", loc("mainmenu/btnUserAction"), "J:X") }
    kickAlert
    {
      hplace = ALIGN_RIGHT
      flow = FLOW_HORIZONTAL
      gap = btnMargin
      children = [
        textButton("btn_personal_tasks", loc("mainmenu/personalTasks/title"), "J:LT")
        textButton("btn_activateorder", loc("flightmenu/btnActivateOrder"), "J:R.Thumb", const { canClickDisabled = true })
        textButton("btn_back", loc("mainmenu/btnBack"), null, const { hintKey = JB.B })
      ]
    }
  ]
}

let navBar = @() {
  watch = isResultScreenW
  size = isResultScreenW.get() ? navBarResultSize : navBarSize
  pos = [0, isResultScreenW.get() ? navBarResultY : navBarY]
  hplace = ALIGN_CENTER
  children = navContent
}

let field = @(name) Computed(@() mpStatScreen.get()[name])
let missionInfo = mkMissionInfo(field, "mpStatWeather")
let raceInfo = mkRightInfoLine(field("raceCheckpoints"))

let missionResultBox = @() {
  watch = missionResultW
  size = [FLEX, resultBoxHeight]
  pos = [0, resultY]
  children = missionResultW.get() == null ? null : mkResultText(missionResultW.get().__merge(const { isMoveIn = true }))
}

function onDetach() {
  closeCard()
  hovered = null
  hideTooltip()
  foreach (offset in tableOffsets)
    offset.set(0)
}

let statsBackdrop = {
  ...fullScreenBlurPanel
  size = isInVr ? [px("1@rw"), px("1@rh")] : FLEX
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  picSaturate = 0.7
}
let resultBackdrop = { ...statsBackdrop, picSaturate = 1.0, children = null }
let backdrop = @() {
  watch = isResultScreenW
  size = FLEX
  children = isResultScreenW.get() ? resultBackdrop : statsBackdrop
}
let statsScoreLine = {
  size = [sw(100), 0]
  pos = [0, px("@titleLogoPlateHeight + 1@bh + 0.02@scrn_tgt")]
  children = mpScoreLine
}
let backHotkeys = [[ $"^Esc | {JB.B}", @() unitLinks.closeOnBack() ? null : sendAction("nav", { id = "btn_back" }) ]]
let statsScreenSize = [sw(100), sh(100)]
let orderLayer = mkOrderActivationLayer({ sendAction, hasBlur = false }, [
  tablesBox
  missionResultBox
  navBar
  @() mkGamercardTop({ leftInfo = missionInfo, rightInfo = raceInfo })
  @() mkGamercardBottom()
])

return {
  size = statsScreenSize
  onDetach
  hotkeys = backHotkeys
  children = [backdrop, statsScoreLine, orderLayer]
}
