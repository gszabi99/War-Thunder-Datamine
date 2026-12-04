
require ecs
require app
require net
require hud
require DagorMath
require DagorDataBlock
require inventory
require DngHuman
require DngWeapon
require WTInput
require AnimV20
require GeomNodeTree
require %game.events
require %game.input.input_events
require %appGame.wt_events
require %appGame.infantry.es.human_weap_common
require %appGame.infantry.es.grenade_thrower_common


def find_grenade_ammo_item_id(item_container : EidList; grenade_type : string)
  var itemId = INVALID_ITEM_ID

  for itemEid in item_container
    query(itemEid) <| $ [es(REQUIRE=hand_grenade)] (item__grenadeType : string; item__id : int)
      if grenade_type == "" || grenade_type == item__grenadeType
        itemId = item__id
        return

    if itemId != INVALID_ITEM_ID
      break

  return itemId

def try_quick_throw_grenade_slot(eid : EntityId; item_container : EidList; grenade_type : string)
  let grenadeAmmoId = find_grenade_ammo_item_id(item_container, grenade_type)
  if grenadeAmmoId != INVALID_ITEM_ID
    send_net_event(eid, RequestQuickThrowGrenade(grenade_ammo_id = grenadeAmmoId))

def set_throwbit(var ct : HumanControlState&;
                 action : ShortcutEventId)
  ct |> human_control_state_set_throw_state(false, HumanControlThrowSlot.HCTS_EMPTY)
  if is_shortcut_down(action)
    ct |> human_control_state_set_throw_state(true, HumanControlThrowSlot.HCTS_EMPTY)

[es(tag=input, REQUIRE=hero)]
def human_grenade_input_action_triggered_es(evt : EventOnKeyDown;
                                            eid : EntityId;
                                            human_weap__currentGunEid : EntityId;
                                            human_weap__throwMode : bool;
                                            human_weap__grenadeThrowServerConfirmed : bool;
                                            human_net_phys : HumanActor;
                                            input__enabled : bool = true;
                                            isInVehicle : bool = false;
                                            itemContainer : EidList)
  if !input__enabled
    return
  if evt.eventId != int(ShortcutEventId.ID_HUMAN_THROW)
    return
  if isInVehicle
    return
  if !can_quick_throw_via_rethrow(human_weap__throwMode, human_weap__grenadeThrowServerConfirmed,
                                  human_net_phys.phys)
    return
  if has(human_weap__currentGunEid, "disableQuickThrow")
    using() <| $(var eventData : DataBlock)
      hud_notify_script("hint:human_hands_full:show", eventData)
    return
  try_quick_throw_grenade_slot(eid, itemContainer, "")


[es(tag=input, REQUIRE=hero)]
def human_grenade_cook_input_es(evt : EventOnKeyDown;
                                eid : EntityId;
                                human_weap__grenadeThrower : EntityId;
                                human_weap__currentGunSlot : int;
                                input__enabled : bool = true)
  if !input__enabled || evt.eventId != int(ShortcutEventId.ID_HUMAN_COOK_GRENADE)
    return
  if human_weap__currentGunSlot != int(HUWeaponSlots.EWS_GRENADE)
    return
  query(human_weap__grenadeThrower) <| $ [es] (grenade_thrower : GrenadeThrower;
                                               grenade_thrower__projectileEntity : EntityId)
    if grenade_thrower.state != GrenadeThrowState.GTS_DRAW
      return
    let atTime = get_sync_time()
    sendEvent(grenade_thrower__projectileEntity, CmdStartCookingGrenade(atTime = atTime))
    send_net_event(eid, RequestCookGrenade(atTime = atTime))


[es(tag=input, REQUIRE=hero, before=human_grenade_input_action_triggered_es)]
def human_grenade_input_es(info : UpdateStageUpdateInput;
                           var human_net_phys : HumanActor&)
  assume ct = human_net_phys.phys.producedCT
  ct |> set_throwbit(ShortcutEventId.ID_HUMAN_THROW)

[es(tag=input, before=human_common_input_action_triggered_es)]
def human_throw_back_grenade_es(evt : EventOnKeyDown;
                                input__enabled : bool = true;
                                grenade_rethrow__grenadeEid : EntityId;
                                var human_net_phys : HumanActor&)
  if input__enabled && evt.eventId == int(ShortcutEventId.ID_HUMAN_USE) && !!grenade_rethrow__grenadeEid
    human_net_phys.phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_THROW_BACK, true)

[es(tag=input)]
def human_cancel_throw_back_grenade_es(evt : EventOnKeyUp;
                                       input__enabled : bool = true;
                                       var human_net_phys : HumanActor&)
  if input__enabled && evt.eventId == int(ShortcutEventId.ID_HUMAN_USE)
    human_net_phys.phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_THROW_BACK, false)

[es(tag=input, before=human_common_input_action_triggered_es)]
def downed_human_throw_grenade_es(evt : EventOnKeyDown;
                                  isDowned : bool;
                                  input__enabled : bool = true;
                                  var human_net_phys : HumanActor&)
  if input__enabled && isDowned && evt.eventId == int(ShortcutEventId.ID_HUMAN_USE)
    human_net_phys.phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_THROW_BACK, true)

[es(tag=input)]
def downed_human_cancel_throw_grenade_es(evt : EventOnKeyUp;
                                         isDowned : bool;
                                         input__enabled : bool = true;
                                         var human_net_phys : HumanActor&)
  if input__enabled && isDowned && evt.eventId == int(ShortcutEventId.ID_HUMAN_USE)
    human_net_phys.phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_THROW_BACK, false)

[es(tag=input)]
def set_human_weap_throw_pos_local_es(info : UpdateStageUpdateInput;
                                      human_net_phys : HumanActor;
                                      animchar : AnimcharBaseComponent;
                                      human_weap__throwMode : bool;
                                      eid : EntityId;
                                      human_weap__grenadeThrower : EntityId;
                                      var human_weap__throwPosLocal : float3&)
  if human_weap__throwMode
    query(human_weap__grenadeThrower) <| $ [es] (grenade_thrower__projectileEntity : EntityId)
      query(grenade_thrower__projectileEntity) <| $ [es] (slot_attach__slotId : int;
                                                          grenade__rightHandSlotId : int = -1)
        if slot_attach__slotId != -1
          
          
          let handSlotId = is_grenade_thrower_in_hands(eid) ? grenade__rightHandSlotId : -1
          let throwSlotId = handSlotId >= 0 ? handSlotId : slot_attach__slotId
          let slotNodeWtm = animchar_getSlotNodeWtm(animchar, throwSlotId)
          if slotNodeWtm == null
            return
          let physTransform = human_net_phys.phys.currentState.location |> location_makeTM()
          let wofs = geomtree_getWtmOfs(*animchar.nodeTree)
          human_weap__throwPosLocal = inverse(physTransform) * (float3x4(*slotNodeWtm)[3] + wofs)
