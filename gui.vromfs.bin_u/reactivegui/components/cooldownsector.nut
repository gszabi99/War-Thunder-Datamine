from "%rGui/globals/ui_library.nut" import *
from "mission" import get_mission_time


function getCoveredPart(cooldown) {
  let { endTime, time, isReverse } = cooldown
  if (endTime < 0)
    return 1.0
  let left = clamp((endTime - get_mission_time()) / time, 0.0, 1.0)
  return isReverse ? 1.0 - left : left
}


function mkCooldownSector(cooldown, color, image = null) {
  if (cooldown == null)
    return null
  return {
    rendObj = ROBJ_PROGRESS_CIRCULAR
    size = FLEX
    image
    fgColor = color
    bgColor = 0
    fValue = -getCoveredPart(cooldown)
    behavior = cooldown.endTime < 0 ? null : Behaviors.RtPropUpdate
    update = @() { fValue = -getCoveredPart(cooldown) }
  }
}

return freeze({
  mkCooldownSector
})
