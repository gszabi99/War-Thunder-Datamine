import "%globalScripts/sharedWatched.nut" as sharedWatched


let liveStatsView = sharedWatched("liveStatsView", @() null)
let spectatorLiveStatsView = sharedWatched("spectatorLiveStatsView", @() null)

return freeze({
  liveStatsView
  spectatorLiveStatsView
})
