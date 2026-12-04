require ecs
require ecs.common
require ecs.safe
require app
require net
require math.base
require DngHuman
require DagorSystem
require AnimV20
require GeomNodeTree
require %game.events
require %appGame.infantry.es.human_weap_common

require %appGame.wt_events

def attach_additional_mod(owner : EntityId;
                          gun_slot : int;
                          mod_tag : string;
                          mod_slot_name : string;
                          mod_template : string;
                          human_weap__gunEids : EidList;
                          var gun_mods__slots : Object)
  if empty(mod_tag) || empty(mod_slot_name) || empty(mod_template) || gun_slot < 0 || length(human_weap__gunEids) <= gun_slot
    return

  var slot = gun_mods__slots[mod_slot_name] |> getRW_ecs_object()
  if slot == null
    return
  *slot |> set(mod_tag, mod_template)

  var nullCustomProps : Object? = null
  human_weap_attach_item_to_gun(owner, gun_slot, mod_tag, mod_slot_name, true, nullCustomProps)


































def human_weap_mod_activate(eid : EntityId;
                            isDowned : bool;
                            human_weap__gunEids : EidList;
                            human_weap__gunMods : Array;
                            human_weap__reloadFinishTime : float;
                            slot_id : int;
                            activate : bool;
                            var human_weap__weapModActivateStartTime : float&;
                            var human_weap__weapModActivateFinishTime : float&;
                            var bipod__enabled : bool?)
  verify(is_server())

  if slot_id < 0 || slot_id >= length(human_weap__gunMods) || isDowned
    return

  let curTime = get_sync_time()

  if !human_weap_can_reload(eid, human_weap__gunEids[slot_id]) || (human_weap__reloadFinishTime > curTime)
    sendEventImmediate(eid, EventOnSelectWeap(curr_gun_slot_id = slot_id))
    sendEventImmediate(eid, CmdInterruptReloadImmediately())

  let gunModEids = get_ecs_EidList(human_weap__gunMods[slot_id])
  for gunMod in *gunModEids
    query(gunMod) <| $ [es] (var weapon_mod__wantActiveState : bool&;
                             weapon_mod__activateTime : float;
                             weapon_mod__deactivateTime : float;
                             gun__ammo : int;
                             gun__totalAmmo : int;
                             ramrodGun : Tag const?)
      if weapon_mod__wantActiveState == activate || (
        ramrodGun != null && gun__ammo == 0 && gun__totalAmmo == 0)
        return
      weapon_mod__wantActiveState = activate
      if activate && bipod__enabled != null
        *bipod__enabled = false
      if human_weap__weapModActivateFinishTime > 0.
        human_weap__weapModActivateStartTime = human_weap__weapModActivateFinishTime - curTime
      else
        human_weap__weapModActivateStartTime = curTime
      human_weap__weapModActivateFinishTime = human_weap__weapModActivateStartTime + (activate ? weapon_mod__activateTime : weapon_mod__deactivateTime)


[es(tag=gameClient, on_appear, track=(human_net_phys__isAiming, human_weap__currentGunModEids), REQUIRE=(human_weap, watchedByPlr))]
def scope_activate_on_aim_es(evt : Event;
                             human_net_phys__isAiming : bool;
                             human_weap__currentGunModEids : EidList;
                             human_weap__gunMods : Array)
  for slotMods in human_weap__gunMods
    let gunModEids = get_ecs_EidList(slotMods)
    if gunModEids != null
      for gunMod in *gunModEids
        query(gunMod) <| $ [es(REQUIRE=gunScope)] (var weapon_mod__active : bool&)
          if weapon_mod__active
            weapon_mod__active = false
  for gunMod in human_weap__currentGunModEids
    query(gunMod) <| $ [es(REQUIRE=gunScope)] (var weapon_mod__active : bool&)
      if weapon_mod__active != human_net_phys__isAiming
        weapon_mod__active = human_net_phys__isAiming


[es]
def human_weap_mod_toggle_es(evt : CmdWeapModToggle; eid : EntityId; human_weap__gunMods : Array)
  if evt.slotId < 0 || evt.slotId >= length(human_weap__gunMods)
    return

  let gunModEids = get_ecs_EidList(human_weap__gunMods[evt.slotId])
  for gunMod in *gunModEids
    query(gunMod) <| $ [es] (weapon_mod__wantActiveState : bool)
      sendEvent(eid, CmdWeapModActivate(slotId = evt.slotId, activate = !weapon_mod__wantActiveState))


[es(tag=server, REQUIRE=human_weap__currentGunEid, track=human_weap__currentGunEid)]
def human_weap_mod_toggle_cancel_es(evt : Event;
                                    human_weap__gunMods : Array;
                                    human_weap__currentGunEid : EntityId;
                                    var human_weap__weapModActivateStartTime : float&;
                                    var human_weap__weapModActivateFinishTime : float&)
  human_weap__weapModActivateStartTime = -1.0
  human_weap__weapModActivateFinishTime = -1.0
  for slotMods in human_weap__gunMods
    let gunModEids = slotMods as EidList
    if gunModEids != null
      for gunMod in *gunModEids
        query(gunMod) <| $ [es] (var weapon_mod__active : bool&;
                                 var weapon_mod__wantActiveState : bool&;
                                 animchar_attach__attachedTo : EntityId)
          if animchar_attach__attachedTo == human_weap__currentGunEid
            if weapon_mod__active != weapon_mod__wantActiveState
              weapon_mod__active = weapon_mod__wantActiveState
          elif weapon_mod__active || weapon_mod__wantActiveState
            weapon_mod__active = false
            weapon_mod__wantActiveState = false


[es(tag=server)]
def human_weap_mod_activate_server_es(evt : CmdWeapModActivate;
                                      eid : EntityId;
                                      isDowned : bool;
                                      human_weap__gunEids : EidList;
                                      human_weap__gunMods : Array;
                                      human_weap__reloadFinishTime : float;
                                      var human_weap__weapModActivateStartTime : float&;
                                      var human_weap__weapModActivateFinishTime : float&;
                                      var bipod__enabled : bool?)
  human_weap_mod_activate(eid, isDowned, human_weap__gunEids, human_weap__gunMods,
                          human_weap__reloadFinishTime,
                          evt.slotId, evt.activate,
                          human_weap__weapModActivateStartTime,
                          human_weap__weapModActivateFinishTime,
                          bipod__enabled)


[es(tag=netClient)]
def human_weap_mod_activate_client_es(evt : CmdWeapModActivate; eid : EntityId)
  send_net_event(eid, HumanRequestModActivate(slotId = evt.slotId, activate = evt.activate))


[es(tag=server)]
def human_weap_mod_activate_req_es(evt : HumanRequestModActivate;
                                   eid : EntityId;
                                   isDowned : bool;
                                   human_weap__gunEids : EidList;
                                   human_weap__gunMods : Array;
                                   human_weap__reloadFinishTime : float;
                                   var human_weap__weapModActivateStartTime : float&;
                                   var human_weap__weapModActivateFinishTime : float&;
                                   var bipod__enabled : bool?)
  human_weap_mod_activate(eid, isDowned, human_weap__gunEids, human_weap__gunMods,
                          human_weap__reloadFinishTime,
                          evt.slotId, evt.activate,
                          human_weap__weapModActivateStartTime,
                          human_weap__weapModActivateFinishTime,
                          bipod__enabled)


[es(REQUIRE=watchedByPlr, after=after_net_phys_sync, REQUIRE_NOT=deadEntity)]
def human_optics_camera_es(info : ParallelUpdateFrameDelayed;
                           human_net_phys : HumanActor;
                           human_weap__currentGunEid : EntityId;
                           human_weap__currentScope : EntityId;
                           var camera__magnification : float&;
                           var human_weap__opticsAttached : bool&)
  var gunScopeEid = human_weap__currentScope
  let isIntegratedScope = get_bool(human_weap__currentGunEid, "gun__integratedScope") ?? false

  if isIntegratedScope && !gunScopeEid
    gunScopeEid = human_weap__currentGunEid

  if !human_weap__currentGunEid
    camera__magnification = 1.0
    return

  let interpK = get_phys_interpk_clamped(human_net_phys.phys, info.curTime)
  let aimPosition = lerp(human_net_phys.phys.previousState.aimPosition, human_net_phys.phys.currentState.aimPosition, interpK)

  let zoomPosition = lerp(human_net_phys.phys.previousState.zoomPosition,
                          human_net_phys.phys.currentState.zoomPosition, interpK)

  let subsEid = get_Eid(human_weap__currentGunEid, "subsidiaryGunEid") ?? INVALID_ENTITY_ID
  if !!subsEid
    human_weap__opticsAttached = false
    let subMagnification = get_float(subsEid, "gun__magnification") ?? 1.0
    camera__magnification = lerp(1.0, subMagnification, lerp(0.0, zoomPosition, aimPosition))
    return

  let scopeZoomFactor = get_float(gunScopeEid, "gunmod__zoomFactor") ?? 0.0
  human_weap__opticsAttached = scopeZoomFactor > 0.0

  let gunMagnification = get_float(human_weap__currentGunEid, "gun__magnification") ?? 1.5

  if !human_weap__opticsAttached
    camera__magnification = lerp(1.0, gunMagnification, zoomPosition)
    return

  let lensOnlyZoom = find_query() <| $ [es] (camcam__lens_only_zoom_enabled : bool)
    return camcam__lens_only_zoom_enabled
  camera__magnification = lerp(1.0, lensOnlyZoom ? gunMagnification : scopeZoomFactor, lerp(0.0, zoomPosition, aimPosition))

[es(tag=gameClient, on_appear, REQUIRE=(deadEntity, watchedByPlr), after=camera_set_sync, before=before_camera_sync)]
def human_reset_optics_on_die_es(evt : Event; var camera__magnification : float&)
  camera__magnification = 1.0

[es(tag=gameClient, on_appear)]
def human_optics_init_cam_node(evt : Event;
                               eid : EntityId;
                               animchar : AnimcharBaseComponent;
                               gunmod__camNode : string;
                               gunmod__frontsightCamNode : string;
                               var gunmod__camNodeId : int&;
                               var gunmod__frontsightCamNodeId : int&)
  gunmod__camNodeId = geomtree_findNodeIndex(*animchar.nodeTree, gunmod__camNode)
  if gunmod__camNodeId < 0
    logerr("node '{gunmod__camNode}' not found in animchar of gun '{getEntityTemplateName(eid)}'")

  if !empty(gunmod__frontsightCamNode)
    gunmod__frontsightCamNodeId = geomtree_findNodeIndex(*animchar.nodeTree, gunmod__frontsightCamNode)
    if gunmod__frontsightCamNodeId < 0
      logerr("node '{gunmod__frontsightCamNode}' not found in animchar of gun '{getEntityTemplateName(eid)}'")

[es(tag=gameClient, on_appear)]
def human_optics_init_lens_only_zoom_cam_shift(evt : Event;
                                               gunmod__camShiftMin : float;
                                               var gunmod__lensOnlyZoomCamShift : float&;
                                               gunmod__variableZoomOptions : Array const?)
  if gunmod__lensOnlyZoomCamShift >= 0.0
    return
  gunmod__lensOnlyZoomCamShift = gunmod__camShiftMin
  if gunmod__variableZoomOptions != null
    for zoomOption in *gunmod__variableZoomOptions
      let camShiftMin = (zoomOption as Object)?.gunmod__camShiftMin ?? gunmod__lensOnlyZoomCamShift
      gunmod__lensOnlyZoomCamShift = min(gunmod__lensOnlyZoomCamShift, camShiftMin)

[es(tag=gameClient)]
def human_weap_change_zoom_to_next(evt : NextVariableZoomGunScope;
                                   human_weap__currentScope : EntityId;
                                   human_weap__currentGunEid : EntityId)
  var gunScopeEid = human_weap__currentScope
  let isIntegratedScope = get_bool(human_weap__currentGunEid, "gun__integratedScope") ?? false

  if isIntegratedScope && !gunScopeEid
    gunScopeEid = human_weap__currentGunEid
  query(gunScopeEid) <| $ [es] (gunmod__variableZoomOptions : Array;
                                gunmod__zoomFactor : float;
                                gunmod__camShiftMin : float;
                                gunmod__camShiftMax : float;
                                var gunmod__previousZoomFactor : float&;
                                var gunmod__previousCamShiftMin : float&;
                                var gunmod__previousCamShiftMax : float&;
                                var gunmod__currentZoomIndex : int&;
                                var gunmod__zoomAnimationTime : float&)
    gunmod__previousZoomFactor = gunmod__zoomFactor
    gunmod__previousCamShiftMin = gunmod__camShiftMin
    gunmod__previousCamShiftMax = gunmod__camShiftMax
    gunmod__currentZoomIndex = (gunmod__currentZoomIndex + 1) % length(gunmod__variableZoomOptions)
    send_net_event(gunScopeEid, ChangeGunModZoomIndex(zoomIndex = gunmod__currentZoomIndex))
    gunmod__zoomAnimationTime = 0.0

[es(tag=server)]
def human_weap_server_change_zoom_to_next(evt : ChangeGunModZoomIndex;
                                          gunmod__zoomFactor : float;
                                          var gunmod__previousZoomFactor : float&;
                                          var gunmod__zoomAnimationTime : float&;
                                          var gunmod__currentZoomIndex : int&)
  gunmod__previousZoomFactor = gunmod__zoomFactor
  gunmod__zoomAnimationTime = 0.0
  gunmod__currentZoomIndex = evt.zoomIndex


[es(tag=server, no_order)]
def human_weap_zoom_animation_server(info : UpdateStageInfoAct;
                                     gunmod__previousZoomFactor : float;
                                     gunmod__currentZoomIndex : int;
                                     gunmod__variableZoomOptions : Array;
                                     gunmod__zoomAnimationViscocity : float;
                                     var gunmod__zoomAnimationTime : float&;
                                     var gunmod__zoomFactor : float&)
  let zoomOptions = gunmod__variableZoomOptions?[gunmod__currentZoomIndex] ?as Object
  let targetZoomFactor = zoomOptions?.gunmod__zoomFactor ?? gunmod__previousZoomFactor
  gunmod__zoomAnimationTime += info.dt
  gunmod__zoomFactor = approach(gunmod__previousZoomFactor, targetZoomFactor, gunmod__zoomAnimationTime, gunmod__zoomAnimationViscocity)

[es(tag=gameClient, no_order)]
def human_weap_zoom_animation(info : UpdateStageInfoAct;
                              gunmod__previousZoomFactor : float;
                              gunmod__previousCamShiftMin : float;
                              gunmod__previousCamShiftMax : float;
                              gunmod__currentZoomIndex : int;
                              gunmod__variableZoomOptions : Array;
                              gunmod__zoomAnimationViscocity : float;
                              var gunmod__zoomAnimationTime : float&;
                              var gunmod__zoomFactor : float&;
                              var gunmod__camShiftMin : float&;
                              var gunmod__camShiftMax : float&)
  let zoomOptions = gunmod__variableZoomOptions?[gunmod__currentZoomIndex] ?as Object
  let targetZoomFactor = zoomOptions?.gunmod__zoomFactor ?? gunmod__previousZoomFactor
  let targetCamShiftMin = zoomOptions?.gunmod__camShiftMin ?? gunmod__previousCamShiftMin
  let targetCamShiftMax = zoomOptions?.gunmod__camShiftMax ?? gunmod__previousCamShiftMax

  gunmod__zoomAnimationTime += info.dt
  gunmod__zoomFactor = approach(gunmod__previousZoomFactor, targetZoomFactor, gunmod__zoomAnimationTime, gunmod__zoomAnimationViscocity)
  gunmod__camShiftMin = approach(gunmod__previousCamShiftMin, targetCamShiftMin, gunmod__zoomAnimationTime, gunmod__zoomAnimationViscocity)
  gunmod__camShiftMax = approach(gunmod__previousCamShiftMax, targetCamShiftMax, gunmod__zoomAnimationTime, gunmod__zoomAnimationViscocity)


[es(tag=server)]
def toogle_laser_es(evt : LaserToggle;
                    squad_member__squad : EntityId;
                    human_weap__currentGunModEids : EidList;
                    human_weap__gunModsBySlot : Array)
  let gunModInSlot = human_weap__gunModsBySlot[evt.slotId] |> get_ecs_object()
  if gunModInSlot == null
    return
  for eid in human_weap__currentGunModEids
    query(eid) <| $ [es] (gunAttachable__slotTag : string;
                          var laserActive : bool&) 
      for kv in *gunModInSlot
        let slotTag = get_string(kv.value, "")
        if slotTag == gunAttachable__slotTag
          laserActive = !laserActive
          query(squad_member__squad) <| $ [es] (var squad__laserActive : bool&)
            squad__laserActive = laserActive
          return

[es(tag=server)]
def toogle_flash_light_es(evt : FlashLightToggle;
                          squad_member__squad : EntityId;
                          human_weap__currentGunModEids : EidList;
                          human_weap__gunModsBySlot : Array)
  let gunModInSlot = human_weap__gunModsBySlot[evt.slotId] |> get_ecs_object()
  if gunModInSlot == null
    return
  for eid in human_weap__currentGunModEids
    query(eid) <| $ [es] (gunAttachable__slotTag : string;
                          var flashlight__on : bool&) 
      for kv in *gunModInSlot
        let slotTag = get_string(kv.value, "")
        if slotTag == gunAttachable__slotTag
          flashlight__on = !flashlight__on
          query(squad_member__squad) <| $ [es] (var squad__flashlightOn : bool&)
            squad__flashlightOn = flashlight__on
          return

[es(tag=server, on_appear, track=(possessedByPlr, human_weap__currentGunEid))]
def update_tactical_device_state_on_hero_change_es(evt : Event;
                                                   possessedByPlr : EntityId;
                                                   human_weap__currentGunEid : EntityId;
                                                   squad_member__squad : EntityId;
                                                   human_weap__currentGunModEids : EidList;
                                                   human_weap__gunModsBySlot : Array;
                                                   human_weap__currentGunSlot : int)
  if !possessedByPlr
    return
  if human_weap__currentGunSlot < 0
    return

  query(human_weap__currentGunEid) <| $ [es] (gun__firingModes : Array; var gun__firingModeIndex : int&)
    query(squad_member__squad) <| $ [es] (squad__firingModeIndex : int)
      let gunModesSize = length(gun__firingModes)
      if squad__firingModeIndex >= gunModesSize
        return
      gun__firingModeIndex = squad__firingModeIndex

  let gunModInSlot = human_weap__gunModsBySlot[human_weap__currentGunSlot] |> get_ecs_object()
  if gunModInSlot == null
    return
  for gunMod in human_weap__currentGunModEids
    query(gunMod) <| $ [es] (gunAttachable__slotTag : string;
                             var flashlight__on : bool?;
                             var laserActive : bool?)
      for kv in *gunModInSlot
        let slotTag = get_string(kv.value, "")
        if slotTag == gunAttachable__slotTag
          query(squad_member__squad) <| $ [es] (squad__flashlightOn, squad__laserActive : bool)
            if flashlight__on != null
              *flashlight__on = squad__flashlightOn
            if laserActive != null
              *laserActive = squad__laserActive
      return

[es(tag=server, on_appear, track=human_gun_attached)]
def update_tactical_device_on_weapon_change_es(evt : Event;
                                               eid : EntityId;
                                               human_gun_attached : bool)
  if human_gun_attached
    return
  query() <| $ [es(REQUIRE=weaponMod)] (animchar_attach__attachedTo : EntityId;
                                        var flashlight__on : bool?;
                                        var laserActive : bool?)
    if animchar_attach__attachedTo == eid
      if flashlight__on != null
        *flashlight__on = false
      if laserActive != null
        *laserActive = false

[es(tag=server, on_appear, REQUIRE=magazine_mod)]
def magazine_mod_attach_additional_magazine_on_mod_appear(evt : Event;
                                                          animchar_attach__attachedTo : EntityId;
                                                          gun_attachable_mod__additionalModSlotNames : StringList;
                                                          gun_attachable_mod__additionalModTemplates : StringList)
  query(animchar_attach__attachedTo) <| $ [es] (gun__owner : EntityId;
                                                gun__initialSlotId : int;
                                                slot_attach__weaponSlotIdx : int;
                                                var gun_mods__slots : Object)
    query(gun__owner) <| $ [es] (human_weap__gunEids : EidList)
      let gunSlot = slot_attach__weaponSlotIdx < 0 ? gun__initialSlotId : slot_attach__weaponSlotIdx
      for slotName, tmpl in gun_attachable_mod__additionalModSlotNames, gun_attachable_mod__additionalModTemplates
        let tmplString = string(tmpl)
        let slotNameString = string(slotName)

        attach_additional_mod(gun__owner, gunSlot, tmplString, slotNameString, tmplString, human_weap__gunEids, gun_mods__slots)

[es(tag=server, on_appear, after=server_init_gun_es)]
def magazine_mod_attach_additional_magazine_on_gun_appear(evt : Event;
                                                          eid aka gun_eid : EntityId;
                                                          gun__owner : EntityId;
                                                          gun__initialSlotId : int;
                                                          slot_attach__weaponSlotIdx : int;
                                                          var gun_mods__slots : Object)
  query() <| $ [es(REQUIRE=magazine_mod)] (animchar_attach__attachedTo : EntityId;
                                           gun_attachable_mod__additionalModSlotNames : StringList;
                                           gun_attachable_mod__additionalModTemplates : StringList)
    if animchar_attach__attachedTo != gun_eid
      return
    query(gun__owner) <| $ [es] (human_weap__gunEids : EidList)
      let gunSlot = slot_attach__weaponSlotIdx < 0 ? gun__initialSlotId : slot_attach__weaponSlotIdx
      for slotName, tmpl in gun_attachable_mod__additionalModSlotNames, gun_attachable_mod__additionalModTemplates
        let tmplString = string(tmpl)
        let slotNameString = string(slotName)

        attach_additional_mod(gun__owner, gunSlot, tmplString, slotNameString, tmplString, human_weap__gunEids, gun_mods__slots)
