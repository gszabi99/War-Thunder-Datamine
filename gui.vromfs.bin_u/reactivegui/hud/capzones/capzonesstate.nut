import "DataBlock" as DataBlock
from "dagor.workcycle" import setInterval, clearTimer
from "%sqstd/underscore.nut" import isEqual
from "eventbus" import eventbus_subscribe, eventbus_unsubscribe
from "guiMission" import getCaptureZones, CZ_IS_HIDDEN, get_current_mission_desc
from "guiRespawn" import getCaptureZoneName
from "%rGui/globals/darg_library.nut" import *
from "%rGui/globalState.nut" import isInFlight
from "%globalScripts/mpTeamConsts.nut" import MP_TEAM_A, MP_TEAM_B

import "%sqstd/ecs.nut" as ecs

const CAP_ZONES_STATE_POLLING_INTERVAL = 1
const CAPTURE_ZONE_CHANGED_EVENT = "captureZoneChanged"

let capZones = Watched([])

let settlementQuery = ecs.SqQuery("capzones_settlement_query", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT]]
  comps_rq = ["sectoredCapzone"]
})

function readCaptureZoneStateIcons() {
  let misBlk = DataBlock()
  get_current_mission_desc(misBlk)
  return misBlk.getBool("captureZoneStateIcons", false)
}

let captureZoneStateIcons = Computed(@()
  isInFlight.get() ? readCaptureZoneStateIcons() : false
)

function prevIfEqualList(cur, prev) {
  let minLen = min(cur.len(), prev.len())
  local hasChanges = cur.len() != prev.len()
  for (local i = 0; i < minLen; i++)
    if (isEqual(cur[i], prev[i]))
      cur[i] = prev[i]
    else
      hasChanges = true
  return hasChanges ? cur : prev
}

let strongpointQuery = ecs.SqQuery("capzones_strongpoint_query", {
  comps_ro = [
    ["capture_zone__zoneId", ecs.TYPE_INT],
    ["capzone_strongpoint__index", ecs.TYPE_INT]
  ]
})


function updateCapZones() {
  let strongpointIdxByZoneId = {}
  strongpointQuery.perform(function(_eid, comp) {
    strongpointIdxByZoneId[comp.capture_zone__zoneId] <- comp.capzone_strongpoint__index
  })
  let settlementZoneIds = {}
  settlementQuery.perform(function(_eid, comp) {
    settlementZoneIds[comp.capture_zone__zoneId] <- true
  })

  capZones.set(prevIfEqualList(
    getCaptureZones(captureZoneStateIcons.get())
      .filter(@(c) (c.flags & CZ_IS_HIDDEN) == 0)
      .map(function(c) {
        let strongpointIdx = strongpointIdxByZoneId?[c.zoneId] ?? -1
        return c.__update({
          strongpointIdx
          strongpointName = strongpointIdx >= 0 ? getCaptureZoneName(c.zoneId) : ""
          isSettlement = c.zoneId in settlementZoneIds
        })
      }),
    capZones.get()
  ))
}

let scoreCountByTeam = Computed(function() {
  let res = { [MP_TEAM_A] = 0, [MP_TEAM_B] = 0 }
  foreach (zone in capZones.get())
    if (zone.isSettlement && zone.team in res)
      res[zone.team]++
  return res
})

let onZoneChanged = @(_) updateCapZones()

local pollingUsersCount = 0

function startPollingZonesState() {
  pollingUsersCount++
  if (pollingUsersCount > 1)
    return
  updateCapZones()
  setInterval(CAP_ZONES_STATE_POLLING_INTERVAL, updateCapZones)
  eventbus_subscribe(CAPTURE_ZONE_CHANGED_EVENT, onZoneChanged)
}

function stopPollingZonesState() {
  if (pollingUsersCount <= 0)
    return
  pollingUsersCount--
  if (pollingUsersCount > 0)
    return
  clearTimer(updateCapZones)
  eventbus_unsubscribe(CAPTURE_ZONE_CHANGED_EVENT, onZoneChanged)
}

return freeze({
  capZones
  captureZoneStateIcons
  scoreCountByTeam
  startPollingZonesState
  stopPollingZonesState
})
