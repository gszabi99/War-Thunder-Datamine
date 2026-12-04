import "math" as math
from "%rGui/airState.nut" import FlaresCount, ChaffsCount
from "%rGui/twsState.nut" import rwrTargetsTriggers, CurrentTime
from "%rGui/planeRwrs/rwrF35ThreatsLibrary.nut" import settings
from "string" import format
from "%sqstd/math_ex.nut" import degToRad
from "%rGui/globals/ui_library.nut" import *

from "%rGui/planeState/planeFlyState.nut" import CompassValue

let { rwrTargets, rwrTargetsOrder } = require("%rGui/twsState.nut")

const greenColor = Color(10, 202, 10, 250)
const cyanColor = Color(0, 200, 255, 250)
const whiteColor = Color(220, 220, 220, 250)
const bgColor = Color(0, 0, 0, 255)

let baseLineWidth = LINE_WIDTH * 0.5

let styleText = {
  color = greenColor
  font = Fonts.hud
  fontFxColor = Color(0, 0, 0, 255)
  fontFxFactor = max(70, baseLineWidth * 90)
  fontFx = FFT_GLOW
  fontSize = getFontDefHt("hud") * 2.0 * 0.4
}

let blinkPhase = Computed(@() ((CurrentTime.get() * 4.0).tointeger() % 2) == 0 ? 0.0 : 1.0)

const outerCircle = 0.85
const innerCircle = 0.45

function makeGridCommands() {
  let commands = [
    [VECTOR_ELLIPSE, 0, 0, outerCircle * 100.0, outerCircle * 100.0],
    [VECTOR_ELLIPSE, 0, 0, innerCircle * 100.0, innerCircle * 100.0],
    [VECTOR_LINE, 0, -outerCircle * 100.0, 0, outerCircle * 100.0],
    [VECTOR_LINE, -outerCircle * 100.0, 0, outerCircle * 100.0, 0],
  ]
  for (local az = 0.0; az < 360.0; az += 10.0) {
    let isMajor = (az.tointeger() % 30) == 0
    let outerR = outerCircle * 100.0
    let innerR = outerR * (isMajor ? 0.90 : 0.95)
    commands.append([VECTOR_LINE,
      math.sin(degToRad(az)) * outerR, -math.cos(degToRad(az)) * outerR,
      math.sin(degToRad(az)) * innerR, -math.cos(degToRad(az)) * innerR])
  }
  return commands
}

let gridCommands = makeGridCommands()

function createGrid(gridStyle) {
  return {
    pos = const [pw(50), ph(50)]
    size = const [pw(100), ph(100)]
    color = greenColor
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = baseLineWidth * gridStyle.lineWidthScale
    fillColor = 0
    commands = gridCommands
  }
}

const iconRadiusBaseRel = 0.135

function calcRwrTargetRadius(target) {
  let minR = innerCircle * 0.3
  let maxR = outerCircle - iconRadiusBaseRel * 0.5
  return (1.0 - target.rangeRel) * minR + target.rangeRel * maxR
}

function createRwrTarget(index, settingsIn, objectStyle) {
  let target = rwrTargets[rwrTargetsOrder[index]]

  if (!target.valid || target.groupId == null)
    return @() { }

  let directionGroup = target.groupId >= 0 && target.groupId < settingsIn.directionGroups.len()
    ? settingsIn.directionGroups[target.groupId] : null
  let targetRadiusRel = calcRwrTargetRadius(target)

  let targetText = directionGroup != null ? directionGroup.text : settingsIn.unknownText

  local targetTypeComp = styleText.__merge({
    rendObj = ROBJ_TEXT
    size = SIZE_TO_CONTENT
    color = greenColor
    fontSize = (styleText.fontSize + 4) * objectStyle.fontScale
    text = targetText
    padding = 3
  })
  let textSize = calc_comp_size(targetTypeComp)
  local targetLabel = @() {
    rendObj = ROBJ_SOLID
    color = bgColor
    pos = [pw(target.x * 100.0 * targetRadiusRel - 0.28 * textSize[0]),
           ph(target.y * 100.0 * targetRadiusRel - 0.28 * textSize[1])]
    children = targetTypeComp
  }

  local attackComp = null
  if (target.track || target.launch) {
    let iconRadiusRel = iconRadiusBaseRel * objectStyle.scale
    let isLaunch = target.launch
    let attackCmds = [
      [VECTOR_ELLIPSE,
        target.x * targetRadiusRel * 100.0,
        target.y * targetRadiusRel * 100.0,
        0.50 * iconRadiusRel * 100.0,
        0.50 * iconRadiusRel * 100.0]
    ]
    attackComp = @() {
      watch = blinkPhase
      color = greenColor
      opacity = isLaunch ? blinkPhase.get() : 1.0
      rendObj = ROBJ_VECTOR_CANVAS
      lineWidth = baseLineWidth * objectStyle.lineWidthScale
      fillColor = 0
      size = FLEX
      commands = attackCmds
    }
  }

  return @() {
    pos = const [pw(50), ph(50)]
    size = FLEX
    children = [targetLabel, attackComp]
  }
}

let rwrTargetsComponent = function(objectStyle) {
  return @() {
    watch = [rwrTargetsTriggers, settings]
    size = FLEX
    children = rwrTargets.map(@(_, i) createRwrTarget(i, settings.get(), objectStyle))
  }
}

function headingBox(style) {
  return @() {
    watch = CompassValue
    pos = const [pw(38), ph(-12)]
    size = const [pw(24), ph(8)]
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = [
      {
        rendObj = ROBJ_FRAME
        size = FLEX
        color = whiteColor
        borderWidth = baseLineWidth * style.grid.lineWidthScale
      }
      styleText.__merge({
        rendObj = ROBJ_TEXT
        size = SIZE_TO_CONTENT
        color = whiteColor
        fontSize = style.grid.fontScale * styleText.fontSize * 1.2
        text = format("%03d", ((360.0 + CompassValue.get()) % 360.0).tointeger())
      })
    ]
  }
}

function mkLabel(x, y, text, color, style) {
  return styleText.__merge({
    rendObj = ROBJ_TEXT
    pos = [pw(x), ph(y)]
    size = SIZE_TO_CONTENT
    fontSize = style.grid.fontScale * styleText.fontSize
    color
    text
  })
}

function scope(scale, style, isCompact = false) {
  let gridScale = 0.98 * style.grid.scale
  let yOff = isCompact ? -4 : 10
  return {
    size = [pw(scale), ph(scale)]
    vplace = ALIGN_CENTER
    hplace = ALIGN_CENTER
    children = [
      {
        pos = [pw(50.0 - gridScale * 50.0), ph(yOff)]
        size = [pw(100.0 * gridScale), ph(100.0 * gridScale)]
        children = [
          rwrTargetsComponent(style.object),
          createGrid(style.grid)
        ]
      },
    ]
  }
}

function labelsOverlay(style) {
  let fs = style.grid.fontScale * styleText.fontSize
  return {
    size = FLEX
    children = [
      mkLabel(-25, -12, "TMD", cyanColor, style),
      mkLabel(-25, -8, "AA1", cyanColor, style),
      mkLabel(6, -12, "JAMMER", whiteColor, style),
      mkLabel(85, -12, "FRN", greenColor, style),
      mkLabel(85, -8, "SEMI", whiteColor, style),
      mkLabel(110, -12, "CNTL>", greenColor, style),
      mkLabel(110, 10, "E v", whiteColor, style),
      mkLabel(110, 20, "AUDIO", greenColor, style),
      mkLabel(-25, 25, "RM-SS", cyanColor, style),
      mkLabel(-25, 29, "ASL", cyanColor, style),
      mkLabel(-25, 50, "HCS-SS", cyanColor, style),
      mkLabel(-25, 54, "HB", cyanColor, style),
      mkLabel(-25, 80, "SCP", greenColor, style),
      mkLabel(110, 80, "MO.TR", greenColor, style),
      mkLabel(-25, 112, "CHAFF", whiteColor, style),
      @() styleText.__merge({
        watch = ChaffsCount
        rendObj = ROBJ_TEXT
        pos = const [pw(-10), ph(112)]
        size = SIZE_TO_CONTENT
        fontSize = fs
        color = whiteColor
        text = format("%02d", ChaffsCount.get())
      }),
      mkLabel(100, 112, "FLARE", whiteColor, style),
      @() styleText.__merge({
        watch = FlaresCount
        rendObj = ROBJ_TEXT
        pos = const [pw(115), ph(112)]
        size = SIZE_TO_CONTENT
        fontSize = fs
        color = whiteColor
        text = format("%02d", FlaresCount.get())
      }),
      headingBox(style),
    ]
  }
}

function tws(posWatched, sizeWatched, scale, style) {
  return function() {
    let sz = sizeWatched.get()
    let side = min(sz[0], sz[1])
    return {
      watch = [posWatched, sizeWatched]
      size = sz
      pos = posWatched.get()
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      children = [
        {
          size = [side, side]
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          children = scope(scale, style, side < 200)
        }
        side < 200 ? null : labelsOverlay(style)
      ]
    }
  }
}

return tws
