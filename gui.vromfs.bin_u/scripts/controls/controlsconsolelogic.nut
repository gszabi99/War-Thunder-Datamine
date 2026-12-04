from "%scripts/options/optionsExt.nut" import set_option, get_option
from "%scripts/options/optionsExtNames.nut" import USEROPT_INVERTY, USEROPT_INVERTY_TANK, USEROPT_INVERTY_HUMAN, USEROPT_INVERTCAMERAY, USEROPT_MOUSE_AIM_SENSE, USEROPT_ZOOM_SENSE, USEROPT_GUNNER_INVERTY
  , USEROPT_GUNNER_VIEW_SENSE, USEROPT_HEADTRACK_ENABLE, USEROPT_HEADTRACK_SCALE_X, USEROPT_HEADTRACK_SCALE_Y
from "%scripts/controls/startControls.nut" import switchControlsMode
from "%scripts/help/helpWnd.nut" import gui_modal_help
from "%sqstd/platform.nut" import is_xbox
from "mission" import get_game_mode
from "%scripts/dagui_natives.nut" import ps4_headtrack_get_enable, ps4_headtrack_calibrate, ps4_headtrack_is_attached, ps4_headtrack_is_active
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET




let getControlsConsoleOptions = @() [
  [USEROPT_INVERTY, "spinner"],
  [USEROPT_INVERTY_TANK, "spinner"],
  [USEROPT_INVERTY_HUMAN, "spinner"],
  [USEROPT_INVERTCAMERAY, "spinner"],
  [USEROPT_MOUSE_AIM_SENSE, "slider"],
  [USEROPT_ZOOM_SENSE, "slider"],
  [USEROPT_GUNNER_INVERTY, "spinner"],
  [USEROPT_GUNNER_VIEW_SENSE, "slider"],
  [USEROPT_HEADTRACK_ENABLE, "spinner", ps4_headtrack_is_attached()],
  [USEROPT_HEADTRACK_SCALE_X, "slider", ps4_headtrack_is_attached()],
  [USEROPT_HEADTRACK_SCALE_Y, "slider", ps4_headtrack_is_attached()]
]

function openControlsConsoleHelp(owner) {
  owner.applyFunc = function(optionsHandler) {
    gui_modal_help(HELP_CONTENT_SET.CONTROLS)
    optionsHandler.applyFunc = null
  }
  owner.applyOptions()
}

function checkHeadtrackRows(owner) {
  let show = ps4_headtrack_is_attached() && ps4_headtrack_get_enable()
  foreach (o in [USEROPT_HEADTRACK_SCALE_X, USEROPT_HEADTRACK_SCALE_Y])
    owner.showOptionRow(get_option(o), show)
  owner.showSceneItem("btn_calibrate", show)
}

function changeHeadtrackEnable(owner, obj) {
  let option = owner.get_option_by_id(obj?.id)
  if (!option)
    return

  set_option(option.type, obj.getValue(), option)
  checkHeadtrackRows(owner)
}

function switchToAdvancedControls(owner) {
  owner.changeControlsMode = true
  owner.backSceneParams = { eventbusName = "gui_start_advanced_controls" }
  switchControlsMode(false)
  owner.goBack()
}

function updateControlsConsoleButtons(owner) {
  owner.showSceneItem("btn_controlsWizard", hasFeature("ControlsPresets") && get_game_mode() != GM_TRAINING && !is_xbox)
  owner.showSceneItem("btn_controlsHelp", hasFeature("ControlsHelp"))
  owner.enableSceneItem("btn_calibrate", ps4_headtrack_is_active())
}

function checkHeadtrackActive(owner) {
  if (owner.lastHeadtrackActive == ps4_headtrack_is_active())
    return

  owner.lastHeadtrackActive = ps4_headtrack_is_active()
  updateControlsConsoleButtons(owner)
}

function calibrateHeadtrack(owner) {
  if (!ps4_headtrack_is_attached())
    return

  if (!ps4_headtrack_is_active()) {
    owner.msgBox("not_available", loc("options/headtrack_camera_not_work"), [["ok", function() {} ]], "ok", { cancel_fn = function() {} })
    return
  }

  owner.msgBox("calibrate", loc("msg/headtrack_calibrate"),
    [["ok", function() { ps4_headtrack_calibrate() } ]],
    "ok", { cancel_fn = function() {} })
}

return freeze({
  getControlsConsoleOptions
  openControlsConsoleHelp
  checkHeadtrackRows
  changeHeadtrackEnable
  switchToAdvancedControls
  updateControlsConsoleButtons
  checkHeadtrackActive
  calibrateHeadtrack
})
