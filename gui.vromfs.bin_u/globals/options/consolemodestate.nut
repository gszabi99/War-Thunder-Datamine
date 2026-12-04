import "%globalScripts/sharedWatched.nut" as sharedWatched

let showConsoleButtons = sharedWatched("showConsoleButtons", @() false)

return freeze({
  showConsoleButtons
})
