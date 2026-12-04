import "%globalScripts/sharedWatched.nut" as sharedWatched

let isLowQualityModelWarning = sharedWatched("isLowQualityModelWarning", @() false)

let hudHintNests = sharedWatched("hudHintNests", @() {})

let hudHintNestPlaces = sharedWatched("hudHintNestPlaces", @() {})

let displayTimers = sharedWatched("hudDisplayTimers", @() {})
let hasIconedHints = sharedWatched("hasIconedHints", @() false)
let hasShipObstacle = sharedWatched("hasShipObstacle", @() false)
const HINT_HIDE_SEC = 0.6

return freeze({
  HINT_HIDE_SEC
  isLowQualityModelWarning
  hudHintNests
  hudHintNestPlaces
  displayTimers
  hasIconedHints
  hasShipObstacle
})
