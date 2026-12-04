import "%globalScripts/sharedWatched.nut" as sharedWatched


let hitCameraSettings = sharedWatched("hitCameraSettings", @() {
  isEnabled = true
  isEnemyDamageShown = true
  hasTankDebuffs = false
  minAliveCrewCount = 2
})
let hitCameraBox = sharedWatched("hitCameraBox", @() null)

return freeze({
  hitCameraSettings
  hitCameraBox
})
