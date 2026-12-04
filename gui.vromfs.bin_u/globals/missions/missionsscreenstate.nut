from "%appGlobals/dargScreenModel.nut" import mkScreenModel

local openCount = 0


let { screen, itemW, setField, setItem, reset } = mkScreenModel("missions", @() { openId = openCount++, title = "",
  tabs = null, curTab = 0, hasSearch = false, searchText = "", filterView = null, rows = [], selected = -1,
  scrollTo = null, cursorTo = null, emptyText = "", desc = {}, isMapShown = false, mapBgColor = "" })

return freeze({ missionsScreen = screen, missionsItemW = itemW, setMissionsField = setField,
  setMissionsItem = setItem, resetMissionsScreen = reset })
