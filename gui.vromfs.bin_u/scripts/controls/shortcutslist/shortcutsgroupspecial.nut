from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/controls/controlsConsts.nut" import CONTROL_TYPE, AxisDirection
from "%scripts/controls/controlsManager.nut" import commitControls
from "%scripts/hud/hudExpoHelpers.nut" import isExpoActive
from "%scripts/options/optionsExtNames.nut" import USEROPT_HUMAN_MOUSE_SENSE, USEROPT_HUMAN_AIM_SENSE_MULT, USEROPT_INVERTY_HUMAN
from "controls" import hasXInputDevice, isXInputDevice
from "globalEnv" import ControlHelpersMode
from "gameOptions" import get_option_multiplier, set_option_multiplier, OPTION_AIM_TIME_NONLINEARITY_HUMAN, OPTION_AIM_ACCELERATION_DELAY_HUMAN
from "%scripts/dagui_library.nut" import *

let unitTypes = require("%scripts/unit/unitTypesList.nut")



return [
  {
    id = "ID_HUMAN_CONTROL_HEADER"
    type = CONTROL_TYPE.HEADER
    unitTypes = [
      unitTypes.HUMAN
    ]
    showFunc = @() hasFeature("HumanEventAccess") || (getPlayerCurUnit()?.isHuman() ?? false) || isExpoActive()
    expoDefaultSectionId = "ID_EXPO_HEADER"
    needShowInHelp = true
  }

  {
    id = "ID_HUMAN_MOVE_HEADER"
    type = CONTROL_TYPE.SECTION
    needShowInHelp = true
  }
  {
    id = "human_walk"
    type = CONTROL_TYPE.AXIS
    axisDirection = AxisDirection.Y
    needShowInHelp = true
  }
  {
    id = "human_strafe"
    type = CONTROL_TYPE.AXIS
    axisDirection = AxisDirection.X
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_JUMP"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_SPRINT"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "hold_button_for_fast_sprint"
    type = CONTROL_TYPE.SWITCH_BOX
    value = @(joyParams) joyParams.holdFastSprintForHuman
    setValue = function(joyParams, objValue) {
      let old = joyParams.holdFastSprintForHuman
      joyParams.holdFastSprintForHuman = objValue
      if (joyParams.holdFastSprintForHuman != old)
        commitControls()
    }
  }
  {
    id = "ID_HUMAN_CRAWL"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_CROUCH"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "human_lean"
    type = CONTROL_TYPE.AXIS
    axisDirection = AxisDirection.X
    needShowInHelp = true
  }
  {
    id = "hold_button_for_lean"
    type = CONTROL_TYPE.SWITCH_BOX
    value = @(joyParams) joyParams.holdLeanForHuman
    setValue = function(joyParams, objValue) {
      let old = joyParams.holdLeanForHuman
      joyParams.holdLeanForHuman = objValue
      if (joyParams.holdLeanForHuman != old)
        commitControls()
    }
  }

  {
    id = "ID_HUMAN_FIRE_HEADER"
    type = CONTROL_TYPE.SECTION
  }
  {
    id = "ID_HUMAN_SHOOT"
    checkAssign = true
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_AIM"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_RELOAD"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_MAIN_WEAPON"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_PISTOL"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_SPECIAL_1"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_MELEE"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_NEXT_SLOT"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_PREV_SLOT"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_HOLD_BREATH"
    checkAssign = false
  }
  {
    id = "hold_button_for_hold_breath"
    type = CONTROL_TYPE.SWITCH_BOX
    value = @(joyParams) joyParams.holdHoldBreathForHuman
    setValue = function(joyParams, objValue) {
      let old = joyParams.holdHoldBreathForHuman
      joyParams.holdHoldBreathForHuman = objValue
      if (joyParams.holdHoldBreathForHuman != old)
        commitControls()
    }
  }
  {
    id = "ID_HUMAN_BIPODTOGGLE"
    checkAssign = true
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_CHANGE_BIPOD_MOUNT_POINT"
    needShowInHelp = true
    checkAssign = false
  }
  {
    id = "ID_HUMAN_NEXT_ZOOM"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_THROW"
    checkAssign = true
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_COOK_GRENADE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_SHOOT_MELEE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_WEAPON_MENU"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_FIRING_MOD_NEXT"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_WEAP_MOD_TOGGLE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_LASER_TOGGLE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_FLASH_LIGHT_TOGGLE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_WEAP_AMMO_TOGGLE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_DROP_SPECIAL_WEAPON"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_SIGHT_NEXT"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_SIGHT_PREV"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_CYCLE_PURCHASED_VEHICLE_ACCESS"
    checkAssign = false
  }
  {
    id = "ID_WEAPON_LOCK_HUMAN"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_SENSOR_TARGET_SWITCH_HUMAN"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_SENSOR_TARGET_LOCK_HUMAN"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_SENSOR_MODES_SWITCH_HUMAN"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_SENSOR_SWITCH_HUMAN"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_NIGHT_VISION"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_THERMAL_WHITE_IS_HOT"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_TOGGLE_RANGEFINDER"
    checkAssign = false
  }

  {
    id = "ID_HUMAN_VIEW_HEADER"
    type = CONTROL_TYPE.SECTION
  }
  {
    id = "mouse_human_sensitivity"
    type = CONTROL_TYPE.SLIDER
    optionType = USEROPT_HUMAN_MOUSE_SENSE
  }
  {
    id = "human_aim_sensitivity_mult"
    type = CONTROL_TYPE.SLIDER
    optionType = USEROPT_HUMAN_AIM_SENSE_MULT
  }
  {
    id = "human_camx"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    axisDirection = AxisDirection.X
  }
  {
    id = "human_camy"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    axisDirection = AxisDirection.Y
  }
  {
    id = "invert_y_human"
    type = CONTROL_TYPE.SWITCH_BOX
    optionType = USEROPT_INVERTY_HUMAN
  }
  {
    id = "human_mouse_aim_x"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    hideAxisOptions = ["rangeSet", "relativeAxis", "kRelSpd", "kRelStep"]
    axisDirection = AxisDirection.X
    needShowInHelp = true
  }
  {
    id = "human_mouse_aim_y"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    hideAxisOptions = ["rangeSet", "relativeAxis", "kRelSpd", "kRelStep"]
    axisDirection = AxisDirection.Y
    needShowInHelp = true
  }
  {
    id = "human_wheelmenu_x"
    type = CONTROL_TYPE.AXIS
    axisDirection = AxisDirection.X
    hideAxisOptions = ["rangeSet", "relativeAxis", "kRelSpd", "kRelStep"]
    checkAssign = @() isXInputDevice()
  }
  {
    id = "human_wheelmenu_y"
    type = CONTROL_TYPE.AXIS
    axisDirection = AxisDirection.Y
    hideAxisOptions = ["rangeSet", "relativeAxis", "kRelSpd", "kRelStep"]
    checkAssign = @() isXInputDevice()
  }
  {
    id = "aim_time_nonlinearity_human"
    type = CONTROL_TYPE.SLIDER
    value = @(_joyParams) 100.0 * get_option_multiplier(OPTION_AIM_TIME_NONLINEARITY_HUMAN)
    setValue = @(_joyParams, objValue)
      set_option_multiplier(OPTION_AIM_TIME_NONLINEARITY_HUMAN, objValue / 100.0)
  }
  {
    id = "aim_acceleration_delay_human"
    type = CONTROL_TYPE.SLIDER
    value = @(_joyParams) 100.0 * get_option_multiplier(OPTION_AIM_ACCELERATION_DELAY_HUMAN)
    setValue = @(_joyParams, objValue)
      set_option_multiplier(OPTION_AIM_ACCELERATION_DELAY_HUMAN, objValue / 100.0)
  }
  {
    id = "ID_TOGGLE_VIEW_HUMAN"
    needShowInHelp = true
  }
  {
    id = "ID_TARGETING_HOLD_HUMAN"
    checkAssign = false
  }
  {
    id = "ID_TARGET_CAMERA_HUMAN_DRONE"
    checkAssign = false
  }
  {
    id = "camera_shake_human"
    type = CONTROL_TYPE.SWITCH_BOX
    value = @(joyParams) joyParams.cameraShakeToogleForHuman
    setValue = function(joyParams, objValue) {
      let old = joyParams.cameraShakeToogleForHuman
      joyParams.cameraShakeToogleForHuman = objValue
      if (joyParams.cameraShakeToogleForHuman != old)
        commitControls()
    }
  }


  {
    id = "ID_HUMAN_UAV"
    type = CONTROL_TYPE.SECTION
  }
  {
    id = "human_uav_roll"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    needShowInHelp = true
  }
  {
    id = "human_uav_pitch"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    needShowInHelp = true
  }
  {
    id = "human_uav_yaw"
    type = CONTROL_TYPE.AXIS
    reqInMouseAim = false
    needShowInHelp = true
  }
  {
    id = "human_uav_throttle"
    type = CONTROL_TYPE.AXIS
    needShowInHelp = true
  }
  {
    id = "human_uav_climb"
    type = CONTROL_TYPE.AXIS
    filterShow = [ ControlHelpersMode.EM_MOUSE_AIM, ControlHelpersMode.EM_INSTRUCTOR ]
  }
  {
    id = "ID_CONTROL_MODE_HUMAN_UAV"
    filterShow = [ControlHelpersMode.EM_MOUSE_AIM, ControlHelpersMode.EM_INSTRUCTOR]
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_LOCK_TARGETING_AT_POINT_HUMAN_UAV"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_UNLOCK_TARGETING_AT_POINT_HUMAN_UAV"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_TOGGLE_VIEW_HUMAN_UAV"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_SCOUT_HUMAN_DRONE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_ARTILLERY_STRIKE"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_UAV_NIGHT_VISION"
    checkAssign = false
    needShowInHelp = true
  }


  {
    id = "ID_HUMAN_OTHER_HEADER"
    type = CONTROL_TYPE.SECTION
  }
  {
    id = "ID_HUMAN_NEXT_AFTER_DEATH"
    checkAssign = true
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_ORDERS_MENU"
    checkAssign = false
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_CONTEXT_COMMAND"
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_KILLSTREAK_WHEEL_MENU"
    checkAssign = false
    showFunc = hasXInputDevice
  }
  {
    id = "ID_START_SUPPORT_PLANE_HUMAN"
    checkAssign = false
  }
  {
    id = "ID_SUPPORT_PLANE_ORBITING_HUMAN"
    checkAssign = false
  }
  {
    id = "ID_HUMAN_USE_MEDKIT"
    checkAssign = false
  }
  {
    id = "hold_button_for_use_medkit"
    type = CONTROL_TYPE.SWITCH_BOX
    value = @(joyParams) joyParams.holdUseMedkitForHuman
    setValue = function(joyParams, objValue) {
      let old = joyParams.holdUseMedkitForHuman
      joyParams.holdUseMedkitForHuman = objValue
      if (joyParams.holdUseMedkitForHuman != old)
        commitControls()
    }
  }
  {
    id = "ID_HUMAN_USE"
    checkAssign = true
    needShowInHelp = true
  }
  {
    id = "ID_HUMAN_USE_ALT"
    checkAssign = true
    needShowInHelp = true
  }
  {
    id = "ID_REPAIR_HUMAN"
    needShowInHelp = true
    checkAssign = false
  }







  {
    id = "ID_EXPO_HEADER"
    type = CONTROL_TYPE.SECTION
  }
  
  {
    id = "ID_EXPO_ORDER"
    checkAssign = false
    dontCheckDupes = true
  }
  {
    id = "ID_EXPO_TOGGLE_CARD"
    checkAssign = false
    dontCheckDupes = true
  }
  {
    id = "ID_EXPO_ADD_TO_WISHLIST"
    checkAssign = false
    dontCheckDupes = true
  }
  {
    id = "ID_EXPO_TEST_FLIGHT"
    checkAssign = false
    dontCheckDupes = true
  }
  {
    id = "ID_EXPO_SHOW_INFO"
    checkAssign = false
    dontCheckDupes = true
  }
]
