require ecs
require DaWeapons
require %game.events
require %appGame.wt_events


let private BURST_MAX_SHOT_INTERVAL_MULT = 2.0
let private NO_SHOT_TIME = -1e30 

def private update_burst_shot(gun : Gun;
                              firing_mode : uint;
                              at_time : float;
                              var last_shot_time : float&;
                              var is_burst_shot : bool&)
  let modeIdx = int(firing_mode)
  var holdToFire = false
  var timeBetweenShots = gun.gunProps.timeBetweenShots
  if gun_checkFiringModeIndex(gun, modeIdx)
    assume mode = gun_getFiringMode(gun, modeIdx)
    holdToFire = (mode.modeType == EFiringModeType.EFM_AUTOMATIC ||
                 (mode.modeType == EFiringModeType.EFM_BURST && mode.burstSize > 1))
    timeBetweenShots *= mode.shotFreqMultiplier
  is_burst_shot = holdToFire && at_time - last_shot_time <= timeBetweenShots * BURST_MAX_SHOT_INTERVAL_MULT
  last_shot_time = at_time

[es(tag=render, before=gun_flash_fx_on_shot)]
def gun_muzzle_fx_burst_on_shot(evt : EventShot;
                                gun : Gun;
                                var gun_muzzle_fx__lastShotTime : float&;
                                var gun_muzzle_fx__isBurstShot : bool&)
  update_burst_shot(gun, evt.launchDesc.firingMode, evt.launchDesc.atTime, gun_muzzle_fx__lastShotTime, gun_muzzle_fx__isBurstShot)

[es(tag=render, before=gun_flash_fx_on_shot)]
def gun_muzzle_fx_burst_on_net_shot(evt : CmdNetShot;
                                    gun : Gun;
                                    var gun_muzzle_fx__lastShotTime : float&;
                                    var gun_muzzle_fx__isBurstShot : bool&)
  update_burst_shot(gun, evt.firingMode, evt.atTime, gun_muzzle_fx__lastShotTime, gun_muzzle_fx__isBurstShot)


[es(tag=render, on_event=(EventStopShoot, EventNetStopShoot))]
def gun_muzzle_fx_burst_on_stop_shoot(evt : Event;
                                      gun : Gun;
                                      var gun_muzzle_fx__lastShotTime : float&)
  if int(gun.curState.burstCounter) == 0
    gun_muzzle_fx__lastShotTime = NO_SHOT_TIME
