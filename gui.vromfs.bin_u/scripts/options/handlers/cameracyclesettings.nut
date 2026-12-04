from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/options/optionsExt.nut" import registerOption
from "%scripts/options/optionsExtNames.nut" import USEROPT_CAMERA_CYCLE_SETTINGS, USEROPT_CAMERA_CYCLE_SETTINGS_HELICOPTER
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "%appGlobals/options/cameraCycleState.nut" import setCameraCycleField
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "gameplayOptions" import get_camera_cycle_blk
from "chard" import save_profile
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const CYCLE_ROWS = [
  { id = "tps", locId = "hotkeys/ID_CAMERA_TPS" }
  { id = "gunner", locId = "hotkeys/ID_CAMERA_GUNNER" }
  { id = "optic_sensor", locId = "options/cameraCycle/optic_sensor" }
  { id = "optic_pod", locId = "options/cameraCycle/optic_pod" }
  { id = "optic_seeker", locId = "options/cameraCycle/optic_seeker" }
  { id = "optic_laser", locId = "options/cameraCycle/optic_laser" }
  { id = "bomb", locId = "hotkeys/ID_CAMERA_BOMBVIEW" }
  { id = "fps", locId = "hotkeys/ID_CAMERA_FPS" }
  { id = "telescope", locId = "options/cameraCycle/telescope" }
  { id = "virtual_fps", locId = "hotkeys/ID_CAMERA_VIRTUAL_FPS" }
]

let getClassName = @(isHelicopter) isHelicopter ? "helicopter" : "aircraft"

function readCycle(blk) {
  let rows = []
  for (local i = 0; i < (blk?.paramCount() ?? 0); i++) {
    let id = blk.getParamName(i)
    let isEnabled = blk.getParamValue(i)
    let cfg = CYCLE_ROWS.findvalue(@(r) r.id == id)
    if (cfg != null && type(isEnabled) == "bool" && rows.findindex(@(r) r.id == id) == null)
      rows.append({ id, locId = cfg.locId, isEnabled })
  }
  foreach (cfg in CYCLE_ROWS)
    if (rows.findindex(@(r) r.id == cfg.id) == null)
      rows.append({ id = cfg.id, locId = cfg.locId, isEnabled = true })
  return rows
}

function writeCycle(isHelicopter, rows) {
  let cycleBlk = get_camera_cycle_blk()
  let className = getClassName(isHelicopter)
  cycleBlk.removeBlock(className)
  if (rows.len() == 0)
    return
  let blk = cycleBlk.addBlock(className)
  foreach (r in rows)
    blk.addBool(r.id, r.isEnabled)
}


let CameraCycleSettings = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/empty.blk"
  isHelicopter = false
  rows = null
  pendingRows = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "cameraCycle" }]

  function initScreen() {
    this.rows = readCycle(get_camera_cycle_blk().getBlockByName(getClassName(this.isHelicopter)))
    setCameraCycleField("title",
      loc(this.isHelicopter ? "options/cameraCycle/helicopter" : "options/cameraCycle/aircraft"))
    this.updateView()
  }

  function updateView() {
    setCameraCycleField("rows", this.rows.map(@(r) {
      id = r.id, label = loc(r.locId), isEnabled = r.isEnabled }))
  }

  function onSetEnabled(id, value) {
    let row = this.rows.findvalue(@(r) r.id == id)
    if (row == null)
      return
    row.isEnabled = value
    this.pendingRows = this.rows
    this.updateView()
  }

  function onMove(id, dir) {
    let { rows } = this
    let idx = rows.findindex(@(r) r.id == id)
    if (idx == null || idx + dir < 0 || idx + dir >= rows.len())
      return
    rows.insert(idx + dir, rows.remove(idx))
    this.pendingRows = rows
    this.updateView()
  }

  function onResetToDefaults() {
    this.rows = readCycle(null)
    this.pendingRows = []
    this.updateView()
  }

  function goBack() {
    if (this.pendingRows != null) {
      writeCycle(this.isHelicopter, this.pendingRows)
      save_profile(false)
    }
    BaseGuiHandlerWT.goBack.call(this)
  }
}
register_gui_handler("CameraCycleSettings", CameraCycleSettings)

subscribeScreenActions("cameraCycle.action", CameraCycleSettings, {
  setEnabled = @(h, p) h.onSetEnabled(p.id, p.value)
  move = @(h, p) h.onMove(p.id, p.dir)
  onResetToDefaults = @(h, _) h.onResetToDefaults()
  goBack = @(h, _) h.goBack()
}.map(whenNoModals))

let openCameraCycleSettings = @(p) handlersManager.loadHandler(CameraCycleSettings, p)

addListenersWithoutEnv({
  OpenCameraCycleSettings = openCameraCycleSettings
})

let mkFillCameraCycleOption = @(id, funcName) function(_optionId, descr, _context) {
  descr.id = id
  descr.controlType = optionControlType.BUTTON
  descr.funcName <- funcName
  descr.delayed <- true
  descr.text <- loc("options/cameraCycle")
  descr.title = descr.text
  descr.showTitle <- false
}

registerOption(USEROPT_CAMERA_CYCLE_SETTINGS,
  mkFillCameraCycleOption("camera_cycle_settings", "onCameraCycleSettings"))
registerOption(USEROPT_CAMERA_CYCLE_SETTINGS_HELICOPTER,
  mkFillCameraCycleOption("camera_cycle_settings_helicopter", "onCameraCycleSettingsHelicopter"))

return freeze({ openCameraCycleSettings })
