import "%globalScripts/sharedWatched.nut" as sharedWatched

const REWARD_SHOW_SEC = 2


let rewardMessage = sharedWatched("rewardMessage", @() null)

let streakView = sharedWatched("streakView", @() null)

let isStreakSlotOpen = sharedWatched("isStreakSlotOpen", @() false)

let hasHudCompass = sharedWatched("hasHudCompass", @() false)

let killerCard = sharedWatched("killerCard", @() null)

return freeze({
  REWARD_SHOW_SEC
  rewardMessage
  streakView
  isStreakSlotOpen
  hasHudCompass
  killerCard
})
