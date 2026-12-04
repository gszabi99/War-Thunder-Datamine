import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColor.nut" as cssColor


let cssColorTable = {}
foreach (name, _ in cssColors)
  cssColorTable[name] <- cssColor(name)

return freeze(cssColorTable)
