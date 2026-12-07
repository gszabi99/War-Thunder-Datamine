from "frp" import Watched


let hasDaguiModalOverBattle = Watched(false)

let hasTopDaguiMsgBox = Watched(false)

return freeze({ hasDaguiModalOverBattle, hasTopDaguiMsgBox })
