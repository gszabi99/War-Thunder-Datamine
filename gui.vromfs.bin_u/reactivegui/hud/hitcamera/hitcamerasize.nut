from "%rGui/globals/ui_library.nut" import *

const RENDER_ASPECT_RATIO = 1.86

let hitCameraWidth = shHud(40)
let hitCameraHeight = (hitCameraWidth / RENDER_ASPECT_RATIO + 0.5).tointeger()
let iconSize = fpx(30)

return freeze({
  hitCameraWidth
  hitCameraHeight
  iconSize
})
