require ecs
require DngHuman
require DagorMath
require AnimV20
require GeomNodeTree
require RenderModule
require %appGame.infantry.es.vehicle.vehicle_events


def set_lookat_from_sight_node(cur_time : float;
                               human_net_phys : HumanActor;
                               optics_cam_node : int;
                               frontsight_cam_node : int;
                               animchar : AnimcharBaseComponent;
                               human__aimTm : float3x4;
                               human_weap__gunOffset : float3;
                               gunmod__gunOffsetMult : float;
                               gun_tm : float3x4;
                               bindedCamera : EntityId;
                               cam_shift_min : float;
                               cam_shift_max : float;
                               cam_fov_min : float;
                               cam_fov_max : float;
                               lens_only_zoom_cam_shift : float;
                               camera__magnification : float;
                               gunmod_eid : EntityId;
                               gunmod__bipodScopeOffset : float;
                               bipod_enabled : bool;
                               use_scope_axis : bool;
                               action__running : bool;
                               var camera__look_at : DPoint3&;
                               var gun_aim_offset : float2&;
                               var camera__lastValidScopeAimOffset : float3&)
  if optics_cam_node < 0
    return

  let wposRelScalar = *animchar.nodeTree |> geomtree_getNodeWposRel(optics_cam_node)
  let wtmOfs = *animchar.nodeTree |> geomtree_getWtmOfs()
  var wpos = DPoint3(wposRelScalar) + DPoint3(wtmOfs)

  var nodeDir = -DPoint3(gun_tm[2])
  var aimOffset = gun_aim_offset
  if frontsight_cam_node > 0
    let fsPos = *animchar.nodeTree |> geomtree_getNodeWposRel(frontsight_cam_node)
    var frontSightTm : float3x4
    *animchar.nodeTree |> geomtree_getNodeWtmRelScalar(0, frontSightTm)
    frontSightTm[3] = fsPos
    let sightDir = normalize(inverse(frontSightTm) * wposRelScalar)
    aimOffset = float2(0.0, atan2(-sightDir.y, sightDir.z))
    let nodeDirF = normalize(fsPos - wposRelScalar)
    nodeDir = DPoint3(nodeDirF)

  assume hphys = human_net_phys.phys
  let interpK = get_phys_interpk_clamped(hphys, cur_time)
  let zoomPosition = lerp(hphys.previousState.zoomPosition, hphys.currentState.zoomPosition, interpK)
  query(bindedCamera) <| $ [es] (fov : float;
                                 camera__active : bool)
    if !camera__active
      return

    var aimTm = human__aimTm
    if abs(aimOffset.y) > 0.0
      var rotTm : float3x4
      rotzTM(-aimOffset.y, rotTm)
      aimTm = human__aimTm * rotTm
    let lookDir = use_scope_axis ? float3(nodeDir) : normalize(aimTm[0])
    let rawShift = is_lens_only_zoom_enabled() ? lens_only_zoom_cam_shift * camera__magnification : cvt(fov, cam_fov_min, cam_fov_max, cam_shift_min, cam_shift_max)
    let baseShift = bipod_enabled ? lerp(gunmod__bipodScopeOffset, rawShift, zoomPosition) : rawShift
    let shift = baseShift + human_weap__gunOffset.x * gunmod__gunOffsetMult
    let threshold = 0.5
    wpos += nodeDir * threshold - DPoint3(lookDir) * (shift + threshold)

  let aimPosition = lerp(hphys.previousState.aimPosition, hphys.currentState.aimPosition, interpK)
  var baseValue = 0.0
  query(gunmod_eid) <| $ [es] (isCameraAlwaysOnScope : Tag const?; gunmod__unzoomedCamLock : float = -1.0)
    if gunmod__unzoomedCamLock >= 0.0
      baseValue = gunmod__unzoomedCamLock
    elif (isCameraAlwaysOnScope != null || bipod_enabled) && !action__running
      baseValue = 1.0
  let lerpFactor = lerp(0.0, max(zoomPosition, baseValue), aimPosition)

  let humanPos = lerp(hphys.previousState.location.P, hphys.currentState.location.P, interpK)
  if !human_net_phys.phys.currentState |> human_phys_state_can_aim()
    wpos = humanPos + DPoint3(camera__lastValidScopeAimOffset)
  else
    camera__lastValidScopeAimOffset = float3(wpos - humanPos)

  camera__look_at = lerp(camera__look_at, wpos, lerpFactor)
  gun_aim_offset = lerp(float2(0.0, 0.0), aimOffset, float2(lerpFactor))


def optics_lookat_camera_impl(cur_time : float;
                              is_in_vehicle : bool;
                              human__aimTm : float3x4;
                              human_net_phys : HumanActor;
                              human_weap__currentGunEid : EntityId;
                              human_weap__gunOffset : float3;
                              bindedCamera : EntityId;
                              human_weap__currentScope : EntityId;
                              action__running : bool;
                              bipod__enabled : bool;
                              camera__magnification : float;
                              var camera__look_at : DPoint3&;
                              var camera__gunAimOffset : float2&;
                              var camera__lastValidScopeAimOffset : float3&)
  var gunScopeEid = human_weap__currentScope
  let isIntegratedScope = get_bool(human_weap__currentGunEid, "gun__integratedScope") ?? false
  if isIntegratedScope && !gunScopeEid
    gunScopeEid = human_weap__currentGunEid

  var gunAttached = false
  var gunTm = human__aimTm
  query(human_weap__currentGunEid) <| $ [es] (animchar : AnimcharBaseComponent;
                                              human_gun_attached : bool;
                                              subsidiaryGunEid : EntityId = INVALID_ENTITY_ID)
    gunAttached = human_gun_attached
    animchar |> animchar_get_tm(gunTm)
    if !!subsidiaryGunEid
      query(subsidiaryGunEid) <| $ [es] (sightPresets : Array const?;
                                         weap__current_sight_preset : int = 0)
        if sightPresets != null && length(*sightPresets) > 0
          let preset = get_ecs_object((*sightPresets)[weap__current_sight_preset])
          let useWeaponSight = preset != null ? preset |> get_bool("useWeaponSight") : null
          if useWeaponSight == null || !*useWeaponSight
            gunScopeEid = subsidiaryGunEid

  if !gunAttached
    return

  query(gunScopeEid) <| $ [es] (gunmod__camNodeId : int;
                                animchar : AnimcharBaseComponent;
                                gunmod__camShiftMin : float;
                                gunmod__camShiftMax : float;
                                gunmod__gunOffsetMult : float;
                                gunmod__camFovMin : float;
                                gunmod__camFovMax : float;
                                gunmod__frontsightCamNodeId : int = -1;
                                gunmod__bipodScopeOffset : float = 0.1;
                                gunmod__lensOnlyZoomCamShift : float = -1.0)
    set_lookat_from_sight_node(cur_time, human_net_phys,
                               gunmod__camNodeId, gunmod__frontsightCamNodeId, animchar,
                               human__aimTm, human_weap__gunOffset, gunmod__gunOffsetMult,
                               gunTm, bindedCamera,
                               gunmod__camShiftMin, gunmod__camShiftMax,
                               gunmod__camFovMin, gunmod__camFovMax,
                               gunmod__lensOnlyZoomCamShift >= 0.0 ? gunmod__lensOnlyZoomCamShift : gunmod__camShiftMin,
                               camera__magnification,
                               gunScopeEid,
                               gunmod__bipodScopeOffset,
                               bipod__enabled,
                               is_in_vehicle,
                               action__running,
                               camera__look_at,
                               camera__gunAimOffset,
                               camera__lastValidScopeAimOffset)


[es(tag=render,
     before=before_camera_sync,
     after=(human_fpv_cam_pos, animchar_cam_target_es, animchar_cam_target_with_offset_es, human_gun_lookat_camera_es),
     REQUIRE=watchedByPlr)]
def human_optics_lookat_camera_es(info : UpdateStageInfoAct;
                                  human__aimTm : float3x4;
                                  human_net_phys : HumanActor;
                                  human_weap__currentGunEid : EntityId;
                                  human_weap__gunOffset : float3;
                                  bindedCamera : EntityId;
                                  human_weap__currentScope : EntityId;
                                  var camera__look_at : DPoint3&;
                                  var camera__gunAimOffset : float2&;
                                  var camera__lastValidScopeAimOffset : float3&;
                                  action__running : bool = false;
                                  isInVehicle : bool = false;
                                  bipod__enabled : bool = false;
                                  camera__magnification : float = 1.0)
  optics_lookat_camera_impl(info.curTime, isInVehicle, human__aimTm, human_net_phys, human_weap__currentGunEid,
                            human_weap__gunOffset, bindedCamera, human_weap__currentScope,
                            action__running, bipod__enabled, camera__magnification,
                            camera__look_at, camera__gunAimOffset, camera__lastValidScopeAimOffset)


[es(tag=render, REQUIRE=watchedByPlr, after=human_seat_bake_slot_attach_es)]
def human_seat_optics_lookat_es(evt : CmdHumanSeatBake;
                                human__aimTm : float3x4;
                                human_net_phys : HumanActor;
                                human_weap__currentGunEid : EntityId;
                                human_weap__gunOffset : float3;
                                bindedCamera : EntityId;
                                human_weap__currentScope : EntityId;
                                var camera__look_at : DPoint3&;
                                var camera__gunAimOffset : float2&;
                                var camera__lastValidScopeAimOffset : float3&;
                                action__running : bool = false;
                                isInVehicle : bool = false;
                                bipod__enabled : bool = false;
                                camera__magnification : float = 1.0)
  optics_lookat_camera_impl(evt.curTime, isInVehicle, human__aimTm, human_net_phys, human_weap__currentGunEid,
                            human_weap__gunOffset, bindedCamera, human_weap__currentScope,
                            action__running, bipod__enabled, camera__magnification,
                            camera__look_at, camera__gunAimOffset, camera__lastValidScopeAimOffset)