require ecs
require ecs.common
require ecs.safe
require soundSystem
require DagorMath
require math.base
require PhysMat
require Dacoll
require gameLibs.pufd_events.pufd_events
require sound_utils.modules.sound_trace_common
require sound_utils.modules.sound_control_common
require gpuReadbackQuery
require landMesh
require PuddleQueryManager
require DagorSystem


def invalid_query_id()
  return -1


def is_valid_query_id(query_id : int)
  return query_id != invalid_query_id()


[es(tag=sound, on_appear)]
def sound_biome_puddle_queries_appear(evt : Event;
                                      var sound_biome_puddle_queries__biomeQueryId : int&;
                                      var sound_biome_puddle_queries__puddleQueryId : int&)

  sound_biome_puddle_queries__biomeQueryId = invalid_query_id()
  sound_biome_puddle_queries__puddleQueryId = invalid_query_id()


[es(tag=sound, after=(sound_begin_update_es, sound_control_update), before=sound_end_update_es)]
def sound_biome_puddle_queries_update(info : ParallelUpdateFrameDelayed;
                                      is_watched_sound : bool = false;
                                      sound_control__state : int = default_sound_control_state();
                                      transform : float3x4;

                                      sound_biome_puddle_queries_vars__speedSq : float;
                                      human_net_phys__isInAir : bool = false;

                                      sound_biome_puddle_queries__maxDistToFloor : float;
                                      sound_biome_puddle_queries__farawayThreshold : float;
                                      sound_biome_puddle_queries__zeroSpeedThreshold : float;
                                      sound_biome_puddle_queries__watchedSpeedToQueryInterval : float4;
                                      sound_biome_puddle_queries__enemySpeedToQueryInterval : float4;
                                      sound_biome_puddle_queries__watchedOtherInAirInterval : float2;
                                      sound_biome_puddle_queries__puddleQueryToDepth : float4;

                                      var sound_biome_puddle_queries__lastQueryTime : float&;
                                      var sound_biome_puddle_queries__biomeQueryId : int&;
                                      var sound_biome_puddle_queries__puddleQueryId : int&;
                                      var sound_biome_puddle_queries__biomeId : int&;
                                      var sound_biome_puddle_queries__puddleDepth : float&)

  assume isInAir = human_net_phys__isInAir

  if is_valid_query_id(sound_biome_puddle_queries__biomeQueryId)

    var biomeResult = BiomeQueryResult()
    let biomeState = biome_query_result(sound_biome_puddle_queries__biomeQueryId, biomeResult)
    if is_gpu_readback_query_successful(biomeState) || is_gpu_readback_query_failed(biomeState)
      sound_biome_puddle_queries__biomeQueryId = invalid_query_id()
      sound_biome_puddle_queries__biomeId = -1
      if is_gpu_readback_query_successful(biomeState)
        if biomeResult.mostFrequentBiomeGroupWeight >= 0.05
          sound_biome_puddle_queries__biomeId = biomeResult.mostFrequentBiomeGroupIndex
          













  elif is_valid_query_id(sound_biome_puddle_queries__puddleQueryId)

    var puddleResult = 0.
    let puddleState = puddle_query_value(sound_biome_puddle_queries__puddleQueryId, puddleResult)
    if is_gpu_readback_query_successful(puddleState) || is_gpu_readback_query_failed(puddleState)
      sound_biome_puddle_queries__puddleQueryId = invalid_query_id()
      sound_biome_puddle_queries__puddleDepth = 0.
      if is_gpu_readback_query_successful(puddleState)
        
        
        sound_biome_puddle_queries__puddleDepth = cvt(puddleResult,
          sound_biome_puddle_queries__puddleQueryToDepth.x, sound_biome_puddle_queries__puddleQueryToDepth.y,
          sound_biome_puddle_queries__puddleQueryToDepth.z, sound_biome_puddle_queries__puddleQueryToDepth.w)

  elif have_sound(sound_control__state)

    var interval = -1.
    if !isInAir
      if sound_biome_puddle_queries_vars__speedSq >= square(sound_biome_puddle_queries__zeroSpeedThreshold)
        if is_watched_sound
          interval = cvt(sqrt(sound_biome_puddle_queries_vars__speedSq), sound_biome_puddle_queries__watchedSpeedToQueryInterval.x, sound_biome_puddle_queries__watchedSpeedToQueryInterval.y, sound_biome_puddle_queries__watchedSpeedToQueryInterval.z, sound_biome_puddle_queries__watchedSpeedToQueryInterval.w)
        else
          interval = cvt(sqrt(sound_biome_puddle_queries_vars__speedSq), sound_biome_puddle_queries__enemySpeedToQueryInterval.x, sound_biome_puddle_queries__enemySpeedToQueryInterval.y, sound_biome_puddle_queries__enemySpeedToQueryInterval.z, sound_biome_puddle_queries__enemySpeedToQueryInterval.w)
    else
      interval = is_watched_sound ? sound_biome_puddle_queries__watchedOtherInAirInterval.x : sound_biome_puddle_queries__watchedOtherInAirInterval.y

    if interval >= 0. && info.curTime >= sound_biome_puddle_queries__lastQueryTime + interval
      sound_biome_puddle_queries__lastQueryTime = info.curTime
      var pos = transform[3]

      if is_watched_sound || length_sq(get_listener_pos() - pos) < square(sound_biome_puddle_queries__farawayThreshold)

        let floorIsDown = is_floor_down(transform[1])
        if isInAir && floorIsDown
          let dirToFloor = make_dir_to_floor(transform[1], floorIsDown)
          var distToFloor = sound_biome_puddle_queries__maxDistToFloor
          var floorPMID = PHYSMAT_INVALID
          if trace_floor(pos, 0.5, distToFloor, floorPMID, dirToFloor, floorIsDown, null, get_trace_flags_for_biome_and_puddle_queries())
            pos += dirToFloor * distToFloor 
          else
            sound_biome_puddle_queries__biomeId = -1
            sound_biome_puddle_queries__puddleDepth = 0.
            return  

        sound_biome_puddle_queries__biomeQueryId = biome_query_start(pos, 0.1)
        if sound_biome_puddle_queries__puddleQueryToDepth.w > 0. 
          sound_biome_puddle_queries__puddleQueryId = puddle_query_start(pos)

      else
        sound_biome_puddle_queries__biomeId = -1
        sound_biome_puddle_queries__puddleDepth = 0.

  else 
    sound_biome_puddle_queries__biomeId = -1
    sound_biome_puddle_queries__puddleDepth = 0.
