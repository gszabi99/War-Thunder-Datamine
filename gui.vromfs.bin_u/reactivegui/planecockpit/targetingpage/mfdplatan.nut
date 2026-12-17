import "string" as string
from "%rGui/airState.nut" import TurretYaw, TurretPitch
from "%rGui/planeState/planeToolsState.nut" import AimLockDist, AimLockValid, RocketMode, BombingMode, TimeBeforeBombRelease
from "%rGui/hud/targetTrackerState.nut" import IsTargetTracked
from "%rGui/planeState/planeWeaponState.nut" import CurWeaponName
from "dagor.localize" import doesLocTextExist, loc
from "dagor.math" import cvt
from "dagor.time" import get_local_unixtime, unixtime_to_local_timetbl
from "%rGui/globals/ui_library.nut" import *

const baseColor = Color(70, 255, 0)
const baseLineWidth = 3
const baseFontSize = 15
const whiteColor = Color(255, 255, 255)

let crosshair = @(){
  watch = IsTargetTracked
  size = FLEX
  rendObj = ROBJ_VECTOR_CANVAS
  color = whiteColor
  lineWidth = baseLineWidth
  commands = const [
    [VECTOR_LINE, 50, 50, 50, 50],
    [VECTOR_LINE, 35, 40, 37, 40],
    [VECTOR_LINE, 35, 40, 35, 42],
    [VECTOR_LINE, 65, 40, 63, 40],
    [VECTOR_LINE, 65, 40, 65, 42],
    [VECTOR_LINE, 35, 60, 37, 60],
    [VECTOR_LINE, 35, 60, 35, 58],
    [VECTOR_LINE, 65, 60, 63, 60],
    [VECTOR_LINE, 65, 60, 65, 58]
  ]
  children = !IsTargetTracked.get() ? {
    size = FLEX
    rendObj = ROBJ_VECTOR_CANVAS
    color = whiteColor
    lineWidth = baseLineWidth
    commands = const [
      [VECTOR_LINE, 0, 50, 47, 50],
      [VECTOR_LINE, 53, 50, 100, 50],
      [VECTOR_LINE, 50, 0, 50, 47],
      [VECTOR_LINE, 50, 53, 50, 100]
    ]
  } : {
    size = const [pw(14), ph(10)]
    pos = const [pw(43), ph(45)]
    rendObj = ROBJ_VECTOR_CANVAS
    color = whiteColor
    lineWidth = baseLineWidth
    commands = const [
      [VECTOR_LINE, 0, 50, 30, 50],
      [VECTOR_LINE, 70, 50, 100, 50],
      [VECTOR_LINE, 50, 0, 50, 30],
      [VECTOR_LINE, 50, 70, 50, 100],
      [VECTOR_LINE, 10, 15, 30, 15],
      [VECTOR_LINE, 10, 15, 10, 35],
      [VECTOR_LINE, 90, 15, 70, 15],
      [VECTOR_LINE, 90, 15, 90, 35],
      [VECTOR_LINE, 10, 85, 30, 85],
      [VECTOR_LINE, 10, 85, 10, 65],
      [VECTOR_LINE, 90, 85, 70, 85],
      [VECTOR_LINE, 90, 85, 90, 65]
    ]
  }
}

let TurretYawMarkPos = Computed(@() (TurretYaw.get() * 100.0).tointeger())
let turretYaw = {
  rendObj = ROBJ_VECTOR_CANVAS
  size = const [pw(20), ph(3)]
  pos = const [pw(40), ph(10)]
  color = baseColor
  lineWidth = baseLineWidth
  commands = [
    [VECTOR_LINE, 0, 100, 100, 100],
    [VECTOR_LINE, 0, 0, 0, 100],
    [VECTOR_LINE, 50, 0, 50, 100],
    [VECTOR_LINE, 100, 0, 100, 100]
  ]
  children = @(){
    watch = TurretYawMarkPos
    rendObj = ROBJ_VECTOR_CANVAS
    size = FLEX
    color = baseColor
    lineWidth = baseLineWidth
    fillColor = Color(0, 0, 0, 0)
    commands = [
      [VECTOR_POLY, TurretYawMarkPos.get(), 100, TurretYawMarkPos.get() - 8, 30, TurretYawMarkPos.get() + 8, 30]
    ]
  }
}

let TurretPitchMarkPos = Computed(@() 5 + cvt(-160.0 + TurretPitch.get() * 160.0, 0, -160, 0, 95).tointeger())
let turretPitch = {
  rendObj = ROBJ_VECTOR_CANVAS
  size = const [pw(3), ph(40)]
  pos = const [pw(90), ph(48)]
  color = baseColor
  lineWidth = baseLineWidth
  commands = [
    [VECTOR_LINE, 0, 0, 0, 100],
    [VECTOR_LINE, 0, 0, 100, 0],
    [VECTOR_LINE, 0, 100, 100, 100],
    [VECTOR_LINE, 0, 5, 100, 5]
  ]
  children = @(){
    watch = TurretPitchMarkPos
    rendObj = ROBJ_VECTOR_CANVAS
    size = FLEX
    color = baseColor
    lineWidth = baseLineWidth
    fillColor = Color(0, 0, 0, 0)
    commands = [
      [VECTOR_POLY, 0, TurretPitchMarkPos.get(), 60, TurretPitchMarkPos.get() - 4, 60, TurretPitchMarkPos.get() + 4]
    ]
  }
}

let DistToTarget = Computed(@() AimLockDist.get() < 20000.0 ? cvt(AimLockDist.get(), 0.0, 20000.0, 100, 28.57).tointeger() : cvt(AimLockDist.get(), 20000, 40000.0, 28.57, 0).tointeger())
let targetDistance = {
  size = const [pw(1.5), ph(50)]
  pos = const [pw(10), ph(25)]
  rendObj = ROBJ_VECTOR_CANVAS
  color = baseColor
  lineWidth = baseLineWidth
  commands = [
    [VECTOR_LINE, 100, 0, 100, 100],
    [VECTOR_LINE, 0, 0, 100, 0],
    [VECTOR_LINE, 0, 7.14, 100, 7.14],
    [VECTOR_LINE, 0, 14.29, 100, 14.29],
    [VECTOR_LINE, 0, 21.43, 100, 21.43],
    [VECTOR_LINE, 0, 28.57, 100, 28.57],
    [VECTOR_LINE, 0, 35.7, 100, 35.7],
    [VECTOR_LINE, 0, 42.86, 100, 42.86],
    [VECTOR_LINE, 0, 50, 100, 50],
    [VECTOR_LINE, 0, 57.14, 100, 57.14],
    [VECTOR_LINE, 0, 64.29, 100, 64.29],
    [VECTOR_LINE, 0, 71.43, 100, 71.43],
    [VECTOR_LINE, 0, 78.57, 100, 78.57],
    [VECTOR_LINE, 0, 85.7, 100, 85.7],
    [VECTOR_LINE, 0, 92.86, 100, 92.86],
    [VECTOR_LINE, 0, 100, 100, 100]
  ]
  children = [
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), -baseFontSize * 0.5]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "40"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(12)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "30"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(26)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "20"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(40)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "16"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(55)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "12"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(69)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "8"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(83)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = Color(255, 0, 0)
      text = "4"
      halign = ALIGN_RIGHT
    }
    {
      size = const [pw(300), SIZE_TO_CONTENT]
      pos = const [pw(-320), ph(97)]
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = baseColor
      text = "0"
      halign = ALIGN_RIGHT
    }
    @(){
      watch = DistToTarget
      size = const [pw(300), ph(3)]
      pos = [pw(100), ph(DistToTarget.get())]
      rendObj = ROBJ_VECTOR_CANVAS
      color = baseColor
      fillColor = Color(0, 0, 0, 0)
      lineWidth = baseLineWidth
      commands = const [
        [VECTOR_LINE, 0, 0, 30, 0],
        [VECTOR_POLY, 30, 0, 60, -100, 60, -40, 100, -40, 100, 40, 60, 40, 60, 100]
      ]
    }
  ]
}

let localTime = @() {
  rendObj = ROBJ_TEXT
  size = SIZE_TO_CONTENT
  pos = const [pw(78), ph(10)]
  color = baseColor
  fontSize = baseFontSize * 1.4
  font = Fonts.hud
  text = "11:22:33"
  behavior = Behaviors.RtPropUpdate
  function update() {
    let time = unixtime_to_local_timetbl(get_local_unixtime())
    return {
      text = string.format("%02d:%02d:%02d", time.hour, time.min, time.sec)
    }
  }
}

function labels(isChina) {
  return {
    size = FLEX
    children = [
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [5, ph(23)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "电\n视" : "Т\nВ"
        behavior = Behaviors.TextArea
      }
      {
        rendObj = ROBJ_FRAME
        color = baseColor
        size = const [pw(3), ph(10)]
        pos = const [2, ph(22)]
        borderWidth = 2
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [5, ph(36)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "红\n外" : "Т\nП"
        behavior = Behaviors.TextArea
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [5, ph(50)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "组\n1" : "Г\n1"
        behavior = Behaviors.TextArea
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [5, ph(64)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "组\n2" : "Г\n2"
        behavior = Behaviors.TextArea
      }
      !isChina ? {
        rendObj = ROBJ_TEXTAREA
        pos = const [5, ph(76)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = "К\nА\nИ"
        behavior = Behaviors.TextArea
      } : null
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [5, ph(89)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "远\n搜" : "П\nД\nВ"
        behavior = Behaviors.TextArea
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [pw(97), ph(8)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "机\n位" : "Т\nМ\nС"
        behavior = Behaviors.TextArea
      }
      !isChina ? {
        rendObj = ROBJ_TEXTAREA
        pos = const [pw(97), ph(20)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = "П\nД\nЦ"
        behavior = Behaviors.TextArea
      } : null
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [pw(97), ph(48)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "稳\n定" : "С\nТ\nБ"
        behavior = Behaviors.TextArea
      }
      @(){
        watch = AimLockValid
        size = FLEX
        children = AimLockValid.get() ? {
          rendObj = ROBJ_FRAME
          color = baseColor
          size = const [pw(3), ph(13)]
          pos = const [pw(96.5), ph(46)]
          borderWidth = 2
        } : null
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [pw(97), ph(62)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "精\n确" : "Т\nЧ\nН"
        behavior = Behaviors.TextArea
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [pw(97), ph(76)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "燃\n油" : "М\nТ\nБ"
        behavior = Behaviors.TextArea
      }
      {
        rendObj = ROBJ_TEXTAREA
        pos = const [pw(97), ph(89)]
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "检\n测" : "С\nК\nН"
        behavior = Behaviors.TextArea
      }
      {
        pos = const [pw(20), ph(97)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = isChina ? "自跟" : "А С"
      }
      !isChina ? {
        pos = const [pw(32), ph(97)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = "Р С П"
      } : null
      !isChina ? {
        pos = const [pw(46), ph(97)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = "У П У"
      } : null
      !isChina ? {
        pos = const [pw(60), ph(97)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = "А Л О"
      } : null
      !isChina ? {
        pos = const [pw(75), ph(97)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = 15
        fontFx = FFT_GLOW
        fontFxFactor = 1
        fontFxColor = baseColor
        text = "П Ш"
      } : null
    ]
  }
}

function shellName(isChina) {
  return @() {
    watch = [CurWeaponName, RocketMode]
    size = SIZE_TO_CONTENT
    rendObj = ROBJ_TEXT
    pos = const [pw(80), ph(90)]
    color = baseColor
    fontSize = 20
    font = Fonts.hud
    text = CurWeaponName.get() && CurWeaponName.get() != "" && doesLocTextExist(CurWeaponName.get())
      ? loc(CurWeaponName.get())
      : RocketMode.get() ? (isChina ? "火箭" : "НАР") : ""
  }
}

let timerValue = Computed(@() TimeBeforeBombRelease.get().tointeger())
let timerSector = Computed(@() cvt(TimeBeforeBombRelease.get(), 0.0, 60.0, -90.0, 250.0).tointeger())
let ccrpVisible = Computed(@() BombingMode.get() && TimeBeforeBombRelease.get() > 0.0)
let timerCCRP = @(){
  watch = ccrpVisible
  size = const [pw(5), ph(5)]
  pos = const [pw(10), ph(90)]
  children = ccrpVisible.get() ? @(){
    watch = timerSector
    rendObj = ROBJ_VECTOR_CANVAS
    size = FLEX
    color = baseColor
    fillColor = Color(0, 0, 0, 0)
    lineWidth = baseLineWidth
    commands = [
      [VECTOR_SECTOR, 0, 0, 100, 100, -90, timerSector.get()],
      const [VECTOR_LINE, 0, -100, 0, -110]
    ]
    children = @(){
      watch = timerValue
      rendObj = ROBJ_TEXT
      size = const [pw(200), ph(200)]
      pos = const [pw(-100), ph(-100)]
      color = baseColor
      font = Fonts.ils31
      fontSize = 25
      fontFx = FFT_GLOW
      fontFxFactor = 1
      fontFxColor = baseColor
      valign = ALIGN_CENTER
      halign = ALIGN_CENTER
      text = timerValue.get().tostring()
    }
  } : null
}


function platan(width, height, isChina = false) {
  let isCompact = height < 350
  return {
    size = [width, height]
    children = [
      crosshair
      turretYaw
      turretPitch
      isCompact ? targetDistance.__merge({ size = [pw(1.5), ph(65)], pos = [pw(10), ph(17)] }) : targetDistance
      isCompact ? null : localTime
      isCompact ? null : labels(isChina)
      shellName(isChina)
      timerCCRP
    ]
  }
}

return platan