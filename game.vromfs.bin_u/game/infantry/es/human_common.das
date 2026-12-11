module human_common shared

require ecs
require DngHuman
require HumanPhys
require DagorMath
require Mission

let HIGH_TIER_MIN_MISSION_RANK = 28

def is_high_tier_unit(eid : EntityId) : bool
  var missionTier = get_mission_max_rank()
  query(eid) <| $ [es] (unit__overrideSkinRank : int)
    missionTier = unit__overrideSkinRank
  return missionTier >= HIGH_TIER_MIN_MISSION_RANK

bitfield SegphysAnimFlags
  flyDownAfter
  weaponDown

bitfield SegphysHumanFlags
  inAirAfter
  isWeaponDown
  wasWeaponDown

def set_current_ladder(eid : EntityId)
  query(eid) <| $ [es] (human_ladder__ladderTm : float3x4;
                        human_ladder__numSteps : int;
                        var human_ladder__curLadderTm : float3x4&;
                        var human_ladder__curNumSteps : int&)
    human_ladder__curLadderTm = human_ladder__ladderTm
    human_ladder__curNumSteps = human_ladder__numSteps

def move_human_to_wish_pos(var human_net_phys : HumanActor; wishPos : float3)
  assume humanPhys     = human_net_phys.phys
  assume humanCurState = human_net_phys.phys.currentState

  var ccdTm : float3x4
  location_toTM(humanPhys.currentState.location, ccdTm)

  let ccdPos = humanPhys.ccdPos
  let prevWorldCcdPos = ccdTm * ccdPos

  humanCurState.location.P = DPoint3(wishPos)
  humanCurState.velocity = float3(0.f)
  humanCurState.breathOffset = float2(0.f)
  humanCurState.moveState = HUMoveState.EMS_STAND

  location_toTM(humanPhys.currentState.location, ccdTm)

  let collRad = humanPhys.collRad
  let ccdRad  = humanPhys.ccdRad
  let speedCollisionHardness = humanPhys.speedCollisionHardness
  let ccdToPos = ccdTm * ccdPos
  let totalOffset = ccdToPos - prevWorldCcdPos
  return humanPhys |> human_phys_processCcdOffset(ccdTm, ccdToPos, totalOffset, collRad - ccdRad, speedCollisionHardness, true, ccdPos)

def is_human_move_blocked(phys : HumanPhys) : bool
  let minMoveSpeed = 0.1
  let moved = float3(phys.currentState.location.P - phys.previousState.location.P)
  let moveVel = moved.xz / max(phys.timeStep, 1e-3) - phys.currentState.standingVelocity.xz
  return phys.currentState.isWishToMove && length_sq(moveVel) <= minMoveSpeed * minMoveSpeed
