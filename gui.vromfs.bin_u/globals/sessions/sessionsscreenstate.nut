from "%appGlobals/dargScreenModel.nut" import mkScreenModel




let { screen, itemW, setField, setItem, reset } = mkScreenModel("sessions",
  @() { rows = [], selectedRoomId = null, emptyText = null, info = null, option = null, noProgressText = "", title = "" })

return freeze({ sessionsScreen = screen, sessionsItemW = itemW, setSessionsField = setField,
  setSessionsItem = setItem, resetSessionsScreen = reset })
