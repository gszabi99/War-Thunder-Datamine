from "%appGlobals/dargScreenModel.nut" import mkScreenModel

local openCount = 0


let { screen, itemW, setField, setItem, reset } = mkScreenModel("replays", @() { openId = openCount++, rows = [],
  selected = -1, cursorTo = null, desc = null })

return freeze({ replaysScreen = screen, replaysItemW = itemW, setReplaysField = setField,
  setReplaysItem = setItem, resetReplaysScreen = reset })
