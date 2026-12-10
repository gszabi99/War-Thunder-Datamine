from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let getTestFlightOptionsWidth = @(frameWidth, framePadding)
  ((frameWidth - 2 * framePadding) * 0.54 + 0.5).tointeger()

let testFlightModel = mkScreenModel("testFlight", @() {
  rows = []
  title = ""
  art = ""
  reason = ""
  available = false
  canUseBuilder = false
  canWish = false
  wishlistFull = false
  needPadCursor = false
  unitTooltipId = ""
  weapons = null
  chooser = null
})

return freeze({ testFlightModel, getTestFlightOptionsWidth })
