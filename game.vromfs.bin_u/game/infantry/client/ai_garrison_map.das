require ecs
require app
require math
require math.base
require Unit
require HeroManager


def zone_border_distance(zone_tm : float3x4; is_box : bool; radius : float; pos : float2) : float
  if is_box
    let local = inverse(zone_tm) * float3(pos.x, 0.0, pos.y)
    let closest = zone_tm * float3(clamp(local.x, -0.5, 0.5), 0.0, clamp(local.z, -0.5, 0.5))
    return length(closest.xz - pos)
  return max(length(pos - zone_tm[3].xz) - radius, 0.0)


[es(tag=gameClient, no_order)]
def capzone_hero_border_distance_es(info : UpdateStageInfoAct;
                                    transform aka zone_transform : float3x4;
                                    box_zone : Tag const?;
                                    sphere_zone__radius : float = 0.0;
                                    capzone__approximateRadius : float = 0.0;
                                    var capzone__heroBorderDistance : float&;
                                    var hud_map__fadeIcon : bool&)
  hud_map__fadeIcon = false
  let hero = get_watched_hero()
  if hero == null || hero.isDelayed
    capzone__heroBorderDistance = -1.0
    return
  let radius = sphere_zone__radius > 0.0 ? sphere_zone__radius : max(capzone__approximateRadius, 0.0)
  capzone__heroBorderDistance = zone_border_distance(zone_transform, box_zone != null, radius, hero.pos.xz)



[es(tag=gameClient, after=capzone_hero_border_distance_es, REQUIRE=garrisonBot)]
def garrison_bot_map_marker_es(info : UpdateStageInfoAct;
                               isAlive : bool;
                               garrison_bot__garrisonEid : EntityId;
                               garrison_bot__enemyMapRadius : float;
                               var hud_map__forceShow : bool&)
  hud_map__forceShow = false
  query(garrison_bot__garrisonEid) <| $ [es] (capzone__heroBorderDistance : float; var hud_map__fadeIcon : bool&)
    hud_map__forceShow = isAlive && capzone__heroBorderDistance >= 0.0 && capzone__heroBorderDistance < garrison_bot__enemyMapRadius
    hud_map__fadeIcon = hud_map__fadeIcon || hud_map__forceShow


[es(tag=gameClient, no_order)]
def garrison_under_attack_es(info : UpdateStageInfoAct; garrison__attackedUntil : float; var garrison__underAttack : bool&)
  garrison__underAttack = get_sync_time() < garrison__attackedUntil
