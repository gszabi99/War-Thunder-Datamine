from "frp" import Watched


let hudExpoView = Watched(null)

let hudExpoCardAnchor = Watched(null)

let isExpoModelsHighQuality = Watched(true)

return freeze({ hudExpoView, hudExpoCardAnchor, isExpoModelsHighQuality })
