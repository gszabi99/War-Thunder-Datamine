




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/text.nut" import mkText
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let sIco = cssConst("sIco")

let infoLineH = calc_str_box("A", { font = fontSmall })[1] + 2
let rightLineH = calc_str_box("A", { font = fontNormal })[1] + 2

function mkLine(textW, color, font, lineH) {
  return @() {
    watch = textW
    size = textW.get() == "" ? null : [SIZE_TO_CONTENT, lineH]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    valign = ALIGN_CENTER
    font
    color
    colorTable = cssColors
    fontFx = FFT_GLOW
    fontFxColor = 0xFF000000
    text = textW.get()
  }
}

let mkInfoLine = @(textW, color = cssColors.commonTextColor) mkLine(textW, color, fontSmall, infoLineH)
let mkRightInfoLine = @(textW) mkLine(textW, cssColors.commonTextColor, fontNormal, rightLineH)

let weatherOpen = mkText("(", fontSmall, cssColors.activeTextColor)
let weatherText = mkText(loc("bad_weather_conditions/short"), fontSmall, cssColors.activeTextColor)
let weatherClose = mkText(")", fontSmall, cssColors.activeTextColor)
let weatherIcon = @() {
  size = sIco
  margin = [0, sIco / 2]
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#weather_cloud_lightning.svg:{sIco}:{sIco}:P")
}

function mkWeatherWarning(weatherW, key) {
  let body = {
    key
    behavior = Behaviors.Button
    onHover = withHoverTooltip(key, @() { content = weatherW.get() })
    onDetach = @() hideTooltip(key)
    margin = [0, 0, 0, sIco / 2]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [weatherOpen, weatherText, weatherIcon, weatherClose]
  }
  return @() {
    watch = weatherW
    children = weatherW.get() == "" ? null : body
  }
}

let mkMissionInfo = @(field, key) {
  flow = FLOW_VERTICAL
  children = [
    mkInfoLine(field("title"), cssColors.activeTextColor)
    {
      flow = FLOW_HORIZONTAL
      children = [mkInfoLine(field("environment")), mkWeatherWarning(field("weatherTooltip"), key)]
    }
    mkInfoLine(field("timeEnd"))
    mkInfoLine(field("scoreLimit"))
    mkInfoLine(field("timeToKick"))
  ]
}

return freeze({
  mkMissionInfo
  mkRightInfoLine
})
