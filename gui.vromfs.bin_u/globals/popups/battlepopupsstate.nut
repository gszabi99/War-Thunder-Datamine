from "frp" import Watched



let battlePopupsState = Watched(null)

let hasDaguiPopup = Watched(false)

return freeze({ battlePopupsState, hasDaguiPopup })
