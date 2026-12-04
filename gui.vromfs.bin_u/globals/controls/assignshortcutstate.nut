from "frp" import Computed, Watched



let assignShortcut = Watched(null)


let isWaitingInput = Computed(@() assignShortcut.get()?.step == "input")

return freeze({
  assignShortcut
  isWaitingInput
})
