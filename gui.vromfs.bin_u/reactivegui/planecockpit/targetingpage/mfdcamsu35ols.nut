import "string" as string
from "%rGui/planeState/planeToolsState.nut" import AimLockValid, AimLockDist, RocketMode
from "%rGui/hud/targetTrackerState.nut" import IsTargetTracked
from "%rGui/planeState/planeWeaponState.nut" import CurWeaponName
from "%rGui/planeState/planeFlyState.nut" import Altitude, Speed
from "dagor.math" import cvt
from "%rGui/globals/ui_library.nut" import *
from "%globalScripts/loc_helpers.nut" import loc_checked

const baseColor = Color(70, 255, 0)
const baseLineWidth = 2
const baseFontSize = 20
const whiteColor = Color(255, 255, 255)
const yellowColor = Color(255, 255, 0)


let crosshair = @(){
  size = FLEX
  children = [
    {
      size = FLEX
      rendObj = ROBJ_VECTOR_CANVAS
      color = whiteColor
      lineWidth = baseLineWidth
      commands = [
        [VECTOR_LINE, 45.8, 45.8, 48.2, 45.8],
        [VECTOR_LINE, 45.8, 45.8, 45.8, 48.2],
        [VECTOR_LINE, 54.2, 45.8, 51.8, 45.8],
        [VECTOR_LINE, 54.2, 45.8, 54.2, 48.2],
        [VECTOR_LINE, 45.8, 54.2, 48.2, 54.2],
        [VECTOR_LINE, 45.8, 54.2, 45.8, 51.8],
        [VECTOR_LINE, 54.2, 54.2, 51.8, 54.2],
        [VECTOR_LINE, 54.2, 54.2, 54.2, 51.8],
      ]
    }
    @() {
      watch = AimLockValid
      size = FLEX
      children = AimLockValid.get() ? {
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = whiteColor
        lineWidth = baseLineWidth
        commands = [
          [VECTOR_LINE, 49.1, 50, 47.3, 50],
          [VECTOR_LINE, 50.9, 50, 52.7, 50],
          [VECTOR_LINE, 50, 49.1, 50, 47.3],
          [VECTOR_LINE, 50, 50.9, 50, 52.7],
        ]
      } : null
    }
  ]
}


let distMarkPos = Computed(@() cvt(AimLockDist.get(), 0.0, 150000.0, 100.0, 0.0).tointeger())
let distanceScale = {
  size = const [pw(3), ph(60)]
  pos = const [pw(5), ph(15)]
  rendObj = ROBJ_VECTOR_CANVAS
  color = baseColor
  lineWidth = baseLineWidth
  commands = [
    [VECTOR_LINE, 100, 0, 100, 100],
    [VECTOR_LINE, 60, 0, 100, 0],
    [VECTOR_LINE, 60, 100, 100, 100],
    [VECTOR_LINE, 60, 20, 100, 20],
    [VECTOR_LINE, 60, 40, 100, 40],
    [VECTOR_LINE, 60, 60, 100, 60],
    [VECTOR_LINE, 60, 80, 100, 80],
  ]
  children = [["150", -4], ["120", 16], ["90", 36], ["60", 56], ["30", 76], ["0", 95]].map(@(d) {
      size = [pw(300), SIZE_TO_CONTENT]
      pos = [pw(-300), ph(d[1])]
      halign = ALIGN_RIGHT
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize - 4
      text = d[0]
    }).append(
    @(){
      watch = [distMarkPos, AimLockValid]
      size = const [pw(100), ph(100)]
      children = AimLockValid.get() ? {
        size = FLEX
        rendObj = ROBJ_VECTOR_CANVAS
        color = baseColor
        fillColor = baseColor
        lineWidth = baseLineWidth
        commands = [
          [VECTOR_POLY, 0, distMarkPos.get(), 60, distMarkPos.get() - 4, 60, distMarkPos.get() + 4]
        ]
      } : null
    })
}


let headerOls = {
  size = FLEX
  children = [
    {
      pos = const [pw(42), ph(1)]
      size = const [pw(16), ph(5)]
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      children = [
        {
          rendObj = ROBJ_FRAME
          size = FLEX
          color = baseColor
          borderWidth = baseLineWidth
        }
        {
          rendObj = ROBJ_TEXT
          size = SIZE_TO_CONTENT
          color = baseColor
          font = Fonts.ils31
          fontSize = baseFontSize + 2
          text = "ОЛС"
        }
      ]
    }
  ]
}


let topLeftInfo = @() {
  watch = [Altitude, Speed]
  size = SIZE_TO_CONTENT
  pos = const [pw(2), ph(2)]
  flow = FLOW_VERTICAL
  children = [
    {
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      text = "0 ТВ"
    }
    {
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      text = string.format("Н = %d", Altitude.get().tointeger())
    }
    {
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize
      text = string.format("Vпр = %d", (Speed.get() * 3.6).tointeger())
    }
  ]
}


let topRightMfi = {
  pos = const [pw(85), ph(2)]
  rendObj = ROBJ_TEXT
  color = baseColor
  font = Fonts.ils31
  fontSize = baseFontSize
  text = "МФИ"
}


let rightLabels = {
  size = FLEX
  children = [
    {
      pos = const [pw(94), ph(20)]
      flow = FLOW_VERTICAL
      gap = 1
      children = ["К","О","Р","Р"].map(@(ch) {
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize - 4
        text = ch
      })
    }
    {
      pos = const [pw(94), ph(38)]
      flow = FLOW_VERTICAL
      gap = 1
      children = ["П","А","М"].map(@(ch) {
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize - 4
        text = ch
      })
    }
    {
      pos = const [pw(94), ph(55)]
      flow = FLOW_VERTICAL
      gap = 1
      children = ["В","Н","Т"].map(@(ch) {
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize - 4
        text = ch
      })
    }
    {
      pos = const [pw(94), ph(70)]
      flow = FLOW_VERTICAL
      gap = 1
      children = ["В","Ц"].map(@(ch) {
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize - 4
        text = ch
      })
    }
  ]
}


let leftLabels = {
  size = FLEX
  children = [
    {
      pos = const [pw(1), ph(20)]
      flow = FLOW_VERTICAL
      gap = 2
      children = "С Е Р И Н К О".split(" ").map(@(ch) {
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize - 2
        text = ch
      })
    }
    {
      pos = const [pw(1), ph(55)]
      flow = FLOW_VERTICAL
      gap = 2
      children = "И Д З".split(" ").map(@(ch) {
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize - 2
        text = ch
      })
    }
  ]
}


let bottomLeftCo = {
  pos = const [pw(2), ph(88)]
  size = const [pw(5), ph(5)]
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = [
    {
      rendObj = ROBJ_FRAME
      size = FLEX
      color = baseColor
      borderWidth = baseLineWidth
    }
    {
      rendObj = ROBJ_TEXT
      color = baseColor
      font = Fonts.ils31
      fontSize = baseFontSize - 2
      text = "С О"
    }
  ]
}


let aimingMode = @() {
  watch = IsTargetTracked
  pos = const [pw(45), ph(85)]
  rendObj = ROBJ_TEXT
  color = yellowColor
  font = Fonts.ils31
  fontSize = baseFontSize + 6
  text = IsTargetTracked.get() ? "ПР" : ""
}


function weaponBar() {
  return @() {
    watch = [CurWeaponName, RocketMode]
    size = FLEX
    children = [
      { pos = const [pw(2), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "ФОН" }
      { pos = const [pw(12), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "ИКФ" }
      { pos = const [pw(22), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "СП" }
      { pos = const [pw(30), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "ВР" }
      { pos = const [pw(38), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "АТАКА" }
      { pos = const [pw(55), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "МОР" }
      { pos = const [pw(70), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "СП1" }
      { pos = const [pw(85), ph(95)], rendObj = ROBJ_TEXT, color = baseColor, font = Fonts.ils31, fontSize = baseFontSize - 2, text = "ЦЕЛЬ" }
      {
        pos = const [pw(80), ph(90)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize
        text = "АВТ"
      }
      {
        pos = const [pw(35), ph(89)]
        rendObj = ROBJ_TEXT
        color = baseColor
        font = Fonts.ils31
        fontSize = baseFontSize + 2
        text = RocketMode.get() ? "НАР" : (CurWeaponName.get() && CurWeaponName.get() != "" ? loc_checked(CurWeaponName.get()) : "")
      }
    ]
  }
}

function su35Ols(width, height) {
  let isCompact = height < 350
  return {
    size = [width, height]
    children = [
      crosshair
      distanceScale
      isCompact ? null : headerOls
      isCompact ? null : topLeftInfo
      isCompact ? null : topRightMfi
      isCompact ? null : rightLabels
      isCompact ? null : leftLabels
      isCompact ? null : bottomLeftCo
      isCompact ? null : aimingMode
      isCompact ? null : weaponBar()
    ]
  }
}

return su35Ols
