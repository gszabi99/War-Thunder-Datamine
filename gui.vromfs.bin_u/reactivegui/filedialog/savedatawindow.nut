



from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
import "%rGui/components/screenModalHost.nut" as mkScreenModalHost
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/fileDialog/saveDataState.nut" import saveDataScreen, setSaveDataField
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const FILE_NAME_ID = "file_name"
const WND_KEY = "saveData"
let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let frameTopPadding = cssConst("frameTopPadding")
let footerH = cssConst("frameFooterHeightLarge")
let rowH = cssConst("leaderboardTrHeight")
let cellPad = px("0.005@scrn_tgt")
let mtimeW = px("0.22@sf")
let iconSize = cssConst("mIco")
let barW = cssConst("scrollBarSize")
let wndW = px("1@maxWindowWidth")
let wndH = px("1@maxWindowHeight")
let wndPos = [(sw(100) - wndW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = wndH })]
let contentH = wndH - frameTopPadding - footerH
let nameRowH = iconSize + 3 * dpPx
let listW = wndW - 2 * framePadding
let listH = contentH - nameRowH
let tableW = listW - barW
let comboSize = [px("1@subsetComboBoxWidth") - 2 * dpPx, cssConst("baseTrHeight") - 4 * dpPx]

let sendAction = @(action, params = {}) eventbus_send("saveData.action", { ...params, action })
let sendButton = @(id) sendAction("button", { id })

let rowsW = Computed(@() saveDataScreen.get().rows)
let listingsW = Computed(@() saveDataScreen.get().listings)
let sortParamW = Computed(@() saveDataScreen.get().sortItems?[saveDataScreen.get().sortIdx].param)
let selectedIdxW = Computed(@() saveDataScreen.get().selectedIdx)
let fileNameW = Computed(@() saveDataScreen.get().fileName)
let focusSeqW = Computed(@() saveDataScreen.get().focusSeq)
let isSelectedLoadedW = Computed(@() rowsW.get()?[selectedIdxW.get()].isLoaded ?? false)

let isOverTableW = Computed(@() saveDataScreen.get().hoveredIdx != null)
let buttonShown = {
  btn_delete = Computed(@() saveDataScreen.get().canDelete && isOverTableW.get() && isSelectedLoadedW.get())
  btn_load = Computed(@() saveDataScreen.get().canLoad && isOverTableW.get() && isSelectedLoadedW.get())
  btn_rewrite = isOverTableW
  btn_save = Computed(@() saveDataScreen.get().isEditFocused && !isOverTableW.get())
}

let columns = [
  { param = "comment", field = "comment", size = FLEX, header = "save/fileName" }
  { param = "mtime", field = "mtimeText", size = mtimeW, header = "filesystem/fileMTime" }
]


let rowBg = @(isSelected, isStriped) isSelected ? cssColors.rowFocusBackgroundColor
  : isStriped ? cssColors.evenTrColor
  : 0

let mkCells = @(texts, sortParam, baseColor) columns.map(@(col, idx) {
  size = [col.size, FLEX]
  padding = [0, cellPad]
  valign = ALIGN_CENTER
  clipChildren = true
  children = mkText(texts[idx], fontNormal, col.param == sortParam ? cssColors.lbActiveColumnColor : baseColor)
})

function onRowState(idx, s) {
  if ((s & S_HOVER) != 0) {
    setSaveDataField("hoveredIdx", idx)
    setSaveDataField("selectedIdx", idx)
  }
  else if (saveDataScreen.get().hoveredIdx == idx)
    setSaveDataField("hoveredIdx", null)
}

function mkRow(row, idx, sortParam) {
  let cells = mkCells(columns.map(@(col) row[col.field]), sortParam, cssColors.activeTextColor)
  return function() {
    let isSelected = selectedIdxW.get() == idx
    return {
      watch = selectedIdxW
      key = $"saveDataRow{idx}"
      size = [tableW, rowH]
      rendObj = ROBJ_BOX
      fillColor = rowBg(isSelected, idx % 2 != 0)
      borderWidth = isSelected ? [0, 0, dpPx, 0] : 0
      borderColor = cssColors.rowFocusForegroundColor
      behavior = Behaviors.Button
      onElemState = @(s) onRowState(idx, s)
      onDetach = @() onRowState(idx, 0)
      onClick = @() setSaveDataField("selectedIdx", idx)
      flow = FLOW_HORIZONTAL
      children = cells
    }
  }
}


function mkTable(_innerW, _offset, _viewH) {
  let headerTexts = columns.map(@(col) loc(col.header))
  return @() {
    watch = [rowsW, sortParamW]
    flow = FLOW_VERTICAL
    children = [
      { size = [tableW, rowH], rendObj = ROBJ_SOLID, color = cssColors.evenTrColor, flow = FLOW_HORIZONTAL,
        children = mkCells(headerTexts, sortParamW.get(), cssColors.commonTextColor) }
    ].extend(rowsW.get().map(@(row, idx) mkRow(row, idx, sortParamW.get())))
  }
}

function mkNameRow() {
  
  function focusName() {
    set_kb_focus(FILE_NAME_ID)
    moveCursorToKey(FILE_NAME_ID)
  }
  let lbHotkeys = [["^J:LB", focusName]]
  let lbImage = mkImageCompByDargKey("J:LB")
  let nameBox = editBox({ id = FILE_NAME_ID, editHint = loc("save/saveNameInput"),
      onFocus = @() setSaveDataField("isEditFocused", true), onBlur = @() setSaveDataField("isEditFocused", false),
      onCancel = @(_) sendAction("close") },
    fileNameW, @(_, value) setSaveDataField("fileName", value))
  return {
    size = [FLEX, nameRowH]
    flow = FLOW_HORIZONTAL
    gap = blockInterval
    children = [
      @() {
        watch = showConsoleButtons
        size = iconSize
        vplace = ALIGN_CENTER
        behavior = Behaviors.Button
        hotkeys = lbHotkeys
        onClick = focusName
        children = showConsoleButtons.get() ? lbImage : null
      }
      nameBox
    ]
  }
}

function mkNavButton(id, text, hotkey, ovr = {}) {
  let shownW = buttonShown[id]
  let btn = button({ id, text = loc(text), hotkey, margin = 0 }.__update(ovr), @() sendButton(id))
  return @() { watch = shownW, children = shownW.get() ? btn : null }
}

function mkSaveDataWindow() {
  let { sortItems, needPadCursor } = saveDataScreen.get()
  let combo = comboBox({ id = "sort_params_list", options = sortItems, hotkey = "J:RB" },
    Computed(@() saveDataScreen.get().sortIdx), @(_, idx) sendAction("sort", { idx }), comboSize)
  let scrollOffsY = Watched(0)
  
  function showRow(idx) {
    let top = (idx + 1) * rowH
    let off = scrollOffsY.get()
    scrollOffsY.set(top < off ? top : top + rowH > off + listH ? top + rowH - listH : off)
    if (showConsoleButtons.get())
      moveCursorToKey($"saveDataRow{idx}")
  }
  
  function stepRow(dir) {
    let count = rowsW.get().len()
    if (count == 0)
      return
    let idx = clamp(selectedIdxW.get() + dir, 0, count - 1)
    setSaveDataField("selectedIdx", idx)
    showRow(idx)
  }
  let rowHotkeys = [["^J:D.Down", @() stepRow(1)], ["^J:D.Up", @() stepRow(-1)]]
  
  function onListed(_) {
    let isEmpty = rowsW.get().len() == 0
    if (isEmpty)
      gui_scene.resetTimeout(0.01, @() set_kb_focus(FILE_NAME_ID))
    if (needPadCursor)
      moveCursorToKey(isEmpty ? FILE_NAME_ID : "saveDataRow0")
  }
  
  function onFocusSeq(_) {
    if (saveDataScreen.get().lastButtonId != "btn_save" && rowsW.get().len() > 0)
      return showRow(selectedIdxW.get())
    set_kb_focus(FILE_NAME_ID)
    if (showConsoleButtons.get())
      moveCursorToKey(FILE_NAME_ID)
  }
  function onAttach() {
    listingsW.subscribe(onListed)
    focusSeqW.subscribe(onFocusSeq)
    if (listingsW.get() > 0)
      onListed(null)
  }
  function onDetach() {
    listingsW.unsubscribe(onListed)
    focusSeqW.unsubscribe(onFocusSeq)
  }
  return wndNavFrame({
    title = loc("save/controlPresets")
    width = wndW
    pos = wndPos
    navBarH = footerH
    headerRight = { rendObj = ROBJ_SOLID, color = cssColors.rowHoverBackgroundColor, padding = dpPx, children = combo }
    onClose = @() sendAction("close")
    content = {
      size = [FLEX, contentH]
      flow = FLOW_VERTICAL
      hotkeys = rowHotkeys
      onAttach
      onDetach
      children = [
        scrollBox({ size = [listW, listH], contentHeight = Computed(@() (rowsW.get().len() + 1) * rowH), scrollOffsY },
          mkTable)
        mkNameRow()
      ]
    }
    navLeft = [mkNavButton("btn_delete", "save/btnDelete", "J:RS")]
    navRight = [
      mkNavButton("btn_load", "save/btnLoad", "J:Y")
      mkNavButton("btn_save", "save/btnSave", "J:X",
        { isEnabled = Computed(@() fileNameW.get() != ""), canClickDisabled = true })
      mkNavButton("btn_rewrite", "save/btnRewrite", "J:X")
    ]
  })
}

let hasMsgBoxW = Computed(@() saveDataScreen.get().hasMsgBox)
let msgBoxBlock = @() { watch = hasMsgBoxW, size = FLEX, stopHotkeys = hasMsgBoxW.get() }
let saveDataHost = mkScreenModalHost(WND_KEY, Computed(@() saveDataScreen.get().isOpen),
  @() { blockControls = true, onClick = @() null, hotkeys = null,
    children = [mkSaveDataWindow(), msgBoxBlock] },
  @() sendAction("detach"))

return freeze({ mkSaveDataWindow, saveDataHost })
