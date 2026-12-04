from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%appGlobals/replays/replayName.nut" import replayName, replayNameTitle, isValidReplayName
from "%rGui/components/editBoxWnd.nut" import mkEditBoxFrame

let okEnabled = Computed(@() isValidReplayName(replayName.get()))
let title = Computed(@() loc(replayNameTitle.get()))
let close = @() eventbus_send("replayName.action", { action = "close" })
let apply = @() eventbus_send("replayName.action", { action = "apply", name = replayName.get() })

return @() mkEditBoxFrame({ title, okEnabled, closeOnEditCancel = true }, replayName, apply, close)
