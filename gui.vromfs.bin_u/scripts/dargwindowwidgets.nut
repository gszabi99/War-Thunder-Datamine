from "%scripts/dagui_library.nut" import *


let mkMpScoreWidget = @(lineY) { widgetId = DargWidgets.SCREEN, screen = "mpScore",
  transform = { pos = [0, to_pixels(lineY)], size = [to_pixels("sw"), 0] } }

return freeze({
  mkMpScoreWidget
})
