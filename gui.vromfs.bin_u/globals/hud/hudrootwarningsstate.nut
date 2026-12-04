import "%globalScripts/sharedWatched.nut" as sharedWatched


let unmappedControlsWarning = sharedWatched("unmappedControlsWarning", @() null)

let timeToKickAlert = sharedWatched("timeToKickAlert", @() null)

let hudDlDataStat = sharedWatched("hudDlDataStat", @() null)

return freeze({
  unmappedControlsWarning
  timeToKickAlert
  hudDlDataStat
})
