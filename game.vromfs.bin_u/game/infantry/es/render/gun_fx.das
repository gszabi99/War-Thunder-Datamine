require ecs
require AnimV20
require GeomNodeTree
require DagorMath
require math
require %game.events

def get_gun_fx_tm(animchar : AnimcharBaseComponent; node_id : int; node_mult_tm : float3x4 const?; offset : float3 const?) : float3x4
  var tm : float3x4
  geomtree_getNodeWtmScalar(*animchar.nodeTree, node_id, tm)
  if offset != null
    tm[3] = tm * (*offset)
  if node_mult_tm != null
    tm = tm * (*node_mult_tm)
  return tm



[es(tag=render, on_appear)]
def gun_fx_sync_tm_on_appear(evt : Event;
                             gun_fx__ownerEid : EntityId;
                             gun_fx__nodeId : int;
                             var transform : float3x4&;
                             gun_fx__nodeMultTm : float3x4 const?;
                             gun_fx__offset : float3 const?)
  if gun_fx__nodeId < 0
    return
  query(gun_fx__ownerEid) <| $ [es] (animchar : AnimcharBaseComponent)
    var tm = get_gun_fx_tm(animchar, gun_fx__nodeId, gun_fx__nodeMultTm, gun_fx__offset)
    let spawnScale = safediv(length(transform[0]), length(tm[0])) 
    for i in 0..3
      tm[i] *= spawnScale
    transform = tm

[es(tag=render, after=slot_attach_init_tms_es)]
def gun_fx_update(info : ParallelUpdateFrameDelayed;
                  gun_fx__ownerEid : EntityId;
                  gun_fx__nodeId : int;
                  var transform : float3x4&;
                  gun_fx__nodeMultTm : float3x4 const?;
                  gun_fx__offset : float3 const?)
  query(gun_fx__ownerEid) <| $ [es] (animchar : AnimcharBaseComponent)
    transform = get_gun_fx_tm(animchar, gun_fx__nodeId, gun_fx__nodeMultTm, gun_fx__offset)

[es(tag=render, no_order, REQUIRE=gun_fx__destroyIfGunDoesNotExist)]
def gun_fx_destroy_if_gun_does_not_exist(info : ParallelUpdateFrameDelayed; eid : EntityId; gun_fx__ownerEid : EntityId)
  if !doesEntityExist(gun_fx__ownerEid)
    destroyEntity(eid)
