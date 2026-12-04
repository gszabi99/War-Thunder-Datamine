import "string" as string
from "%rGui/planeState/planeFlyState.nut" import Speed, BarAltitude, Overload, CompassValue
from "%rGui/planeIlses/ilsConstants.nut" import mpsToKnots, metrToFeet, metrToNavMile, mpsToKmh
from "%rGui/style/airHudStyle.nut" import hudFontHgt
from "%rGui/twsState.nut" import IsTwsActivated, rwrTargetsTriggers
from "%rGui/planeRwrs/rwrL150ThreatsLibrary.nut" import settings
from "%rGui/planeState/planeToolsState.nut" import HmdYaw, RadarTargetPosValid, RadarTargetDistRate
from "%rGui/rocketAamAimState.nut" import HmdTrackerVisible, HmdTrackerX, HmdTrackerY, GuidanceLockState
from "%rGui/hud/targetTrackerState.nut" import HmdTargetX, HmdTargetY, HmdTargetVisible
from "%rGui/style/screenState.nut" import isInVr
from "%rGui/radarState.nut" import DistanceMax, AamLaunchZoneDistMax, AamLaunchZoneDistMin, AamLaunchZoneDistDgftMin, AamLaunchZoneDistDgftMax, AamLaunchZoneDist
from "%sqstd/math.nut" import floor, round, atan2, PI
from "guidanceConstants" import GuidanceLockResult
from "%rGui/globals/ui_library.nut" import *

let { rwrTargets } = require("%rGui/twsState.nut")

let baseLineWidth = floor(LINE_WIDTH + 0.5)
let baseColor = isInVr ? Color(10, 255, 10, 30) : Color(10, 255, 10, 10)

let crosshair = {
  pos = const [pw(50), ph(50)]
  size = ph(2)
  rendObj = ROBJ_VECTOR_CANVAS
  color = baseColor
  lineWidth = baseLineWidth
  commands = [
    [VECTOR_LINE, 20, 0, 100, 0],
    [VECTOR_LINE, -20, 0, -100, 0],
    [VECTOR_LINE, 0, 20, 0, 100],
    [VECTOR_LINE, 0, -20, 0, -100]
  ]
}

let SpeedValue = Computed(@() round(Speed.get() * mpsToKnots).tointeger())
let SpeedValueM = Computed(@() round(Speed.get() * mpsToKmh).tointeger())
let speedVal = @(is_metric) function() {
  let valWatch = is_metric ? SpeedValueM : SpeedValue
  return {
    size = const [pw(3.5), ph(2.3)]
    pos = const [pw(38), ph(49)]
    halign = ALIGN_RIGHT
    children = [
      {
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        fillColor = Color(0, 0, 0, 0)
        lineWidth = baseLineWidth
        commands = [
          [VECTOR_RECTANGLE, 0, 0, 100, 100]
        ]
      },
      @() {
        watch = valWatch
        size = SIZE_TO_CONTENT
        padding = const [0, 5]
        rendObj = ROBJ_TEXT
        color = baseColor
        fontSize = hudFontHgt * 1.2
        text = valWatch.get().tostring()
      }
    ]
  }
}

let BarAltitudeValue = Computed(@() (BarAltitude.get() * metrToFeet).tointeger())
let BarAltitudeValueM = Computed(@() BarAltitude.get().tointeger())
let AltVal = @(is_metric) function() {
  let valWatch = is_metric ? BarAltitudeValueM : BarAltitudeValue
  return {
    size = const [pw(5), ph(2.3)]
    pos = const [pw(60), ph(49)]
    halign = ALIGN_RIGHT
    children = [
      {
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        fillColor = Color(0, 0, 0, 0)
        lineWidth = baseLineWidth
        commands = [
          [VECTOR_RECTANGLE, 0, 0, 100, 100]
        ]
      },
      @() {
        watch = valWatch
        size = SIZE_TO_CONTENT
        padding = const [0, 5]
        rendObj = ROBJ_TEXT
        color = baseColor
        fontSize = hudFontHgt * 1.2
        text = valWatch.get() < 1000 ? string.format(",%03d", valWatch.get() % 1000) : string.format("%d,%03d", valWatch.get() / 1000, valWatch.get() % 1000)
      }
    ]
  }
}

let armLabel = {
  size = FLEX
  pos = const [pw(41), ph(55)]
  rendObj = ROBJ_TEXT
  color = baseColor
  fontSize = hudFontHgt * 1.2
  text = "ARM"
}

let OverloadWatch = Computed(@() (floor(Overload.get() * 10)).tointeger())
let overload = @() {
  watch = OverloadWatch
  size = FLEX
  pos = const [pw(41), ph(45)]
  rendObj = ROBJ_TEXT
  color = baseColor
  fontSize = hudFontHgt * 1.2
  text = string.format("%.1f", OverloadWatch.get() / 10.0)
}

let rwrCircle = {
  rendObj = ROBJ_VECTOR_CANVAS
  color = baseColor
  size = FLEX
  lineWidth = baseLineWidth
  fillColor = Color(0, 0, 0, 0)
  commands = [
    [VECTOR_SECTOR, 50, 50, 35, 35, 10, 350]
  ]
  behavior = Behaviors.RtPropUpdate
  update = @() {
    transform = {
      rotate = HmdYaw.get() - 90.0
    }
  }
}

let rwrPriorityTarget = Computed(function() {
  rwrTargetsTriggers.get()
  local firstValid = null
  for (local i = 0; i < rwrTargets.len(); i++) {
    if (rwrTargets[i]?.valid) {
      if (rwrTargets[i]?.priority)
        return rwrTargets[i]
      firstValid = firstValid ?? rwrTargets[i]
    }
  }
  return firstValid
})

let rwrTargetText = Computed(@() rwrPriorityTarget.get() != null
  ? (settings.get().directionGroups?[rwrPriorityTarget.get().groupId].text ?? settings.get().unknownText)
  : settings.get().unknownText)

let rwrTargetAngle = Computed(@() rwrPriorityTarget.get() != null
  ? atan2(rwrPriorityTarget.get().y, rwrPriorityTarget.get().x) * (180.0 / PI) + 90
  : null)

let rwr = @() {
  watch = IsTwsActivated
  size = ph(7)
  pos = const [pw(38), ph(35)]
  children = IsTwsActivated.get() ? [
    rwrCircle
    @() {
      watch = rwrTargetText
      size = FLEX
      rendObj = ROBJ_TEXT
      color = baseColor
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      fontSize = hudFontHgt * 1.2
      text = rwrTargetText.get()
    }
    @() {
      watch = rwrTargetAngle
      size = rwrTargetAngle.get() != null ? FLEX : const [0, 0]
      rendObj = ROBJ_VECTOR_CANVAS
      color = baseColor
      lineWidth = baseLineWidth
      fillColor = Color(0,0,0,0)
      commands = rwrTargetAngle.get() != null
        ? const [[VECTOR_POLY, 42.5, 7.5, 50, 0, 57.5, 7.5, 50, 15]]
        : const []
      transform = {
        rotate = rwrTargetAngle.get() ?? 0
      }
    }
  ] : null
}

let generateCompassMark = function(num, width) {
  return {
    size = [width * 0.15, ph(100)]
    flow = FLOW_VERTICAL
    children = [
      {
        size = [baseLineWidth * 0.8, baseLineWidth * (num % 10 == 0 ? 6 : 4)]
        rendObj = ROBJ_SOLID
        color = baseColor
        lineWidth = baseLineWidth
        hplace = ALIGN_CENTER
      }
      {
        size = SIZE_TO_CONTENT
        rendObj = ROBJ_TEXT
        color = baseColor
        hplace = ALIGN_CENTER
        fontSize = hudFontHgt * 1.2
        font = Fonts.hud
        text = num % 10 == 0 ? (num / 10).tostring() : ""
      }
    ]
  }
}

function compass(width) {
  let children = []
  const step = 5.0

  for (local i = 0; i <= 2.0 * 360.0 / step; ++i) {
    let num = (i * step) % 360
    children.append(generateCompassMark(num, width))
  }
  let getOffset = @() (360.0 + CompassValue.get() + HmdYaw.get()) * 0.03 * width
  return {
    size = FLEX
    behavior = Behaviors.RtPropUpdate
    update = @() {
      transform = {
        translate = [-getOffset() + 0.425 * width, 0]
      }
    }
    flow = FLOW_HORIZONTAL
    children = children
  }
}

function compassWrap(width, height) {
  return {
    size = [width * 0.2, height]
    pos = [width * 0.4, height * 0.65]
    clipChildren = true
    children = compass(width * 0.2)
  }
}

let CompassInt = Computed(@() ((360.0 + CompassValue.get() + HmdYaw.get()) % 360.0).tointeger())
let compassVal = {
  size = const [pw(4), ph(3)]
  pos = const [pw(48), ph(70)]
  rendObj = ROBJ_VECTOR_CANVAS
  color = baseColor
  lineWidth = baseLineWidth
  fillColor = Color(0, 0, 0, 0)
  commands = [
    [VECTOR_RECTANGLE, 0, 0, 100, 100]
  ]
  children = @() {
    watch = CompassInt
    rendObj = ROBJ_TEXT
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    size = FLEX
    color = baseColor
    lineWidth = baseLineWidth
    font = Fonts.hud
    fontSize = hudFontHgt * 1.4
    text = CompassInt.get().tostring()
  }
}

let isAAMMode = Computed(@() GuidanceLockState.get() > GuidanceLockResult.RESULT_STANDBY)
function aamReticle(width, height) {
  let leftBound = 0.37 * width
  let rightBound = 0.63 * width
  let topBound = 0.35 * height
  let bottomBound = 0.7 * height
  let aamCancel = Computed(@() HmdTrackerX.get() < leftBound || HmdTrackerX.get() > rightBound || HmdTrackerY.get() < topBound || HmdTrackerY.get() > bottomBound)
  return @() {
    watch = isAAMMode
    size = ph(1.2)
    children = isAAMMode.get() ? [
      {
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        fillColor = Color(0, 0, 0, 0)
        lineWidth = baseLineWidth
        commands = const [
          [VECTOR_POLY, -100, 0, 0, -100, 100, 0, 0, 100]
        ]
      }
      @(){
        watch = aamCancel
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        lineWidth = baseLineWidth
        commands = aamCancel.get() ? const [
          [VECTOR_LINE, -100, -100, 100, 100],
          [VECTOR_LINE, -100, 100, 100, -100]
        ] : const []
      }
    ] : null
    behavior = Behaviors.RtPropUpdate
    update = @() {
      transform = {
        translate = HmdTrackerVisible.get() ? [clamp(HmdTrackerX.get(), leftBound, rightBound), clamp(HmdTrackerY.get(), topBound, bottomBound)] : [width * 0.5, height * 0.5]
      }
    }
  }
}

function ccrpReticle(width, height) {
  let leftBound = 0.37 * width
  let rightBound = 0.63 * width
  let topBound = 0.35 * height
  let bottomBound = 0.7 * height
  let aimLockLimited = Computed(@() HmdTargetX.get() < leftBound || HmdTargetX.get() > rightBound || HmdTargetY.get() < topBound || HmdTargetY.get() > bottomBound)
  return @() {
    watch = HmdTargetVisible
    size = ph(2)
    children = HmdTargetVisible.get() ? [
      {
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        fillColor = Color(0, 0, 0, 0)
        lineWidth = baseLineWidth
        commands = const [
          [VECTOR_RECTANGLE, -50, -50, 100, 100],
          [VECTOR_LINE, 0, 0, 0, 0]
        ]
      }
      @(){
        watch = aimLockLimited
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        lineWidth = baseLineWidth
        commands = aimLockLimited.get() ? const [
          [VECTOR_LINE, -50, -50, 50, 50],
          [VECTOR_LINE, -50, 50, 50, -50]
        ] : const []
      }
    ] : null
    animations = [
      { prop = AnimProp.opacity, from = 1, to = -1, duration = 0.5, loop = true, easing = InOutSine, trigger = "aim_lock_limit" }
    ]
    behavior = Behaviors.RtPropUpdate
    update = function() {
      if (aimLockLimited.get())
        anim_start("aim_lock_limit")
      else
        anim_request_stop("aim_lock_limit")
      return {
        transform = {
          translate = HmdTargetVisible.get() ? [clamp(HmdTargetX.get(), leftBound, rightBound), clamp(HmdTargetY.get(), topBound, bottomBound)] : [width * 0.5, height * 0.5]
        }
      }
    }
  }
}

let IsLaunchZoneVisible = Computed(@() isAAMMode.get() && RadarTargetPosValid.get() && AamLaunchZoneDistMax.get() > 0.0)
let MaxDistLaunch = Computed(@() (DistanceMax.get() * 1000.0 * metrToNavMile).tointeger())
let MaxDistLaunchKm = Computed(@() DistanceMax.get().tointeger())
let MaxLaunchPos = Computed(@() ((1.0 - min(AamLaunchZoneDistMax.get(), 1.0)) * 100.0).tointeger())
let MinLaunchPos = Computed(@() ((1.0 - min(AamLaunchZoneDistMin.get(), 1.0)) * 100.0).tointeger())
let IsDgftLaunchZoneVisible = Computed(@() min(AamLaunchZoneDistDgftMax.get(), 1.0) > 0.0)
let MaxLaunchDgftPos = Computed(@() ((1.0 - min(AamLaunchZoneDistDgftMax.get(), 1.0)) * 100.0).tointeger())
let MinLaunchDgftPos = Computed(@() ((1.0 - min(AamLaunchZoneDistDgftMin.get(), 1.0)) * 100.0).tointeger())
let RadarClosureSpeed = Computed(@() (RadarTargetDistRate.get() * mpsToKnots * -1.0).tointeger())
let RadarClosureSpeedKmh = Computed(@() (RadarTargetDistRate.get() * mpsToKmh * -1.0).tointeger())
let launchDistArrow = {
  rendObj = ROBJ_VECTOR_CANVAS
  size = const [pw(30), ph(7)]
  color = baseColor
  lineWidth = baseLineWidth
  commands = const [
    [VECTOR_LINE, 0, 0, 100, 50],
    [VECTOR_LINE, 0, 100, 100, 50]
  ]
}
let launchZone = @(is_metric) function() {
  let radarClosureWatched = is_metric ? RadarClosureSpeedKmh : RadarClosureSpeed
  let maxDistWatched = is_metric ? MaxDistLaunchKm : MaxDistLaunch
  let launchDistMark = [
    @(){
      watch = radarClosureWatched
      rendObj = ROBJ_TEXT
      size = SIZE_TO_CONTENT
      color = baseColor
      fontSize = hudFontHgt * 1.1
      text = radarClosureWatched.get().tostring()
    },
    launchDistArrow
  ]
  return {
    watch = IsLaunchZoneVisible
    size = const [pw(2), ph(15)]
    pos = const [pw(60.1), ph(30)]
    children = IsLaunchZoneVisible.get() ? [
      @(){
        watch = AamLaunchZoneDist
        size = FLEX
        pos = [pw(-100), ph((1.0 - min(AamLaunchZoneDist.get(), 1.0)) * 100.0)]
        flow = FLOW_HORIZONTAL
        halign = ALIGN_RIGHT
        children = launchDistMark
      },
      {
        size = const [pw(25), FLEX]
        flow = FLOW_VERTICAL
        children = [
          @(){
            watch = maxDistWatched
            rendObj = ROBJ_TEXT
            size = SIZE_TO_CONTENT
            color = baseColor
            fontSize = hudFontHgt * 1.2
            text = maxDistWatched.get().tostring()
          },
          {
            size = FLEX
            children = [
              {
                rendObj = ROBJ_SOLID
                color = baseColor
                size = [FLEX, baseLineWidth]
              },
              {
                rendObj = ROBJ_SOLID
                color = baseColor
                size = [FLEX, baseLineWidth]
                pos = const [0, ph(100)]
              },
              @() {
                watch = [MaxLaunchPos, MinLaunchPos]
                rendObj = ROBJ_VECTOR_CANVAS
                size = FLEX
                color = baseColor
                lineWidth = baseLineWidth
                commands = [
                  [VECTOR_LINE, 0, MaxLaunchPos.get(), 100, MaxLaunchPos.get()],
                  [VECTOR_LINE, 0, MinLaunchPos.get(), 100, MinLaunchPos.get()],
                  [VECTOR_LINE, 0, MaxLaunchPos.get(), 0, MinLaunchPos.get()]
                ]
              },
              @(){
                watch = IsDgftLaunchZoneVisible
                size = FLEX
                children = IsDgftLaunchZoneVisible.get() ? @(){
                  watch = [MaxLaunchDgftPos, MinLaunchDgftPos]
                  rendObj = ROBJ_VECTOR_CANVAS
                  size = FLEX
                  color = baseColor
                  lineWidth = baseLineWidth
                  commands = [
                    [VECTOR_LINE, 0, MaxLaunchDgftPos.get(), 100, MaxLaunchDgftPos.get()],
                    [VECTOR_LINE, 0, MinLaunchDgftPos.get(), 100, MinLaunchDgftPos.get()],
                    [VECTOR_LINE, 100, MaxLaunchDgftPos.get(), 100, MinLaunchDgftPos.get()]
                  ]
                } : null
              }
            ]
          }
        ]
      }
    ] : null
  }
}

function targetDir(width, height) {
  let leftBound = 0.37 * width
  let rightBound = 0.63 * width
  let topBound = 0.35 * height
  let bottomBound = 0.7 * height
  let aamCancel = Computed(@() HmdTrackerX.get() < leftBound || HmdTrackerX.get() > rightBound || HmdTrackerY.get() < topBound || HmdTrackerY.get() > bottomBound)
  let aimLockLimited = Computed(@() HmdTargetX.get() < leftBound || HmdTargetX.get() > rightBound || HmdTargetY.get() < topBound || HmdTargetY.get() > bottomBound)
  let isTargetDirVisible = Computed(@() HmdTrackerVisible.get() ? aamCancel.get() :
   (HmdTargetVisible.get() ? aimLockLimited.get() : false))
  return @() {
    watch = isTargetDirVisible
    size = FLEX
    children = isTargetDirVisible.get() ? {
      size = const [pw(4), ph(4)]
      pos = const [pw(50), ph(50)]
      rendObj = ROBJ_VECTOR_CANVAS
      color = baseColor
      lineWidth = baseLineWidth
      commands = const [
        [VECTOR_LINE, 0, 0, 100, 0]
      ]
      behavior = Behaviors.RtPropUpdate
      update = function() {
        let target = HmdTrackerVisible.get() ? [HmdTrackerX.get(), HmdTrackerY.get()] : (HmdTargetVisible.get() ? [HmdTargetX.get(), HmdTargetY.get()] : [0, 0])
        return {
          transform = {
            rotate = atan2(height * -0.5 + target[1], width * -0.5 + target[0]) * (180.0 / PI)
            pivot = 0
          }
        }
      }
    } : null
  }
}

function hmd(width, height, is_metric) {
  return {
    size = [width, height]
    children = [
      crosshair
      speedVal(is_metric)
      AltVal(is_metric)
      armLabel
      overload
      rwr
      compassWrap(width, height)
      compassVal
      aamReticle(width, height)
      ccrpReticle(width, height)
      launchZone(is_metric)
      targetDir(width, height)
    ]
  }
}

return hmd
