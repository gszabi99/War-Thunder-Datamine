import "DataBlock" as DataBlock
from "%rGui/utils/cacheDasScriptForView.nut" import getDasScriptByPath
from "console" import register_command
from "dagor.math" import E3DCOLOR
from "blkLoad" import tryLoadBlk
from "%rGui/hydrophoneMeasureHints.nut" import mkHydrophoneMeasureHints
from "%rGui/globals/ui_library.nut" import *

let sonarDebugEnabled = Watched(false)
register_command(@() sonarDebugEnabled.set(!sonarDebugEnabled.get()), "sonar.debug")


local activeSonarIndication = null

function getActiveSonarConfig() {
  let hudBlk = DataBlock()
  if (!tryLoadBlk(hudBlk, "config/hud.blk"))
    return {}

  let cfgBlk = hudBlk?.activeSonar
  return {
    disabledTicksColor = cfgBlk?.getE3dcolor("disabledTicksColor", E3DCOLOR(192, 192, 192, 255))
    activeTicksColor = cfgBlk?.getE3dcolor("activeTicksColor", E3DCOLOR(38, 127, 0, 255))
    minorTickLenPx = cfgBlk?.getReal("minorTickLenPx", 3.0)
    majorTickLenPx = cfgBlk?.getReal("majorTickLenPx", 9.0)
    ticksPerArc = cfgBlk?.getInt("ticksPerArc", 25)
    majorTickEvery = cfgBlk?.getInt("majorTickEvery", 4)
    tickLineWidth = cfgBlk?.getReal("tickLineWidth", 1.5)
    cooldownBarColor = cfgBlk?.getE3dcolor("cooldownBarColor", E3DCOLOR(38, 127, 0, 255))
    cooldownBarOffset = cfgBlk?.getReal("cooldownBarOffset", 5.0)
    cooldownBarWidth = cfgBlk?.getReal("cooldownBarWidth", 3.0)
    pulseRingColor = cfgBlk?.getE3dcolor("pulseRingColor", E3DCOLOR(38, 127, 0, 255))
    pulseRingAlpha = cfgBlk?.getReal("pulseRingAlpha", 0.33)
    pulseRingMinSaturation = cfgBlk?.getReal("pulseRingMinSaturation", 0.0)
    pulseAnimationTime = cfgBlk?.getReal("pulseAnimationTime", 2.0)
    pulseRingWidth = cfgBlk?.getReal("pulseRingWidth", 40.0)
    pulseFadeTime = cfgBlk?.getReal("pulseFadeTime", 0.6)
    rangeTextColor = cfgBlk?.getE3dcolor("rangeTextColor", E3DCOLOR(10, 202, 10, 250))
  }
}

function getActiveSonarIndication() {
  if (activeSonarIndication != null)
    return activeSonarIndication

  activeSonarIndication = {
    size = FLEX
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath("%rGui/sonarIndication.das")
    drawFunc = "draw_active_sonar_indication"
    setupFunc = "setup_data"
    font = Fonts.tiny_text_hud
  }.__update(getActiveSonarConfig())

  return activeSonarIndication
}

let sonarIndicationDebug = {
  size = FLEX
  rendObj = ROBJ_DAS_CANVAS
  script = getDasScriptByPath("%rGui/sonarIndicationDebug.das")
  drawFunc = "draw_sonar_indication"
  setupFunc = "setup_data"
  fovColor = Color(180, 180, 180, 255)
  targetColor = Color(255, 0, 0, 255)
  font = Fonts.hud
}

const HP_CONE_RADIUS = 350.0
const HP_GAIN_RADIUS = 80.0
const HP_BEARING_ARR_WIDTH_RATIO = 1.0 / 32 
const HP_BEARING_ARR_ASPECT = 5 
const HP_BEARING_ARR_WIDTH = HP_CONE_RADIUS * HP_BEARING_ARR_WIDTH_RATIO
const HP_BEARING_ARR_HEIGHT = HP_BEARING_ARR_WIDTH * HP_BEARING_ARR_ASPECT

let hpBearingSize = hdpxi(HP_CONE_RADIUS) * 2
let hpGainSize = hdpxi(HP_GAIN_RADIUS) * 2
let hpGainCenterSize = hdpxi(HP_GAIN_RADIUS)
let hpBearingArrWidth = hdpxi(HP_BEARING_ARR_WIDTH)
let hpBearingArrHeight = hdpxi(HP_BEARING_ARR_HEIGHT)

let hydrophoneMeasureIndication = @() {
  size = FLEX
  rendObj = ROBJ_DAS_CANVAS
  script = getDasScriptByPath("%rGui/hydrophoneMeasure.das")
  drawFunc = "draw_hydrophone_measure"
  setupFunc = "setup_data"
  coneRadius = HP_CONE_RADIUS
  gainRadius = HP_GAIN_RADIUS
  bearingArrWidth = HP_BEARING_ARR_WIDTH
  bearingArrHeight = HP_BEARING_ARR_HEIGHT
  hpBearingPicture    = Picture($"!ui/gameuiskin/hydrophone_bearing.svg:{hpBearingSize}:{hpBearingSize}:K")
  hpAimPicture        = Picture("ui/gameuiskin#hydrophone_aim.avif")
  hpGainCenterPicture = Picture($"!ui/gameuiskin/hydrophone_gain_center.svg:{hpGainCenterSize}:{hpGainCenterSize}:K")
  hpGainPicture       = Picture($"!ui/gameuiskin/hydrophone_gain.svg:{hpGainSize}:{hpGainSize}:K")
  hpBearingArrPicture = Picture($"!ui/gameuiskin/hydrophone_bearing_arrow.svg:{hpBearingArrWidth}:{hpBearingArrHeight}:F")
}

local activeSonarInterceptIndication = null

function getActiveSonarInterceptConfig() {
  let hudBlk = DataBlock()
  if (!tryLoadBlk(hudBlk, "config/hud.blk"))
    return {}

  let cfgBlk = hudBlk?.activeSonarIntercept
  return {
    pulseArcColor = cfgBlk?.getE3dcolor("pulseArcColor", E3DCOLOR(255, 0, 0, 128))
    pulseSectorColor = cfgBlk?.getE3dcolor("pulseSectorColor", E3DCOLOR(0, 0, 0, 0))
    pulseArcRadius = cfgBlk?.getReal("pulseArcRadius", 0.25)
    pulseArcWidth = cfgBlk?.getReal("pulseArcWidth", 0.5)
    pulseArcLineWidth = cfgBlk?.getReal("pulseArcLineWidth", 20.0)
    pulseArrowSize = cfgBlk?.getReal("pulseArrowSize", 0.025)
    pulseFadeTime = cfgBlk?.getReal("pulseFadeTime", 1.0)
  }
}

function getActiveSonarInterceptIndication() {
  if (activeSonarInterceptIndication != null)
    return activeSonarInterceptIndication

  activeSonarInterceptIndication = {
    size = FLEX
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath("%rGui/activeSonarInterceptIndication.das")
    drawFunc = "draw_active_sonar_intercept_indication"
    setupFunc = "setup_data"
  }.__update(getActiveSonarInterceptConfig())

  return activeSonarInterceptIndication
}

function sonarIndication() {
  let hydrophoneMeasureHints = mkHydrophoneMeasureHints(HP_CONE_RADIUS)
  return @(){
    watch = sonarDebugEnabled
    size = FLEX
    children = [
      getActiveSonarIndication()
      hydrophoneMeasureIndication
      hydrophoneMeasureHints
      sonarDebugEnabled.get() ? sonarIndicationDebug : null
      getActiveSonarInterceptIndication()
    ]
  }
}

return freeze({
  sonarIndication
})
