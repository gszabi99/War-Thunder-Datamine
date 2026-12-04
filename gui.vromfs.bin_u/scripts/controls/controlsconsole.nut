from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/options/dargOptionsModal.nut" import DargOptionsModal
from "%scripts/breadcrumb.nut" import setBreadcrumbGoBackParams, getBackSceneName
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/controls/controlsUtils.nut" import gui_modal_controlsWizard
from "dagor.workcycle" import setInterval, clearTimer
from "%scripts/dagui_natives.nut" import ps4_headtrack_is_active
from "%appGlobals/controls/controlsConsoleState.nut" import controlsConsoleScreenModel, setControlsConsoleField,
  resetControlsConsoleScreen
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/controls/controlsConsoleLogic.nut" import getControlsConsoleOptions, openControlsConsoleHelp,
  checkHeadtrackRows, changeHeadtrackEnable, switchToAdvancedControls, updateControlsConsoleButtons,
  checkHeadtrackActive, calibrateHeadtrack
from "%scripts/dagui_library.nut" import *

const HEADTRACK_CHECK_SEC = 1.0
let buttonCalls = freeze({
  btn_back = @(h) h.goBack()
  btn_apply = @(h) h.onApply(null)
  btn_switchMode = @(h) h.onSwitchModeButton()
  btn_controlsHelp = @(h) h.onControlsHelp()
  btn_calibrate = @(h) h.onCalibrate()
  btn_controlsWizard = @(_) gui_modal_controlsWizard()
})


let ControlsConsole = class (DargOptionsModal) {
  wndType = handlerType.BASE
  sceneBlkName = "%gui/options/optionsDargShell.blk"
  sceneNavBlkName = null
  screenModel = controlsConsoleScreenModel
  
  needVoiceChat = false

  changeControlsMode = false
  options = null
  lastHeadtrackActive = false
  checkHeadtrack = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "controlsConsole" }]

  function initScreen() {
    setBreadcrumbGoBackParams(this)
    resetControlsConsoleScreen()
    setControlsConsoleField("backSceneName", getBackSceneName())
    this.options = getControlsConsoleOptions()
    this.publishOptions(this.options)

    checkHeadtrackRows(this)
    this.updateButtons()

    this.lastHeadtrackActive = ps4_headtrack_is_active()
    this.checkHeadtrack = this.onUpdate.bindenv(this)
    setInterval(HEADTRACK_CHECK_SEC, this.checkHeadtrack)
  }

  function onDestroy() {
    clearTimer(this.checkHeadtrack)
  }

  onControlsHelp = @() openControlsConsoleHelp(this)
  onHeadtrackEnableChange = @(obj) changeHeadtrackEnable(this, obj)
  onSwitchModeButton = @() switchToAdvancedControls(this)
  updateButtons = @() updateControlsConsoleButtons(this)
  onUpdate = @() checkHeadtrackActive(this)
  onCalibrate = @() calibrateHeadtrack(this)
}
register_gui_handler("ControlsConsole", ControlsConsole)

let controlsConsoleActions = {
  changeValue = @(h, p) h.setControlValue(p.id, p.value)
  button = @(h, p) buttonCalls?[p.id](h)
}.map(whenNoModals)
subscribeScreenActions("controlsConsole.action", ControlsConsole, controlsConsoleActions)

return freeze({ controlsConsoleActions })
