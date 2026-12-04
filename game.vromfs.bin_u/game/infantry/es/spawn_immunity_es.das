require ecs
require math
require math.base
require %game.events

def is_spawn_immunity_disabled()
  return find_query() <| $ [es(REQUIRE=spawn_immunity_disabler)] () => true

[es]
def spawn_immunity_es(info : ParallelUpdateFrameDelayed;
                      var hitpoints__dmgMult : float&;
                      var spawn_immunity__timer : float&;
                      transform : float3x4;
                      spawn_immunity__posInited : bool;
                      spawn_immunity__initialPos : float3 const&;
                      spawn_immunity__immuneDistance : float = 5.0f)
  if spawn_immunity__timer < 0.0f || !spawn_immunity__posInited
    return

  spawn_immunity__timer -= info.dt

  if spawn_immunity__timer < 0.0f
    hitpoints__dmgMult = 1.0f
    return

  let distSq = distance_sq(spawn_immunity__initialPos, transform[3])
  if distSq < square(spawn_immunity__immuneDistance)
    hitpoints__dmgMult = 0.0f
  else
    hitpoints__dmgMult = 1.0f
    spawn_immunity__timer = -1.f

[es(on_event=(EventUnitRespawn, EventUnitSpawned))]
def spawn_immunity_init_es(evt : Event;
                           dynamic_respawn__spawnOnUnitEid : EntityId;
                           var spawn_immunity__initialPos : float3&;
                           var spawn_immunity__posInited : bool&;
                           transform : float3x4)
  if !dynamic_respawn__spawnOnUnitEid
    spawn_immunity__initialPos = transform[3]
    spawn_immunity__posInited = true


[es(on_event=EventOnEntityReanimated)]
def set_immunity_on_reanimation(evt : Event;
                                transform : float3x4;
                                reanimation__immunityDuration : float;
                                var spawn_immunity__timer : float&;
                                var spawn_immunity__initialPos : float3&;
                                var spawn_immunity__posInited : bool&)
  if is_spawn_immunity_disabled()
    return
  spawn_immunity__posInited = true
  spawn_immunity__initialPos = transform[3]
  spawn_immunity__timer = reanimation__immunityDuration


[es(on_appear)]
def spawn_immunity_disabled_on_appear_es(evt : Event;
                                         var spawn_immunity__timer : float&)
  if is_spawn_immunity_disabled()
    spawn_immunity__timer = -1.f



[es(on_appear, REQUIRE=spawn_immunity_disabler)]
def spawn_immunity_disabler_appear_es(evt : Event)
  query() <| $ [es] (var spawn_immunity__timer : float&;
                     var hitpoints__dmgMult : float&)
    if spawn_immunity__timer > 0.f
      spawn_immunity__timer = -1.f
      hitpoints__dmgMult = 1.f
