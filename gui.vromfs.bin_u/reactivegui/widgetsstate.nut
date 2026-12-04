from "eventbus" import eventbus_subscribe
from "%sqstd/globalState.nut" import hardPersistWatched
from "%rGui/globals/ui_library.nut" import *

let widgets = hardPersistWatched("rGui.widgetsState.widgets", [])


function setWidgets(v) {
  let list = v.widgetsList ?? []
  widgets.set(list.filter(@(w) w?.transform == null).extend(list.filter(@(w) w?.transform != null)))
}

eventbus_subscribe("updateWidgets", setWidgets)

return widgets