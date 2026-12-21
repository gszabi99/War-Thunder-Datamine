from "%appGlobals/style/cssColors.nut" import activeTextColor
from "%appGlobals/hud/displayTimerRecord.nut" import mkCountdownUpdate, timerRingFill
from "%rGui/components/text.nut" import pictureName
from "%rGui/style/hudTextStyle.nut" import hudTextShade, mkWinkAnim
from "%rGui/globals/ui_library.nut" import *

const RING_BG_COLOR = 0x33555555
const WHITE = 0xFFFFFFFF

let displayTimerSize = shHud(7)
let defaultSizes = freeze({ slotSize = displayTimerSize, contentSize = shHud(6), ringSize = shHud(7),
  ring2Size = shHud(9), iconSize = shHud(3.6) })

let mkRing = @(ring, size, image, fgColor, maxAngle = null) {
  size
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  rendObj = ROBJ_PROGRESS_CIRCULAR
  image = Picture($"ui/gameuiskin#{image}:{size}:{size}:P")
  fgColor
  bgColor = RING_BG_COLOR
  behavior = Behaviors.RtPropUpdate
  update = @() { fValue = timerRingFill(ring, maxAngle) }
}

let timeText = @(timer) {
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  rendObj = ROBJ_TEXT
  font = Fonts.medium_text_hud
  color = activeTextColor
  ...hudTextShade
  behavior = timer?.textEnd == null ? null : Behaviors.RtPropUpdate
  rtRecalcLayout = true
  text = timer?.text ?? ""
  update = timer?.textEnd == null ? null : mkCountdownUpdate(timer.textEnd)
}

let showAnims = freeze([
  { prop = AnimProp.opacity, from = 0, to = 1, duration = 0.15, easing = InQuad, play = true }
  { prop = AnimProp.opacity, from = 1, to = 0, duration = 0.15, easing = OutQuad, playFadeOut = true }
])
let iconWink = freeze(mkWinkAnim(1.5, 100.0 / 255))

function mkTimer(cfg, timer, sizes) {
  let { id, color = null } = cfg
  let icon = timer?.icon ?? (type(cfg?.icon) == "function" ? cfg.icon() : cfg?.icon)
  let { slotSize, contentSize } = sizes
  let { ringSize = (contentSize * 7 / 6).tointeger(), ring2Size = (contentSize * 1.5).tointeger(),
    iconSize = (contentSize * 0.6).tointeger() } = sizes
  return {
    key = id
    size = slotSize
    animations = showAnims
    children = {
      size = contentSize
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      children = [
        timer?.ring2 == null ? null : mkRing(timer.ring2, ring2Size, "circular_progress_2.svg", WHITE, 360)
        mkRing(timer.ring, ringSize, "circular_progress_1.svg", timer?.ringColor ?? WHITE)
        icon == null ? null : {
          
          key = timer?.isWinking ?? false
          size = iconSize
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          rendObj = ROBJ_IMAGE
          keepAspect = true
          image = Picture($"{pictureName(icon)}:{iconSize}:{iconSize}:P")
          color
          animations = timer?.isWinking ? iconWink : null
        }
        timer?.text != null || timer?.textEnd != null ? timeText(timer) : null
      ]
    }
  }
}

function mkDisplayTimer(cfg, timer, sizes = defaultSizes) {
  let { id, isHiddenWatched = null } = cfg
  let timerComp = mkTimer(cfg, timer, sizes)
  if (isHiddenWatched == null)
    return timerComp
  return @() {
    watch = isHiddenWatched
    key = id
    waitForChildrenFadeOut = true
    children = isHiddenWatched.get() ? null : timerComp
  }
}

return freeze({
  mkDisplayTimer
  displayTimerSize
})
