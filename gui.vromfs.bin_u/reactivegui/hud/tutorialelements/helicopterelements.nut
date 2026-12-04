from "%appGlobals/hud/hudTutorialElementsState.nut" import TutorialAnchor
from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import tutPx, hudText, arrow, placed
from "%rGui/globals/ui_library.nut" import *


function mkPointer(id, anchor, locId, textPlace, arrowHeight, rotate, arrowPlace) {
  let [textAt, textSelf, textOffset] = textPlace
  let [arrowAt, arrowSelf, arrowOffset] = arrowPlace
  return {
    id
    anchor
    content = @() {
      size = FLEX
      children = [
        placed(hudText(locId, { halign = ALIGN_RIGHT }), textAt, textSelf, textOffset.map(tutPx))
        placed(arrow([tutPx(30), tutPx(arrowHeight)], rotate), arrowAt, arrowSelf, arrowOffset.map(tutPx))
      ]
    }
  }
}

let sidePointer = @(id, anchor, locId, textOffsetX) mkPointer(id, anchor, locId,
  [[0, 0], [1, 1], [-textOffsetX, -50]], 75, 135, [[0, 0], [1, 1], [-15, 15]])

return [
  mkPointer("hud_tutorial_helicopter_vertical_speed", TutorialAnchor.verticalSpeed, "controls/help/vertical_speed",
    [[0.5, 0], [0.5, 1], [0, -60]], 65, 215, [[0.3, 0], [0.3, 0], [0, -65]])
  mkPointer("hud_tutorial_helicopter_velocity_vector", TutorialAnchor.velocityVector, "controls/help/velocity_vector_marker",
    [[0, 0], [1, 0], [0, -50]], 75, 115, [[0, 0], [1, 0], [0, -50]])
  mkPointer("hud_tutorial_helicopter_altimeter", TutorialAnchor.altimeter, "controls/help/altimeter",
    [[0.9, 0], [0, 1], [0, -80]], 75, 205, [[0.9, 0], [0, 0], [0, -80]])
  mkPointer("hud_tutorial_helicopter_attitude_indicator", TutorialAnchor.attitudeIndicator, "controls/help/attitude_indicator",
    [[0, 0], [1, -1], [-40, 10]], 75, 80, [[0, 1], [0.5, 0], [0, -30]])
  sidePointer("hud_tutorial_helicopter_rotor_pitch", TutorialAnchor.rotorPitch, "controls/help/helicopter_rotor_pitch", 20)
  sidePointer("hud_tutorial_helicopter_rotor_rpm", TutorialAnchor.rotorRpm, "controls/help/helicopter_rotor_rpm", 20)
  sidePointer("hud_tutorial_helicopter_speed", TutorialAnchor.speed, "controls/help/helicopter_speed", 40)
]
