from "frp" import Watched


let hasDaguiModalOverBattle = Watched(false)

let isInDaguiMsgbox = Watched(false)

return freeze({ hasDaguiModalOverBattle, isInDaguiMsgbox })
