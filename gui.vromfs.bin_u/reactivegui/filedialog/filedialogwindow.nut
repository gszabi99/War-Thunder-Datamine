



from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/components/screenModalHost.nut" as mkScreenModalHost
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/fileDialog/fileDialogState.nut" import fileDialogScreen, setFileDialogField
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const PATH_ID = "dir_path"
const NAME_ID = "fileDialogName"
const WND_KEY = "fileDialog"
const ARROW_ICON = "#ui/gameuiskin#spinnerListBox_arrow_up.svg"
let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let framePadding = cssConst("framePadding")
let frameTopPadding = cssConst("frameTopPadding")
let footerH = cssConst("frameFooterHeightLarge")
let btnH = cssConst("buttonHeight")
let btnMargin = cssConst("buttonMargin")
let rowH = cssConst("leaderboardTrHeight")
let headerH = cssConst("leaderboardHeaderHeight")
let iconSize = cssConst("cIco")
let barW = cssConst("scrollBarSize")
let blockInterval = cssConst("blockInterval")
let navW = px("0.3@sf")
let navItemH = px("(0.038*@sf)\\1")
let navItemIndent = px("3*@sf/@pf_outdated")
let navIconCenter = cssConst("missionBoxImageOffsetX")
let chapterTextPad = cssConst("missionItemTextPaddingLeft")
let separatorMargin = px("0.003@sf")
let cellPad = px("0.005@scrn_tgt")
let pathPad = px("8@sf/@pf")
let wndW = px("1@srw")
let wndH = px("1@maxWindowHeight")
let wndPos = [(sw(100) - wndW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = wndH })]
let innerW = wndW - 2 * framePadding
let contentH = wndH - frameTopPadding - footerH
let toolbarH = btnH + 2 * btnMargin + 2 * dpPx
let nameRowH = btnH + btnMargin + 2 * dpPx
let bodyH = contentH - toolbarH - nameRowH

let filterW = px("0.45@sf") / 2

let dirColW = headerH + 1

let sendAction = @(action, params = {}) eventbus_send("fileDialog.action", { ...params, action })
function setIfNew(field, value) {
  if (fileDialogScreen.get()[field] != value)
    setFileDialogField(field, value)
}

let screenField = @(field) Computed(@() fileDialogScreen.get()[field])
let rowsW = screenField("rows")
let headerW = screenField("header")
let selectedIdxW = screenField("selectedIdx")
let navItemsW = screenField("navItems")
let isNavVisibleW = screenField("isNavVisible")
let canToggleNavW = screenField("canToggleNav")
let pathPartsW = screenField("pathParts")
let isPathEditingW = screenField("isPathEditing")
let pathTextW = screenField("pathText")
let fileNameW = screenField("fileName")
let filtersW = screenField("filters")
let filterIdxW = screenField("filterIdx")
let canBackW = screenField("canBack")
let canForwardW = screenField("canForward")
let openTextW = screenField("openText")
let isOpenW = screenField("isOpen")
let focusSeqW = screenField("focusSeq")
let filterItemsW = Computed(@() filtersW.get().map(@(text) { text }))

let navSeparator = freeze({ size = [dpPx, FLEX], margin = [0, separatorMargin], rendObj = ROBJ_SOLID,
  color = cssColors.separatorBlockColor })


let cellWidth = @(width) width == "fw" ? FLEX : width == "h" ? dirColW : px(width)
let iconPic = @(icon) mkIconPicture(icon, iconSize)

function iconButton(id, icon, rotate, hotkey, tooltip, action, isEnabled = null) {
  let pic = iconPic(icon)
  let transform = rotate == 0 ? null : { rotate }
  let content = @(_sf, enabled, color) { size = iconSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
    rendObj = ROBJ_IMAGE, image = pic, color = enabled ? color : cssColors.disabledTextColor, transform }
  return button({ id, hotkey, isEnabled, content, minWidth = btnH, size = [btnH, btnH], margin = 0,
    tooltip = @() loc(tooltip) }, @() sendAction(action))
}

function focusPath() {
  setIfNew("pathText", fileDialogScreen.get().dirPath)
  setIfNew("isPathEditing", true)
  gui_scene.resetTimeout(0.01, @() set_kb_focus(PATH_ID))
}

function endPathEdit() {
  if (isPathEditingW.get()) {
    set_kb_focus(null)
    setIfNew("isPathEditing", false)
  }
}


let hoveredKey = Watched(null)
function setHovered(key, sf) {
  if ((sf & S_HOVER) != 0)
    hoveredKey.set(key)
  else if (hoveredKey.get() == key)
    hoveredKey.set(null)
}

function mkPathPart(part) {
  let { id, text, tooltip } = part
  let normalText = mkText(text, fontNormal, 0xFFFFFFFF)
  let hoverText = mkText(text, fontNormal, cssColors.activeTextColor)
  let onHover = withHoverTooltip(id, @() { content = tooltip })
  return @() {
    watch = hoveredKey
    key = id
    padding = cellPad
    rendObj = ROBJ_SOLID
    color = hoveredKey.get() == id ? cssColors.hoverMenuButtonColor : 0
    behavior = Behaviors.Button
    onElemState = @(sf) setHovered(id, sf)
    onHover
    function onDetach() {
      setHovered(id, 0)
      hideTooltip(id)
    }
    onClick = @() sendAction("pathPart", { id })
    children = hoveredKey.get() == id ? hoverText : normalText
  }
}


function mkNavItem(item, idx) {
  let key = $"fileDialogNav{idx}"
  let { isChapter, hasPath, text } = item
  let pic = hasPath ? iconPic("#ui/gameuiskin#btn_load_from_file.svg") : null
  let textX = navItemH + (isChapter ? chapterTextPad : blockInterval)
  let normalText = mkText(text, fontNormal,
    isChapter ? cssColors.chapterUnlockedColor : cssColors.missionUnlockedColor, { pos = [textX, 0] })
  let hoverText = mkText(text, fontNormal, cssColors.missionUnlockedHoverColor, { pos = [textX, 0] })
  let icon = pic == null ? null
    : { size = iconSize, pos = [navIconCenter - iconSize / 2, 0], rendObj = ROBJ_IMAGE, image = pic }
  return @() {
    watch = hoveredKey
    key
    size = [navW - (isChapter ? 0 : navItemIndent), navItemH]
    margin = [0, 0, 0, isChapter ? 0 : navItemIndent]
    rendObj = ROBJ_SOLID
    color = hasPath && hoveredKey.get() == key ? cssColors.listboxHoverOptionColor : 0
    behavior = hasPath ? Behaviors.Button : null
    onElemState = @(sf) setHovered(key, sf)
    onDetach = @() setHovered(key, 0)
    onClick = @() sendAction("nav", { id = item.id })
    valign = ALIGN_CENTER
    children = [icon, hasPath && hoveredKey.get() == key ? hoverText : normalText]
  }
}


let cellScrollPx = px("15*@scrn_tgt") / 100


function mkCell(cell, color, key, fwW) {
  let { text = "", image = null, tdalign = null, tooltip = "", width = "fw" } = cell
  let hasTooltip = key != null && (tooltip ?? "") != ""
  let cellW = cellWidth(width)
  return {
    key = hasTooltip ? key : null
    behavior = hasTooltip ? Behaviors.Button : null
    eventPassThrough = hasTooltip
    skipDirPadNav = hasTooltip
    onHover = hasTooltip ? withHoverTooltip(key, @() { content = tooltip }) : null
    onDetach = hasTooltip ? @() hideTooltip(key) : null
    size = [cellW, FLEX]
    
    padding = image != null ? [0, 0, 0, cellPad] : [0, cellPad]
    valign = ALIGN_CENTER
    halign = image != null ? ALIGN_CENTER : tdalign == "right" ? ALIGN_RIGHT : ALIGN_LEFT
    clipChildren = true
    children = image != null ? { size = iconSize, rendObj = ROBJ_IMAGE, image = iconPic(image) }
      : tdalign != "right"
        ? mkOverflowText({ text, font = fontNormal, color, width = (width == "fw" ? fwW : cellW) - 2 * cellPad,
            height = rowH, pxPerSec = cellScrollPx, delaySec = 8.0, sleepSec = 8.0, isActive = true })
      : mkText(text, fontNormal, color)
  }
}

let fwWidth = @(cells, tableW)
  tableW - cells.reduce(@(sum, c) (c?.width ?? "fw") == "fw" ? sum : sum + cellWidth(c.width), 0)


function mkHeaderCell(cell, fwW) {
  let { id, width = "fw" } = cell
  let content = mkCell(cell,
    cell?.active ? cssColors.lbActiveColumnColor : cssColors.commonTextColor, null, fwW)
  return {
    key = id
    size = [cellWidth(width), FLEX]
    behavior = Behaviors.Button
    onClick = @() sendAction("column", { id })
    children = content
  }
}

function selectRow(idx) {
  setIfNew("selectedIdx", idx)
  sendAction("select")
}


function mkRow(row, idx, tableW) {
  let key = $"fileDialogRow{idx}"
  let fwW = fwWidth(row.cells, tableW)
  let cells = row.cells.map(@(cell, col) mkCell(cell, cssColors.activeTextColor, $"{key}_{col}", fwW))
  return function() {
    let isSelected = selectedIdxW.get() == idx
    return {
      watch = [selectedIdxW, hoveredKey]
      key
      size = [tableW, rowH]
      rendObj = ROBJ_BOX
      fillColor = isSelected ? cssColors.rowFocusBackgroundColor
        : hoveredKey.get() == key ? cssColors.rowHoverBackgroundColor
        : row.even ? cssColors.evenTrColor
        : 0
      borderWidth = isSelected ? [0, 0, dpPx, 0] : 0
      borderColor = cssColors.rowFocusForegroundColor
      behavior = Behaviors.Button
      onElemState = @(sf) setHovered(key, sf)
      onDetach = @() setHovered(key, 0)
      onClick = @() selectRow(idx)
      function onDoubleClick() {
        endPathEdit()
        sendAction("open")
      }
      flow = FLOW_HORIZONTAL
      children = cells
    }
  }
}


let mkTable = @(tableW) function() {
  let headerFwW = fwWidth(headerW.get(), tableW)
  return {
    watch = [rowsW, headerW]
    flow = FLOW_VERTICAL
    children = [{
      size = [tableW, headerH]
      flow = FLOW_HORIZONTAL
      children = headerW.get().map(@(cell) mkHeaderCell(cell, headerFwW))
    }].extend(rowsW.get().map(@(row, idx) mkRow(row, idx, tableW)))
  }
}

function mkFileDialogWindow() {
  let { title, needPadCursor } = fileDialogScreen.get()
  let scrollOffsY = Watched(0)
  function showRow(idx) {
    let top = headerH + idx * rowH
    let off = scrollOffsY.get()
    scrollOffsY.set(top < off ? top : top + rowH > off + bodyH ? top + rowH - bodyH : off)
    if (showConsoleButtons.get())
      moveCursorToKey($"fileDialogRow{idx}")
  }
  
  function stepRow(dir) {
    let count = rowsW.get().len()
    if (count == 0 || fileDialogScreen.get().hasMsgBox)
      return
    let idx = clamp((selectedIdxW.get() ?? -1) + dir, 0, count - 1)
    selectRow(idx)
    showRow(idx)
  }
  let rowHotkeys = [["^J:D.Down", @() stepRow(1)], ["^J:D.Up", @() stepRow(-1)]]
  
  function onFocusSeq(_) {
    let { isNameEditing } = fileDialogScreen.get()
    if (!isNameEditing && selectedIdxW.get() != null)
      showRow(selectedIdxW.get())
    else if (showConsoleButtons.get())
      moveCursorToKey(NAME_ID)
  }
  let navButton = iconButton("btn_navigation", "#ui/gameuiskin#table_score_icon", 0, "J:LS",
    "filesystem/btnNavigation", "toggleNav")
  let toolButtons = [
    iconButton("btn_backward", ARROW_ICON, 270, "J:R.Thumb.Left", "filesystem/btnBackward", "back", canBackW)
    iconButton("btn_forward", ARROW_ICON, 90, "J:R.Thumb.Right", "filesystem/btnForward", "forward", canForwardW)
    iconButton("btn_up", ARROW_ICON, 0, "J:LB", "filesystem/btnUp", "up")
  ]
  let goButton = iconButton("btn_refresh", ARROW_ICON, 90, "J:RB", "filesystem/btnGo", "refresh")
  let refreshButton = iconButton("btn_refresh", "#ui/gameuiskin#refresh.svg", 0, "J:RB", "filesystem/btnRefresh",
    "refresh")
  let pathBox = editBox({ id = PATH_ID, tooltip = @() loc("filesystem/directoryPathInput"),
      paddingInInput = true,
      onBlur = @() setIfNew("isPathEditing", false), onCancel = @(_) set_kb_focus(null),
      onReturn = @(_) sendAction("pathGo", { text = fileDialogScreen.get().pathText }) },
    pathTextW, @(_, text) setIfNew("pathText", text), [FLEX, btnH])
  let pathCrumbs = @() {
    watch = pathPartsW
    size = [FLEX, btnH]
    rendObj = ROBJ_BOX
    fillColor = cssColors.editboxColor
    borderColor = cssColors.editboxBorderColor
    borderWidth = dpPx
    behavior = Behaviors.Button
    onClick = focusPath
    padding = [0, 0, 0, pathPad]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    clipChildren = true
    children = pathPartsW.get().map(mkPathPart)
  }
  let pathHotkeys = [["^J:Y", @() fileDialogScreen.get().hasMsgBox ? null
    : isPathEditingW.get() ? set_kb_focus(null) : focusPath()]]
  let upHotkeys = freeze([["^Backspace", @() sendAction("up")]])
  let toolbar = @() {
    watch = [canToggleNavW, isPathEditingW]
    size = [FLEX, toolbarH]
    padding = [btnMargin, btnMargin, 0, btnMargin]
    flow = FLOW_HORIZONTAL
    gap = btnMargin
    hotkeys = upHotkeys
    children = [canToggleNavW.get() ? navButton : null].extend(toolButtons, [
      { size = [FLEX, btnH], hotkeys = pathHotkeys, children = isPathEditingW.get() ? pathBox : pathCrumbs }
      isPathEditingW.get() ? goButton : refreshButton
    ])
  }
  let navList = @() {
    watch = [isNavVisibleW, navItemsW]
    size = FLEX_V
    flow = FLOW_HORIZONTAL
    children = !isNavVisibleW.get() ? null : [
      { size = [navW, FLEX], flow = FLOW_VERTICAL, children = navItemsW.get().map(mkNavItem) }
      navSeparator
    ]
  }
  
  let contentHeight = Computed(@() headerH + rowsW.get().len() * rowH)
  let mkFileTable = @(width) scrollBox({ size = [width, bodyH], contentHeight, scrollOffsY },
    @(_innerW, _offset, _viewH) mkTable(width - barW))
  let fullTable = mkFileTable(innerW)
  let tableBesideNav = mkFileTable(innerW - navW - dpPx - 2 * separatorMargin)
  let fileTable = @() { watch = isNavVisibleW, children = isNavVisibleW.get() ? tableBesideNav : fullTable }
  let nameBox = editBox({ id = NAME_ID, tooltip = @() loc("filesystem/fileNameInput"),
      onFocus = @() setIfNew("isNameEditing", true), onBlur = @() setIfNew("isNameEditing", false),
      onCancel = @(_) set_kb_focus(null), onReturn = @(_) sendAction("nameGo") },
    fileNameW, function(_, text) {
      setIfNew("fileName", text)
      sendAction("fileName")
    }, [FLEX, btnH])
  let filterCombo = @() {
    watch = filterItemsW
    children = filterItemsW.get().len() == 0 ? null
      : comboBox({ id = "file_filter", options = filterItemsW.get(), hotkey = "J:RS", tooltip = loc("filesystem/filters") },
          filterIdxW, @(_, idx) sendAction("filter", { idx }), [filterW, btnH])
  }
  let nameHotkeys = [["^J:X", @() fileDialogScreen.get().hasMsgBox ? null
    : fileDialogScreen.get().isNameEditing ? set_kb_focus(null) : set_kb_focus(NAME_ID)]]
  let baseOpenButton = button({ id = "btn_open", text = openTextW, hotkey = JB.A, margin = 0 }, @() sendAction("open"))
  function openButton() {
    let desc = baseOpenButton()
    let click = desc.onClick
    return desc.__update({
      function onClick(evt = null) {
        if (evt?.devId != null)
          endPathEdit()
        click(evt)
      }
    })
  }
  return wndNavFrame({
    title
    width = wndW
    pos = wndPos
    navBarH = footerH
    onClose = @() sendAction("cancel")
    content = {
      size = [innerW, contentH]
      flow = FLOW_VERTICAL
      hotkeys = rowHotkeys
      function onAttach() {
        focusSeqW.subscribe(onFocusSeq)
        
        if (needPadCursor)
          moveCursorToKey("fileDialogRow0")
      }
      onDetach = @() focusSeqW.unsubscribe(onFocusSeq)
      children = [
        toolbar
        { size = [FLEX, bodyH], flow = FLOW_HORIZONTAL, children = [navList, fileTable] }
        { size = [FLEX, nameRowH], flow = FLOW_HORIZONTAL, hotkeys = nameHotkeys, children = [nameBox, filterCombo] }
      ]
    }
    navRight = [
      openButton
      button({ id = "btn_cancel", text = loc("mainmenu/btnCancel"), hotkey = JB.B, margin = 0 }, @() sendAction("cancel"))
    ]
  })
}


let fileDialogHost = mkScreenModalHost(WND_KEY, isOpenW,
  @() { onClick = @() null, hotkeys = null, children = [
    mkFileDialogWindow()
    
    mkGamercardTop({ onBack = @() sendAction("cancel"), skipDirPadNav = true })
    mkGamercardBottom({ skipDirPadNav = true })
  ] },
  @() sendAction("cancel"))

return freeze({ mkFileDialogWindow, fileDialogHost })
