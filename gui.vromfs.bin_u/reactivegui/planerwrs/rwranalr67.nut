from "%rGui/twsState.nut" import rwrTargetsTriggers, CurrentTime
from "%rGui/planeRwrs/rwrAnAlr67ThreatsLibrary.nut" import settings
from "%rGui/globals/ui_library.nut" import *

let { rwrTargets, rwrTargetsOrder } = require("%rGui/twsState.nut")

let { ThreatType } = require("%rGui/planeRwrs/rwrAnAlr67ThreatsLibrary.nut")

const color = Color(10, 202, 10, 250)
const backgroundColor = Color(0, 0, 0, 255)

let baseLineWidth = LINE_WIDTH * 0.5

let styleText = {
  color = color
  font = Fonts.hud
  fontFxColor = Color(0, 0, 0, 255)
  fontFxFactor = max(70, baseLineWidth * 90)
  fontFx = FFT_GLOW
  fontSize = getFontDefHt("hud") * 2.0
}

const outerCircle = 0.8
const middleCircle = 0.55
const innerCircle = 0.15

const nonLethalThreatsRadius = (1.0 + outerCircle) * 0.5
const lethalThreatsRadius = (outerCircle + middleCircle) * 0.5
const criticalThreatsRadius = (middleCircle + innerCircle) * 0.5

function calcRwrTargetRadius(target, directionGroup) {
  if (target.launch)
    return criticalThreatsRadius
  else if (target.track) {
    if (directionGroup?.type == ThreatType.SAM ||
        directionGroup?.type == ThreatType.AI)
      return lethalThreatsRadius
    else
      return criticalThreatsRadius
  }
  else if (directionGroup != null) {
    if (directionGroup?.lethalRangeRel != null)
      return target.rangeRel < directionGroup.lethalRangeRel ? lethalThreatsRadius : nonLethalThreatsRadius
    else if (directionGroup?.type == ThreatType.WEAPON)
      return criticalThreatsRadius
    else
      return nonLethalThreatsRadius
  }
  else
    return nonLethalThreatsRadius
}

const iconRadiusBaseRel = 0.2

function createRwrTarget(index, settingsIn, objectStyle) {
  let target = rwrTargets[rwrTargetsOrder[index]]

  if (!target.valid || target.groupId == null)
    return @() { }

  let directionGroup = target.groupId >= 0 && target.groupId < settingsIn.directionGroups.len() ? settingsIn.directionGroups[target.groupId] : null
  let targetRadiusRel = calcRwrTargetRadius(target, directionGroup)

  local targetTypeText = styleText.__merge({
    rendObj = ROBJ_TEXT
    size = SIZE_TO_CONTENT
    fontSize = styleText.fontSize * objectStyle.fontScale
    text = directionGroup != null ? directionGroup.text : settingsIn.unknownText
    padding = 5
  })
  let targetTypeTextSize = calc_comp_size(targetTypeText)
  let targetX = target.x * targetRadiusRel * 100.0
  let targetY = target.y * targetRadiusRel * 100.0
  local targetType = @() {
    rendObj = ROBJ_SOLID
    color = backgroundColor
    pos = [pw(targetX - 0.16 * targetTypeTextSize[0]), ph(targetY - 0.16 * targetTypeTextSize[1])]
    children = targetTypeText
  }

  let iconRadius = iconRadiusBaseRel * objectStyle.scale * 100.0

  local background = null

  local icon = null
  if (directionGroup != null && directionGroup?.type != null) {
    local iconPoints = null
    if (directionGroup.type == ThreatType.AI) {
      iconPoints = [
        targetX - 0.50 * iconRadius, targetY - 0.50 * iconRadius,
        targetX,                     targetY - 0.75 * iconRadius,
        targetX + 0.50 * iconRadius, targetY - 0.50 * iconRadius
      ]
    }
    else if (directionGroup.type == ThreatType.SHIP) {
      iconPoints = [
        targetX - 0.60 * iconRadius, targetY + 0.40 * iconRadius,
        targetX - 0.50 * iconRadius, targetY + 0.75 * iconRadius,
        targetX - 0.50 * iconRadius, targetY + 0.75 * iconRadius,
        targetX + 0.50 * iconRadius, targetY + 0.75 * iconRadius,
        targetX + 0.50 * iconRadius, targetY + 0.75 * iconRadius,
        targetX + 0.60 * iconRadius, targetY + 0.40 * iconRadius
      ]
    }
    if (iconPoints != null) {
      let backgroundCommands = [ [VECTOR_POLY].extend(iconPoints) ]
      let iconCommands = [ [VECTOR_LINE].extend(iconPoints) ]
      background = @() {
        rendObj = ROBJ_VECTOR_CANVAS
        color = backgroundColor
        fillColor = backgroundColor
        lineWidth = baseLineWidth * (4 + 5) * objectStyle.lineWidthScale
        size = FLEX
        commands = backgroundCommands
      }
      icon = @() {
        rendObj = ROBJ_VECTOR_CANVAS
        color = color
        fillColor = 0
        lineWidth = baseLineWidth * 4 * objectStyle.lineWidthScale
        size = FLEX
        commands = iconCommands
      }
    }
  }

  let attackOpacityRwr = Computed(@() (target.launch && ((CurrentTime.get() * 4.0).tointeger() % 2) == 0 ? 0.0 : 1.0))

  return @() {
    watch = attackOpacityRwr,
    size = FLEX,
    opacity = attackOpacityRwr.get(),
    pos = const [pw(50), ph(50)]
    children = [
      background,
      targetType,
      icon
    ]
  }
}

let rwrTargetsComponent = function(objectStyle) {
  return @() {
    watch = [ rwrTargetsTriggers, settings ]
    size = FLEX
    children = rwrTargets.map(@(_, i) createRwrTarget(i, settings.get(), objectStyle))
  }
}

function scope(scale, style) {
  return {
    size = [pw(scale * style.grid.scale), ph(scale * style.grid.scale)]
    vplace = ALIGN_CENTER
    hplace = ALIGN_CENTER
    children = rwrTargetsComponent(style.object)
  }
}

function tws(posWatched, sizeWatched, scale, style) {
  return @() {
    watch = [posWatched, sizeWatched]
    size = sizeWatched.get()
    pos = posWatched.get()
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = scope(scale, style)
  }
}

return tws