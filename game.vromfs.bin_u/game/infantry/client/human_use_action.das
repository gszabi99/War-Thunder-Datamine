require ecs
require ecs.common
require app
require %appGame.infantry.es.human_use_action_common
require %appGame.infantry.es.action_common
require %appGame.infantry.es.door_operations_common
require %appGame.infantry.es.inventory_common
require %appGame.infantry.es.team_common
require %appGame.infantry.es.vehicle.vehicle_seats_common
require net
require Unit
require HumanPhys
require DngHuman
require inventory
require DagorDataBlock
require hud
require %game.events


def get_vehicle_enter_seat(hero_eid : EntityId; aim_tm : float3x4; seat_check_offset : float; seat_sphere_radius : float; vehicle_eid : EntityId) : EntityId
  var seatEid = INVALID_ENTITY_ID
  let playerEid = get_Eid(hero_eid, "possessedByPlr") ?? INVALID_ENTITY_ID
  query(vehicle_eid) <| $ [es] (unit__ref : UnitRef;
                                transform aka vehicle_transform : float3x4;
                                vehicle_seats__seatEids : EidList)
    let tree = get_entity_visual_node_tree(unit__ref)
    if tree == null
      return
    if get_entity_coll_res(unit__ref, null) == null
      return
    assume collres = *get_entity_coll_res(unit__ref, null)
    seatEid = find_nearest_free_seat(playerEid, aim_tm[3], aim_tm[0], seat_check_offset, seat_sphere_radius, *tree, collres, vehicle_transform, vehicle_seats__seatEids)
  return seatEid


[es(tag=( render, gameClient) , REQUIRE=watchedByPlr)]
def human_use_action_es(info : ParallelUpdateFrameDelayed;
                        eid aka human_eid : EntityId;
                        transform aka human_transform : float3x4;
                        human_net_phys : HumanActor const?;
                        human__aimTm : float3x4;
                        human_weap__gunEids : EidList;
                        human_use_object__lookAtObject : EntityId;
                        human_inventory__selectedItem : EntityId;
                        human_use_object__selectedObject : EntityId;
                        human_breath__isUnderWater = false;
                        isAlive = true;
                        isInVehicle = false;
                        human_use_object__vehicleSeatCheckOffset = 0.5f;
                        human_use_object__vehicleSeatSphereRadius = 0.3f;
                        var useActionAvailable : int&;
                        var human_use_object__vehicleSeatEid : EntityId&;
                        var useActionEid : EntityId&;
                        var lookAtEid : EntityId&;
                        var pickupItemName : das_string&;
                        var pickupItemEid : EntityId&;
                        human__canPlantCarryingBomb : bool = false)
  useActionAvailable = int(HumanAction.ACTION_NONE)
  human_use_object__vehicleSeatEid = INVALID_ENTITY_ID
  lookAtEid = INVALID_ENTITY_ID
  if human_net_phys == null || !isAlive
    pickupItemName := ""
    pickupItemEid = INVALID_ENTITY_ID
    useActionEid = INVALID_ENTITY_ID
    lookAtEid = INVALID_ENTITY_ID
    return
  if human_inventory__selectedItem == INVALID_ENTITY_ID
    pickupItemEid = INVALID_ENTITY_ID
    useActionEid = INVALID_ENTITY_ID
    pickupItemName := ""
  let selectedItemEid = human_inventory__selectedItem
  let selectedObjectEid = human_use_object__selectedObject
  if selectedObjectEid != INVALID_ENTITY_ID && doesEntityExist(selectedObjectEid)
    let doorState = get_int(selectedObjectEid, "door_operations__state")
    if doorState != null
      query(selectedObjectEid) <| $[es] (transform aka door_transform : float3x4;
                                         initialTransform aka door_initialTransform : float3x4;
                                         isDoor : bool = true;
                                         door__isLocked : bool = false;
                                         door__isLocking : bool = false)
        if !door__isLocking && !door__isLocked
          let stateAfterAction = get_door_main_action(*doorState, door_transform, door_initialTransform, human_transform[3])
          if isDoor
            useActionAvailable = stateAfterAction == int(DoorState.OPENED) ? int(HumanAction.ACTION_OPEN_DOOR) : int(HumanAction.ACTION_CLOSE_DOOR)
          else
            useActionAvailable = stateAfterAction == int(DoorState.OPENED) ? int(HumanAction.ACTION_OPEN_WINDOW) : int(HumanAction.ACTION_CLOSE_WINDOW)
    elif get_bool(selectedObjectEid, "isDowned") ?? false
      if !human_breath__isUnderWater
        useActionAvailable = int(HumanAction.ACTION_REVIVE_TEAMMATE)
    else
      let attachedGunEid = get_Eid(selectedObjectEid, "human_attached_gun__attachedGunEid") ?? INVALID_ENTITY_ID
      if attachedGunEid != INVALID_ENTITY_ID
        pass
      elif has(selectedObjectEid, "vehicle_seats__seats") && get_bool(selectedObjectEid, "isAlive") ?? false
        useActionAvailable = isInVehicle ? int(HumanAction.ACTION_NONE) : int(HumanAction.ACTION_USE)
        if !isInVehicle
          human_use_object__vehicleSeatEid = get_vehicle_enter_seat(human_eid, human__aimTm, human_use_object__vehicleSeatCheckOffset, human_use_object__vehicleSeatSphereRadius, selectedObjectEid)
      elif has(selectedObjectEid, "lootable") && !has(selectedObjectEid, "lootableGunOnly") && !(get_bool(selectedObjectEid, "isAlive") ?? true)
        useActionAvailable = int(HumanAction.ACTION_LOOT_BODY)
      elif has(selectedObjectEid, "squad_member__squad") && has(selectedObjectEid, "human")
        useActionAvailable = int(HumanAction.ACTION_REQUEST_AMMO)
      elif has(selectedObjectEid, "human_gun_attached")
        useActionAvailable = int(HumanAction.ACTION_USE)
      elif has(selectedObjectEid, "buildByPlayer")
        useActionAvailable = int(HumanAction.ACTION_NONE)
      elif has(selectedObjectEid, "plantSite") || has(selectedObjectEid, "supplyLaptop")
        useActionAvailable = int(HumanAction.ACTION_NONE)
      else
        useActionAvailable = int(HumanAction.ACTION_USE)
    useActionEid = selectedObjectEid
  elif selectedItemEid != INVALID_ENTITY_ID
    var tryPickUp = false
    query(selectedItemEid) <| $ [es] (item__weapTemplate : string = ""; item__pickupOnlyAmmo : Tag const?)
      if item__pickupOnlyAmmo != null
        useActionAvailable = int(HumanAction.ACTION_PICK_UP_WEAPON_AMMO)
        return
      if item__weapTemplate != ""
        query(selectedItemEid) <| $ [es] (item__weapSlots : Array)
          tryPickUp = false
          var haveEmptySlot = false
          for slot in item__weapSlots
            let slotName = get_string(slot, "")
            let slotIdx = HUWeaponSlots(slotName)
            if human_weap__gunEids[int(slotIdx)] != INVALID_ENTITY_ID
              continue
            haveEmptySlot = true
            break
          if !haveEmptySlot
            useActionAvailable = int(HumanAction.ACTION_SWITCH_WEAPONS)
          else
            tryPickUp = true
      else
        tryPickUp = true

    if tryPickUp
      let volume = get_float(selectedItemEid, "item__volume") ?? 0f
      if volume == 0f || can_pickup_item_by_volume(selectedItemEid, eid)
        useActionAvailable = int(HumanAction.ACTION_PICK_UP)
      elif !can_pickup_item_by_uniqueness(eid, selectedItemEid)
        useActionAvailable = int(HumanAction.ACTION_DENIED_ALREADY_EQUIPIED)
      else
        useActionAvailable = int(HumanAction.ACTION_DENIED_TOO_MUCH_WEIGHT)
    query(selectedItemEid) <| $ [es] (item__name : string)
      pickupItemName := item__name
    pickupItemEid = selectedItemEid
  elif has(selectedItemEid, "stationary_gun")
    useActionAvailable = int(HumanAction.ACTION_USE)
  elif check_action_precondition(eid, "recover")
    useActionAvailable = int(HumanAction.ACTION_RECOVER)
  elif check_action_precondition(eid, "melee")
    useActionAvailable = int(HumanAction.ACTION_MELEE)
  elif human__canPlantCarryingBomb
    useActionAvailable = int(HumanAction.ACTION_PLANT_BOMB)
  if human_use_object__lookAtObject != INVALID_ENTITY_ID && doesEntityExist(human_use_object__lookAtObject)
    lookAtEid = human_use_object__lookAtObject

[es(tag=( render, gameClient), on_appear, track=(useActionAvailable, human_use_object__vehicleSeatEid), REQUIRE=watchedByPlr, REQUIRE_NOT=isReplayObserved)]
def human_use_action_hud_es(evt : Event;
                            useActionAvailable : int;
                            human_use_object__vehicleSeatEid : EntityId)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:human_use_action:hide", eventData)
    hud_notify_script("hint:human_enter_driver_seat:hide", eventData)
    hud_notify_script("hint:human_enter_passenger_seat:hide", eventData)
    if human_use_object__vehicleSeatEid != INVALID_ENTITY_ID
      var isDriver = false
      query(human_use_object__vehicleSeatEid) <| $ [es] (seat__isDriver : bool)
        isDriver = seat__isDriver
      if isDriver
        hud_notify_script("hint:human_enter_driver_seat:show", eventData)
      else
        hud_notify_script("hint:human_enter_passenger_seat:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_USE)
      hud_notify_script("hint:human_use_action:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_PICK_UP)
      hud_notify_script("hint:human_use_pick_up:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_PICK_UP_WEAPON_AMMO)
      hud_notify_script("hint:human_use_pick_up_weapon_ammo:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_SWITCH_WEAPONS)
      hud_notify_script("hint:human_use_switch_weapons:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_OPEN_DOOR)
      hud_notify_script("hint:human_use_open_door:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_CLOSE_DOOR)
      hud_notify_script("hint:human_use_close_door:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_OPEN_WINDOW)
      hud_notify_script("hint:human_use_open_window:show", eventData)
    elif useActionAvailable == int(HumanAction.ACTION_CLOSE_WINDOW)
      hud_notify_script("hint:human_use_close_window:show", eventData)

[es(tag=(render, gameClient), on_disappear, REQUIRE=(watchedByPlr, useActionAvailable, human_use_object__vehicleSeatEid), REQUIRE_NOT=isReplayObserved)]
def human_use_action_hud_hide_es(evt : Event)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:human_use_action:hide", eventData)
    hud_notify_script("hint:human_enter_driver_seat:hide", eventData)
    hud_notify_script("hint:human_enter_passenger_seat:hide", eventData)

[es(tag=gameClient, on_appear, REQUIRE=hero, REQUIRE_NOT=isReplayObserved, track=human_use_object__selectedBuilding, before=ui_useful_box_ammo_count_changed_es)]
def ui_useful_box_hint_es(evt : Event;
                          human_use_object__selectedBuilding : EntityId;
                          team aka hero_team : int)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:resupply/useful_box:hide", eventData)
    query(human_use_object__selectedBuilding) <| $ [es] (team aka box_team : int;
                                                         useful_box__useCount : int;
                                                         useful_box__anyTeam : Tag const?;
                                                         armorBox : Tag const?;
                                                         humanAmmoBox : Tag const?;
                                                         explosiveBox : Tag const?;
                                                         paid_box__price : int = -1)
      if (useful_box__anyTeam == null && !is_teams_friendly(hero_team, box_team))
        return
      if useful_box__useCount <= 0
        hud_notify_script("hint:resupply/useful_box_empty:show", eventData)
      else
        if paid_box__price > 0
          set(eventData, "price", paid_box__price)
        if explosiveBox != null
          hud_notify_script("hint:resupply/explosive_box_refill:show", eventData)
        elif armorBox != null
          hud_notify_script("hint:resupply/armor_box_refill:show", eventData)
        elif humanAmmoBox != null
          hud_notify_script("hint:resupply/ammo_box_refill:show", eventData)
        else
          hud_notify_script("hint:resupply/medkit_box_refill:show", eventData)

[es(tag=gameClient, on_disappear, REQUIRE=(hero, human_use_object__selectedBuilding, team), REQUIRE_NOT=isReplayObserved)]
def ui_useful_box_hint_hide_es(evt : Event)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:resupply/useful_box:hide", eventData)


[es(tag=gameClient, on_appear, track=useful_box__useCount)]
def ui_useful_box_ammo_count_changed_es(evt : Event;
                                        eid aka box_eid : EntityId;
                                        useful_box__useCount : int)
  query() <| $ [es(REQUIRE=watchedByPlr, REQUIRE_NOT=isReplayObserved)] (human_use_object__selectedBuilding : EntityId)
    if useful_box__useCount <= 0 && human_use_object__selectedBuilding == box_eid
      using() <| $(var eventData : DataBlock)
        hud_notify_script("hint:resupply/useful_box:hide", eventData)
        hud_notify_script("hint:resupply/useful_box_empty:show", eventData)

[es(tag=gameClient, REQUIRE=hero, on_appear, REQUIRE_NOT=isReplayObserved, track=(bipod__placeable, bipod__enabled))]
def ui_place_bipod_tip_es(evt : Event;
                          bipod__placeable : bool;
                          bipod__enabled : bool)
  using() <| $(var eventData : DataBlock)
    if bipod__placeable && !bipod__enabled
      hud_notify_script("hint:human_place_bipod:show", eventData)
    else
      hud_notify_script("hint:human_place_bipod:hide", eventData)

[es(tag=gameClient, REQUIRE=(hero, bipod__placeable, bipod__enabled), REQUIRE_NOT=isReplayObserved, on_disappear)]
def ui_displace_bipod_tip_es(evt : Event)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:human_place_bipod:hide", eventData)

[es(tag=gameClient, REQUIRE=watchedByPlr, REQUIRE_NOT=isReplayObserved, on_appear, track=(burning__isBurning, burning__isPuttingOut))]
def human_burning_tip_show_es(evt : Event;
                              burning__isBurning : bool;
                              burning__isPuttingOut : bool)
  using() <| $(var eventData : DataBlock)
    if burning__isBurning && !burning__isPuttingOut
      hud_notify_script("hint:burning_tip:show", eventData)
    else
      hud_notify_script("hint:burning_tip:hide", eventData)

[es(tag=gameClient, on_disappear, REQUIRE=(watchedByPlr, burning__isBurning, burning__isPuttingOut), REQUIRE_NOT=isReplayObserved)]
def human_burning_tip_hide_es(evt : Event)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:burning_tip:hide", eventData)

[es(tag=gameClient, REQUIRE=watchedByPlr, REQUIRE_NOT=isReplayObserved, on_appear, track=(grenade_rethrow__grenadeEid))]
def grenade_rethrow_tip_show_es(evt : Event;
                                eid : EntityId;
                                grenade_rethrow__grenadeEid : EntityId)
  using() <| $(var eventData : DataBlock)
    if !!grenade_rethrow__grenadeEid
      query(grenade_rethrow__grenadeEid) <| $ [es] (shell__owner : EntityId)
        if eid != shell__owner
          hud_notify_script("hint:human_throw_back:show", eventData)
    else
      hud_notify_script("hint:human_throw_back:hide", eventData)

[es(tag=gameClient, on_disappear, REQUIRE=(watchedByPlr, grenade_rethrow__grenadeEid), REQUIRE_NOT=isReplayObserved)]
def grenade_rethrow_tip_hide_es(evt : Event)
  using() <| $(var eventData : DataBlock)
    hud_notify_script("hint:human_throw_back:hide", eventData)

def notify_take_driver_seat_tip(can_take_driver_seat : bool)
  using() <| $(var eventData : DataBlock)
    if can_take_driver_seat
      hud_notify_script("hint:human_take_driver_seat:show", eventData)
    else
      hud_notify_script("hint:human_take_driver_seat:hide", eventData)


[es(tag=gameClient, REQUIRE=hero, REQUIRE_NOT=isReplayObserved, on_appear, track=(human_vehicle__occupiedSeatEid, isAlive))]
def human_take_driver_seat_tip_show_es(evt : Event;
                                       isAlive aka human_isAlive : bool;
                                       human_vehicle__occupiedSeatEid : EntityId;
                                       human_anim__vehicleSelected : EntityId)
  var canTakeDriverSeat = false
  if human_isAlive && !!human_vehicle__occupiedSeatEid && !!human_anim__vehicleSelected
    var isDriverSeatOccupied = false
    query(human_vehicle__occupiedSeatEid) <| $ [es] (seat__isDriver : bool)
      isDriverSeatOccupied = seat__isDriver
    if !isDriverSeatOccupied
      query(human_anim__vehicleSelected) <| $ [es] (vehicle__controlledByDriver : EntityId;
                                                    isAlive aka vehicle_isAlive : bool = true)
        canTakeDriverSeat = vehicle_isAlive && !vehicle__controlledByDriver
  notify_take_driver_seat_tip(canTakeDriverSeat)


[es(tag=gameClient, on_disappear, REQUIRE=(hero, isAlive, human_vehicle__occupiedSeatEid, human_anim__vehicleSelected), REQUIRE_NOT=isReplayObserved)]
def human_take_driver_seat_tip_hide_es(evt : Event)
  notify_take_driver_seat_tip(false)


[es(tag=gameClient, REQUIRE=(vehicle__controlledByDriver, heroVehicle), on_appear, track=(vehicle__controlledByDriver, isAlive))]
def vehicle_driver_seat_show_tip_es(evt : Event;
                                    vehicle__controlledByDriver : EntityId;
                                    vehicle_seats__seatEids : EidList;
                                    isAlive aka vehicle_isAlive : bool = true)
  if !vehicle_isAlive || !!vehicle__controlledByDriver
    notify_take_driver_seat_tip(false)
    return
  for seatEid in vehicle_seats__seatEids
    var ownerEid = INVALID_ENTITY_ID
    query(seatEid) <| $ [es] (seat__ownerEid : EntityId)
      ownerEid = seat__ownerEid
    var notified = false
    query(ownerEid) <| $ [es(REQUIRE=hero, REQUIRE_NOT=isReplayObserved)] (isAlive aka human_isAlive : bool)
      notify_take_driver_seat_tip(human_isAlive)
      notified = true
    if notified
      return


def notify_leave_vehicle_tip(can_leave_vehicle : bool)
  using() <| $(var eventData : DataBlock)
    if can_leave_vehicle
      hud_notify_script("hint:human_leave_vehicle:show", eventData)
    else
      hud_notify_script("hint:human_leave_vehicle:hide", eventData)


[es(tag=gameClient, REQUIRE=(heroVehicle, vehicle_seats__seatEids), on_appear, track=isAlive)]
def vehicle_leave_vehicle_tip_show_es(evt : Event;
                                      isAlive aka vehicle_isAlive : bool = true)
  if is_spectating() || is_playing_replay()
    return
  notify_leave_vehicle_tip(vehicle_isAlive)


[es(tag=gameClient, REQUIRE=(heroVehicle, vehicle_seats__seatEids), on_disappear)]
def vehicle_leave_vehicle_tip_hide_es(evt : Event)
  if is_spectating() || is_playing_replay()
    return
  notify_leave_vehicle_tip(false)
