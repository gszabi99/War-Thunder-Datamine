import "%globalScripts/sharedWatched.nut" as sharedWatched



let hudMapColumn = sharedWatched("hudMapColumn", @() null)
let isHudMapVisible = sharedWatched("isHudMapVisible", @() false)
let hudMapSize = sharedWatched("hudMapSize", @() 0)
let hudMapBgColor = sharedWatched("hudMapBgColor", @() null)

return freeze({
  hudMapColumn
  isHudMapVisible
  hudMapSize
  hudMapBgColor
})
