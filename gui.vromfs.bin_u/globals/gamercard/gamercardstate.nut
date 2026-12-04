from "frp" import Watched


let gamercardView = Watched(null)
let gamercardCounters = Watched({
  hasNewInvites = false
  hasClanAlert = false
  newChatCount = 0
  chatTooltip = ""
  hasUnseenRewards = false
  queueText = ""
})

let setGamercardCounters = @(fields) fields.findindex(@(v, k) gamercardCounters.get()[k] != v) == null ? null
  : gamercardCounters.mutate(@(c) c.__update(fields))


let topMenuRightView = Watched([])

return freeze({
  gamercardView
  gamercardCounters
  setGamercardCounters
  topMenuRightView
})
