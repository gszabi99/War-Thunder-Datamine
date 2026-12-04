import "%globalScripts/sharedWatched.nut" as sharedWatched


let actionBarTimerRecords = sharedWatched("actionBarTimerRecords", @() {})

let actionBarTimersPlace = sharedWatched("actionBarTimersPlace", @() null)

return freeze({
  actionBarTimerRecords
  actionBarTimersPlace
})
