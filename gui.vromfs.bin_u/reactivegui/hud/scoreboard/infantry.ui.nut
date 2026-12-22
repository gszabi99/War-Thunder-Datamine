from "%rGui/missionState.nut" import scoreLimit, localTeam, ticketsTeamA, ticketsTeamB
from "%rGui/hud/scoreboard/hudElemsPkg.nut" import mkTeamProgress, mkTeamCapPoint,
  mkConfrontationCapPoint, CAPZONE_CAPTURE_PULSE_TRIGGER
from "%rGui/hud/capZones/capZonesState.nut" import startPollingZonesState, capZones,
  stopPollingZonesState, captureZoneStateIcons
from "%appGlobals/hud/capZonesSectorState.nut" import capturingCapZoneSector
from "%rGui/hud/plantSites/plantSitesState.nut" import plantSitesList
from "%rGui/hud/plantSites/plantSiteHudPoint.nut" import mkPlantSiteHudPoint
from "console" import register_command
from "%rGui/globals/ui_library.nut" import *
from "%rGui/hud/scoreboard/capZonesStateIcons.ui.nut" import mkCaptureZonesStateIcons
from "%rGui/hud/state/confrontation_es.nut" import isConfrontation
from "%rGui/hud/hqStrike/hqStrikeTimer.nut" import mkHqStrikeTimers


const ANIM_TRIGGER_ALLY = "main_anim_ally"
const ANIM_TRIGGER_ENEMY = "main_anim_enemy"



local lastPulseSeq = 0
capturingCapZoneSector.subscribe(function(v) {
  let seq = v?.captureCompletedSeq ?? 0
  if (seq > lastPulseSeq)
    anim_start(CAPZONE_CAPTURE_PULSE_TRIGGER)
  lastPulseSeq = seq
})

function mkCaptureZones() {
  let zonesCount = Computed(@() capZones.get().len())
  let zonePoints = {}
  function getZonePoint(idx) {
    if (idx not in zonePoints)
      zonePoints[idx] <- mkTeamCapPoint(Computed(@() capZones.get()?[idx]), localTeam)
    return zonePoints[idx]
  }
  return function() {
    let children = capZones.get().map(@(_cz, idx) getZonePoint(idx))
    children.extend(plantSitesList.get().filter(@(s) s.isActive).map(mkPlantSiteHudPoint))
    return {
      watch = [zonesCount, plantSitesList]
      flow = FLOW_HORIZONTAL
      gap = hdpx(2)
      valign = ALIGN_CENTER
      children
    }
  }
}


function mkConfrontationCapZone() {
  let confrontationCapZone = Computed(function() {
    let capturingZone = capturingCapZoneSector.get()
    let {
      zoneName = "", captureProgress = 0, numCapturersTeamA = null, numCapturersTeamB = null
    } = capturingZone
    if (zoneName == "")
      return null

    let capZone = capZones.get().findvalue(@(cz) cz?.watchedHeroInZone ?? false)
    if (capZone == null)
      return null

    let { iconIdx = -1, strongpointIdx = -1, strongpointName = "", progress = 0.0 } = capZone

    let zoneProgress = strongpointIdx >= 0 ? progress * 0.01 : captureProgress
    let zoneTeamA = capZone.numCapturersTeamA
    let zoneTeamB = capZone.numCapturersTeamB

    return {
      iconIdx, zoneName, strongpointIdx, strongpointName,
      captureProgress = zoneProgress
      isMyTeamCapture = (localTeam.get() == 1) == (zoneProgress < 0)
      numCapturersTeamA = numCapturersTeamA ?? max(zoneTeamA, 0)
      numCapturersTeamB = numCapturersTeamB ?? max(zoneTeamB, 0)
    }
  })

  return mkConfrontationCapPoint(confrontationCapZone, localTeam)
}


register_command(@() anim_start(ANIM_TRIGGER_ALLY), "ui.debug.infantry_battle_hud.play_anim_a")
register_command(@() anim_start(ANIM_TRIGGER_ENEMY), "ui.debug.infantry_battle_hud.play_anim_b")

return function mkBattleHud() {
  let localTeamTicketsW = Computed(@() localTeam.get() == 2
    ? ticketsTeamB.get()
    : ticketsTeamA.get())
  let enemyTeamTicketsW = Computed(@() localTeam.get() == 2
    ? ticketsTeamA.get()
    : ticketsTeamB.get())

  let onAllyTickets = @(score) score > 0 && anim_start(ANIM_TRIGGER_ALLY)
  let onEnemyTickets = @(score) score > 0 && anim_start(ANIM_TRIGGER_ENEMY)
  let allyProgress = mkTeamProgress(true, localTeamTicketsW, scoreLimit, ANIM_TRIGGER_ALLY)
  let enemyProgress = mkTeamProgress(false, enemyTeamTicketsW, scoreLimit, ANIM_TRIGGER_ENEMY)

  return {
    key = {}
    size = FLEX_H
    children = function() {
      return {
        watch = isConfrontation
        size = FLEX_H
        children = isConfrontation.get()
          ? {
              size = FLEX_H
              flow = FLOW_VERTICAL
              gap = hdpx(4)
              children = [mkConfrontationCapZone(), mkHqStrikeTimers]
            }
          : @() {
              watch = captureZoneStateIcons
              flow = FLOW_HORIZONTAL
              gap = hdpx(4)
              hplace = ALIGN_CENTER
              valign = ALIGN_CENTER
              children = captureZoneStateIcons.get()
                ? mkCaptureZonesStateIcons()
                : [ allyProgress, mkCaptureZones(), enemyProgress ]
            }
      }
    }
    onAttach = function() {
      localTeamTicketsW.subscribe(onAllyTickets)
      enemyTeamTicketsW.subscribe(onEnemyTickets)
      startPollingZonesState()
    }
    onDetach = function() {
      localTeamTicketsW.unsubscribe(onAllyTickets)
      enemyTeamTicketsW.unsubscribe(onEnemyTickets)
      stopPollingZonesState()
    }
  }
}
