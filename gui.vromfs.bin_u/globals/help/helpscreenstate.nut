from "frp" import Watched, Computed

let helpScreen = Watched(null)
let helpPreview = Watched(null)
let battleHelpId = Computed(@() helpScreen.get()?.isDargModal ? helpScreen.get().id : null)

return freeze({ helpScreen, helpPreview, battleHelpId })
