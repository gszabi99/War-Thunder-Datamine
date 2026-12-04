from "frp" import Watched


let battleRoute = Watched(null)
let battleHolderId = Watched(null)

let battleHolderRoute = Watched("hud")

return freeze({ battleRoute, battleHolderId, battleHolderRoute })
