from "dagor.time" import get_time_msec
from "math" import min, max


function mkTimerRing(period, current = 0, dir = 1, isCyclic = false) {
  let speed = period ? dir * 360.0 / period : 0
  return { angle = current * speed, speed, t0 = get_time_msec(), isCyclic }
}

let mkStaticTimerRing = @[pure, nodiscard] (value) { angle = 360 * value, speed = 0, t0 = 0, isCyclic = false }
let countdownEnd = @(sec) get_time_msec() + (1000 * sec).tointeger()


function mkCountdownUpdate(textEnd) {
  local lastSec = null
  return function() {
    let sec = max(0, (textEnd - get_time_msec()) / 1000).tointeger()
    if (sec == lastSec)
      return null
    lastSec = sec
    return { text = sec.tostring() }
  }
}


function timerRingFill(ring, maxAngle = null) {
  local angle = ring.angle + ring.speed * (get_time_msec() - ring.t0) / 1000.0
  if (ring.isCyclic)
    angle = angle > 360 ? angle % 360 : angle < 0 ? 360 - (-angle % 360) : angle
  if (maxAngle != null)
    angle = min(angle, maxAngle)
  let rest = angle % 360
  return angle > 0 && rest == 0 ? 1.0 : (rest < 0 ? rest + 360 : rest) / 360.0
}

return freeze({
  mkTimerRing
  mkStaticTimerRing
  countdownEnd
  mkCountdownUpdate
  timerRingFill
})
