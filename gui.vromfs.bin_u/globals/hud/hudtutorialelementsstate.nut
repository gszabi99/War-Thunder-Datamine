import "%globalScripts/sharedWatched.nut" as sharedWatched


const TutorialAnchor = {
  map = "map"
  multiplayerScore = "multiplayerScore"
  hitCamera = "hitCamera"
  dmPanel = "dmPanel"
  tankDebuffs = "tankDebuffs"
  aircraftInstruments = "aircraftInstruments"
  gunnersStateItem = "actionBarItem|AI_GUNNERS_STATE"
  verticalSpeed = "verticalSpeed"
  velocityVector = "velocityVector"
  altimeter = "altimeter"
  attitudeIndicator = "attitudeIndicator"
  rotorPitch = "rotorPitch0"
  rotorRpm = "rotorRpm"
  speed = "speed"
}


let tutorialElementsFile = sharedWatched("tutorialElementsFile", @() null)

let tutorialElementsShown = sharedWatched("tutorialElementsShown", @() {})

let tutorialElementsAnchors = sharedWatched("tutorialElementsAnchors", @() {})

return freeze({
  TutorialAnchor
  tutorialElementsFile
  tutorialElementsShown
  tutorialElementsAnchors
})
