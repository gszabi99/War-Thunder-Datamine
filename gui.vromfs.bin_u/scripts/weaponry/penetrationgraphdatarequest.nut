from "%scripts/weaponry/graphCompareBullets/bulletsGraphState.nut" import getBulletCacheSaveId
from "%scripts/weaponry/graphCompareBullets/armorPenetrationDataRequest.nut" import requestArmorPenetrationData
from "eventbus" import eventbus_send
from "math" import cos, PI

let { graphColorList } = require("%scripts/weaponry/graphCompareBullets/bulletsGraphState.nut")

let PENETRATION_ANGLES = [0, 30, 60]
const DEG_TO_RAD = PI / 180.0



let scaleByAngle = @(penetrationData, angle) penetrationData.map(@(p) {
  distance = p.distance
  penetration = p.penetration * cos(angle * DEG_TO_RAD)
})

let mkGraphParams = @(penetrationData) PENETRATION_ANGLES.map(@(angle, idx) {
  angle
  graphColor = graphColorList[idx].int
  graphData = scaleByAngle(penetrationData, angle)
})

let penetrationDataCache = {}
let pendingCallbacks = {}
local activeBulletId = null
let getGraphKey = @(bullet) $"{getBulletCacheSaveId(bullet)}:{bullet.esUnitType}"

function requestPenetrationGraphData(bullet, onData) {
  let bulletId = getGraphKey(bullet)
  let cached = penetrationDataCache?[bulletId]
  if (cached != null)
    return onData(mkGraphParams(cached))
  if (bulletId in pendingCallbacks) {
    pendingCallbacks[bulletId].append(onData)
    return
  }

  pendingCallbacks[bulletId] <- [onData]
  requestArmorPenetrationData(bullet, null, function(res) {
    let { penetrationData = [] } = res
    penetrationDataCache[bulletId] <- penetrationData
    let graphParams = mkGraphParams(penetrationData)
    foreach (callback in pendingCallbacks.$rawdelete(bulletId))
      callback(graphParams)
  })
}

function requestTooltipPenetrationGraphData(bullet) {
  let bulletId = getGraphKey(bullet)
  activeBulletId = bulletId
  requestPenetrationGraphData(bullet, @(graphParams) activeBulletId == bulletId
    ? eventbus_send("update_bullets_penetration_graph_state", { graphData = { graphParams } }) : null)
}

function clearActivePenetrationGraphRequest() {
  activeBulletId = null
}

return freeze({
  requestPenetrationGraphData
  requestTooltipPenetrationGraphData
  clearActivePenetrationGraphRequest
})
