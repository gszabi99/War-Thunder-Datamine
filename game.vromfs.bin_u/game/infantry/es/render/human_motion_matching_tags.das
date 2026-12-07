require ecs
require ecs.common
require AnimV20
require DngHuman
require HumanAnim
require DngWeapon
require MotionMatching
require %gameLibs.anim.motionMatching.das.tags_common
require %game.events
require PropsManager


def need_enable_motion_matching(human_anim__lowerStateLowerSprint : int;
                                human_anim__lowerStateRun : int;
                                human_anim__lowerStateWalk : int;
                                human_anim__lowerStateStand : int;
                                human_anim__lowerStateRotateLeft : int;
                                human_anim__lowerStateRotateRight : int;
                                human_anim__comboStateFullBodyWalk : int;
                                human_anim__comboStateFullBodyRun : int;
                                human_anim__comboStateFullBodyCrouch : int;
                                from_crawl_transition_state_id : int;
                                anim_state_id : int)
  return (anim_state_id == human_anim__lowerStateLowerSprint || anim_state_id == human_anim__lowerStateRun ||
    anim_state_id == human_anim__lowerStateWalk || anim_state_id == human_anim__lowerStateStand ||
    anim_state_id == human_anim__lowerStateRotateLeft || anim_state_id == human_anim__lowerStateRotateRight ||
    anim_state_id == human_anim__comboStateFullBodyWalk || anim_state_id == human_anim__comboStateFullBodyRun ||
    anim_state_id == human_anim__comboStateFullBodyCrouch ||
    anim_state_id == from_crawl_transition_state_id)

enum WishStandState
  STAND
  CROUCH

def update_mm_tags_from_human_state(human_anim__lowerStateLowerSprint : int;
                                    human_anim__lowerStateRun : int;
                                    human_anim__lowerStateWalk : int;
                                    human_anim__lowerStateStand : int;
                                    human_anim__lowerStateRotateLeft : int;
                                    human_anim__lowerStateRotateRight : int;
                                    human_anim__comboStateFullBodyWalk : int;
                                    human_anim__comboStateFullBodyRun : int;
                                    human_anim__comboStateFullBodyCrouch : int;
                                    prev_anim_state_id : int;
                                    next_anim_state_id : int;
                                    from_crawl_transition_state_id : int;
                                    applied_ct : HumanControlState;
                                    wish_to_move : bool;
                                    full_body_allowed : bool;
                                    is_crouch : bool;
                                    motion_matching__dataBaseEid : EntityId;
                                    var motion_matching__controller : MotionMatchingController)
  query(motion_matching__dataBaseEid) <| $ [es] (mm_tag_id__sprint : int;
                                                 mm_tag_id__walk : int;
                                                 mm_tag_id__stand : int;
                                                 mm_tag_id__crouch : int;
                                                 mm_tag_id__turnOnSpot : int;
                                                 mm_tag_id__fullBodyMovement : int;
                                                 mm_tag_id__fullBodyCrouch : int)
    remove_tag(motion_matching__controller, mm_tag_id__sprint)
    remove_tag(motion_matching__controller, mm_tag_id__walk)
    remove_tag(motion_matching__controller, mm_tag_id__stand)
    remove_tag(motion_matching__controller, mm_tag_id__crouch)
    remove_tag(motion_matching__controller, mm_tag_id__turnOnSpot)
    if !full_body_allowed
      set_tag(motion_matching__controller, mm_tag_id__fullBodyMovement, false)
      set_tag(motion_matching__controller, mm_tag_id__fullBodyCrouch, false)
    else
      remove_tag(motion_matching__controller, mm_tag_id__fullBodyMovement)
      remove_tag(motion_matching__controller, mm_tag_id__fullBodyCrouch)

    let wishStandState = (applied_ct.is_control_bit_set(HumanPhysControlType.HCT_CROUCH) || is_crouch) ? WishStandState.CROUCH : WishStandState.STAND

    if next_anim_state_id == human_anim__lowerStateLowerSprint
      set_tag(motion_matching__controller, mm_tag_id__sprint, true)
      if wish_to_move
        set_tag(motion_matching__controller, mm_tag_id__stand, false)
    elif next_anim_state_id == human_anim__lowerStateRun || next_anim_state_id == human_anim__lowerStateWalk
      if wishStandState == WishStandState.STAND
        set_tag(motion_matching__controller, mm_tag_id__walk, true)
        if wish_to_move
          set_tag(motion_matching__controller, mm_tag_id__stand, false)
      elif wishStandState == WishStandState.CROUCH
        if next_anim_state_id == human_anim__comboStateFullBodyCrouch
          set_tag(motion_matching__controller, mm_tag_id__fullBodyCrouch, true)
        else
          set_tag(motion_matching__controller, mm_tag_id__crouch, true)
    elif (next_anim_state_id == human_anim__lowerStateStand ||
          next_anim_state_id == human_anim__lowerStateRotateLeft ||
          next_anim_state_id == human_anim__lowerStateRotateRight ||
          next_anim_state_id == from_crawl_transition_state_id)
      if wishStandState == WishStandState.STAND
        set_tag(motion_matching__controller, mm_tag_id__stand, true)
      elif wishStandState == WishStandState.CROUCH
        if next_anim_state_id == human_anim__comboStateFullBodyCrouch
          set_tag(motion_matching__controller, mm_tag_id__fullBodyCrouch, true)
        else
          set_tag(motion_matching__controller, mm_tag_id__crouch, true)
        if (next_anim_state_id == human_anim__lowerStateRotateLeft ||
            next_anim_state_id == human_anim__lowerStateRotateRight ||
            prev_anim_state_id == human_anim__lowerStateRotateLeft ||
            prev_anim_state_id == human_anim__lowerStateRotateRight)
          set_tag(motion_matching__controller, mm_tag_id__turnOnSpot, true)
    elif next_anim_state_id == human_anim__comboStateFullBodyWalk || next_anim_state_id == human_anim__comboStateFullBodyRun
      set_tag(motion_matching__controller, mm_tag_id__fullBodyMovement, true)
    elif next_anim_state_id == human_anim__comboStateFullBodyCrouch
      set_tag(motion_matching__controller, mm_tag_id__fullBodyCrouch, true)

[es(tag=gameClient, after=(human_anim_es, force_anim_state_es, wait_motion_matching_job_es), before=(anim_state_es, update_tag_changes_es), REQUIRE_NOT=animchar__lockAnimStateChange)]
def update_human_mm_tags_es(evt : ParallelUpdateFrameDelayed;
                            animchar__animState : Object;
                            animchar__animStateDirty : bool;
                            human_anim__lowerStateLowerSprint : int;
                            human_anim__lowerStateRun : int;
                            human_anim__lowerStateWalk : int;
                            human_anim__lowerStateStand : int;
                            human_anim__lowerStateRotateLeft : int;
                            human_anim__lowerStateRotateRight : int;
                            human_anim__comboStateFullBodyWalk : int;
                            human_anim__comboStateFullBodyRun : int;
                            human_anim__comboStateFullBodyCrouch : int;
                            human_anim__fromCrawlTransitionAnimId : int;
                            human_anim__fullBodyAllowed : bool;
                            human_net_phys : HumanActor;
                            motion_matching__dataBaseEid : EntityId;
                            var motion_matching__prevLowerAnimState : int&;
                            var motion_matching__prevControlState : int&;
                            var motion_matching__prevFullBodyAllowed : bool&;
                            var motion_matching__enabled : bool&;
                            var motion_matching__controller : MotionMatchingController)
  assume phys = human_net_phys.phys
  assume curState = phys.currentState
  if (motion_matching__dataBaseEid == INVALID_ENTITY_ID ||
      (!animchar__animStateDirty && motion_matching__prevLowerAnimState >= 0 &&
       int(phys.appliedCT.packedState) == motion_matching__prevControlState &&
       human_anim__fullBodyAllowed == motion_matching__prevFullBodyAllowed) &&
       phys.previousState.isWishToMove == phys.currentState.isWishToMove &&
       phys.previousState.standState == phys.currentState.standState)
    return

  for state in animchar__animState
    if state.key == "lower"
      let nextLowerStateId = get_int(state.value) ?? 0
      let isCrouching = phys.currentState.standState == HUStandState.ESS_CROUCH

      update_mm_tags_from_human_state(human_anim__lowerStateLowerSprint,
                                      human_anim__lowerStateRun,
                                      human_anim__lowerStateWalk,
                                      human_anim__lowerStateStand,
                                      human_anim__lowerStateRotateLeft,
                                      human_anim__lowerStateRotateRight,
                                      human_anim__comboStateFullBodyWalk,
                                      human_anim__comboStateFullBodyRun,
                                      human_anim__comboStateFullBodyCrouch,
                                      motion_matching__prevLowerAnimState,
                                      nextLowerStateId,
                                      human_anim__fromCrawlTransitionAnimId,
                                      phys.appliedCT,
                                      curState.isWishToMove,
                                      human_anim__fullBodyAllowed,
                                      isCrouching,
                                      motion_matching__dataBaseEid,
                                      motion_matching__controller)
      motion_matching__prevLowerAnimState = nextLowerStateId
      motion_matching__prevControlState = int(phys.appliedCT.packedState)
      motion_matching__prevFullBodyAllowed = human_anim__fullBodyAllowed
      motion_matching__enabled = (need_enable_motion_matching(human_anim__lowerStateLowerSprint,
                                                              human_anim__lowerStateRun,
                                                              human_anim__lowerStateWalk,
                                                              human_anim__lowerStateStand,
                                                              human_anim__lowerStateRotateLeft,
                                                              human_anim__lowerStateRotateRight,
                                                              human_anim__comboStateFullBodyWalk,
                                                              human_anim__comboStateFullBodyRun,
                                                              human_anim__comboStateFullBodyCrouch,
                                                              human_anim__fromCrawlTransitionAnimId,
                                                              nextLowerStateId) &&
        hasAvailableAnimations(*motion_matching__controller.dataBase, motion_matching__controller.currentTags))

[es(tag=gameClient, after=wait_motion_matching_job_es, before=update_human_mm_tags_es)]
def update_mm_tag_turn_in_move(evt : ParallelUpdateFrameDelayed;
                               human_net_phys : HumanActor;
                               mm_trajectory__featureDirections : Point3List;
                               motion_matching__dataBaseEid : EntityId;
                               var motion_matching__controller : MotionMatchingController)
  if empty(mm_trajectory__featureDirections)
    return
  query(motion_matching__dataBaseEid) <| $ [es] (mm_tag_id__turnInMove : int)
    let angleThreshold = 0.866f 
    if (human_net_phys.phys.currentState.moveState == HUMoveState.EMS_RUN &&
        !human_net_phys.phys.appliedCT.is_control_bit_set(HumanPhysControlType.HCT_CROUCH) &&
        dot(mm_trajectory__featureDirections[0], back(mm_trajectory__featureDirections)) < angleThreshold)
      set_tag(motion_matching__controller, mm_tag_id__turnInMove, true)
    else
      remove_tag(motion_matching__controller, mm_tag_id__turnInMove)

[es(tag=gameClient, on_event=AnimationDataBaseAssigned, track=human_anim__isFpv, REQUIRE_NOT=animchar__lockAnimStateChange)]
def set_mm_view_mode_tag_es(evt : Event;
                            human_anim__isFpv : bool;
                            human_anim__lowerStateLowerSprint : int;
                            human_anim__lowerStateRun : int;
                            human_anim__lowerStateWalk : int;
                            human_anim__lowerStateStand : int;
                            human_anim__lowerStateRotateLeft : int;
                            human_anim__lowerStateRotateRight : int;
                            human_anim__comboStateFullBodyWalk : int;
                            human_anim__comboStateFullBodyRun : int;
                            human_anim__comboStateFullBodyCrouch : int;
                            human_anim__fromCrawlTransitionAnimId : int;
                            animchar__animState : Object;
                            motion_matching__dataBaseEid : EntityId;
                            var motion_matching__enabled : bool&;
                            var motion_matching__controller : MotionMatchingController)
  query(motion_matching__dataBaseEid) <| $ [es] (mm_tag_id__1stPersonView : int; mm_tag_id__3rdPersonView : int)
    
    
    if human_anim__isFpv
      remove_tag(motion_matching__controller, mm_tag_id__1stPersonView)
      set_tag(motion_matching__controller, mm_tag_id__3rdPersonView, false)
    else
      remove_tag(motion_matching__controller, mm_tag_id__3rdPersonView)
      set_tag(motion_matching__controller, mm_tag_id__1stPersonView, false)
    for state in animchar__animState
      if state.key == "lower"
        let nextLowerStateId = get_int(state.value) ?? 0
        motion_matching__enabled = (need_enable_motion_matching(human_anim__lowerStateLowerSprint,
                                                                human_anim__lowerStateRun,
                                                                human_anim__lowerStateWalk,
                                                                human_anim__lowerStateStand,
                                                                human_anim__lowerStateRotateLeft,
                                                                human_anim__lowerStateRotateRight,
                                                                human_anim__comboStateFullBodyWalk,
                                                                human_anim__comboStateFullBodyRun,
                                                                human_anim__comboStateFullBodyCrouch,
                                                                human_anim__fromCrawlTransitionAnimId,
                                                                nextLowerStateId) &&
          hasAvailableAnimations(*motion_matching__controller.dataBase, motion_matching__controller.currentTags))

[es(tag=gameClient, on_event=AnimationDataBaseLoaded)]
def init_mm_tags_es(evt : Event;
                    dataBase : AnimationDataBase;
                    var mm_tag_id__sprint : int&;
                    var mm_tag_id__walk : int&;
                    var mm_tag_id__stand : int&;
                    var mm_tag_id__crouch : int&;
                    var mm_tag_id__turnOnSpot : int&;
                    var mm_tag_id__turnInMove : int&;
                    var mm_tag_id__1stPersonView : int&;
                    var mm_tag_id__3rdPersonView : int&;
                    var mm_tag_id__fullBodyMovement : int&;
                    var mm_tag_id__fullBodyCrouch : int&)
  mm_tag_id__sprint = get_tag_index(dataBase, "sprint")
  mm_tag_id__walk = get_tag_index(dataBase, "walk")
  mm_tag_id__stand = get_tag_index(dataBase, "stand")
  mm_tag_id__crouch = get_tag_index(dataBase, "crouch")
  mm_tag_id__turnOnSpot = get_tag_index(dataBase, "turn_on_spot")
  mm_tag_id__turnInMove = get_tag_index(dataBase, "turn_in_move")
  mm_tag_id__1stPersonView = get_tag_index(dataBase, "1st_person_view")
  mm_tag_id__3rdPersonView = get_tag_index(dataBase, "3rd_person_view")
  mm_tag_id__fullBodyMovement = get_tag_index(dataBase, "full_body_movement")
  mm_tag_id__fullBodyCrouch = get_tag_index(dataBase, "full_body_crouch")


def get_selected_weapon_var_id(human_weap__currentGunSlot : int;
                               human_weap__gunEids : EidList)
  if human_weap__currentGunSlot < 0
    return -1
  var weaponEnumVarId = -1
  query(human_weap__gunEids[human_weap__currentGunSlot]) <| $ [es(REQUIRE_NOT=grenade_thrower)] (gun__propsId : PropsId)
    get_props_GunToAnimProps(gun__propsId) <| $(gunAnimProps : GunToAnimProps)
      weaponEnumVarId = gunAnimProps.enumVarId
  query(human_weap__gunEids[human_weap__currentGunSlot]) <| $ [es(REQUIRE=grenade_thrower)] (grenade_thrower__selectedGrenadeVarId : int)
    weaponEnumVarId = grenade_thrower__selectedGrenadeVarId
  return weaponEnumVarId


[es(tag=gameClient, on_event=AnimationDataBaseLoaded)]
def init_mm_tags_for_weapons(evt : Event;
                             eid aka database_eid : EntityId;
                             dataBase : AnimationDataBase;
                             motion_matching__weaponToTag : Object;
                             var motion_matching__weaponEnumVars : IntList;
                             var motion_matching__weaponTags : IntList)
  clear(motion_matching__weaponEnumVars)
  clear(motion_matching__weaponTags)
  for weaponTagPair in motion_matching__weaponToTag
    let enumVarId = animV20_get_enum_value_by_name(weaponTagPair.key)
    let mmTag = get_ecs_string(weaponTagPair.value)
    let mmTagId = mmTag != null ? dataBase |> getTagIdx(string(*mmTag)) : -1
    if enumVarId >= 0 && mmTagId >= 0
      push(motion_matching__weaponEnumVars, enumVarId)
      push(motion_matching__weaponTags, mmTagId)
  query() <| $ [es] (motion_matching__dataBaseEid : EntityId;
                     human_weap__currentGunSlot : int;
                     human_weap__gunEids : EidList;
                     var motion_matching__weaponTagIdx : int&)
    if motion_matching__dataBaseEid != database_eid
      return
    let weaponEnumVarId = get_selected_weapon_var_id(human_weap__currentGunSlot, human_weap__gunEids)
    let weaponIdx = find_index(motion_matching__weaponEnumVars, weaponEnumVarId)
    if weaponIdx >= 0
      motion_matching__weaponTagIdx = motion_matching__weaponTags[weaponIdx]
    else
      motion_matching__weaponTagIdx = dataBase |> getTagIdx("default_weapon")


[es(tag=gameClient, on_appear, track=human_weap__currentGunSlot, on_event=AnimationDataBaseAssigned, after=init_animations_es)]
def detect_mm_tag_from_current_weapon(evt : Event;
                                      human_weap__currentGunSlot : int;
                                      human_weap__gunEids : EidList;
                                      motion_matching__dataBaseEid : EntityId;
                                      var motion_matching__weaponTagIdx : int&;
                                      var motion_matching__controller : MotionMatchingController)
  let weaponEnumVarId = get_selected_weapon_var_id(human_weap__currentGunSlot, human_weap__gunEids)
  let prevWeaponTagIdx = motion_matching__weaponTagIdx
  query(motion_matching__dataBaseEid) <| $ [es] (motion_matching__weaponEnumVars : IntList;
                                                 motion_matching__weaponTags : IntList)
    let weaponIdx = find_index(motion_matching__weaponEnumVars, weaponEnumVarId)
    if weaponIdx >= 0
      motion_matching__weaponTagIdx = motion_matching__weaponTags[weaponIdx]
    else
      motion_matching__weaponTagIdx = *motion_matching__controller.dataBase |> getTagIdx("default_weapon")

  if prevWeaponTagIdx >= 0 && motion_matching__controller.currentTags |> isTagRequired(uint(prevWeaponTagIdx))
    motion_matching__controller.currentTags |> removeTag(uint(prevWeaponTagIdx))
  if motion_matching__weaponTagIdx >= 0
    motion_matching__controller.currentTags |> requireTag(uint(motion_matching__weaponTagIdx))
