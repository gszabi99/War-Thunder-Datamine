from "%scripts/fileDialog/fileDialog.nut" import FileDialog
from "%scripts/dargScreenBridge.nut" import locText
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used, dgs_get_argv
import "%scripts/fileDialog/dargDialogBridge.nut" as mkDargDialogBridge
from "%appGlobals/fileDialog/fileDialogState.nut" import fileDialogScreen, setFileDialogField, resetFileDialogScreen
from "%scripts/dagui_library.nut" import *

let localizeCell = @(cell) { ...cell, text = locText(cell?.text), tooltip = locText(cell?.tooltip) }

let actions = {
  toggleNav = @(d, _) d.onNavigation()
  nav = @(d, p) d.onNavItem(p.id)
  back = @(d, _) d.onBack()
  forward = @(d, _) d.onForward()
  up = @(d, _) d.onUp()
  refresh = @(d, _) d.onRefresh()
  pathPart = @(d, p) d.onDirPathPartClick({ id = p.id })
  pathGo = @(d, p) d.openFileOrDir(p.text)
  column = @(d, p) d.onFileTableColumnClick({ id = p.id })
  select = @(d, _) d.updateSelectedFileName()
  fileName = @(d, _) d.onFileNameEditBoxChangeValue()
  nameGo = @(d, _) d.onFileNameEditBoxActivate()
  filter = @(d, p) d.onFilterIdx(p.idx)
  open = @(d, _) d.onOpen()
  cancel = @(d, _) d.onCancel()
}
let bridge = mkDargDialogBridge("fileDialog.action", setFileDialogField, @() fileDialogScreen.get().focusSeq, actions)



let DargFileDialog = class (FileDialog) {
  hasView = @() true
  isValid = @() bridge.isCurrent(this)

  function goBack() {
    if (!bridge.release(this))
      return
    resetFileDialogScreen()
  }

  
  setFocusToFileTable = @() null
  setTitle = @(text) setFileDialogField("title", text)
  isPathBoxFocused = @() fileDialogScreen.get().isPathEditing
  isNameBoxFocused = @() fileDialogScreen.get().isNameEditing
  getTypedFileName = @() fileDialogScreen.get().fileName
  getTypedDirPath = @() fileDialogScreen.get().isPathEditing ? fileDialogScreen.get().pathText : this.dirPath
  getSelectedRowId = @() fileDialogScreen.get().rows?[fileDialogScreen.get().selectedIdx].row_id
  
  function selectTableRow(rowIdx) {
    setFileDialogField("selectedIdx", rowIdx - 1)
    this.updateSelectedFileName()
  }

  
  function fillDirPathObj(_forceUpdate = false) {
    setFileDialogField("dirPath", this.dirPath)
    setFileDialogField("pathText", this.dirPath)
    setFileDialogField("pathParts", this.getDirPathParts())
  }

  fillFileNameObj = @() setFileDialogField("fileName", this.fileName)

  function fillFileTableObj(forceUpdate = false) {
    if (!forceUpdate && this.fileTableObjFilledPath == this.dirPath
        && this.fileTableObjFilledFilter == this.currentFilter)
      return
    this.fileTableObjFilledPath = this.dirPath
    this.fileTableObjFilledFilter = this.currentFilter

    let { rows } = this.getFileTableView()
    let { visibleColumns } = this
    setFileDialogField("header",
      rows[0].cells.map(@(cell, idx) { ...localizeCell(cell), width = visibleColumns[idx].column?.width }))
    setFileDialogField("rows", rows.slice(1).map(@(row) { ...row, cells = row.cells.map(localizeCell) }))
    setFileDialogField("selectedIdx", null)
    this.restoreLastSelectedFile()
  }

  function fillNavListObj(forceUpdate = false) {
    if (forceUpdate || !this.isNavListObjFilled) {
      this.isNavListObjFilled = true
      setFileDialogField("navItems", this.getNavItems().map(@(item) {
        id = item.id, text = locText(item.itemText), isChapter = item.isChapter, hasPath = item.itemIcon != ""
      }))
    }
    setFileDialogField("isNavVisible", this.isNavigationVisible)
    setFileDialogField("canToggleNav", this.isNavigationToggleAllowed)
  }

  function fillFiltersObj(_forceUpdate = false) {
    let texts = this.filters.len() < 2 ? []
      : this.getFilterItems().map(@(f) f.isAllFiles ? $"{loc("filesystem/allFiles")} (*.*)"
          : $"{loc("filesystem/file")} {f.fileExtensionUpper} (*.{f.fileExtension})")
    setFileDialogField("filters", texts)
    setFileDialogField("filterIdx", this.filters.indexof(this.currentFilter) ?? 0)
  }

  function updateButtons() {
    setFileDialogField("openText", this.getOpenButtonText())
    setFileDialogField("canBack", this.dirHistoryBefore.len() > 0)
    setFileDialogField("canForward", this.dirHistoryAfter.len() > 0)
  }

  function onNavItem(id) {
    let path = this.cachedPathByNavItemId?[id]
    if (path != null && path != this.dirPath)
      this.openDirectory(path)
  }

  function onFilterIdx(idx) {
    let filter = this.filters?[idx]
    if (filter == null || filter == this.currentFilter)
      return
    this.currentFilter = filter
    setFileDialogField("filterIdx", idx)
    this.fillFileTableObj(true)
  }
}

function openDargFileDialog(params) {
  
  if (dgs_get_argv("noshell"))
    return
  let dialog = DargFileDialog(get_cur_gui_scene(), params)
  bridge.open(dialog)
  setFileDialogField("needPadCursor", !is_mouse_last_time_used())
  dialog.initScreen()
  if (bridge.isCurrent(dialog))
    setFileDialogField("isOpen", true)
}

return freeze({ openDargFileDialog })
