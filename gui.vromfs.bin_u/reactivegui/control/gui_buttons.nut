from "%rGui/globals/ui_library.nut" import *

let swapAB = gui_scene.circleButtonAsAction
let confirmButton = swapAB ? "J:B" : "J:A"
gui_scene.config.setClickButtons([confirmButton, "J:RT", "Space"])

return freeze({
  A = confirmButton
  B = swapAB ? "J:A" : "J:B"
  Confirm = $"{confirmButton} | J:RT | Space | Enter | NumEnter"
})