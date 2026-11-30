import "%rGui/interopGen.nut" as interopGet
from "%rGui/globals/ui_library.nut" import *

enum HydrophoneStep {
  SEARCH_NOISE = 0
  GAIN_ADJUSTMENT = 1
  RECEIVE_PARAMS = 2
}

let hydrophoneState = {
  isActive = Watched(false)
  isGainMode = Watched(false)
  isGainCorrect = Watched(false)
  isBearingCaught = Watched(false)
  showResult = Watched(false)
  isResultConfirmed = Watched(false)
  isResultAlly = Watched(false)
  isTargetMeasured = Watched(false)
  isReadyToLaunch = Watched(false)
  isOutOfRange = Watched(false)
  lockTimeLeft = Watched(0)
  lockRange = Watched(0.0)
  bearingColor = Watched(0)
  gainCorrectColor = Watched(0)
  confirmedColor = Watched(0)
  failColor = Watched(0)
  lockedColor = Watched(0)
  fovCenterX = Watched(0)
  fovCenterY = Watched(0)
}

interopGet({
  stateTable = hydrophoneState
  prefix = "hydrophone"
  postfix = "Update"
})

let { isGainMode, isGainCorrect, isBearingCaught, showResult, isResultConfirmed, isResultAlly,
  isTargetMeasured, isReadyToLaunch, isOutOfRange, bearingColor, gainCorrectColor, confirmedColor,
  failColor, lockedColor } = hydrophoneState

let isMeasured = Computed(@() isTargetMeasured.get() && !isGainMode.get())
let hasConfirmed = Computed(@() showResult.get() && isResultConfirmed.get())
let isAlly = Computed(@() hasConfirmed.get() && isResultAlly.get())
let isFailed = Computed(@() showResult.get() && !isResultConfirmed.get() && !isMeasured.get())

let hydrophoneStep = Computed(@() showResult.get() || isMeasured.get() ? HydrophoneStep.RECEIVE_PARAMS
  : isGainMode.get() ? HydrophoneStep.GAIN_ADJUSTMENT
  : HydrophoneStep.SEARCH_NOISE)

let stepFadeColor = Computed(@() mul_color(bearingColor.get(), 0.5))
let passFadeColor = Computed(@() mul_color(gainCorrectColor.get(), 0.5))

let noiseLocId = Computed(@() isBearingCaught.get() || hasConfirmed.get() || isMeasured.get()
  ? "hud/hydrophone/noiseDetect" : "hud/hydrophone/noiseSearch")

let noiseColor = Computed(@() isMeasured.get() ? gainCorrectColor.get()
  : hydrophoneStep.get() > HydrophoneStep.SEARCH_NOISE ? passFadeColor.get()
  : isBearingCaught.get() ? gainCorrectColor.get()
  : confirmedColor.get())

let signalColor = Computed(@() isMeasured.get() ? gainCorrectColor.get()
  : hydrophoneStep.get() > HydrophoneStep.GAIN_ADJUSTMENT ? passFadeColor.get()
  : isGainCorrect.get() ? gainCorrectColor.get()
  : isGainMode.get() ? confirmedColor.get()
  : isBearingCaught.get() ? bearingColor.get()
  : stepFadeColor.get())

let launchLocId = Computed(@() isFailed.get() ? "hud/hydrophone/signalFailed"
  : isAlly.get() ? "hud/hydrophone/targetAlly"
  : "hud/hydrophone/launchPermitted")

let launchColor = Computed(@() isFailed.get() ? failColor.get()
  : isAlly.get() ? gainCorrectColor.get()
  : isTargetMeasured.get() ? lockedColor.get()
  : hasConfirmed.get() ? gainCorrectColor.get()
  : stepFadeColor.get())

let isLockShown = Computed(@() isTargetMeasured.get() && !isFailed.get() && !isAlly.get())
let lockDistColor = Computed(@() isOutOfRange.get() ? failColor.get() : launchColor.get())

let isTorpedoOutOfRange = Computed(@() isMeasured.get() && isOutOfRange.get())

let rechargeLocId = Computed(@() isTorpedoOutOfRange.get() ? "fcs_torpedo_too_far_to_launch"
  : "hud/hydrophone/recharge")

let rechargeColor = Computed(@() isTorpedoOutOfRange.get() ? failColor.get()
  : isMeasured.get() && isReadyToLaunch.get() ? gainCorrectColor.get()
  : stepFadeColor.get())

return {
  hydrophoneIsActive = hydrophoneState.isActive
  hydrophoneFovCenterX = hydrophoneState.fovCenterX
  hydrophoneFovCenterY = hydrophoneState.fovCenterY
  hydrophoneStep
  noiseLocId
  noiseColor
  signalColor
  launchLocId
  launchColor
  isLockShown
  lockDistColor
  hydrophoneLockRange = hydrophoneState.lockRange
  hydrophoneLockTimeLeft = hydrophoneState.lockTimeLeft
  rechargeLocId
  rechargeColor
}
