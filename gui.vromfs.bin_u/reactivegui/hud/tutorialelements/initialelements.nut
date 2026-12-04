from "%appGlobals/hud/hudTutorialElementsState.nut" import TutorialAnchor
from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import placed, toggled, hint
from "%rGui/globals/ui_library.nut" import *

let iconSize = sh(30.0 / 10.8)
let hintStyle = freeze({ place = "hudTutorial", font = Fonts.small_text_hud })

let mkIcon = @(id, name) toggled(id, {
  rendObj = ROBJ_IMAGE
  size = iconSize
  image = Picture($"ui/gameuiskin#{name}.svg:{iconSize}:{iconSize}:P")
})

let mkControlHint = @(name) toggled($"tutorial_initial_fighter_{name}_hint", {
  size = [sw(100), SIZE_TO_CONTENT]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    mkIcon($"tutorial_icon_{name}_new", "new_icon")
    mkIcon($"tutorial_icon_{name}_done", "new_reward_icon")
    hint($"hud_tutorial_fighter_initial_controls_{name}", hintStyle)
  ]
})

const controls = ["elevator_max", "ailerons_min", "ailerons_max", "mouse_aim", "throttle_min", "throttle_max", "fire"]
let hintsColumn = @() { flow = FLOW_VERTICAL, gap = shHud(0.46), children = controls.map(mkControlHint) }

return [
  {
    id = "tutorial_initial_fighter_all_hints"
    anchor = TutorialAnchor.aircraftInstruments
    content = @() placed(hintsColumn(), [0.02, 1.3])
    
    noAnchorBoxContent = @() hintsColumn().__update({ pos = [sw(2.04), elemh(290)] })
  }
]
