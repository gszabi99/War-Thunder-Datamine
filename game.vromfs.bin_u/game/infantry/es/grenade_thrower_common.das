module grenade_thrower_common shared
require ecs
require %game.events
require net
require HumanPhys
require WeapHelpers
require DngHuman
require DagorMath

def anim_attach(var slot_attach__slotId : int&;
                eid : EntityId;
                slot_id : int;
                attach_eid : EntityId)
  query(attach_eid) <| $ [es] (var animchar_attach__attachedTo : EntityId&)
    animchar_attach__attachedTo = eid
  slot_attach__slotId = slot_id


def anim_detach(var slot_attach__slotId : int&;
                attach_eid : EntityId)
  query(attach_eid) <| $ [es] (var animchar_attach__attachedTo : EntityId&)
    animchar_attach__attachedTo = INVALID_ENTITY_ID
  slot_attach__slotId = -1


def is_grenade_thrower_in_hands(owner_eid : EntityId)
  return (get_int(owner_eid, "human_weap__currentGunSlot") ?? -1) == int(HUWeaponSlots.EWS_GRENADE)


def lean_lerp(no_lean, left, right : float; lean_k : float)
  return lean_k < 0.0 ? lerp(no_lean, left, -lean_k) : lerp(no_lean, right, lean_k)

def lean_lerp(no_lean, left, right : float3; lean_k : float)
  return lean_k < 0.0 ? lerp(no_lean, left, float3(-lean_k)) : lerp(no_lean, right, float3(lean_k))

def calc_grenade_throw_offset(human_eid : EntityId; is_quick_throw : bool)
  var offset = float3()
  query(human_eid) <| $ [es] (human_net_phys : HumanActor;
                              human_phys__grenadeQuickThrowOffset : float3;
                              human_phys__grenadeQuickThrowOffsetLeanLeft : float3;
                              human_phys__grenadeQuickThrowOffsetLeanRight : float3;
                              human_phys__grenadePointThrowOffset : float3;
                              human_phys__grenadePointThrowOffsetLeanLeft : float3;
                              human_phys__grenadePointThrowOffsetLeanRight : float3)
    let leanK = safediv(human_net_phys.phys.currentState.leanPosition, human_net_phys.phys.leanDegrees)
    offset = (is_quick_throw
      ? lean_lerp(human_phys__grenadeQuickThrowOffset, human_phys__grenadeQuickThrowOffsetLeanLeft, human_phys__grenadeQuickThrowOffsetLeanRight, leanK)
      : lean_lerp(human_phys__grenadePointThrowOffset, human_phys__grenadePointThrowOffsetLeanLeft, human_phys__grenadePointThrowOffsetLeanRight, leanK))
  return offset

def attach_projectile(owner_eid : EntityId;
                      gun_eid : EntityId;
                      projectile_entity : EntityId;
                      attach : bool;
                      have_ammo : bool)
  var result = false
  query(projectile_entity) <| $ [es] (gun_attach__mainSlotId : int;
                                      gun_attach__altSlotId : int = -1;
                                      gun_attach__holsterSlotsIds : IntList const?;
                                      var slot_attach__slotId : int&;
                                      var gun__visible : bool&)
    if attach
      let useAltSlot = gun_attach__altSlotId >= 0 && !is_grenade_thrower_in_hands(owner_eid)
      anim_attach(slot_attach__slotId, owner_eid, useAltSlot ? gun_attach__altSlotId : gun_attach__mainSlotId, projectile_entity)
    elif have_ammo && gun_attach__holsterSlotsIds != null && (*gun_attach__holsterSlotsIds)[int(HUWeaponSlots.EWS_GRENADE)] >= 0
      anim_attach(slot_attach__slotId, owner_eid, (*gun_attach__holsterSlotsIds)[int(HUWeaponSlots.EWS_GRENADE)], projectile_entity)
    else
      anim_detach(slot_attach__slotId, projectile_entity)

    gun__visible = attach && get_bool(owner_eid, "human_weap__throwMode") ?? false
    if attach && gun_eid != INVALID_ENTITY_ID
      set(gun_eid, "human_gun_attached", true)
    result = true
  return result

def grenade_thrower_select_current_grenade(human_eid : EntityId;
                                           grenade_thrower_eid : EntityId)
  var result = false
  query(human_eid) <| $ [es] (itemContainer : EidList)
    query(grenade_thrower_eid) <| $ [es(REQUIRE=grenade_thrower)] (gun__ammoHolderIds : IntList&;
                                                                   gun__shell_prop_ids : PropsIdList&;
                                                                   grenade_thrower__currentGrenadeTypeIndex : int)
      result = grenade_thrower_select_grenade(human_eid, itemContainer, gun__ammoHolderIds, gun__shell_prop_ids, grenade_thrower__currentGrenadeTypeIndex)
  return result

def grenade_thrower_select_next_grenade(human_eid : EntityId;
                                        grenade_thrower_eid : EntityId)
  var result = false
  query(human_eid) <| $ [es] (itemContainer : EidList)
    query(grenade_thrower_eid) <| $ [es(REQUIRE=grenade_thrower)] (gun__ammoHolderIds : IntList&;
                                                                   gun__shell_prop_ids : PropsIdList&;
                                                                   grenade_thrower__grenadeTypesCount : int;
                                                                   grenade_thrower__currentGrenadeTypeIndex : int)
      if grenade_thrower__grenadeTypesCount <= 0
        return
      let grenadeIndexToSelect = (grenade_thrower__currentGrenadeTypeIndex + 1) % grenade_thrower__grenadeTypesCount
      result = grenade_thrower_select_grenade(human_eid, itemContainer, gun__ammoHolderIds, gun__shell_prop_ids, grenadeIndexToSelect)
  return result

def grenade_thrower_select_grenade(human_eid : EntityId;
                                   itemContainer : EidList;
                                   gun__ammoHolderIds : IntList;
                                   gun__shell_prop_ids : PropsIdList;
                                   grenade_index_to_select : int)
  var result = false
  gather_ammo_for_gun(gun__ammoHolderIds, gun__shell_prop_ids, itemContainer) <| $(ammoItems)
    let ammoItemsCount = length(ammoItems)
    if ammoItemsCount <= 0
      return
    let wishItemId = ammoItems[grenade_index_to_select % ammoItemsCount]
    send_net_event(human_eid, HumanRequestSetWishAmmoItemType(slot_id = int(HUWeaponSlots.EWS_GRENADE), item_id = wishItemId))
    result = true
  return result
