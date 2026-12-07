require ecs
require soundEvent
require PropsManager
require DaWeaponProps
require sound_utils.modules.sound_player_common
require %appGame.wt_events


[es(tag=sound)]
def human_grenade_cook_sound(evt : EventOnGrenadeCooked;
                             shell__owner : EntityId;
                             shell__shell_id__shell_id : PropsId)
  let shellSoundProps = shell_sound_try_get_props(shell__shell_id__shell_id)
  if shellSoundProps == null
    return
  query(shell__owner) <| $ [es] (is_watched_sound : bool;
                                 transform : float3x4;
                                 grenade_thrower__soundPrefix = "infantry/")
    let path : string = is_watched_sound ? (*shellSoundProps).grenadeThrowHero : (*shellSoundProps).grenadeThrowEnemy
    if !empty(path)
      oneshot("{grenade_thrower__soundPrefix}{path}", transform[3])
