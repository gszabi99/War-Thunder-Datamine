import "%scripts/time.nut" as time
import "%scripts/sqDagui/framework/progressMsg.nut" as progressMsg
import "DataBlock" as DataBlock
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
import "%scripts/fileDialog/dargDialogBridge.nut" as mkDargDialogBridge
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%appGlobals/fileDialog/saveDataState.nut" import saveDataScreen, setSaveDataField, resetSaveDataScreen
from "%scripts/dagui_library.nut" import *

const SAVEDATA_PROGRESS_MSG_ID = "SAVEDATA_IO_OPERATION"
const LOCAL_SORT_ENTITIES_ID = "saveDataLastSort"

let buttonCalls = freeze({
  btn_delete = @(h) h.onBtnDelete()
  btn_load = @(h) h.onBtnLoad()
  btn_save = @(h) h.onBtnSave()
  btn_rewrite = @(h) h.onBtnRewrite()
})

let actions = freeze({
  sort = @(d, p) d.onChangeSortParam(p.idx)
  function button(d, p) {
    setSaveDataField("lastButtonId", p.id)
    buttonCalls?[p.id](d)
  }
  
  function close(d, _) {
    let { isEditFocused, fileName } = saveDataScreen.get()
    if (isEditFocused && fileName != "")
      setSaveDataField("fileName", "")
    else
      d.onCancel()
  }
  detach = @(d, _) d.onCancel()
})
let bridge = mkDargDialogBridge("saveData.action", setSaveDataField, @() saveDataScreen.get().focusSeq, actions,
  { detach = true })


let SaveDataDialog = class {
  getSaveDataContents = null

  doLoad = null
  doSave = null
  doDelete = null
  doCancel = null

  entries = []
  createEntry = @(comment = "", path = "", mtime = 0) { comment = comment, path = path, mtime = mtime }

  sortParams = [
    { id = "releaseDate", param = "mtime", asc = true }
    { id = "releaseDate", param = "mtime", asc = false }
    { id = "name", param = "comment", asc = true }
    { id = "name", param = "comment", asc = false }
  ]

  isValid = @() bridge.isCurrent(this)

  function goBack() {
    if (!bridge.release(this))
      return
    resetSaveDataScreen()
  }

  function initScreen() {
    if (!this.getSaveDataContents) {
      script_net_assert_once("SaveDataDialog: no listing function",
                               "SaveDataDialog: no mandatory listing function")
      this.goBack()
      return
    }

    resetSaveDataScreen()
    setSaveDataField("sortItems", this.sortParams.map(@(p) { param = p.param, text = "{0} ({1})".subst(
      loc($"items/sort/{p.id}"), loc(p.asc ? "items/sort/ascending" : "items/sort/descending")) }))
    setSaveDataField("sortIdx", loadLocalByAccount(LOCAL_SORT_ENTITIES_ID, 0))
    setSaveDataField("canLoad", this.doLoad != null)
    setSaveDataField("canDelete", this.doDelete != null)
    setSaveDataField("needPadCursor", !is_mouse_last_time_used())
    setSaveDataField("isOpen", true)
    this.requestEntries()
  }

  function showWaitAnimation(show) {
    if (show)
      progressMsg.create(SAVEDATA_PROGRESS_MSG_ID, null)
    else
      progressMsg.destroy(SAVEDATA_PROGRESS_MSG_ID)
  }

  function onReceivedSaveDataListing(blk) {
    if (!this.isValid())
      return

    this.entries.clear()
    foreach (_id, meta in blk) {
      if (meta instanceof DataBlock)
        this.entries.append({ path = meta.path, comment = meta.comment, mtime = meta.mtime })
    }
    this.showWaitAnimation(false)

    this.updateEntriesList()
  }

  function updateEntriesList() {
    let { param, asc } = this.sortParams[saveDataScreen.get().sortIdx]
    this.entries.sort(@(a, b) (asc ? 1 : -1) * (a[param] <=> b[param]))
    let isEntryLoaded = this.isEntryLoaded
    
    setSaveDataField("selectedIdx", min(saveDataScreen.get().hoveredIdx ?? 0, max(0, this.entries.len() - 1)))
    setSaveDataField("rows", this.entries.map(@(e) {
      comment = e.comment, mtimeText = time.buildTabularDateTimeStr(e.mtime), isLoaded = isEntryLoaded(e) }))
    setSaveDataField("listings", saveDataScreen.get().listings + 1)
  }

  function requestEntries() {
    this.showWaitAnimation(true)
    let cb = Callback(this.onReceivedSaveDataListing, this)
    this.getSaveDataContents(@(blk) cb(blk))
  }

  function onChangeSortParam(idx) {
    saveLocalByAccount(LOCAL_SORT_ENTITIES_ID, idx)
    setSaveDataField("sortIdx", idx)
    this.updateEntriesList()
  }

  isEntryLoaded = @(entry) entry && entry.path != "" && entry.comment != ""

  getSelectedEntry = @() this.entries?[saveDataScreen.get().selectedIdx]

  function onBtnDelete() {
    let curEntry = this.getSelectedEntry()
    if (!curEntry)
      return

    log("SAVE DIALOG: onBtnDelete for entry")
    debugTableData(curEntry)

    scene_msg_box("savedata_delete_msg_box",
                    null,
                    loc("save/confirmDelete", { name = curEntry.comment }),
                    [["yes", Callback(@() this.doDelete(curEntry), this)], ["no", function() {}]],
                    "no",
                    { cancel_fn = @() null })
  }

  function onBtnSave() {
    let entryName = saveDataScreen.get().fileName
    if (entryName == "") {
      showInfoMsgBox(loc("save/saveNameMissing"))
      return
    }

    let entry = this.entries.findvalue(@(e) e.comment == entryName) ?? this.createEntry(entryName)
    log("SAVE DIALOG: onBtnSave for entry:")
    debugTableData(entry)

    if (entry.path == "")
      this.doSave(entry)
    else
      this.doRewrite(entry)
  }

  function onBtnRewrite() {
    let selectedEntry = this.getSelectedEntry()
    if (!selectedEntry)
      return

    log("SAVE DIALOG: onBtnRewrite for entry:")
    debugTableData(selectedEntry)
    this.doRewrite(selectedEntry)
  }

  function doRewrite(entry) {
    scene_msg_box("savedata_overwrite_msg_box",
      null,
      loc("save/confirmOverwrite", { name = entry.comment }),
      [
        ["yes", Callback(@() this.doSave(entry), this)],
        ["no", @() null]
      ],
      "no",
    { cancel_fn = @() null })
  }

  function onBtnLoad() {
    let curEntry = this.getSelectedEntry()
    if (!curEntry)
      return

    log("SAVE DIALOG: onBtnLoad for entry:")
    debugTableData(curEntry)

    scene_msg_box("savedata_confirm_load_msg_box",
                    null,
                    loc("save/confirmLoad", { name = curEntry.comment }),
                    [["yes", Callback(@() this.doLoad(curEntry), this)], ["no", function() {}]],
                    "no",
                    { cancel_fn = @() null })
  }

  function onCancel() {
    if (this.doCancel)
      this.doCancel()
    this.goBack()
  }
}

function openSaveDataDialog(dialog) {
  bridge.open(dialog)
  dialog.initScreen()
}

return freeze({ SaveDataDialog, openSaveDataDialog })
