from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "eventbus" import eventbus_subscribe
from "frp" import Watched
import "%globalScripts/sharedWatched.nut" as sharedWatched

let { is_cursor_visible_in_gui = null } = require_optional("dagui")








let isMouseCursorVisible = sharedWatched("isMouseCursorVisible", @() false)
let forceHideCursor = Watched(false)
if (is_cursor_visible_in_gui != null)
  isMouseCursorVisible.set(is_cursor_visible_in_gui())
eventbus_subscribe("on_changed_cursor_visibility", @(evt) isMouseCursorVisible.set(evt.visible))

isMouseCursorVisible.subscribe(function(isVisible) {
  broadcastEvent("ChangedCursorVisibility", { isVisible = isVisible })
})

return freeze({
  isMouseCursorVisible
  forceHideCursor
})
