import "%rGui/rwrSetting.nut" as rwrSetting
from "%rGui/twsState.nut" import rwrTargetsTriggers, RwrSignalHoldTimeInv, CurrentTime
from "%rGui/globals/ui_library.nut" import *

let { rwrTargets, rwrTargetsOrder } = require("%rGui/twsState.nut")

const color = Color(10, 202, 10, 250)
const backgroundColor = Color(0, 0, 0, 255)

let baseLineWidth = LINE_WIDTH * 0.5

let styleText = {
  color = color
  font = Fonts.hud
  fontFxColor = Color(0, 0, 0, 255)
  fontFxFactor = max(70, baseLineWidth * 90)
  fontFx = FFT_GLOW
  fontSize = getFontDefHt("hud") * 2.5
}

let ThreatType = {
  BAND_E = 0,
  BAND_G = 1,
  BAND_I = 2
}

function calcRwrTargetRadius(target) {
  return 0.2 + 0.8 * target.rangeRel
}

function createRwrTarget(index, settings, objectStyle) {
  let target = rwrTargets[rwrTargetsOrder[index]]

  if (!target.valid || target.groupId == null)
    return @() { }

  let directionGroup = target.groupId >= 0 && target.groupId < settings.directionGroups.len() ? settings.directionGroups[target.groupId] : null
  let targetRadiusRel = calcRwrTargetRadius(target)

  local targetType = null
  if (directionGroup == null || directionGroup?.text != null)
    targetType = @()
      styleText.__merge({
        rendObj = ROBJ_TEXT
        pos = [pw(target.x * 100.0 * targetRadiusRel), ph(target.y * 100.0 * targetRadiusRel)]
        size = FLEX
        halign = ALIGN_CENTER
        valign = ALIGN_CENTER
        fontSize = objectStyle.fontScale * styleText.fontSize
        text = directionGroup != null ? directionGroup.text : settings.unknownText
      })

  let targetIconSizeRel = 0.07 * objectStyle.scale
  let targetAttackIconSizeRel = targetIconSizeRel * 1.3
  let attackOpacityRwr = Computed(@() (target.launch && ((CurrentTime.get() * 2.0).tointeger() % 2) == 0 ? 0.0 : 1.0))
  local attack = null
  if (target.track || target.launch) {
    attack = @() {
      watch = attackOpacityRwr
      color = color
      opacity = attackOpacityRwr.get()
      rendObj = ROBJ_VECTOR_CANVAS
      lineWidth = baseLineWidth * 2 * objectStyle.lineWidthScale
      fillColor = 0
      size = const [pw(100), ph(100)]
      commands = [
        [ VECTOR_POLY,
          (target.x * targetRadiusRel - targetAttackIconSizeRel) * 100.0,
          (target.y * targetRadiusRel - targetAttackIconSizeRel) * 100.0,
          (target.x * targetRadiusRel + targetAttackIconSizeRel) * 100.0,
          (target.y * targetRadiusRel - targetAttackIconSizeRel) * 100.0,
          (target.x * targetRadiusRel + targetAttackIconSizeRel) * 100.0,
          (target.y * targetRadiusRel + targetAttackIconSizeRel) * 100.0,
          (target.x * targetRadiusRel - targetAttackIconSizeRel) * 100.0,
          (target.y * targetRadiusRel + targetAttackIconSizeRel) * 100.0 ]
       ]
    }
  }

  local iconColor = backgroundColor
  local commands = [
    [ VECTOR_RECTANGLE,
      (target.x * targetRadiusRel - targetAttackIconSizeRel) * 100.0,
      (target.y * targetRadiusRel - targetAttackIconSizeRel) * 100.0,
      targetAttackIconSizeRel * 2.0 * 100.0,
      targetAttackIconSizeRel * 2.0 * 100.0 ]
    ]

  if (directionGroup != null && directionGroup?.type != null) {
    iconColor = color
    if (directionGroup.type == ThreatType.BAND_E)
      commands = [
        [ VECTOR_LINE, 0, 0, target.x * targetRadiusRel * 100.0, target.y * targetRadiusRel * 100.0] ]
    else if (directionGroup.type == ThreatType.BAND_G)
      commands = [
        [ VECTOR_LINE_DASHED, 0, 0, target.x * targetRadiusRel * 100.0, target.y * targetRadiusRel * 100.0, 10, 20] ]
    else if (directionGroup.type == ThreatType.BAND_I)
      commands = [
        [ VECTOR_LINE_DASHED, 0, 0, target.x * targetRadiusRel * 100.0, target.y * targetRadiusRel * 100.0, 20, 40] ]
  }

  let icon = @() {
    color = iconColor
    rendObj = ROBJ_VECTOR_CANVAS
    lineWidth = baseLineWidth * 2 * objectStyle.lineWidthScale
    fillColor = backgroundColor
    size = const [pw(100), ph(100)]
    commands = commands
  }

  let ageOpacity = Computed(@() 1.0 - min(target.age * RwrSignalHoldTimeInv.get(), 1.0))

  return @() {
    size = FLEX
    watch = ageOpacity
    opacity = ageOpacity.get()
    children = [
      {
        pos = const [pw(50), ph(50)]
        size = FLEX
        children = [
          icon,
          attack
        ]
      },
      targetType
    ]
  }
}

let directionGroups = [
  {
    text = "E"
    originalName = "E",
    type = ThreatType.BAND_E
  },
  {
    text = "G"
    originalName = "G",
    type = ThreatType.BAND_G
  },
  {
    text = "I"
    originalName = "I",
    type = ThreatType.BAND_I
  }
]

let settings = Computed(function() {
  let directionGroupOut = array(rwrSetting.get().direction.len())
  for (local i = 0; i < rwrSetting.get().direction.len(); ++i) {
    let direction = rwrSetting.get().direction[i]
    let directionGroupIndex = directionGroups.findindex(@(directionGroup) loc(directionGroup.originalName) == direction.text)
    if (directionGroupIndex != null) {
      let directionGroup = directionGroups[directionGroupIndex]
      directionGroupOut[i] = {
        text = directionGroup?.text
        type = directionGroup?.type
      }
    }
  }
  return { directionGroups = directionGroupOut, unknownText = "U" }
})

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
