require ecs
require AppTime
require math
require math.base
require AnimV20
require GeomNodeTree
require DngHuman
require DngWeapon
require %game.events


let GRENADE_LEVER_AIM_VEL = float3(5.0, 1.0, -0.4)
let GRENADE_LEVER_THROW_AIM_VEL = float3(10.0, 1.0, 0.0)
let GRENADE_LEVER_LEFT_HAND_AIM_VEL = float3(8.0, 2.0, 0.0)
let GRENADE_LEVER_LOCAL_OMEGA = float3(0.0, -14.14, 14.14)
let GRENADE_LEVER_LIFE_TIME = 10.0


[es(tag=render, before=grenade_start_cooking_es)]
def grenade_lever_hide_on_cook_es(evt : CmdStartCookingGrenade;
                                  grenade_lever__nodeName : string;
                                  shell__explTime : float;
                                  var animchar_render : AnimcharRendComponent)
  if shell__explTime > 0. || animchar_render.sceneInstance == null
    return
  let leverMeshNodeId = *animchar_render.sceneInstance |> scene_instance_getNodeId(grenade_lever__nodeName)
  if leverMeshNodeId >= 0
    animchar_render.sceneInstance |> scene_instance_show_node(leverMeshNodeId, false)


[es(tag=render, before=grenade_start_cooking_es)]
def grenade_lever_spawn_on_cook_es(evt : CmdStartCookingGrenade;
                                   grenade_lever__templateName : string;
                                   grenade_lever__nodeName : string;
                                   shell__owner : EntityId;
                                   shell__explTime : float;
                                   slot_attach__slotId : int;
                                   gun_attach__altSlotId : int;
                                   animchar : AnimcharBaseComponent)
  if shell__explTime > 0. || empty(grenade_lever__templateName)
    return

  let leverNodeId = geomtree_findNodeIndex(*animchar.nodeTree, grenade_lever__nodeName)
  if leverNodeId < 0
    return

  var grenadeTm = IDENT_TM
  geomtree_getNodeWtmScalar(*animchar.nodeTree, leverNodeId, grenadeTm)
  var soldierVelocity = float3()
  var aimDir = float3()
  var isCookedByHand = true
  query(shell__owner) <| $ [es] (human_net_phys : HumanActor; human_weap__grenadeThrower : EntityId)
    soldierVelocity = human_net_phys.phys.currentState.velocity
    aimDir = normalize(human_net_phys.phys.currentState.gunDir)
    query(human_weap__grenadeThrower) <| $ [es] (grenade_thrower : GrenadeThrower)
      isCookedByHand = grenade_thrower.state != GrenadeThrowState.GTS_THROW

  let isLeftHand = gun_attach__altSlotId >= 0 && slot_attach__slotId == gun_attach__altSlotId
  let aimVel = (isLeftHand ? GRENADE_LEVER_LEFT_HAND_AIM_VEL :
                isCookedByHand ? GRENADE_LEVER_AIM_VEL : GRENADE_LEVER_THROW_AIM_VEL)

  let aimRight = normalize(cross(aimDir, float3(0., 1., 0.)))
  let aimUp = cross(aimRight, aimDir)
  let velocity = aimDir * aimVel.x + aimUp * aimVel.y + aimRight * aimVel.z
  let omega = normalize(rotate(grenadeTm, GRENADE_LEVER_LOCAL_OMEGA)) * length(GRENADE_LEVER_LOCAL_OMEGA)
  createEntity(grenade_lever__templateName) <| $(var init : ComponentsInitializer)
    set(init, "transform", grenadeTm)
    set(init, "discarded_item_ragdoll__throwVel", velocity + soldierVelocity)
    set(init, "discarded_item_ragdoll__throwOmega", omega)
    set(init, "entity_destroyer__destroyAtTime", get_sync_time() + GRENADE_LEVER_LIFE_TIME)
