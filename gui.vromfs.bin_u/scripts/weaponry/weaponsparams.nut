import "DataBlock" as DataBlock
from "%scripts/dagui_library.nut" import *

let saclosMissileBeaconIRSourceBand = mkWatched(persist, "saclosMissileBeaconIRSourceBand", 4)
let reloadCooldownTimeByCaliber = mkWatched(persist, "reloadCooldownTimeByCaliber", {})


function initWeaponParams() {
  let blk = DataBlock()
  blk.load("config/gameplay.blk")
  if (blk?.sensorsConstants)
    saclosMissileBeaconIRSourceBand.set(blk.sensorsConstants?.saclosMissileBeaconInfraRedBrightnessSourceBand ?? 4)

  reloadCooldownTimeByCaliber.set({})
  let cooldown_time = blk?.reloadCooldownTimeByCaliber
  if (!cooldown_time)
    return

  foreach (time in cooldown_time.getAllByName("time"))
    reloadCooldownTimeByCaliber.mutate(@(v) v[time.x] <- time.y)
}

return freeze({
  saclosMissileBeaconIRSourceBand
  reloadCooldownTimeByCaliber
  initWeaponParams
})
