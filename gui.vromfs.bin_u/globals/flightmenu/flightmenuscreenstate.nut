from "frp" import Watched


let flightMenuScreen = Watched({
  buttons = [], focusSeq = 0, defaultBtnId = null, lastSelectedBtnId = null, title = ""
})

let setFlightMenuButtons = @(buttons) flightMenuScreen.mutate(@(s) s.buttons = buttons)

let setFlightMenuTitle = @(title) flightMenuScreen.mutate(@(s) s.title <- title)
let setFlightMenuDefaultButton = @(id) flightMenuScreen.mutate(@(s) s.defaultBtnId <- id)
let setFlightMenuLastSelectedButton = @(id) flightMenuScreen.mutate(@(s) s.lastSelectedBtnId <- id)

let restoreFlightMenuFocus = @() flightMenuScreen.mutate(function(s) {
  s.focusSeq++
})

return freeze({
  flightMenuScreen
  setFlightMenuButtons
  setFlightMenuTitle
  setFlightMenuDefaultButton
  setFlightMenuLastSelectedButton
  restoreFlightMenuFocus
})
