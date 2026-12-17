require ecs
require AppTime
require math
require math.base
require AnimV20
require GeomNodeTree
require DngHuman
require DngWeapon
require %appGame.wt_events
require %appGame.infantry.es.grenade_thrower_common


let GRENADE_LEVER_AIM_VEL = float3(5.0, 1.0, -0.4)
let GRENADE_LEVER_THROW_AIM_VEL = float3(10.0, 1.0, 0.0)
let GRENADE_LEVER_LEFT_HAND_AIM_VEL = float3(8.0, 2.0, 0.0)
let GRENADE_LEVER_LOCAL_OMEGA = float3(0.0, -14.14, 14.14)
let GRENADE_LEVER_LIFE_TIME = 10.0


[es(tag=render, on_appear, track=shell__explTime)]
def grenade_lever_hide_on_cook_es(evt : Event;
                                  grenade_lever__nodeName : string;
                                  shell__explTime : float;
                                  var animchar_render : AnimcharRendComponent)
  if shell__explTime <= 0. || animchar_render.sceneInstance == null
    return
  let leverMeshNodeId = *animchar_render.sceneInstance |> scene_instance_getNodeId(grenade_lever__nodeName)
  if leverMeshNodeId >= 0
    animchar_render.sceneInstance |> scene_instance_show_node(leverMeshNodeId, false)


def private spawn_grenade_lever(lever_template : string; lever_tm : float3x4; owner : EntityId; is_left_hand : bool; is_in_hand : bool)
  var soldierVelocity = float3()
  var aimDir = float3()
  var isCookedByHand = true
  var noLeanThrowOffset = float3()
  query(owner) <| $ [es] (human_net_phys : HumanActor;
                          human_weap__grenadeThrower : EntityId;
                          human_phys__grenadeQuickThrowOffset : float3;
                          human_phys__grenadePointThrowOffset : float3)
    noLeanThrowOffset = is_left_hand ? human_phys__grenadeQuickThrowOffset : human_phys__grenadePointThrowOffset
    soldierVelocity = human_net_phys.phys.currentState.velocity
    aimDir = normalize(human_net_phys.phys.currentState.gunDir)
    query(human_weap__grenadeThrower) <| $ [es] (grenade_thrower : GrenadeThrower)
      isCookedByHand = grenade_thrower.state != GrenadeThrowState.GTS_THROW

  let aimVel = (is_left_hand ? GRENADE_LEVER_LEFT_HAND_AIM_VEL :
                isCookedByHand ? GRENADE_LEVER_AIM_VEL : GRENADE_LEVER_THROW_AIM_VEL)
  let aimRight = normalize(cross(aimDir, float3(0., 1., 0.)))
  let aimUp = cross(aimRight, aimDir)
  let velocity = aimDir * aimVel.x + aimUp * aimVel.y + aimRight * aimVel.z
  let omega = normalize(rotate(lever_tm, GRENADE_LEVER_LOCAL_OMEGA)) * length(GRENADE_LEVER_LOCAL_OMEGA)
  var tm = lever_tm
  if is_in_hand && !isCookedByHand
    
    let leanShift = calc_grenade_throw_offset(owner, is_left_hand) - noLeanThrowOffset
    tm[3] += aimDir * leanShift.x + aimUp * leanShift.y + aimRight * leanShift.z
  createEntity(lever_template) <| $(var init : ComponentsInitializer)
    set(init, "transform", tm)
    set(init, "discarded_item_ragdoll__throwVel", velocity + soldierVelocity)
    set(init, "discarded_item_ragdoll__throwOmega", omega)
    set(init, "entity_destroyer__destroyAtTime", get_sync_time() + GRENADE_LEVER_LIFE_TIME)

[es(tag=render)]
def grenade_lever_spawn_on_cook_es(evt : EventOnGrenadeCooked;
                                   eid : EntityId;
                                   grenade_lever__templateName : string;
                                   grenade_lever__nodeName : string;
                                   shell__owner : EntityId;
                                   animchar : AnimcharBaseComponent)
  let leverNodeId = geomtree_findNodeIndex(*animchar.nodeTree, grenade_lever__nodeName)
  if empty(grenade_lever__templateName)
    return
  var leverTm = IDENT_TM
  geomtree_getNodeWtmScalar(*animchar.nodeTree, max(leverNodeId, 0), leverTm)
  let isLeftHand = !is_grenade_thrower_in_hands(shell__owner)
  spawn_grenade_lever(grenade_lever__templateName, leverTm, shell__owner, isLeftHand, !has(eid, "proj__physObj"))
