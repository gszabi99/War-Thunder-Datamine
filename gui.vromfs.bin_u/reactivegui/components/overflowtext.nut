



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px

const PAUSE_SEC = 2.0
let speed = px("20*@scrn_tgt/100.0")

function mkScrollerAnim(excess, pxPerSec, delaySec, sleepSec) {
  let moveSec = excess / pxPerSec.tofloat()
  let cycle = delaySec + moveSec + sleepSec
  let [pauseEnd, moveEnd] = [delaySec / cycle, (delaySec + moveSec) / cycle]
  return [{ prop = AnimProp.translate, from = [0, 0], to = [-excess, 0], duration = cycle, play = true, loop = true,
    easing = @(t) t <= pauseEnd ? 0.0 : t >= moveEnd ? 1.0 : (t - pauseEnd) / (moveEnd - pauseEnd) }]
}

function mkOverflowText(p) {
  let { text, font, color, width, height, padLeft = 0, isActive = false, pxPerSec = speed, delaySec = PAUSE_SEC,
    sleepSec = PAUSE_SEC, measureText = null } = p
  let textW = calc_str_box(measureText ?? text, { font })[0] + 1
  let excess = textW + padLeft - width
  let isMoving = excess > 0 && isActive
  return { key = isMoving ? $"move_{text}" : null, size = [width, height], clipChildren = true, children = {
    size = [textW, SIZE_TO_CONTENT], pos = [padLeft, 0], vplace = ALIGN_CENTER, padding = const [1, 0],
    transform = isMoving ? true : null,
    animations = isMoving ? mkScrollerAnim(excess, pxPerSec, delaySec, sleepSec) : null,
    children = { size = FLEX_H, rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, preformatted = FMT_NO_WRAP,
      font, color, text } } }
}

return mkOverflowText
