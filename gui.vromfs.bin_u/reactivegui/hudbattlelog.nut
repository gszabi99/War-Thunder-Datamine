import "%rGui/components/scrollableData.nut" as scrollableData
import "%rGui/battleLogState.nut" as battleLogState
import "%rGui/components/hudLog.nut" as hudLog
from "%rGui/chat/chatParts.nut" import battleLogEntry
from "%rGui/globals/ui_library.nut" import *

let logBox = hudLog({
  logComponent = scrollableData.make(battleLogState)
  messageComponent = battleLogEntry
})

return freeze({
  size = FLEX_H
  children = logBox
})
