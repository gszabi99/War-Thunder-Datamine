import "%sqstd/ecs.nut" as ecs
import "%rGui/style/teamColors.nut" as teamColors
from "%rGui/missionState.nut" import localTeam
from "%rGui/hud/capZones/capZonesState.nut" import capZones
from "%sqstd/time.nut" import secondsToTimeSimpleString
from "mission" import get_mission_time
from "dagor.workcycle" import setInterval, clearTimer
from "%rGui/globals/ui_library.nut" import *

const UPDATE_INTERVAL = 0.5

let hqStrikes = Watched({})
let curTime = Watched(get_mission_time())

function updateStrike(_evt, eid, comp) {
  let team = comp.hq_strike__team
  let explodeAt = comp.hq_strike__explodeAt
  if (team >= 0 && explodeAt > 0)
    hqStrikes.mutate(@(v) v[eid] <- { team, explodeAt, zoneId = comp.capture_zone__zoneId })
  else if (eid in hqStrikes.get())
    hqStrikes.mutate(@(v) v.$rawdelete(eid))
}

ecs.register_es("hq_strike_ui_state_es",
  {
    [["onInit", "onChange"]] = updateStrike
    onDestroy = function(_evt, eid, _comp) {
      if (eid in hqStrikes.get())
        hqStrikes.mutate(@(v) v.$rawdelete(eid))
    }
  },
  {
    comps_track = [
      ["hq_strike__team", ecs.TYPE_INT],
      ["hq_strike__explodeAt", ecs.TYPE_FLOAT],
    ]
    comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT]]
  }
)

function updateTime() {
  curTime.set(get_mission_time())
}

function updateTimer(strikes) {
  clearTimer(updateTime)
  if (strikes.len() == 0)
    return
  updateTime()
  setInterval(UPDATE_INTERVAL, updateTime)
}

hqStrikes.subscribe(updateTimer)

function getZoneLetter(zoneId) {
  let iconIdx = capZones.get().findvalue(@(c) c.zoneId == zoneId)?.iconIdx
  return iconIdx == null ? "" : ('A' + iconIdx).tochar()
}

function mkStrikeTimer(strike) {
  let { team, explodeAt, zoneId } = strike
  return @() {
    watch = [curTime, localTeam, teamColors, capZones]
    rendObj = ROBJ_TEXT
    font = Fonts.medium_text
    fontFx = FFT_SHADOW
    color = team == localTeam.get() ? teamColors.get().teamBlueColor : teamColors.get().teamRedColor
    text = loc(team == localTeam.get() ? "hq_strike/timer_ally" : "hq_strike/timer_enemy",
      { zone = getZoneLetter(zoneId), time = secondsToTimeSimpleString(max(explodeAt - curTime.get(), 0)) })
  }
}

let mkHqStrikeTimers = @() {
  watch = hqStrikes
  hplace = ALIGN_CENTER
  flow = FLOW_VERTICAL
  halign = ALIGN_CENTER
  children = hqStrikes.get().values().map(mkStrikeTimer)
}

return freeze({
  mkHqStrikeTimers
})
