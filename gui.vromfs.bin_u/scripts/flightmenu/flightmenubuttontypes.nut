import "%sqStdLibs/helpers/enums.nut" as enums
from "%scripts/flightMenu/flightMenuState.nut" import canRestart, canBailout
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "replays" import is_replay_playing
from "mission" import is_benchmark_game_mode, get_game_mode
from "guiMission" import ERT_ATTEMPTS, MISSION_STATUS_SUCCESS, MISSION_STATUS_FAIL, get_mission_restore_type, get_num_attempts_left, get_mission_status
from "%scripts/dagui_natives.nut" import toggle_freecam
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import is_multiplayer
from "%scripts/hud/hudExpoHelpers.nut" import isExpoActive

let buttons = {
  types = []

  template = {
    idx = -1
    name = ""
    buttonId = ""
    labelText = ""
    onClickFuncName = ""
    brBefore = false
    brAfter = false
    isAvailableInMission = @() true
    canShowOnMissionFailed = false
    isVisible = @() this.canShowOnMissionFailed || get_mission_status() != MISSION_STATUS_FAIL
    getUpdatedLabelText = @() "" 
  }
}

function typeConstructor() {
  this.buttonId = $"btn_{this.name.tolower()}"
  this.labelText = $"#flightmenu/btn{this.name}"
  this.onClickFuncName = $"on{this.name}"
}

local idx = 0
enums.addTypes(buttons, {
  RESUME = {
    idx = idx++
    name = "Resume"
    brAfter = true
  }
  OPTIONS = {
    idx = idx++
    name = "Options"
    isAvailableInMission = @() !is_benchmark_game_mode()
  }
  CONTROLS = {
    idx = idx++
    name = "Controls"
    isAvailableInMission = @() !is_benchmark_game_mode() && hasFeature("ControlsAdvancedSettings")
  }
  STATS = {
    idx = idx++
    name = "Stats"
    isAvailableInMission = @() is_multiplayer()
  }
  CONTROLS_HELP = {
    idx = idx++
    name = "ControlsHelp"
    isAvailableInMission = @() !is_benchmark_game_mode() && hasFeature("ControlsHelp") && !isExpoActive()
  }
  RESTART = {
    idx = idx++
    name = "Restart"
    canShowOnMissionFailed = true
    isVisible = canRestart
  }
  BAILOUT = {
    idx = idx++
    name = "Bailout"
    isVisible = canBailout
    getUpdatedLabelText = function getUpdatedLabelText() {
      local txt = getPlayerCurUnit()?.unitType.getBailoutButtonText() ?? ""
      if (!is_multiplayer() && get_mission_restore_type() == ERT_ATTEMPTS) {
        local attemptsTxt
        let numLeft = get_num_attempts_left()
        if (numLeft < 0)
          attemptsTxt = loc("options/attemptsUnlimited")
        else {
          local attempts = loc(numLeft == 1 ? "options/attemptLeft" : "options/attemptsLeft")
          attemptsTxt = $"{numLeft} {attempts}"
        }
        txt = "".concat(txt, loc("ui/parentheses/space", { text = attemptsTxt }))
      }
      return txt
    }
  }
  QUIT_MISSION = {
    idx = idx++
    name = "QuitMission"
    canShowOnMissionFailed = true
    brBefore = true
    getUpdatedLabelText = function getUpdatedLabelText() {
      return loc(
        is_replay_playing() ? "flightmenu/btnQuitReplay"
        : (get_mission_status() == MISSION_STATUS_SUCCESS
            && get_game_mode() == GM_DYNAMIC) ? "flightmenu/btnCompleteMission"
        : "flightmenu/btnQuitMission"
      )
    }
  }
  FREECAM = {
    idx = idx++
    name = "Freecam"
    isVisible = @() toggle_freecam!=null
  }
}, typeConstructor)

buttons.types.sortby("idx")
return buttons
