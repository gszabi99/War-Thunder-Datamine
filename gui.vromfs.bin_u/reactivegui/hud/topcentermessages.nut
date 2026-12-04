import "%rGui/hud/killerCard.nut" as killerCardPart
import "%rGui/hud/mainNotifications.nut" as mainNotifications
import "%rGui/hud/streakMessage.nut" as streakMessage
import "%rGui/hud/deathReasons.nut" as deathReasons
import "%rGui/hud/rewardMessage.nut" as rewardMessage
from "%rGui/hud/topCenterHintNests.nut" import warningHints, rewardHints, navalTopHints
from "%appGlobals/hud/topCenterState.nut" import hasHudCompass, killerCard
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/globals/ui_library.nut" import *

let compassOffset = freeze([cssConst("notificationsWithCompassTopOffset"), 0, 0, 0])


let notifications = @() {
  watch = hasHudCompass
  size = FLEX_H
  margin = hasHudCompass.get() ? compassOffset : null
  flow = FLOW_VERTICAL
  children = [mainNotifications, streakMessage]
}

let columnSize = freeze([shHud(100), SIZE_TO_CONTENT])
let columnPos = freeze([0, shHud(6)])

let columnPosWithCard = freeze([0, shHud(2)])

let unitParts = freeze([killerCardPart, notifications, warningHints, deathReasons, rewardMessage, rewardHints,
  navalTopHints])

let unitColumn = freeze({
  size = FLEX
  children = @() {
    watch = killerCard
    size = columnSize
    pos = killerCard.get() == null ? columnPos : columnPosWithCard
    hplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    children = unitParts
  }
})



let cutsceneColumn = freeze({
  size = FLEX
  children = {
    size = columnSize
    pos = columnPosWithCard
    hplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    children = [killerCardPart, { size = FLEX_H, margin = [shHud(12.75), 0, 0, 0], children = deathReasons }]
  }
})

return freeze({
  unitColumn
  cutsceneColumn
})
