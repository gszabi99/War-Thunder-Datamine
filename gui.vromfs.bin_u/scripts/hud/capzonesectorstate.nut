import "%sqstd/ecs.nut" as ecs
from "math" import fabs
from "guiMission" import MISSION_CAPTURING_ZONE, MISSION_CAPTURING_STOP, MISSION_CAPTURED_ZONE
from "%scripts/dagui_library.nut" import *
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

let sectors = {}
let heroCapturerEid = Watched(ecs.INVALID_ENTITY_ID)
let heroSectorEid = Watched(ecs.INVALID_ENTITY_ID)

let capturerSectorQuery = ecs.SqQuery("capturerSectorQuery", {
  comps_ro = [["capturer__sectorEid", ecs.TYPE_EID]]
})



local prevHeroState = null

let isCaptureRunning = @(progress) progress != 0.0 && fabs(progress) < 1.0

function sendSectorState(eid, sector, event_id) {
  prevHeroState = { eid, progress = sector.progress }
  g_hud_event_manager.onHudEvent("zoneCapturingEvent", {
    eventId = event_id
    zoneName = $"{sector.index + 1}"
    captureProgress = sector.progress
    isHeroAction = true
    presenceCount = sector.presenceCount
  })
}

function sendStop() {
  prevHeroState = null
  g_hud_event_manager.onHudEvent("zoneCapturingEvent", {
    eventId = MISSION_CAPTURING_STOP
    zoneName = ""
    captureProgress = 0.0
    isHeroAction = true
  })
}

function syncHeroRing() {
  let sectorEid = heroSectorEid.get()
  let sector = sectors?[sectorEid]
  if (sector != null) {
    let prev = prevHeroState?.eid == sectorEid ? prevHeroState.progress : null
    let wasRunning = prev != null && isCaptureRunning(prev)
    if (isCaptureRunning(sector.progress))
      sendSectorState(sectorEid, sector, MISSION_CAPTURING_ZONE)
    else if (wasRunning && fabs(sector.progress) >= 1.0)
      sendSectorState(sectorEid, sector, MISSION_CAPTURED_ZONE)
    else
      sendSectorState(sectorEid, sector, MISSION_CAPTURING_STOP)
  }
  else if (prevHeroState != null)
    sendStop()
}

heroCapturerEid.subscribe(function(eid) {
  heroSectorEid.set(capturerSectorQuery.perform(eid, @(_eid, comp) comp.capturer__sectorEid) ?? ecs.INVALID_ENTITY_ID)
})
heroSectorEid.subscribe(@(_) syncHeroRing())

function onSectorUpdate(eid, comp) {
  sectors[eid] <- {
    index = comp.capzone_sector__index
    progress = comp.capzone_sector__progress
    presenceCount = comp.capzone_sector__presenceCount.getAll()
  }
  if (eid == heroSectorEid.get())
    syncHeroRing()
}

function onSectorDestroy(eid) {
  sectors.$rawdelete(eid)
  if (eid == heroSectorEid.get())
    syncHeroRing()
}

ecs.register_es("capzone_sector_hero_track_ui",
  {
    [["onInit", "onChange"]] = @(eid, comp) heroCapturerEid.set(comp.vehicle__controlledByDriver ?? eid)
    onDestroy = @() heroCapturerEid.set(ecs.INVALID_ENTITY_ID)
  },
  {
    comps_rq = ["watchedByPlr"]
    comps_no = ["isReplayObserved"]
    comps_track = [["vehicle__controlledByDriver", ecs.TYPE_EID, null]]
  }
)

ecs.register_es("capzone_sector_capturer_track_ui",
  {
    onChange = function(eid, comp) {
      if (eid == heroCapturerEid.get())
        heroSectorEid.set(comp.capturer__sectorEid)
    }
  },
  {
    comps_track = [["capturer__sectorEid", ecs.TYPE_EID]]
  }
)

ecs.register_es("capzone_sector_progress_track_ui",
  {
    [["onInit", "onChange"]] = onSectorUpdate
    onDestroy = @(eid, _comp) onSectorDestroy(eid)
  },
  {
    comps_rq = ["capzoneSector"]
    comps_ro = [["capzone_sector__index", ecs.TYPE_INT]]
    comps_track = [
      ["capzone_sector__progress", ecs.TYPE_FLOAT],
      ["capzone_sector__presenceCount", ecs.TYPE_INT_LIST]
    ]
  }
)
