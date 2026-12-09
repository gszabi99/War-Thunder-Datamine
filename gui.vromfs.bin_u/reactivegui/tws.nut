import "%rGui/rwrSetting.nut" as rwrSetting
import "math" as math
from "%rGui/twsState.nut" import rwrTargetsTriggers, rwrTargetsPresenceTriggers, rwrTrackingTargetAgeMin, rwrLaunchingTargetAgeMin, mlwsTargetsTriggers, mlwsTargetsAgeMin, lwsTargetsTriggers
  , lwsTargetsAgeMin, IsMlwsLwsHudVisible, MlwsLwsSignalHoldTimeInv, RwrSignalHoldTimeInv, RwrNewTargetHoldTimeInv, IsRwrHudVisible, LastTargetAge
  , CurrentTime
from "%rGui/airState.nut" import MlwsLwsForMfd, MfdFontScale, RwrForMfd, RwrMfdPlacements
from "%rGui/planeState/planeToolsState.nut" import MfdRwrColor, RwrScale
from "%rGui/style/airHudStyle.nut" import hudFontHgt, isColorOrWhite, fontOutlineFxFactor, greenColor, fontOutlineColor
from "%rGui/compassState.nut" import CompassValue
from "%rGui/utils/cacheDasScriptForView.nut" import getDasScriptByPath
from "dagor.math" import IPoint3
from "%rGui/globals/ui_library.nut" import *

let { mlwsTargets, lwsTargets, rwrTargets, rwrTargetsPresence } = require("%rGui/twsState.nut")

const backgroundColor = Color(0, 0, 0, 50)
const RADAR_LINES_OPACITY = 0.42

const indicatorRadius = 70.0
const trackRadarsRadius = 0.04
const azimuthMarkLength = 50 * 3 * trackRadarsRadius
let scaleLineWidth = hdpx(LINE_WIDTH)
const targetLineWidth = hdpx(1)
const sectorLineWidth = hdpx(30)
const targetStateBorder = hdpx(3)

let txtStatePadding = [hdpx(9), hdpx(4), hdpx(6), hdpx(4)]

let styleText = {
  color = greenColor
  font = Fonts.hud
  fontFxColor = fontOutlineColor
  fontFxFactor = fontOutlineFxFactor
  fontFx = FFT_GLOW
  fontSize = hudFontHgt
}

enum centralMarkType {
  plane
  empty
  cross
  bigCross
}


let mfdRwrSettings = Watched({
    textColor = MfdRwrColor.get()
    backgroundColor = Color(0, 0, 0, 255)
    lineColor = MfdRwrColor.get()
    circleCnt = -1
    angleMarkStep = 30.0
    hasCompass = false
    digitalCompass = false
    centralMark = centralMarkType.plane
  })

function getMfdRwrRect(rect, scale = 1.0) {
  let width = rect[2] * scale
  let height = rect[3] * scale
  return [
    rect[0] + (1.0 - scale) * 0.5 * rect[2] + 0.17 * width,
    rect[1] + (1.0 - scale) * 0.5 * rect[3] + 0.17 * height,
    0.66 * width, 0.66 * height
  ]
}

function mkMfdRwr(scale, style, mkScope, mkLabels) {
  return function() {
    let pageScale = RwrScale.get()
    return {
      watch = [RwrMfdPlacements, RwrScale]
      children = RwrMfdPlacements.get().map(function(rect) {
        let bounds = getMfdRwrRect([rect.x, rect.y, rect.z, rect.w], pageScale)
        let side = min(bounds[2], bounds[3])
        return {
          pos = [bounds[0], bounds[1]]
          size = [bounds[2], bounds[3]]
          halign = ALIGN_CENTER
          valign = ALIGN_CENTER
          children = [
            {
              size = [side, side]
              hplace = ALIGN_CENTER
              vplace = ALIGN_CENTER
              children = mkScope(scale, style, side < 200)
            }
            side < 200 ? null : mkLabels(style)
          ]
        }
      })
    }
  }
}

function mfdRwrSettingsUpd(page_blk) {
  let textC = page_blk.getIPoint3("textColor", IPoint3(-1, -1, -1))
  let lineC = page_blk.getIPoint3("lineColor", IPoint3(-1, -1, -1))
  let backC = page_blk.getIPoint3("backgroundColor", IPoint3(0, 0, 0))
  mfdRwrSettings.set({
    textColor = textC.x < 0 ? MfdRwrColor.get() : Color(textC.x, textC.y, textC.z, 255)
    lineColor = lineC.x < 0 ? MfdRwrColor.get() : Color(lineC.x, lineC.y, lineC.z, 255)
    backgroundColor = Color(backC.x, backC.y, backC.z, 255)
    circleCnt = page_blk.getInt("circleCnt", -1)
    angleMarkStep = page_blk.getReal("angleMarkStep", 30)
    hasCompass = page_blk.getBool("hasCompass", false)
    digitalCompass = page_blk.getBool("digitalCompass", false)
    centralMark = centralMarkType?[page_blk.getStr("centralMark", "plane")] ?? centralMarkType.plane
  })
}

let targetsCommonOpacity = Computed(@() max(0.0, 1.0 - min(LastTargetAge.get() * min(RwrSignalHoldTimeInv.get(), MlwsLwsSignalHoldTimeInv.get()), 1.0)))

function centeredIcon(colorWatched, centralCircleSizeMult) {
  let circleCommands = [
    [VECTOR_ELLIPSE, 50, 50, indicatorRadius * 0.1 * centralCircleSizeMult, indicatorRadius * 0.1 * centralCircleSizeMult]
  ]
  return {
    size = FLEX
    children = [
      @() {
        watch = [targetsCommonOpacity, colorWatched]
        rendObj = ROBJ_VECTOR_CANVAS
        size = FLEX
        fillColor = 0
        color = colorWatched.get()
        opacity = targetsCommonOpacity.get()
        lineWidth = scaleLineWidth
        commands = circleCommands
      },
      @() {
        watch = colorWatched
        rendObj = ROBJ_VECTOR_CANVAS
        lineWidth = scaleLineWidth
        fillColor = 0
        color = colorWatched.get()
        vplace = ALIGN_CENTER
        hplace = ALIGN_CENTER
        size = [pw(10 * centralCircleSizeMult), ph(10 * centralCircleSizeMult)]
        pos = const [0, 0]
        opacity = RADAR_LINES_OPACITY
        commands = const [
          [VECTOR_LINE, 10, 50, 90, 50],
          [VECTOR_LINE, 50, 10, 50, 90]
        ]
      }
    ]
  }
}

let aircraftVectorImageCommands = (function() {
  const tailW = 25
  const tailH = 10
  const tailOffset1 = 10
  const tailOffset2 = 5
  const tailOffset3 = 25
  const fuselageWHalf = 10
  const wingOffset1 = 45
  const wingOffset2 = 30
  const wingW = 32
  const wingH = 18
  const wingOffset3 = 30
  const noseOffset = 5

  return [
    [VECTOR_POLY,
      
      50, 100 - tailOffset1,
      50 - tailW, 100 - tailOffset2,
      50 - tailW, 100 - tailOffset2 - tailH,
      50 - fuselageWHalf, 100 - tailOffset3,
      
      50 - fuselageWHalf, 100 - wingOffset1,
      50 - fuselageWHalf - wingW, 100 - wingOffset2,
      50 - fuselageWHalf - wingW, 100 - wingOffset2 - wingH,
      50 - fuselageWHalf, wingOffset3,
      
      50, noseOffset,
      
      50 + fuselageWHalf, wingOffset3,
      50 + fuselageWHalf + wingW, 100 - wingOffset2 - wingH,
      50 + fuselageWHalf + wingW, 100 - wingOffset2,
      50 + fuselageWHalf, 100 - wingOffset1,
      
      50 + fuselageWHalf, 100 - tailOffset3,
      50 + tailW, 100 - tailOffset2 - tailH,
      50 + tailW, 100 - tailOffset2
    ]
  ]
}())


function centeredAircraftIcon(colorWatched, centralCircleSizeMult) {
  let lineWidth = hdpx(2)
  let aircraftIcon = @() {
    watch = colorWatched
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth
    fillColor = 0
    color = colorWatched.get()
    vplace = ALIGN_CENTER
    hplace = ALIGN_CENTER
    size = [pw(10 * centralCircleSizeMult), ph(10 * centralCircleSizeMult)]
    opacity = RADAR_LINES_OPACITY
    commands = aircraftVectorImageCommands
  }
  let circleCommands = [
    [VECTOR_ELLIPSE, 50, 50, indicatorRadius * 0.1 * centralCircleSizeMult, indicatorRadius * 0.1 * centralCircleSizeMult]
  ]

  return {
    size = FLEX
    children = [
      @() {
        watch = [targetsCommonOpacity, colorWatched]
        rendObj = ROBJ_VECTOR_CANVAS
        size = FLEX
        fillColor = 0
        color = colorWatched.get()
        opacity = targetsCommonOpacity.get()
        lineWidth = scaleLineWidth
        commands = circleCommands
      },
      aircraftIcon
    ]
  }
}

let targetsOpacityMult = Computed(@() math.floor((math.sin(CurrentTime.get() * 10.0) + 0.5)))
let targetsOpacity = Computed(@() max(0.0, 1.0 - min(LastTargetAge.get() * MlwsLwsSignalHoldTimeInv.get(), 1.0)) * targetsOpacityMult.get())

let createCircle = @(colorWatched, backGroundColorEnabled, scale = 1.0, isForTank = false, circleCnt = -1) function() {
  local circles = [[VECTOR_ELLIPSE, 50, 50, indicatorRadius * scale, indicatorRadius * scale]]
  if (circleCnt > 1) {
    let step = indicatorRadius / circleCnt
    for (local i = 1; i < circleCnt; ++i) {
      circles.append([VECTOR_ELLIPSE, 50, 50, step * i * scale, step * i * scale])
    }
  }
  return {
    watch = [targetsOpacity, colorWatched]
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = scaleLineWidth
    fillColor = backGroundColorEnabled ? backgroundColor : 0
    color = colorWatched.get()
    opacity = !isForTank ? 1.0 : targetsOpacity.get()
    size = FLEX
    commands = circles
  }
}

function createAzimuthMark(colorWatch, scale = 1.0, isForTank = false, angleStep = 30, circles = -1) {
  let angle = math.PI * angleStep / 180.0
  let dashCount = 360.0 / angleStep
  let circleCnt = max(circles, 1)
  let step = indicatorRadius / circleCnt * scale
  let commandsCount = (dashCount * circleCnt).tointeger()
  let azimuthMarksCommands = array(commandsCount).map(@(_, i) [
    VECTOR_LINE,
    50 + math.cos(i * angle) * (step * (i / dashCount + 1).tointeger() - azimuthMarkLength),
    50 + math.sin(i * angle) * (step * (i / dashCount + 1).tointeger() - azimuthMarkLength),
    50 + math.cos(i * angle) * step * (i / dashCount + 1).tointeger(),
    50 + math.sin(i * angle) * step * (i / dashCount + 1).tointeger(),
  ])

  return @() {
    watch = [targetsOpacity, colorWatch]
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = targetLineWidth
    fillColor = 0
    size = FLEX
    color = colorWatch.get()
    opacity = !isForTank ? RADAR_LINES_OPACITY : targetsOpacity.get() * RADAR_LINES_OPACITY
    commands = azimuthMarksCommands
  }
}

let twsBackground = @(colorWatched, isForTank = false) function() {

  let res = { watch = [IsMlwsLwsHudVisible, MlwsLwsForMfd] }

  if (!IsMlwsLwsHudVisible.get() && !MlwsLwsForMfd.get())
    return res

  return res.__update({
    size = FLEX
    children = [
      createCircle(colorWatched, true, 1, isForTank, -1),
      createAzimuthMark(colorWatched, 1, isForTank)
    ]
  })
}

let rwrBackground = @(colorWatched, scale, forMfd) function() {

  let res = { watch = [IsRwrHudVisible, IsMlwsLwsHudVisible] }

  if (!IsRwrHudVisible.get() && !RwrForMfd.get())
    return res

  return res.__update({
    size = const [pw(75), ph(75)]
    pos = const [pw(12.5), ph(12.5)]
    children = [
      createCircle(colorWatched, !IsMlwsLwsHudVisible.get(), scale, false, forMfd ? mfdRwrSettings.get().circleCnt : -1)
      createAzimuthMark(colorWatched, scale, false, forMfd ? mfdRwrSettings.get().angleMarkStep : 30.0, forMfd ? mfdRwrSettings.get().circleCnt : -1)
    ]
  })
}

let rocketVector =
  [
    
    [VECTOR_LINE, -15, -40, -15, -30],
    [VECTOR_LINE, -15, -40, -5, -35],
    [VECTOR_LINE, -15, -30, -5, -25],
    
    [VECTOR_LINE, 15, -40, 15, -30],
    [VECTOR_LINE, 15, -40, 5, -35],
    [VECTOR_LINE, 15, -30, 5, -25],
    
    [VECTOR_LINE, -15, 0, -15, 10],
    [VECTOR_LINE, -15, 0, -5, 5],
    [VECTOR_LINE, -15, 10, -5, 15],
    
    [VECTOR_LINE, 15, 0, 15, 10],
    [VECTOR_LINE, 15, 0, 5, 5],
    [VECTOR_LINE, 15, 10, 5, 15],
    
    [VECTOR_LINE, -5, -25, -5, 0],
    [VECTOR_LINE, 5, -25, 5, 0],
    [VECTOR_LINE, -5, -35, 5, -35],
    
    [VECTOR_LINE, -5, 15, -5, 30],
    [VECTOR_LINE, 5, 15, 5, 30],
    
    [VECTOR_LINE, -5, 30, 0, 40],
    [VECTOR_LINE, 5, 30, 0, 40]
  ]

const sectorOpacityMult = 0.25
const mlwsRadiusMin = 20.0
const mlwsRadiusMax = 100.0
const mlwsMarkHalfSize = 0.225


function calcMlwsRadiusMax(target, areaSize, bounds) {
  if (bounds == null || areaSize <= 0.0)
    return mlwsRadiusMax
  let distMax = areaSize * math.sqrt(2.0)
  let markHalfSize = mlwsMarkHalfSize * areaSize
  let limitX = (target.x < 0.0 ? bounds.left : bounds.right) - markHalfSize
  let limitY = (target.y < 0.0 ? bounds.top : bounds.bottom) - markHalfSize
  let distX = limitX / max(math.fabs(target.x), 0.001)
  let distY = limitY / max(math.fabs(target.y), 0.001)
  return clamp(min(distX, distY) / distMax, 0.0, 1.0) * mlwsRadiusMax
}

let lswTargetTransform = {
  pivot = 0.0
  rotate = 135.0 
}

function createMlwsTarget(index, colorWatch, areaSize, bounds) {
  let target = mlwsTargets[index]
  let radiusMax = max(calcMlwsRadiusMax(target, areaSize, bounds), mlwsRadiusMin)
  let targetOpacity = Computed(@() max(0.0, 1.0 - min(target.age * MlwsLwsSignalHoldTimeInv.get(), 1.0)) * targetsOpacityMult.get())
  let radius = mlwsRadiusMin + target.rangeRel * (radiusMax - mlwsRadiusMin)
  let targetComponent = @() {
    watch = [targetOpacity, colorWatch]
    color = isColorOrWhite(colorWatch.get())
    rendObj = ROBJ_VECTOR_CANVAS
    pos = [pw(radius), ph(radius)]
    size = const [pw(50), ph(50)]
    lineWidth = targetLineWidth
    fillColor = 0
    opacity = targetOpacity.get()
    transform = lswTargetTransform
    commands = rocketVector
    children = target.enemy ? null
      : {
          color = isColorOrWhite(colorWatch.get())
          rendObj = ROBJ_VECTOR_CANVAS
          lineWidth = targetLineWidth
          fillColor = backgroundColor
          opacity = targetOpacity.get()
          size = FLEX
          commands = const [[VECTOR_ELLIPSE, 0, 0, 45, 45]]
        }
  }

  local sector = null
  if (target.sector > 2.0) {
    let commands = [
      [VECTOR_SECTOR, 0, 0, 143, 143, 45 - target.sector, 45 + target.sector]
    ]
    sector = @() {
      watch = [targetOpacity, colorWatch]
      color = isColorOrWhite(colorWatch.get())
      rendObj = ROBJ_VECTOR_CANVAS
      size = const [pw(100), ph(100)]
      lineWidth = sectorLineWidth
      fillColor = 0
      opacity = targetOpacity.get() * sectorOpacityMult
      commands
    }
  }

  return {
    size = FLEX
    pos = const [pw(50), ph(50)]
    transform = {
      pivot = 0.0
      rotate = math.atan2(target.y, target.x) * (180.0 / math.PI) - 45
    }
    children = [
      targetComponent,
      sector
    ]
  }
}

let cmdsLwsTargetTank = freeze([
  [VECTOR_LINE, 15, 0, 0, 50],
  [VECTOR_LINE, -15, 0, 0, 50],
  [VECTOR_LINE, 15, 0, -15, 0],
])

let cmdsLwsTargetNonTank = freeze([
  [VECTOR_LINE, 0, -25, 0, 5],
  [VECTOR_LINE, 0, 13, 0, 27],
  [VECTOR_LINE, 5, 13, 11, 22],
  [VECTOR_LINE, -5, 13, -11, 22],
  [VECTOR_LINE, -6, 10, -15, 10],
  [VECTOR_LINE, 6, 10, 15, 10]
])

function createLwsTarget(index, colorWatched, isForTank = false) {
  let target = lwsTargets[index]
  let targetOpacity = Computed(@() max(0.0, 1.0 - min(target.age * MlwsLwsSignalHoldTimeInv.get(), 1.0)) * targetsOpacityMult.get())
  let targetComponent = @() {
    watch = [targetOpacity, colorWatched]
    color = isColorOrWhite(colorWatched.get())
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = targetLineWidth
    fillColor = 0
    opacity = targetOpacity.get()
    size = const [pw(50), ph(50)]
    pos = const [pw(100), ph(100)]
    commands = isForTank ? cmdsLwsTargetTank : cmdsLwsTargetNonTank

    transform = lswTargetTransform

    children = target.enemy ? null
      : {
          color = isColorOrWhite(colorWatched.get())
          rendObj = ROBJ_VECTOR_CANVAS
          lineWidth = targetLineWidth
          fillColor = backgroundColor
          opacity = targetOpacity.get()
          size = FLEX
          commands = const [[VECTOR_ELLIPSE, 0, 0, 45, 45]]
        }
  }

  local sector = null
  if (target.sector > 2.0) {
    let commands = [
      [VECTOR_SECTOR, 0, 0, 143, 143, -90 - target.sector, -90 + target.sector]
    ]
    sector = @() {
      watch = [targetOpacity, colorWatched]
      color = isColorOrWhite(colorWatched.get())
      rendObj = ROBJ_VECTOR_CANVAS
      size = const [pw(100), ph(100)]
      lineWidth = sectorLineWidth
      fillColor = 0
      opacity = targetOpacity.get() * sectorOpacityMult
      commands
      transform = lswTargetTransform
    }
  }

  return {
    size = FLEX
    pos = const [pw(50), ph(50)]
    transform = {
      pivot = 0.0
      rotate = math.atan2(target.y, target.x) * (180.0 / math.PI) - 45
    }
    children = [
      targetComponent,
      sector
    ]
  }
}

let cmdsRwrTarget = [
  [VECTOR_SECTOR, -0, -0, 35, 25, -230, 230],
  [VECTOR_SECTOR, -0, -0, 45, 35, -240, 240],
  [VECTOR_SECTOR, -0, -0, 55, 45, -250, 250]
]

let rwrTargetTransform = {
  pivot = 0.0
  rotate = 45.0
}

function createRwrTarget(target, colorWatched, fontSizeMult, centralCircleSizeMult, forMfd) {


  if (!target.valid)
    return @() { }

  let targetRange = 0.3 + target.rangeRel * 0.7

  let targetOpacityRwr = Computed(@() max(0.0, 1.0 - min(target.age * RwrSignalHoldTimeInv.get(), 1.0)) *
    (target.launch && ((CurrentTime.get() * 4.0).tointeger() % 2) == 0 ? 0.0 : 1.0) *
    (target.show ? 1.0 : 0.2))
  let priorityTargetWidth = target.priority ? 2 : 1
  let priorityTargetOpacity = priorityTargetWidth
  let priorityTargetLineWidth = hdpx(priorityTargetWidth)

  local targetComponent = null
  local targetType = null
  if (target.groupId != null)
    targetType = @()
      styleText.__merge({
        watch = [colorWatched, MfdFontScale]
        rendObj = ROBJ_TEXT
        pos = [pw(target.x * 100.0 * targetRange), ph(target.y * 100.0 * targetRange)]
        size = FLEX
        halign = ALIGN_CENTER
        valign = ALIGN_CENTER
        fontSize = forMfd ? (fontSizeMult * (MfdFontScale.get() > 0.0 ? MfdFontScale.get() : 1.0) * hudFontHgt) : hudFontHgt
        text = target.groupId >= 0 && target.groupId < rwrSetting.get().direction.len() ? rwrSetting.get().direction[target.groupId].text : "?"
        color = forMfd ? mfdRwrSettings.get().textColor : isColorOrWhite(colorWatched.get())
      })
  else
    targetComponent = @() {
      watch = colorWatched
      color = isColorOrWhite(colorWatched.get())
      rendObj = ROBJ_VECTOR_CANVAS
      lineWidth = priorityTargetLineWidth
      fillColor = 0
      size = const [pw(50), ph(50)]
      pos = [pw(85 * targetRange), ph(85 * targetRange)]
      commands = cmdsRwrTarget
      transform = rwrTargetTransform
      children = target.enemy ? null
        : {
            color = isColorOrWhite(colorWatched.get())
            rendObj = ROBJ_VECTOR_CANVAS
            lineWidth = priorityTargetLineWidth
            size = FLEX
            commands = const [[VECTOR_LINE, -20, -40, -20, 40]]
          }
      }

  local trackLine = null
  if (target.track || target.launch) {
    const nearRadius = -175
    let farRadius = target.groupId != null ? nearRadius + 90 * target.rangeRel : nearRadius + 110 * target.rangeRel
    const dashLength = hdpx(5)
    const spaceLength = hdpx(3)
    trackLine = @() {
      watch = colorWatched
      color = isColorOrWhite(colorWatched.get())
      rendObj = ROBJ_VECTOR_CANVAS
      size = const [pw(50), ph(50)]
      pos = const [pw(100), ph(100)]
      lineWidth = priorityTargetLineWidth
      commands = [
        [VECTOR_LINE_DASHED, nearRadius, nearRadius, farRadius, farRadius, dashLength, spaceLength]
      ]
    }
  }

  local sector = null
  if (target.sector > 2.0) {
    let lineWidth = hdpx(35)
    let commands = [
      [VECTOR_SECTOR, 0, 0, 100 * targetRange, 100 * targetRange, -target.sector, target.sector]
    ]
    sector = @() {
      watch = [targetOpacityRwr, colorWatched]
      color = isColorOrWhite(colorWatched.get())
      rendObj = ROBJ_VECTOR_CANVAS
      size = const [pw(100), ph(100)]
      lineWidth
      fillColor = 0
      opacity = targetOpacityRwr.get() * priorityTargetOpacity
      commands
      transform = rwrTargetTransform
    }
  }

  local newTarget = null
  local age0 = target.age0
  let age0Rel = age0 * RwrNewTargetHoldTimeInv.get()
  if (RwrNewTargetHoldTimeInv.get() < 10.0 && age0Rel < 1.0) {
    let newTargetRadius = 20.0 / targetRange
    newTarget = @() {
      watch = colorWatched
      color = isColorOrWhite(colorWatched.get())
      rendObj = ROBJ_VECTOR_CANVAS
      lineWidth = priorityTargetLineWidth
      fillColor = 0
      size = [pw(100 * targetRange), ph(100 * targetRange)]
      commands = [ [VECTOR_ELLIPSE, 100.0, 0.0, newTargetRadius, newTargetRadius] ]
      transform = rwrTargetTransform
    }
  }

  local iffMark = null
  if (targetType != null && !target.enemy) {
    iffMark = @() {
      watch = colorWatched
      color = isColorOrWhite(colorWatched.get())
      rendObj = ROBJ_VECTOR_CANVAS
      lineWidth = priorityTargetLineWidth
      fillColor = 0
      size = FLEX
      pos = [pw(target.x * 100.0 * targetRange), ph(target.y * 100.0 * targetRange)]
      commands = const [[VECTOR_LINE, 40, 35, 60, 35]]
    }
  }

  local elevationMark = null
  if (target.priority && math.fabs(target.elev) > 0.1) {
    let elevationMarkRadius = indicatorRadius * 0.2 * centralCircleSizeMult
    let start = target.elev > 0.1 ? 180 : 0
    let commands = [[VECTOR_SECTOR, 50, 50, elevationMarkRadius, elevationMarkRadius, start, start + 180]]
    elevationMark = @() {
      watch = [targetOpacityRwr, colorWatched]
      rendObj = ROBJ_VECTOR_CANVAS
      size = FLEX
      color = colorWatched.get()
      fillColor = 0
      opacity = targetOpacityRwr.get()
      lineWidth = scaleLineWidth * 4
      commands
    }
  }

  let targetChildren = [
    {
      pos = const [pw(50), ph(50)]
      size = FLEX
      transform = {
        pivot = 0.0
        rotate = math.atan2(target.y, target.x) * (180.0 / math.PI) - 45.0
      }
      children = [
        trackLine,
        sector,
        targetComponent,
        newTarget 
      ]
    },
    targetType,
    iffMark,
    elevationMark
  ]

  return @() {
    watch = targetOpacityRwr
    size = FLEX
    opacity = targetOpacityRwr.get()
    children = targetChildren
  }
}

function createRwrTargetPresence(index, colorWatched) {
  let targetPresence = rwrTargetsPresence[index]

  let targetOpacityRwr = Computed(@() max(0.0, targetPresence.presents ? 1.0 - min(targetPresence.age * RwrSignalHoldTimeInv.get(), 0.9) : 0.1))
  let prioritySizeMult = targetPresence.priority ? 2 : 1
  let priorityLineWidth = hdpx(2 * prioritySizeMult)

  local targetPresenceType = @()
    styleText.__merge({
      watch = [rwrSetting, colorWatched]
      rendObj = ROBJ_TEXT
      size = FLEX
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      text = index < rwrSetting.get().presence.len() ? rwrSetting.get().presence[index].text : ""
      color = isColorOrWhite(colorWatched.get())
    })
  local targetPresenceBorder = @() {
    watch = colorWatched
    rendObj = ROBJ_VECTOR_CANVAS
    size = FLEX
    lineWidth = priorityLineWidth
    color = isColorOrWhite(colorWatched.get())
    fillColor = 0
    commands = const [
      [VECTOR_RECTANGLE, 10, 30, 80, 40]
    ]
  }

  const colsMax = 3
  let row = index / colsMax
  let col = index - row * colsMax
  let cols = min(rwrTargetsPresence.len() - row * colsMax, colsMax)

  return @() {
    watch = [IsMlwsLwsHudVisible, targetOpacityRwr]
    pos = [pw((cols - 1) * -42.5 + col * 85), IsMlwsLwsHudVisible.get() ? ph(200 + row * 50) : ph(150 + row * 50)]
    size = FLEX
    opacity = targetOpacityRwr.get()
    children = [
      targetPresenceType,
      targetPresenceBorder
    ]
  }
}

let mkTargetsStateBorder = @(colorWatched) @() {
  watch = colorWatched
  rendObj = ROBJ_BOX
  size = FLEX
  borderWidth = targetStateBorder
  borderColor = isColorOrWhite(colorWatched.get())
}

function mlwsTargetsState(colorWatched) {
  let mlwsTargetsStateOpacity = Computed(@() max(0.0, 1.0 - mlwsTargetsAgeMin.get() * MlwsLwsSignalHoldTimeInv.get()) *
    (((CurrentTime.get() * 4.0).tointeger() % 2) == 0 ? 0.0 : 1.0))
  let targetsState = @()
    styleText.__merge({
      watch = colorWatched
      rendObj = ROBJ_TEXT
      padding = txtStatePadding
      text = loc("hud/mlws_missile")
      color = isColorOrWhite(colorWatched.get())
    })
  let targetsStateBorder = mkTargetsStateBorder(colorWatched)
  return @() {
    watch = [IsMlwsLwsHudVisible, mlwsTargetsStateOpacity]
    pos = [pw(100), IsMlwsLwsHudVisible.get() ? ph(-165) : ph(-115)]
    hplace = ALIGN_CENTER
    opacity = mlwsTargetsStateOpacity.get()
    children = mlwsTargetsStateOpacity.get() > 0.01
      ? [ targetsState, targetsStateBorder ]
      : null
  }
}

function mlwsTargetsComponent(colorWatch, areaSize, boundsWatched) {
  let watch = boundsWatched == null ? mlwsTargetsTriggers : [mlwsTargetsTriggers, boundsWatched]

  return @() {
    watch
    size = FLEX
    children = mlwsTargets.filter(@(t) t != null).map(@(_, i) createMlwsTarget(i, colorWatch, areaSize, boundsWatched?.get()))
  }
}

function lwsTargetsState(colorWatched) {
  let lwsTargetsStateOpacity = Computed(@() max(0.0, 1.0 - lwsTargetsAgeMin.get() * MlwsLwsSignalHoldTimeInv.get()) *
    (((CurrentTime.get() * 4.0).tointeger() % 2) == 0 ? 0.0 : 1.0))
  let targetsState = @()
    styleText.__merge({
      watch = colorWatched
      rendObj = ROBJ_TEXT
      padding = txtStatePadding
      text = loc("hud/lws_laser")
      color = isColorOrWhite(colorWatched.get())
    })
  let targetsStateBorder = mkTargetsStateBorder(colorWatched)
  return @() {
    watch = [IsMlwsLwsHudVisible, lwsTargetsStateOpacity]
    pos = [pw(-100), IsMlwsLwsHudVisible.get() ? ph(-165) : ph(-115)]
    hplace = ALIGN_CENTER
    opacity = lwsTargetsStateOpacity.get()
    children = lwsTargetsStateOpacity.get() > 0.01
      ? [ targetsState, targetsStateBorder ]
      : null
  }
}

function lwsTargetsComponent(colorWatched, isForTank = false) {

  return @() {
    watch = lwsTargetsTriggers
    size = FLEX
    children = lwsTargets.filter(@(t) t != null).map(@(_, i) createLwsTarget(i, colorWatched, isForTank))
  }
}

function rwrTargetsState(colorWatched) {
  let rwrTargetsLaunch = Computed(@() rwrLaunchingTargetAgeMin.get() * RwrSignalHoldTimeInv.get() < 1.0 )
  let rwrTargetsStateOpacity = Computed(@() max(0.0, 1.0 - min(rwrTrackingTargetAgeMin.get(), rwrLaunchingTargetAgeMin.get()) * RwrSignalHoldTimeInv.get()) *
    (rwrTargetsLaunch.get() && ((CurrentTime.get() * 4.0).tointeger() % 2) == 0 ? 0.0 : 1.0) )
  let targetsState = @()
    styleText.__merge({
      watch = [rwrTargetsLaunch, colorWatched]
      rendObj = ROBJ_TEXT
      padding = txtStatePadding
      text = rwrTargetsLaunch.get() ? loc("hud/rwr_launch") : loc("hud/rwr_track")
      color = isColorOrWhite(colorWatched.get())
    })
  let targetsStateBorder = mkTargetsStateBorder(colorWatched)
  return @() {
    watch = [IsMlwsLwsHudVisible, rwrTargetsStateOpacity]
    pos = [pw(0), IsMlwsLwsHudVisible.get() ? ph(-165) : ph(-115)]
    hplace = ALIGN_CENTER
    opacity = rwrTargetsStateOpacity.get()
    children = rwrTargetsStateOpacity.get() > 0.01
      ? [ targetsState, targetsStateBorder ]
      : null
  }
}

let rwrTargetsComponent = function(colorWatched, fontSizeMult, centralCircleSizeMult, forMfd) {
  return @() {
    watch = rwrTargetsTriggers
    size = FLEX
    children = rwrTargets.map(@(target) createRwrTarget(target, colorWatched, fontSizeMult, centralCircleSizeMult, forMfd))
  }
}

let rwrTargetsPresenceComponent = function(colorWatched) {
  return @() {
    watch = rwrTargetsPresenceTriggers
    size = FLEX
    children = rwrTargetsPresence.filter(@(t) t != null).map(@(_, i) createRwrTargetPresence(i, colorWatched))
  }
}

let compass = @(colorWatched, forMfd, scale, angleStep) function() {

  let res = { watch = mfdRwrSettings }

  if (!forMfd || !mfdRwrSettings.get().hasCompass)
    return res

  let angle = math.PI * angleStep / 180.0
  let dashCount = (360.0 / angleStep).tointeger()

  let commands = array(dashCount).map(@(_, i) [
    VECTOR_LINE,
    50 + math.cos(i * angle) * (indicatorRadius + azimuthMarkLength * 0.5),
    50 + math.sin(i * angle) * (indicatorRadius + azimuthMarkLength * 0.5),
    50 + math.cos(i * angle) * indicatorRadius,
    50 + math.sin(i * angle) * indicatorRadius,
  ])

  local azimuthMarks = []
  if (!mfdRwrSettings.get().digitalCompass) {
    azimuthMarks.append(
      {
        rendObj = ROBJ_TEXT
        pos = const [pw(48), ph(125)]
        size = const [pw(4), SIZE_TO_CONTENT]
        color = mfdRwrSettings.get().textColor
        font = Fonts.hud
        fontSize = 20 * scale
        text = "S"
        halign = ALIGN_CENTER
      }
      {
        rendObj = ROBJ_TEXT
        pos = const [pw(48), ph(-32)]
        size = const [pw(4), SIZE_TO_CONTENT]
        color = mfdRwrSettings.get().textColor
        font = Fonts.hud
        fontSize = 20 * scale
        text = "N"
        halign = ALIGN_CENTER
      }
      {
        rendObj = ROBJ_TEXT
        pos = const [pw(-30), ph(46)]
        size = const [SIZE_TO_CONTENT, ph(8)]
        color = mfdRwrSettings.get().textColor
        font = Fonts.hud
        fontSize = 20 * scale
        text = "W"
        valign = ALIGN_CENTER
      }
      {
        rendObj = ROBJ_TEXT
        pos = const [pw(125), ph(46)]
        size = const [SIZE_TO_CONTENT, ph(8)]
        color = mfdRwrSettings.get().textColor
        font = Fonts.hud
        fontSize = 20 * scale
        text = "E"
        valign = ALIGN_CENTER
      }
    )
  }
  else {
    for (local i = 0; i < dashCount; ++i) {
      azimuthMarks.append({
        rendObj = ROBJ_TEXT
        pos = const [pw(40), ph(-33)]
        size = const [pw(20), ph(100)]
        color = mfdRwrSettings.get().textColor
        font = Fonts.hud
        fontSize = 20 * scale
        text = (i * angleStep).tointeger()
        halign = ALIGN_CENTER
        transform = {
          rotate = i * angleStep
          pivot = const [0.5, 0.5 + 0.33]
        }
      })
    }
  }

  return {
    watch = [mfdRwrSettings, colorWatched]
    size = [pw(75 * scale), ph(75 * scale)]
    pos = [pw(50 - 75 * scale * 0.5), ph(50 - 75 * scale * 0.5)]
    rendObj = ROBJ_VECTOR_CANVAS
    color = colorWatched.get()
    fillColor = 0
    lineWidth = 2
    commands
    children = azimuthMarks
    behavior = Behaviors.RtPropUpdate
    update = @() {
      transform = {
        rotate = CompassValue.get()
      }
    }
  }
}

function centralCross(colorWatched, centralCircleSizeMult) {
  return @() {
    watch = colorWatched
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = 2
    fillColor = 0
    color = colorWatched.get()
    vplace = ALIGN_CENTER
    hplace = ALIGN_CENTER
    size = [pw(20 * centralCircleSizeMult), ph(20 * centralCircleSizeMult)]
    opacity = RADAR_LINES_OPACITY
    commands = const [
      [VECTOR_LINE, 0, 50, 100, 50],
      [VECTOR_LINE, 50, 0, 50, 100]
    ]
  }
}

function centralBigCross(colorWatched, _centralCircleSizeMult) {
  return @() {
    watch = colorWatched
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = 2
    fillColor = 0
    color = colorWatched.get()
    vplace = ALIGN_CENTER
    hplace = ALIGN_CENTER
    size = FLEX
    opacity = RADAR_LINES_OPACITY
    commands = const [
      [VECTOR_LINE, 0, 50, 100, 50],
      [VECTOR_LINE, 50, 0, 50, 100]
    ]
  }
}

function getCentralMark(forMfd, centralMark) {
  if (!forMfd)
    return centeredIcon
  if (centralMark == centralMarkType.plane)
    return centeredAircraftIcon
  else if (centralMark == centralMarkType.empty)
    return null
  else if (centralMark == centralMarkType.cross)
    return centralCross
  else if (centralMark == centralMarkType.bigCross)
    return centralBigCross
  return centeredAircraftIcon
}

function scope(colorWatched, relativCircleRadius, scale, ratio, needDrawCentralIcon,
    needDrawBackground, fontSizeMult, needAdditionalLights, forMfd, centralCircleSizeMult, mlwsAreaSize, mlwsBoundsWatched) {
  let lineColor = forMfd ? Computed(@() mfdRwrSettings.get().lineColor) : colorWatched
  return @(){
    watch = mfdRwrSettings
    size = FLEX
    children = [
      twsBackground(colorWatched, !needDrawCentralIcon), 
      needDrawBackground ? rwrBackground(lineColor, scale, forMfd) : null, 
      needDrawCentralIcon ? getCentralMark(forMfd, mfdRwrSettings.get().centralMark)?(colorWatched, centralCircleSizeMult) : null, 
      compass(lineColor, forMfd, scale, mfdRwrSettings.get().angleMarkStep),
      {
        size = [pw(relativCircleRadius * scale * ratio), ph(relativCircleRadius * scale)]
        vplace = ALIGN_CENTER
        hplace = ALIGN_CENTER
        children = [
          needAdditionalLights ? mlwsTargetsState(lineColor) : null
          mlwsTargetsComponent(lineColor, mlwsAreaSize, mlwsBoundsWatched)
          needAdditionalLights ? lwsTargetsState(lineColor) : null
          lwsTargetsComponent(lineColor, !needDrawCentralIcon)
          needAdditionalLights ? rwrTargetsState(lineColor) : null
          rwrTargetsComponent(lineColor, fontSizeMult, centralCircleSizeMult, forMfd)
          needAdditionalLights ? rwrTargetsPresenceComponent(lineColor) : null
        ]
      }
    ]
  }
}

let tws = kwarg(function(colorWatched, posWatched, sizeWatched, relativCircleSize = 0, scale = 1.0,
    needDrawCentralIcon = true, needDrawBackground = true, fontSizeMult = 1.0,
    needAdditionalLights = true, forMfd = false, centralCircleSizeMult = 1.0, mlwsBoundsWatched = null) {
  return @() {
    watch = [posWatched, sizeWatched]
    size = sizeWatched.get()
    pos = posWatched.get()
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = scope(colorWatched, relativCircleSize, scale, sizeWatched.get()[0] > 0.0 ? sizeWatched.get()[1] / sizeWatched.get()[0] : 1.0,
     needDrawCentralIcon, needDrawBackground, fontSizeMult, needAdditionalLights, forMfd, centralCircleSizeMult,
     sizeWatched.get()[1] * relativCircleSize * scale * 0.01, mlwsBoundsWatched)
  }
})

let twsDas = kwarg(function(colorWatched, posWatched, sizeWatched) {
  return @() {
    watch = [posWatched, sizeWatched, colorWatched]
    size = sizeWatched.get()
    pos = posWatched.get()
    rendObj = ROBJ_DAS_CANVAS
    script = getDasScriptByPath("%rGui/tws.das")
    drawFunc = "draw_hud"
    setupFunc = "setup_data"

    lineWidth = LINE_WIDTH
    color = colorWatched.get()
    font = Fonts.hud
    fontSize = hudFontHgt
    fontFxColor = fontOutlineColor
    fontFxFactor = fontOutlineFxFactor
    textColor = isColorOrWhite(colorWatched.get())
  }
})

return freeze({
  tws
  twsDas
  mfdRwrSettings
  mfdRwrSettingsUpd
  getMfdRwrRect
  mkMfdRwr
})