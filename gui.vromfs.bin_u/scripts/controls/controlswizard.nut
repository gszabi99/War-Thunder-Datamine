from "dagor.workcycle" import defer, setInterval, clearTimer
from "dagor.time" import get_time_msec
from "eventbus" import eventbus_subscribe
from "modules" import on_module_unload
from "chard" import save_profile
from "%appGlobals/controls/controlsWizardState.nut" import controlsWizard, wizardAxisValue, wizardInputText, wizardAxisName,
  wizardDaguiModal
from "%scripts/dargScreenBridge.nut" import mkComboItems, resolveColorTags
from "%scripts/controls/controlsConsts.nut" import MAX_SHORTCUTS, CONTROL_TYPE
from "%sqstd/platform.nut" import isSony, isXbox
from "%scripts/controls/activeInputDevice.nut" import locByInputDevice
from "%scripts/help/helpPreview.nut" import showHelpPreview, closeHelpPreview
from "%scripts/controls/controlsUtils.nut" import getControlsPresetBySelectedType, canChangeHelpersMode
from "%scripts/controls/controlsType.nut" import openWizardHost
from "%scripts/controls/controlsCompatibility.nut" import joystickSetCurSettings, setShortcutsAndSaveControls, joystickGetCurSettings, getShortcuts
from "%scripts/options/optionsExt.nut" import set_option, get_option
from "%scripts/options/optionsExtNames.nut" import USEROPT_HELPERS_MODE, USEROPT_VIEWTYPE, USEROPT_HELPERS_MODE_GM, USEROPT_CONTROLS_PRESET
from "%scripts/controls/controlsState.nut" import getCurControlsPreset, setPreviewControlsPresetByName, isPresetChanged
from "%scripts/controls/controlsPresets.nut" import getControlsPresetFilename
from "%scripts/controls/controlsManager.nut" import commitControls
from "%scripts/controls/controlsTypeUtils.nut" import applyJoyPresetXchange
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv, broadcastEvent
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "math" import abs, ceil, fabs, floor
from "globalEnv" import ControlHelpersMode
from "steam" import steam_is_overlay_active
from "controls" import isXInputDevice, setBindMode
from "%globalScripts/inputDeviceConsts.nut" import *
from "%scripts/dagui_natives.nut" import joystick_get_default, is_axis_digital, get_axis_index
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "app" import isAppActive
from "types" import String, Array, Integer

let { recommendedControlPresets } = require("%scripts/controls/controlsUtils.nut")
let { getLocalizedControlName, remapAxisName, getShortcutText, addHotkeyTxt } = require("%scripts/controls/controlsVisual.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const INPUT_TIMER_SEC = 0.03
const KEY_ESCAPE = 1
const XINPUT_START = 4
const MAX_WIZARD_INPUTS = 3
const DEVICES = {
  keyboard = STD_KEYBOARD_DEVICE_ID
  mouse = STD_MOUSE_DEVICE_ID
  joystick = JOYSTICK_DEVICE_0_ID
}

local activeWizard = null
local lastSessionId = 0

let aircraft_controls_wizard_config = [
  { id = "helpers_mode"
    type = CONTROL_TYPE.LISTBOX
    optionType = USEROPT_HELPERS_MODE
    isFilterObj = true
    skipAllBefore = [null, "msg/use_mouse_for_control", "msg/use_mouse_for_control", "msg/use_mouse_for_control"]
  }
    { id = "msg_defaults",
      text = loc("msg/mouseAimDefaults"),
      type = CONTROL_TYPE.MSG_BOX,
      options = ["#options/resetToDefaults", "#options/no"],
      defValue = 1,
      skipAllBefore = [null, "ID_BASIC_CONTROL_HEADER"]
    }
    { id = "msg_wasd_type",
      getText = @() locByInputDevice("controls/askKeyboardWasdType"),
      type = CONTROL_TYPE.MSG_BOX
      options = recommendedControlPresets.map(@(name) $"#msgbox/btn_{name}")
      defValue = 1,
      onButton = function(value) {
        let cType = recommendedControlPresets[value]
        let preset = getControlsPresetBySelectedType(cType)
        this.applyPreset(preset.fileName)
      }
    }
  { id = "msg/use_mouse_for_control", type = CONTROL_TYPE.MSG_BOX
    filterHide = [ControlHelpersMode.EM_MOUSE_AIM]
    needSkip = @() (isSony || isXbox)
    options = ["controls/useMouseControl", "controls/useMouseView", "controls/UseMouseNone"],
    skip = [null, null, ["msg/mouseWheelAction", "ID_CAMERA_NEUTRAL"]]
    onButton = function(value) {
      this.curJoyParams.setMouseAxis(0, ["ailerons", "camx", ""][value])
      this.curJoyParams.setMouseAxis(1, ["elevator", "camy", ""][value])
      this.curJoyParams.mouseJoystick = value == 0;
    }
  }


  { id = "ID_BASIC_CONTROL_HEADER", type = CONTROL_TYPE.HEADER }
    { id = "elevator", type = CONTROL_TYPE.AXIS, isVertical = true, showInverted = function() { return true }, msgType = "_elevator"
      images = ["wizard_elevator_up", "wizard_elevator_down"] }
    { id = "ailerons", type = CONTROL_TYPE.AXIS, msgType = "_horizontal"
      images = ["wizard_ailerons_right", "wizard_ailerons_left"] }
    { id = "rudder", type = CONTROL_TYPE.AXIS, msgType = "_horizontal"
      images = ["wizard_rudder_right", "wizard_rudder_left"] }
    { id = "throttle", type = CONTROL_TYPE.AXIS, isVertical = true,
      images = ["wizard_throttle_up", "wizard_throttle_down"]
      isSlider = true
      onAxisDone = function(isAxis, isSkipped) {
          if (isSkipped) {
            this.skipList.append("msg/holdThrottleForWEP")
            return
          }
          if (isAxis) {
            this.curJoyParams.holdThrottleForWEP = false
            this.skipList.append("msg/holdThrottleForWEP")
          }
          let axis = this.curJoyParams.getAxis(get_axis_index("throttle"))
          axis.relative = !isAxis
          commitControls()
        }
      skip = ["msg/holdThrottleForWEP"] 
    }
    { id = "msg/holdThrottleForWEP", type = CONTROL_TYPE.MSG_BOX
      options = ["#options/yes", "#options/no", "options/skip"],
      onButton = function(value) { if (value < 2) this.curJoyParams.holdThrottleForWEP = value == 0 }
    }
    "ID_IGNITE_BOOSTERS"
    "ID_FIRE_MGUNS"
    "ID_FIRE_CANNONS"
    "ID_BAY_DOOR"
    "ID_BOMBS"
    "ID_ROCKETS"
    "ID_WEAPON_LOCK"
    "ID_AGM_LOCK"
    "ID_GUIDED_BOMBS_LOCK"
    "ID_FLARES"
    "ID_COUNTERMEASURES_FLARES"
    "ID_COUNTERMEASURES_CHAFF"
    


    "ID_FUEL_TANKS"
    "ID_AIR_DROP"
    "ID_SENSOR_SWITCH"
    "ID_SENSOR_TYPE_SWITCH"
    "ID_SENSOR_MODE_SWITCH"
    "ID_SENSOR_ACM_SWITCH"
    "ID_SENSOR_SCAN_PATTERN_SWITCH"
    "ID_SENSOR_STABILIZATION_SWITCH"
    "ID_SENSOR_DIRECTION_AXES_RESET"
    "ID_SENSOR_RANGE_SWITCH"
    "ID_SENSOR_TARGET_SWITCH"
    "ID_SENSOR_TARGET_LOCK"
    { id = "weapon_aim_heading", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", buttonRelative = true }
    { id = "weapon_aim_pitch",   type = CONTROL_TYPE.AXIS, isVertical = true,       buttonRelative = true }
    "ID_RELOAD_GUNS"
    "ID_GEAR"
    { id = "ID_AIR_BRAKE", filterShow = [ControlHelpersMode.EM_REALISTIC, ControlHelpersMode.EM_FULL_REAL] }
    "ID_FLAPS"
    "ID_LOCK_TARGET"
    "ID_TOGGLE_LASER_DESIGNATOR"
    "ID_NEXT_TARGET"
    "ID_PREV_TARGET"
    "ID_TACTICAL_MAP"
    "ID_MPSTATSCREEN"
    "ID_TOGGLE_CHAT_TEAM"
    "ID_TOGGLE_CHAT"


  { id = "ID_VIEW_CONTROL_HEADER", type = CONTROL_TYPE.HEADER }
    { id = "msg/viewControl", type = CONTROL_TYPE.MSG_BOX
      options = ["#options/yes", "#options/no"], 
      skipAllBefore = [null, "ID_FULL_AERODYNAMICS_HEADER"]
    }

    { id = "viewtype", type = CONTROL_TYPE.MSG_BOX
      optionType = USEROPT_VIEWTYPE
    }
    "ID_CAMERA_DEFAULT"
    { id = "camx", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", relSens = 0.75
      images = ["wizard_camx_right", "wizard_camx_left"]
      axesList = ["camx", "turret_x"]
      filterHide = [ControlHelpersMode.EM_MOUSE_AIM] }
    { id = "camy", type = CONTROL_TYPE.AXIS, isVertical = true, relSens = 0.75
      images = ["wizard_camy_up", "wizard_camy_down"]
      axesList = ["camy", "turret_y"]
      filterHide = [ControlHelpersMode.EM_MOUSE_AIM] }
    { id = "msg/relative_camera_axis", type = CONTROL_TYPE.MSG_BOX
      options = ["#options/yes", "#options/no"],
      skip = ["neutral_cam_pos", null]
      onButton = function(value) {
        foreach (a in ["camx", "camy", "turret_x", "turret_y"]) {
          let axis = this.curJoyParams.getAxis(get_axis_index(a))
          axis.relative = value != 0
          axis.innerDeadzone = (value != 0) ? 0.25 : 0.05
        }
        commitControls()
      }
    }
      { id = "neutral_cam_pos", type = CONTROL_TYPE.SHORTCUT_GROUP
        shortcuts = ["camx_rangeSet", "camy_rangeSet", "turret_x_rangeSet", "turret_y_rangeSet"]
      }
    "ID_TOGGLE_VIEW"
    "ID_TARGET_CAMERA"

      
      { id = "msg/mouseWheelAction", type = CONTROL_TYPE.MSG_BOX
        options = ["controls/none", "controls/zoom", "controls/throttle"], defValue = 1
        onButton = function(value) {
          this.curJoyParams.setMouseAxis(2, ["", "zoom", "throttle"][value])
        }
      }
      "ID_CAMERA_NEUTRAL" 

    "ID_ZOOM_TOGGLE"
    { id = "zoom", type = CONTROL_TYPE.AXIS, filterHide = [ControlHelpersMode.EM_MOUSE_AIM]
      isSlider = true }
    { id = "msg/trackIR", type = CONTROL_TYPE.MSG_BOX
      filterHide = [ControlHelpersMode.EM_MOUSE_AIM]
      options = ["#options/yes", "#options/no", "options/skip"], defValue = 1
      skip = [null, "trackIrZoom", "trackIrZoom"]
    }
      { id = "trackIrZoom", type = CONTROL_TYPE.MSG_BOX
        filterHide = [ControlHelpersMode.EM_MOUSE_AIM]
        options = ["#options/yes", "#options/no"]
        onButton = function(value) { if (value < 2) this.curJoyParams.trackIrZoom = value == 0 }
      }


  { id = "ID_FULL_AERODYNAMICS_HEADER", type = CONTROL_TYPE.HEADER
    filterShow = [ControlHelpersMode.EM_FULL_REAL]
  }
    { id = "ID_TRIM", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_TRIM_RESET", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_TRIM_SAVE", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "helicopter_trim_elevator", type = CONTROL_TYPE.AXIS, isVertical = true, buttonRelative = true
      images = ["wizard_elevator_up", "wizard_elevator_down"]
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "helicopter_trim_ailerons", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", buttonRelative = true
      images = ["wizard_ailerons_right", "wizard_ailerons_left"]
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "helicopter_trim_rudder", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", buttonRelative = true
      images = ["wizard_rudder_right", "wizard_rudder_left"]
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "trim_elevator", type = CONTROL_TYPE.AXIS, isVertical = true, buttonRelative = true
      images = ["wizard_elevator_up", "wizard_elevator_down"]
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "trim_ailerons", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", buttonRelative = true
      images = ["wizard_ailerons_right", "wizard_ailerons_left"]
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "trim_rudder", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", buttonRelative = true
      images = ["wizard_rudder_right", "wizard_rudder_left"]
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_FLAPS_DOWN", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_FLAPS_UP", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "brake_right",  type = CONTROL_TYPE.AXIS, filterHide = [ControlHelpersMode.EM_MOUSE_AIM]
      images = ["wizard_brake_right_stop", "wizard_brake_right_go"]
      isSlider = true }
    { id = "brake_left",   type = CONTROL_TYPE.AXIS, filterHide = [ControlHelpersMode.EM_MOUSE_AIM]
      images = ["wizard_brake_left_stop", "wizard_brake_left_go"]
      isSlider = true }


  { id = "ID_ENGINE_CONTROL_HEADER", type = CONTROL_TYPE.HEADER
    filterShow = [ControlHelpersMode.EM_FULL_REAL]
  }
    { id = "ID_COMPLEX_ENGINE", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_TOGGLE_ENGINE", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "prop_pitch", type = CONTROL_TYPE.AXIS, isSlider = true, buttonRelative = true
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_PROP_PITCH_AUTO", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "mixture", type = CONTROL_TYPE.AXIS, isSlider = true, buttonRelative = true
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_MIXTURE_AUTO", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "radiator", type = CONTROL_TYPE.AXIS, isSlider = true, buttonRelative = true
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "oil_radiator", type = CONTROL_TYPE.AXIS, isSlider = true, buttonRelative = true,
      filterShow = [ControlHelpersMode.EM_FULL_REAL]  }
    { id = "ID_RADIATOR_AUTO", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "turbo_charger", type = CONTROL_TYPE.AXIS, isSlider = true, buttonRelative = true
      filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_TOGGLE_AUTO_TURBO_CHARGER", filterShow = [ControlHelpersMode.EM_FULL_REAL] }
    { id = "ID_SUPERCHARGER", filterShow = [ControlHelpersMode.EM_FULL_REAL] }


  { id = "msg/wizard_done_msg", type = CONTROL_TYPE.MSG_BOX }
]

let tank_controls_wizard_config = [
  { id = "helpers_mode"
    type = CONTROL_TYPE.LISTBOX
    optionType = USEROPT_HELPERS_MODE_GM
    isFilterObj = true
  }
  { id = "ID_ENGINE_CONTROL_HEADER", type = CONTROL_TYPE.HEADER }
    { id = "gm_throttle", type = CONTROL_TYPE.AXIS, isVertical = true }
    { id = "gm_steering", type = CONTROL_TYPE.AXIS, msgType = "_horizontal", showInverted = function() { return true } }
    { id = "gm_clutch", type = CONTROL_TYPE.AXIS, isVertical = true, filterHide = [ControlHelpersMode.EM_MOUSE_AIM] }

  { id = "ID_BASIC_CONTROL_HEADER", type = CONTROL_TYPE.HEADER }
    "ID_FIRE_GM"
    "ID_FIRE_GM_SECONDARY_GUN"
    "ID_FIRE_GM_MACHINE_GUN"
    "ID_REPAIR_TANK"
    "ID_ACTION_BAR_ITEM_1"
    "ID_ACTION_BAR_ITEM_2"
    "ID_ACTION_BAR_ITEM_3"
    "ID_ACTION_BAR_ITEM_4"
    "ID_ACTION_BAR_ITEM_5"
    "ID_ACTION_BAR_ITEM_6"
    "ID_SHOOT_ARTILLERY"
    "ID_SENSOR_SWITCH_TANK"
    "ID_SENSOR_TYPE_SWITCH_TANK"
    "ID_SENSOR_MODE_SWITCH_TANK"
    "ID_SENSOR_ACM_SWITCH_TANK"
    "ID_SENSOR_SCAN_PATTERN_SWITCH_TANK"
    "ID_SENSOR_RANGE_SWITCH_TANK"
    "ID_SENSOR_TARGET_LOCK_SWITCH"
    "ID_SENSOR_TARGET_LOCK_TANK"

  { id = "ID_VIEW_CONTROL_HEADER", type = CONTROL_TYPE.HEADER }
    { id = "gm_mouse_aim_x", type = CONTROL_TYPE.AXIS, filterHide = [ControlHelpersMode.EM_MOUSE_AIM], msgType = "_horizontal" }
    { id = "gm_mouse_aim_y", type = CONTROL_TYPE.AXIS, filterHide = [ControlHelpersMode.EM_MOUSE_AIM], isVertical = true }
    "ID_TOGGLE_VIEW_GM"
    "ID_ZOOM_TOGGLE"

  { id = "ID_MISC_CONTROL_HEADER", type = CONTROL_TYPE.HEADER }
    "ID_TACTICAL_MAP"  
    "ID_MPSTATSCREEN"  
    "ID_TOGGLE_CHAT_TEAM" 
    "ID_TOGGLE_CHAT" 

  { id = "msg/wizard_done_msg", type = CONTROL_TYPE.MSG_BOX }
]

function initControlsWizardConfig(arr) {
  for (local i = 0; i < arr.len(); i++) {
    if (arr[i] instanceof String)
      arr[i] = { id = arr[i] }
    if (!("type" in arr[i]))
      arr[i].type <- CONTROL_TYPE.SHORTCUT
    if (arr[i].type == CONTROL_TYPE.AXIS) {
      if (!("axesList" in arr[i]) || arr[i].axesList.len() < 1)
        arr[i].axesList <- [arr[i].id]
      arr[i].axisIndex <- []
      foreach (a in arr[i].axesList)
        arr[i].axisIndex.append(get_axis_index(a))
      arr[i].modifiersId <- {}
    }
    arr[i].shortcutId <- -1
  }
}

function applySelectedPreset(presetName) {
  if (isInArray(presetName, ["keyboard", "keyboard_shooter"]))
    set_option(USEROPT_HELPERS_MODE, ControlHelpersMode.EM_MOUSE_AIM)
  return getControlsPresetFilename(presetName)
}

function isInArrayRecursive(v, arr) {
  foreach (i in arr) {
    if (v == i)
      return true
    else if (i instanceof Array && isInArrayRecursive(v, i))
        return true
  }
  return false
}

let ControlsWizard = class {
  owner = null
  baseOwner = null
  sessionId = 0
  tickFn = null
  lastTick = 0
  nativeCapture = false
  page = "presets"
  pageTitle = ""
  presetItems = null
  presetIdx = 0
  question = null
  prompt = null
  currentAssign = ""
  gestureInProgress = false
  statusText = ""
  statusEnds = null
  inputDev = null
  inputBtn = null

  controls_wizard_config = null

  filter = null
  skipAllBefore = null
  skipList = null

  msgTimer = 0.0
  waitAxisAddTime = 3.0

  presetSelected = ""
  curJoyParams = null
  presetupAxisRawValues = null
  shortcutNames = null
  shortcutItems = null
  shortcuts = null

  curIdx = -1
  curItem = null
  maxCheckSc = -1  
  isListenButton = false
  isListenAxis = false
  isButtonsListenInCurBox = false
  isAxisListenInCurBox = false

  prevItems = null

  axisApplyParams = null

  repeatItemsList = null
  isRepeat = false

  axisMaxChosen = false
  axisTypeButtons = false

  bindAxisNum = -1
  lastBindAxisNum = -1
  selectedAxisNum = -1
  bindAxisFixVal = 0.0
  bindAxisCurVal = 0.0
  axisFixTime = 0.8
  axisCurTime = 0.0

  lastTryAxisNum = -1
  lastTryTime = 0.0


  optionsToSave = null

  waitMsgButton = false
  constructor(baseOwner, modalHost, sessionId) {
    this.owner = modalHost ?? baseOwner
    this.baseOwner = baseOwner
    this.sessionId = sessionId
    let wizard = this
    this.tickFn = @() wizard.tick()
    this.skipList = []
    this.optionsToSave = []
    this.repeatItemsList = []
    this.prevItems = []
    this.shortcutNames = []
    this.shortcutItems = []

    this.curJoyParams = joystickGetCurSettings()
    this.initAxisPresetup()
  }

  function start() {
    this.askPresetsWnd()
    this.lastTick = get_time_msec()
    setInterval(INPUT_TIMER_SEC, this.tickFn)
  }

  function publish() {
    let isBinding = this.page == "binding"
    let isListening = isBinding && (this.isListenButton || this.isListenAxis)
    controlsWizard.set({
      sessionId = this.sessionId
      page = this.page
      title = this.pageTitle
      presets = this.presetItems
      presetIdx = this.presetIdx
      usePreset = this.presetSelected != ""
      question = this.question
      prompt = this.prompt
      itemId = this.curItem?.id
      itemText = isBinding ? loc(this.getItemText(this.curItem)) : ""
      currentAssign = this.currentAssign
      fixedAxis = this.selectedAxisNum >= 0 && this.selectedAxisNum == this.bindAxisNum
      statusText = this.statusText
      statusEnds = this.statusEnds
      isListenButton = isBinding && this.isListenButton
      isListenAxis = isBinding && this.isListenAxis
      axisVertical = this.curItem?.isVertical ?? false
      canClose = !isListening && this.page != "status"
      canGoBack = this.page != "presets" && this.page != "status" && this.prevItems.len() > 0
      canSwitch = isBinding && this.selectedAxisNum < 0 && !this.axisMaxChosen
      canResetAxis = isBinding && (this.axisMaxChosen || this.selectedAxisNum >= 0)
    })
  }

  function setCapture(value) {
    if (this.nativeCapture == value)
      return
    this.nativeCapture = value
    this.owner.guiScene?.sleepKeyRepeat(value)
    setBindMode(value)
  }

  function tick() {
    if (!handlersManager.isHandlerValid(this.owner))
      return this.finish()
    let now = get_time_msec()
    let dt = (now - this.lastTick) * 0.001
    this.lastTick = now
    let isActive = this.owner.isSceneActiveNoModals()
    this.setCapture(isActive && this.page == "binding" && this.isListenButton)
    wizardDaguiModal.set(!isActive)
    if (!isActive)
      return
    if (this.page == "binding")
      this.onAxisInputTimer(dt)
    if (this.page == "status")
      this.onUpdate(dt)
  }

  function initShortcutsNames() {
    this.shortcutNames = []
    this.shortcutItems = []

    for (local i = 0; i < this.controls_wizard_config.len(); i++) {
      let item = this.controls_wizard_config[i]

      if (item.type == CONTROL_TYPE.SHORTCUT) {
        item.shortcutId = this.shortcutNames.len()
        this.shortcutNames.append(item.id)
        this.shortcutItems.append(item)
      }
      else if (item.type == CONTROL_TYPE.SHORTCUT_GROUP) {
        item.shortcutId = []
        foreach (_idx, name in item.shortcuts) {
          item.shortcutId.append(this.shortcutNames.len())
          this.shortcutNames.append(name)
          this.shortcutItems.append(item)
        }
      }
      else if (item.type == CONTROL_TYPE.AXIS) {
        item.modifiersId = {}
        foreach (name in ["rangeMax", "rangeMin"]) { 
          item.modifiersId[name] <- []
          foreach (a in item.axesList) {
            item.modifiersId[name].append(this.shortcutNames.len())
            this.shortcutNames.append($"{a}_{name}")
            this.shortcutItems.append(item)
          }
        }
      }
    }
  }

  function getItemText(item) {
    if ("getText" in item)
      return item.getText()
    if ("text" in item)
      return item.text
    if (item.type == CONTROL_TYPE.AXIS)
      return $"controls/{item.id}"
    else if ("optionType" in item)
      return $"options/{get_option(item.optionType).id}"

    return $"hotkeys/{item.id}"
  }

  function getItemName(item) {
    if ("name" in item)
      return item.name
    else if (item.type == CONTROL_TYPE.AXIS)
      return $"controls/{item.id}"
    return $"hotkeys/{item.id}"
  }

  function nextItem() {
    if (activeWizard != this)
      return

    this.isButtonsListenInCurBox = false
    this.isAxisListenInCurBox = false

    local isItemOk = true
    this.isRepeat = false
    if (this.repeatItemsList.len() > 0) {
      this.curItem = this.repeatItemsList[0]
      this.repeatItemsList.remove(0)
      isItemOk = false
      this.isRepeat = true
    }
    else {
      this.curIdx++
      if (!(this.curIdx in this.controls_wizard_config)) {
        this.doApply()
        return
      }

      this.curItem = this.controls_wizard_config[this.curIdx]

      this.switchListenAxis(false)
      this.switchListenButton(false)

      if (this.skipAllBefore != null)
        if (this.skipAllBefore == this.curItem.id)
          this.skipAllBefore = null
        else
          return this.nextItem()
      if (isInArray(this.curItem.id, this.skipList))
        return this.nextItem()
      if (("isFilterObj" in this.curItem) && this.curItem.isFilterObj && !canChangeHelpersMode()) {
        if ("optionType" in this.curItem) {
          let config = get_option(this.curItem.optionType)
          this.filter = config.values[config.value]
        }
        else
          assert(false, "Error: not found optionType in wizard filterObj.")
        return this.nextItem()
      }
      if (this.filter != null &&
           ((("filterShow" in this.curItem) && !isInArray(this.filter, this.curItem.filterShow))
             || (("filterHide" in this.curItem) && isInArray(this.filter, this.curItem.filterHide))))
        return this.nextItem()

      if ("needSkip" in this.curItem && this.curItem.needSkip && this.curItem.needSkip())
        return this.nextItem()
    }

    if (this.curItem.type == CONTROL_TYPE.HEADER) {
      this.pageTitle = loc(this.getItemText(this.curItem))
      return this.nextItem()
    }
    else if (this.curItem.type == CONTROL_TYPE.SHORTCUT || this.curItem.type == CONTROL_TYPE.SHORTCUT_GROUP) {
      this.askShortcut()
    }
    else if (this.curItem.type == CONTROL_TYPE.AXIS) {
      this.axisMaxChosen = false
      this.askAxis()
    }
    else if (this.curItem.type == CONTROL_TYPE.MSG_BOX) {
      this.showQuestion("choice")
    }
    else if (this.curItem.type == CONTROL_TYPE.LISTBOX) {
      this.showQuestion("options")
    }
    else
      return this.nextItem()

    if (isItemOk)
      this.prevItems.append(this.curIdx)

    this.publish()
  }

  function onPrevItem() {
    this.isButtonsListenInCurBox = false
    this.isAxisListenInCurBox = false

    if (this.curIdx == 0) {
      this.askPresetsWnd()
      return
    }

    if (this.prevItems.len() == 0)
      return

    this.repeatItemsList = []

    local lastIdx = this.prevItems[this.prevItems.len() - 1]
    if (this.isRepeat) {
      this.curIdx = lastIdx - 1
      this.prevItems.remove(this.prevItems.len() - 1)
      this.nextItem()
    }
    else if (this.curItem.type == CONTROL_TYPE.AXIS && this.axisMaxChosen) {
      this.axisMaxChosen = false
      this.selectedAxisNum = -1
      this.askAxis()
    }
    else {
      this.prevItems.remove(this.prevItems.len() - 1)
      if (this.prevItems.len() == 0)
        return

      lastIdx = this.prevItems[this.prevItems.len() - 1]
      this.prevItems.remove(this.prevItems.len() - 1)
      this.curIdx = lastIdx - 1

      let lastItem = this.controls_wizard_config[lastIdx]
      if ("skip" in lastItem)
        for (local i = this.skipList.len() - 1; i >= 0; i--)
          if (isInArrayRecursive(this.skipList[i], lastItem.skip))
            this.skipList.remove(i)

      this.nextItem()
    }
  }

  function setPage(page) {
    if (this.page == "presets" && page != "presets")
      closeHelpPreview()
    this.page = page
  }

  function askShortcut() {
    this.setPage("binding")
    this.axisMaxChosen = false
    wizardAxisName.set("")
    this.prompt = { text = loc("hotkeys/msg/press_a_key"), image = "" }
    this.isButtonsListenInCurBox = true
    this.clearShortcutInfo()
    this.switchListenButton(true)
    this.setCurAssignedButtonsText()
    this.publish()
  }

  function askAxis() {
    this.setPage("binding")
    wizardAxisValue.set(0.5)
    this.axisApplyParams = null

    this.isButtonsListenInCurBox = !this.axisMaxChosen || this.axisTypeButtons
    this.clearShortcutInfo()
    this.switchListenButton(this.isButtonsListenInCurBox)

    this.isAxisListenInCurBox = !this.axisMaxChosen || !this.axisTypeButtons
    this.switchListenAxis(this.isAxisListenInCurBox, !this.axisMaxChosen)
    if (!this.axisMaxChosen) {
      this.bindAxisNum = -1
      this.selectedAxisNum = -1
    }
    this.updateAxisPressKey()
    this.updateAxisName()
    this.setCurAssignedButtonsText()
    this.publish()
  }

  function setCurAssignedButtonsText() {
    local axisAssignText = ""
    local buttonAssignText = ""

    if (this.curItem.type == CONTROL_TYPE.AXIS) {
      let axis = this.curJoyParams.getAxis(this.curItem.axisIndex[0])
      let curPreset = getCurControlsPreset()
      if (axis.axisId >= 0)
        axisAssignText = addHotkeyTxt(remapAxisName(curPreset, axis.axisId))
      if (this.isButtonsListenInCurBox)
        buttonAssignText = getShortcutText({
          shortcuts = this.shortcuts,
          shortcutId = this.curItem.modifiersId[this.axisMaxChosen ? "rangeMin" : "rangeMax"][0],
          cantBeEmpty = false
        })
    }
    else if (this.curItem.type == CONTROL_TYPE.SHORTCUT)
      buttonAssignText = getShortcutText({
        shortcuts = this.shortcuts,
        shortcutId = this.curItem.shortcutId,
        cantBeEmpty = false
      })

    local assignText = "".concat(axisAssignText,
      (buttonAssignText == "" || axisAssignText == "") ? "" : loc("ui/semicolon"),
      buttonAssignText)
    if (assignText == "")
      assignText = "---"

    this.currentAssign = resolveColorTags("".concat(loc("controls/currentAssign"), loc("ui/colon"), assignText))
  }

  function getAxisPrompt() {
    local imgId = 0
    local msgLocId = "hotkeys/msg/choose_maxValue"
    if (this.axisTypeButtons && this.axisMaxChosen) {
      msgLocId = "hotkeys/msg/choose_minValue_button"
      imgId = 1
    }
    if (!this.axisTypeButtons)
      if (this.selectedAxisNum >= 0) {
        msgLocId = "hotkeys/msg/choose_minValue_axis"
        imgId = 1
      }
    if ("msgType" in this.curItem)
      msgLocId = "".concat(msgLocId, this.curItem.msgType)

    let image = this.curItem?.images?[imgId]
    return { text = loc(msgLocId), image = image == null ? "" : $"#ui/images/wizard/{image}" }
  }

  function updateAxisPressKey() {
    this.prompt = this.getAxisPrompt()
  }

  function setAxisType(isButtons) {
    this.axisTypeButtons = isButtons
    if (this.axisTypeButtons)
      this.switchListenAxis(false)
    else {
      this.clearShortcutInfo()
      this.switchListenButton(false)
    }

  }

  function switchListenButton(value) {
    this.isListenButton = value
    this.setInputText(value ? "?" : "")
    this.setCapture(value && this.owner.isSceneActiveNoModals())
  }

  function switchListenAxis(value, reinitPresetup = false) {
    this.isListenAxis = value
    if (!value)
      return
    if (reinitPresetup)
      this.initAxisPresetup()
  }

  function switchAllListenModes() {
    if (this.page != "binding" || this.selectedAxisNum >= 0 || this.axisMaxChosen)
      return
    this.axisCurTime = 0.0
    this.clearShortcutInfo()
    let enable = !(this.isListenAxis || this.isListenButton)
    if (this.isAxisListenInCurBox)
      this.switchListenAxis(enable, true)
    if (this.isButtonsListenInCurBox)
      this.switchListenButton(enable)
    this.publish()
  }

  function onButtonDone() {
    if (this.curItem.type == CONTROL_TYPE.AXIS)
      if (!this.axisMaxChosen) {
        this.axisMaxChosen = true
        this.setAxisType(true)
        this.askAxis()
        return
      }
      else {
        let axis = this.curJoyParams.getAxis(this.curItem.axisIndex[0])
        axis.relative = ("buttonRelative" in this.curItem) ? this.curItem.buttonRelative : false
        axis.relSens = ("relSens" in this.curItem) ? this.curItem.relSens : 1.0
        axis.relStep = ("relStep" in this.curItem) ? this.curItem.relStep : 0
        commitControls()
      }

    if (this.curItem.type == CONTROL_TYPE.AXIS && ("onAxisDone" in this.curItem))
      this.curItem.onAxisDone.call(this, !this.axisTypeButtons, false)
    this.nextItem()
  }

  function onButtonEntered() {
    let devs = this.inputDev
    let btns = this.inputBtn
    this.switchListenButton(false)
    if (devs.len() > 0 && this.bindShortcut(devs, btns)) {
      this.publish()
      return
    }
    this.onButtonDone()
  }

  function isKbdOrMouse(devs) { 
    local isKbd = null
    foreach (d in devs)
      if (d > 0)
        if (isKbd == null)
          isKbd = d < JOYSTICK_DEVICE_0_ID
        else if (isKbd != (d < JOYSTICK_DEVICE_0_ID))
            return null
    return isKbd
  }

  function doBind(devs, btns, shortcutId) {
    if (shortcutId instanceof Array) {
      foreach (id in shortcutId)
        this.doBind(devs, btns, id)
    }
    else if (shortcutId instanceof Integer && devs.len() > 0) {
      let isKbd = this.isKbdOrMouse(devs)
      if (isKbd == null)
        this.shortcuts[shortcutId] = [{ dev = devs, btn = btns }]
      else {
        for (local i = this.shortcuts[shortcutId].len() - 1; i >= 0; i--)
          if (isKbd == this.isKbdOrMouse(this.shortcuts[shortcutId][i].dev))
            this.shortcuts[shortcutId].remove(i)   
        this.shortcuts[shortcutId].append({ dev = devs, btn = btns })
        if (this.shortcuts[shortcutId].len() > MAX_SHORTCUTS)
          this.shortcuts[shortcutId].remove(0)
      }
    }
  }

  function bindShortcut(devs, btns) {
    local shortcutId = this.curItem.shortcutId
    if (this.curItem.type == CONTROL_TYPE.AXIS)
      shortcutId = this.curItem.modifiersId[this.axisMaxChosen ? "rangeMin" : "rangeMax"]

    let curBinding = this.findButtons(devs, btns, shortcutId)
    if (!curBinding || curBinding.len() == 0) {
      this.doBind(devs, btns, shortcutId)
      return false
    }

    let actionText = []
    foreach (binding in curBinding)
      actionText.append(loc($"hotkeys/{this.shortcutNames[binding[0]]}"))
    let msg = loc("hotkeys/msg/unbind_question", { action = ", ".join(actionText) })
    this.msgBox("controls_wizard_bind_existing_shortcut", msg, [
      ["add", function() {
        this.doBind(devs, btns, shortcutId)
        this.onButtonDone()
      }],
      ["replace", function() {
        foreach (binding in curBinding) {
          this.shortcuts[binding[0]].remove(binding[1])
          let item = this.shortcutItems[binding[0]]
          if (!isInArray(item, this.repeatItemsList))
            this.repeatItemsList.append(item)
        }
        this.doBind(devs, btns, shortcutId)
        this.onButtonDone()
      }],
      ["cancel", function() { this.askShortcut() }],
      ["skip", function() { this.onButtonDone() }],
    ], "add")
    return true
  }

  function findButtons(devs, btns, shortcutId) {
    let firstSc = (shortcutId instanceof Integer) ? shortcutId : shortcutId[0]
    let scItem = this.shortcutItems[firstSc]
    if (firstSc > this.maxCheckSc)
      this.maxCheckSc = firstSc
    let res = []
    let foundedItems = []

    for (local i = 0; i < this.maxCheckSc; i++) {
      if (firstSc == i || ((shortcutId instanceof Array) && isInArray(i, shortcutId)))
        continue
      let item = this.shortcutItems[i]
      if (item == scItem && (item.type != CONTROL_TYPE.AXIS || i == scItem.modifiersId[this.axisMaxChosen ? "rangeMin" : "rangeMax"]))
        continue
      if (isInArray(item, this.repeatItemsList) || isInArray(item, foundedItems))
        continue

      let event = this.shortcuts[i]
      foreach (btnIdx, button in event) {
        if (!button || button.dev.len() != devs.len())
          continue
        local numEqual = 0
        for (local j = 0; j < button.dev.len(); j++)
          for (local k = 0; k < devs.len(); k++)
            if ((button.dev[j] == devs[k]) && (button.btn[j] == btns[k]))
              numEqual++

        if (numEqual == btns.len()) {
          res.append([i, btnIdx])
          foundedItems.append(item)
        }
      }
    }
    return res
  }

  function onCancelButtonInput() {
    if (this.isButtonsListenInCurBox || (this.curItem.type == CONTROL_TYPE.AXIS && !this.axisTypeButtons)) {
      this.switchListenButton(false)
      this.switchListenAxis(false)
      this.selectedAxisNum = -1
      this.axisApplyParams = null
      if ("onAxisDone" in this.curItem)
        this.curItem.onAxisDone.call(this, !this.axisTypeButtons, true)
      this.nextItem()
    }
  }

  function updateInputText() {
    let count = this.inputDev.len()
    this.setInputText("".concat(this.getShortcutText({ dev = this.inputDev, btn = this.inputBtn }),
      count == 0 ? "?" : count < MAX_WIZARD_INPUTS ? " + ?" : ""))
  }

  function setInputText(text) {
    wizardInputText.set(text)
  }

  function onInput(dev, btn, isDown) {
    if (this.page != "binding" || !this.owner.isSceneActiveNoModals())
      return

    if (dev == JOYSTICK_DEVICE_0_ID && btn == XINPUT_START && isXInputDevice()) {
      if (isDown)
        return
      if (this.selectedAxisNum >= 0 || this.axisMaxChosen)
        this.onResetAxisInput()
      else
        this.switchAllListenModes()
      return
    }
    if (dev == STD_KEYBOARD_DEVICE_ID && btn == KEY_ESCAPE) {
      if (!isDown)
        this.onCancelButtonInput()
      return
    }
    if (!this.isListenButton)
      return
    if (!isAppActive() || steam_is_overlay_active()) {
      if (this.inputDev.len() > 0) {
        this.clearShortcutInfo()
        this.updateInputText()
      }
      return
    }
    if (dev == STD_GESTURE_DEVICE_ID)
      this.gestureInProgress = isDown
    if (dev == STD_MOUSE_DEVICE_ID && this.gestureInProgress)
      return
    if (!isDown) {
      if (this.inputDev.len() > 0)
        this.onButtonEntered()
      return
    }
    let joy = dev == JOYSTICK_DEVICE_0_ID ? joystick_get_default() : null
    let buttons = this.inputBtn
    if (this.inputDev.len() >= MAX_WIZARD_INPUTS || (joy != null && btn >= joy.getButtonCount())
        || (dev == STD_KEYBOARD_DEVICE_ID && btn == 0)
        || this.inputDev.findindex(@(d, idx) d == dev && buttons[idx] == btn) != null)
      return
    this.inputDev.append(dev)
    this.inputBtn.append(btn)
    this.updateInputText()
  }

  function getShortcutText(sc) {
    let text = []
    let curPreset = getCurControlsPreset()
    for (local i = 0; i < sc.dev.len(); i++)
      text.append(getLocalizedControlName(curPreset, sc.dev[i], sc.btn[i]))
    return " + ".join(text)
  }

  function clearShortcutInfo() {
    this.inputDev = []
    this.inputBtn = []
    this.gestureInProgress = false
  }

  function onAxisSelected() {
    this.switchListenAxis(false)
    this.onAxisDone()
  }

  function onAxisDone() {
    this.switchListenAxis(false)
    this.switchListenButton(false)

    let config = this.presetupAxisRawValues[this.selectedAxisNum]

    this.axisApplyParams = {}
    this.axisApplyParams.invert <- false
    if (fabs(config.min - this.bindAxisFixVal) < fabs(config.max - this.bindAxisFixVal))
      this.axisApplyParams.invert = true
    this.axisApplyParams.relSens <- ("relSens" in this.curItem) ? this.curItem.relSens : 1.0
    this.axisApplyParams.relStep <- ("relStep" in this.curItem) ? this.curItem.relStep : 0

    this.axisApplyParams.isSlider <- ("isSlider" in this.curItem) ? this.curItem.isSlider : false
    this.axisApplyParams.kAdd <- 0
    this.axisApplyParams.kMul <- 1.0

    if (!this.axisApplyParams.isSlider) {
      let minDev = min(abs(config.max), abs(config.min))
      if (minDev >= 3200) 
        this.axisApplyParams.kMul = 0.1 * floor(320000.0 / minDev)
      else
        this.axisApplyParams.isSlider = true  
    }
    if (this.axisApplyParams.isSlider) {
      this.axisApplyParams.kMul = 2.0 * 32000 / (config.max - config.min) * 1.05 
      this.axisApplyParams.kMul = 0.1 * ceil(10.0 * this.axisApplyParams.kMul)
      this.axisApplyParams.kAdd = -0.5 * (config.min + config.max) / 32000 * this.axisApplyParams.kMul
    }

    let curPreset = getCurControlsPreset()
    this.setInputText(remapAxisName(curPreset, this.selectedAxisNum))
    this.showMsg("\n".concat(loc("hotkeys/msg/axis_choosen"), wizardInputText.get()), config)
  }

  function bindAxis() {
    if (!this.axisApplyParams)
      return

    foreach (idx, _aName in this.curItem.axesList) {
      let axisIndex = this.curItem.axisIndex[idx]
      this.curJoyParams.bindAxis(axisIndex, this.selectedAxisNum)
      let axis = this.curJoyParams.getAxis(axisIndex)
      axis.inverse = this.axisApplyParams.invert
      axis.innerDeadzone = this.axisApplyParams.isSlider ? 0 : 0.02
      axis.nonlinearity = this.axisApplyParams.isSlider ? 0 : 1
      axis.relative = false
      axis.relSens = this.axisApplyParams.relSens
      axis.relStep = this.axisApplyParams.relStep
      axis.kAdd = this.axisApplyParams.kAdd
      axis.kMul = this.axisApplyParams.kMul
    }

    commitControls()

    
    foreach (arr in this.curItem.modifiersId)
      foreach (id in arr)
        this.shortcuts[id] = []

    if ("onAxisDone" in this.curItem)
      this.curItem.onAxisDone.call(this, !this.axisTypeButtons, false)

    this.axisApplyParams = null
    this.selectedAxisNum = -1
    this.nextItem()
  }

  function onAxisApply() {
    let curBinding = this.findAxis(this.selectedAxisNum)
    if (curBinding.len() == 0) {
      this.bindAxis()
      return false
    }

    let actionText = []
    foreach (binding in curBinding)
      actionText.append(loc(this.getItemName(binding)))
    let msg = loc("hotkeys/msg/unbind_axis_question", {
      button = wizardInputText.get(), action = ", ".join(actionText)
    })
    this.msgBox("controls_wizard_bind_existing_axis", msg, [
      ["add", function() { this.bindAxis() }],
      ["replace", function() {
        this.repeatItemsList.extend(curBinding)
        this.bindAxis()
      }],
      ["cancel", function() { this.askAxis() }],
      ["skip", function() { this.onCancelButtonInput() }],
    ], "add")
  }

  function findAxis(curAxisId) {
    let res = []
    for (local i = 0; i <= this.curIdx; i++) {
      let item = this.controls_wizard_config[i]
      if (item.type != CONTROL_TYPE.AXIS || item == this.curItem)
        continue

      let axis = this.curJoyParams.getAxis(item.axisIndex[0])
      if (curAxisId == axis.axisId && !isInArray(item, this.repeatItemsList) && !isInArray(item, res))
        res.append(item)
    }
    return res
  }

  function updateAxisName() {
    let device = joystick_get_default()
    wizardAxisName.set(device != null ? remapAxisName(getCurControlsPreset(), this.bindAxisNum) : "")
  }

  function getCurAxisNum(device, dt, checkLastTryAxis = true) {
    if (device == null)
      return -1
    local foundAxis = -1
    let curPreset = getCurControlsPreset()
    let numAxes = curPreset.getNumAxes()
    if (numAxes > this.presetupAxisRawValues.len())
      this.initAxisPresetup(false) 

    local deviation = 12000 
    for (local i = 0; i < numAxes; i++) {
      let rawPos = device.getAxisPosRaw(i)
      if (rawPos != 0 && !this.presetupAxisRawValues[i].inited) {
        
        this.presetupAxisRawValues[i].inited = true
        this.presetupAxisRawValues[i].def = rawPos
        this.presetupAxisRawValues[i].min = rawPos
        this.presetupAxisRawValues[i].max = rawPos
      }
      else {
        if (rawPos > this.presetupAxisRawValues[i].max)
          this.presetupAxisRawValues[i].max = rawPos
        if (rawPos < this.presetupAxisRawValues[i].min)
          this.presetupAxisRawValues[i].min = rawPos
      }

      let dPos = fabs(rawPos - this.presetupAxisRawValues[i].def)
      if (dPos > deviation) {
        foundAxis = i
        deviation = dPos

        if (fabs(rawPos - this.presetupAxisRawValues[i].last) < 1000) {  
          this.presetupAxisRawValues[i].stuckTime += dt
          if (this.presetupAxisRawValues[i].stuckTime > 3.0)
            this.presetupAxisRawValues[i].def = rawPos 
        }
        else {
          this.presetupAxisRawValues[i].last = rawPos
          this.presetupAxisRawValues[i].stuckTime = 0.0
        }
      }
    }

    if (checkLastTryAxis)
      if (foundAxis >= 0) {
        if (this.lastTryAxisNum != foundAxis) {
          this.lastTryAxisNum = foundAxis
          this.lastTryTime += dt
        }
      }
      else if (this.lastTryAxisNum >= 0)
          if (this.lastTryTime > 1.0 ||
              (this.presetupAxisRawValues[this.lastTryAxisNum].max - this.presetupAxisRawValues[this.lastTryAxisNum].min) >= 16000)
            foundAxis = this.lastTryAxisNum

    return foundAxis
  }

  function onAxisInputTimer(dt) {
    if (!this.isListenAxis || !isAppActive() || steam_is_overlay_active())
      return

    let device = joystick_get_default()
    if (device == null)
      return

    let foundAxis = this.getCurAxisNum(device, dt)
    if (this.selectedAxisNum < 0) {
      if (foundAxis != this.bindAxisNum) {
        this.bindAxisNum = foundAxis
        this.axisCurTime = 0.0
      }
    }

    if (this.lastBindAxisNum != this.bindAxisNum) {
      this.lastBindAxisNum = this.bindAxisNum
      this.updateAxisName()
      if (is_axis_digital(this.bindAxisNum)) {
        this.setAxisType(false)
        this.publish()
      }
    }

    if (this.bindAxisNum < 0) {
      this.bindAxisCurVal = 0
      wizardAxisValue.set(0.5)
      return
    }

    this.axisCurTime += dt

    let val = device.getAxisPosRaw(this.bindAxisNum)
    local checkTime = true
    if (val != this.bindAxisCurVal) {
      this.bindAxisCurVal = val
      wizardAxisValue.set(this.getAxisPosition(this.bindAxisCurVal))
      this.axisCurTime = 0.0
      if (fabs(val - this.bindAxisCurVal) > 1000)
        checkTime = false
    }

    if (checkTime)
      if ((this.axisCurTime >= this.axisFixTime && fabs(val) > 3000) || this.axisCurTime >= 2.0 * this.axisFixTime)  
        if (this.selectedAxisNum != this.bindAxisNum) {
          this.selectedAxisNum = this.bindAxisNum
          this.bindAxisFixVal = this.bindAxisCurVal
          this.setAxisType(false)

          this.updateAxisPressKey()
          this.updateAxisName()
          this.publish()
        }
        else if (fabs(val - this.bindAxisFixVal) > 12000)
          this.onAxisSelected()
  }

  function onResetAxisInput() {
    if (this.page != "binding" || this.curItem.type != CONTROL_TYPE.AXIS)
      return
    this.selectedAxisNum = -1
    this.axisMaxChosen = false
    this.initAxisPresetup()
    this.askAxis()
  }

  function getAxisPosition(raw) {
    let value = this.curItem?.showInverted?() ? -raw : raw
    return (32000 + ((this.curItem?.isVertical ?? false) ? -value : value)).tofloat() / 64000
  }

  function initAxisPresetup(fullInit = true) {
    if (fullInit) {
      this.presetupAxisRawValues = []
      this.lastTryAxisNum = -1
    }
    let device = joystick_get_default()
    if (device == null)
      return

    let curPreset = getCurControlsPreset()
    let start = this.presetupAxisRawValues.len()
    for (local i = start; i < curPreset.getNumAxes(); i++) {
      let rawPos = device.getAxisPosRaw(i)
      this.presetupAxisRawValues.append({
                                     def = rawPos,
                                     min = rawPos,
                                     max = rawPos,
                                     last = rawPos,
                                     stuckTime = 0.0,
                                     inited = is_axis_digital(i) || rawPos != 0
                                  })
    }
  }

  function getQuestion() {
    let config = "optionType" in this.curItem ? get_option(this.curItem.optionType) : null
    let choices = config?.items ?? this.curItem?.options ?? []
    return {
      text = loc(this.getItemText(this.curItem))
      choices = choices.len() == 0 ? const ["msgbox/btn_ok"] : choices
      selected = config?.value ?? this.curItem?.defValue ?? 0
    }
  }

  function showQuestion(page) {
    this.setPage(page)
    let { text, choices, selected } = this.getQuestion()
    this.question = {
      text
      selected
      items = choices.map(function(item) {
        let label = item instanceof String ? item : item?.text ?? ""
        let id = label.startswith("#") ? label.slice(1) : label
        return { text = loc(id), hint = loc($"{id}/tooltip", "") }
      })
    }
    this.waitMsgButton = true
  }

  function onMsgButton(value) {
    if (!this.waitMsgButton || !(value in this.question.items))
      return

    this.waitMsgButton = false
    defer(function() {
      if (activeWizard != this)
        return
      if ("optionType" in this.curItem) {
        this.optionsToSave.append({ type = this.curItem.optionType, value = value })
        if ("isFilterObj" in this.curItem && this.curItem.isFilterObj) {
          let config = get_option(this.curItem.optionType)
          this.filter = config.values[value]
        }
      }
      if (("skipAllBefore" in this.curItem) && (value in this.curItem.skipAllBefore))
        this.skipAllBefore = this.curItem.skipAllBefore[value]
      if (("skip" in this.curItem) && (value in this.curItem.skip) && this.curItem.skip[value])
        if (this.curItem.skip[value] instanceof Array)
          this.skipList.extend(this.curItem.skip[value])
        else
          this.skipList.append(this.curItem.skip[value])
      if ("onButton" in this.curItem)
        this.curItem.onButton.call(this, value)
      this.nextItem()
    }.bindenv(this))
  }

  function askPresetsWnd() {
    this.curIdx = -1
    this.setPage("presets")
    this.pageTitle = loc("hotkeys/msg/choose_preset_or_wizard")
    this.switchListenButton(false)
    this.switchListenAxis(false)
    let option = get_option(USEROPT_CONTROLS_PRESET)
    this.presetItems = mkComboItems(option.items)
    this.processPresetValue(option.value)
  }

  function processPresetValue(presetValue) {
    let values = get_option(USEROPT_CONTROLS_PRESET).values
    if (!(presetValue in values))
      return
    this.presetIdx = presetValue
    this.presetSelected = values[presetValue]
    setPreviewControlsPresetByName(this.presetSelected)
    showHelpPreview()
    this.publish()
  }

  function onPresetDone() {
    if (this.page == "presets" && this.presetSelected != "")
      this.applyPreset(applySelectedPreset(this.presetSelected))
  }

  function applyPreset(preset) {
    applyJoyPresetXchange(preset)
    this.finish()
  }

  function startManualSetup() {
    if (this.page != "presets")
      return
    this.msgBox("ask_unit_type", loc("mainmenu/askWizardForUnitType"), [
      ["aviation", @() this.startManualSetupForUnitType(ES_UNIT_TYPE_AIRCRAFT)],
      ["army", @() this.startManualSetupForUnitType(ES_UNIT_TYPE_TANK)]
    ], "aviation")
  }

  function startManualSetupForUnitType(esUnitType) {
    if (esUnitType == ES_UNIT_TYPE_TANK)
      this.controls_wizard_config = tank_controls_wizard_config
    else if (esUnitType == ES_UNIT_TYPE_AIRCRAFT)
      this.controls_wizard_config = aircraft_controls_wizard_config
    else
      script_net_assert_once("unsupported unit type", "Given unit type has not wizard config")

    initControlsWizardConfig(this.controls_wizard_config)
    this.initShortcutsNames()
    this.shortcuts = getShortcuts(this.shortcutNames)

    this.curIdx = -1
    this.nextItem()
  }

  function doApply() {
    foreach (option in this.optionsToSave)
      set_option(option.type, option.value)
    joystickSetCurSettings(this.curJoyParams)
    setShortcutsAndSaveControls(this.shortcuts, this.shortcutNames)
    save_profile(false)
    this.finish()
  }

  function msgBox(id, text, buttons, defaultButton, options = {}) {
    let wizard = this
    return this.owner.msgBox(id, text, buttons.map(function(button) {
      let callback = button?[1]
      return callback == null ? button : [button[0], @() activeWizard == wizard ? callback.call(wizard) : null]
    }), defaultButton, options)
  }

  function goBack() {
    if (this.curIdx > 0)
      this.msgBox("ask_save", loc("hotkeys/msg/wizardSaveUnfinished"), [
        ["yes", @() this.doApply()],
        ["no", @() this.finish()],
        ["cancel", @() null]
      ], "yes", { cancel_fn = @() null })
    else
      this.finish()
  }

  function dispose() {
    clearTimer(this.tickFn)
    this.tickFn = null
    this.setCapture(false)
    wizardDaguiModal.set(false)
    setPreviewControlsPresetByName("")
    if (this.owner != this.baseOwner && handlersManager.isHandlerValid(this.owner))
      this.owner.goBack()
  }

  function finish() {
    if (activeWizard != this)
      return
    activeWizard = null
    this.dispose()
    closeHelpPreview()
    controlsWizard.set(null)
    isPresetChanged.set(true)
    broadcastEvent("ControlsPresetChanged")
  }

  function showMsg(msg = null, config = null, time = 1.0) {
    this.setPage("status")
    this.statusText = msg ?? loc("mainmenu/btnOk")
    this.msgTimer = time + this.waitAxisAddTime
    this.statusEnds = config == null ? null : [this.getAxisPosition(config.min), this.getAxisPosition(config.max)]
    this.publish()
  }

  function onUpdate(dt) {
    if (this.msgTimer > 0) {
      this.msgTimer -= dt
      if (this.msgTimer <= 0)
        this.afterMsg()
      else if (this.msgTimer <= this.waitAxisAddTime)
        if (this.getCurAxisNum(joystick_get_default(), dt, false) < 0) {
          this.msgTimer = 0
          this.afterMsg()
        }
    }
  }

  function afterMsg() {
    if (this.axisApplyParams)
      this.onAxisApply()
    else
      this.nextItem()
  }
}

function openWizard(_) {
  let baseOwner = handlersManager.getActiveBaseHandler()
  if (activeWizard != null || baseOwner == null)
    return
  let hasControlsSurface = baseOwner.sceneBlkName == "%gui/controlsDargShell.blk"
    || baseOwner.sceneBlkName == "%gui/options/optionsDargShell.blk"
  let modalHost = hasControlsSurface ? null : openWizardHost()
  if (!hasControlsSurface && modalHost == null)
    return
  lastSessionId++
  activeWizard = ControlsWizard(baseOwner, modalHost, lastSessionId)
  activeWizard.start()
}

let actions = freeze({
  input = @(wizard, p) wizard.onInput(DEVICES[p.device], p.btn, p.isDown)
  previous = @(wizard, _) wizard.onPrevItem()
  cancel = @(wizard, _) wizard.goBack()
  keep = @(wizard, _) wizard.onCancelButtonInput()
  switch = @(wizard, _) wizard.switchAllListenModes()
  resetAxis = @(wizard, _) wizard.onResetAxisInput()
  preset = @(wizard, p) wizard.page == "presets" ? wizard.processPresetValue(p.idx) : null
  applyPreset = @(wizard, _) wizard.onPresetDone()
  manual = @(wizard, _) wizard.startManualSetup()
  answer = @(wizard, p) (wizard.page == "choice" || wizard.page == "options") ? wizard.onMsgButton(p.idx) : null
})

function onAction(p) {
  let wizard = activeWizard
  if (wizard == null || p.sessionId != wizard.sessionId)
    return
  if (!handlersManager.isHandlerValid(wizard.owner) || p.action == "detach")
    return wizard.finish()
  if (!wizard.owner.isSceneActiveNoModals())
    return

  actions?[p.action](wizard, p)
}

eventbus_subscribe("controlsWizard.open", openWizard)
eventbus_subscribe("controlsWizard.action", onAction)
eventbus_subscribe("controls.bindGesture", @(p) activeWizard?.onInput(STD_GESTURE_DEVICE_ID, p.gesture, p.isDown))
addListenersWithoutEnv({
  AfterJoinEventRoom = @(_) activeWizard?.finish()
  SwitchedBaseHandler = @(_) activeWizard != null && activeWizard.baseOwner != handlersManager.getActiveBaseHandler()
    ? activeWizard.finish() : null
})
on_module_unload(@(isAppClosing) isAppClosing ? null : activeWizard?.dispose())
