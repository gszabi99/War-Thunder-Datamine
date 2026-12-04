require ecs
require vehicle
require soundEvent
require sound_utils.modules.sound_player_common
require vehicle_sounds.modules.vehicle_sound_occlusion_common


[es(tag=sound, on_event=ParallelUpdateFrameDelayed, after=(vehicle_phys_es, sound_control_update, sound_begin_update_es), before=sound_end_update_es, REQUIRE=vehicle_sound_occlusion__blob)]
def ground_vehicle_gear_sound(evt : Event;
                              eid : EntityId;
                              vehicle_net_phys : VehiclePhysActor;
                              var ground_vehicle_gear_sound__gear : int&;
                              @shared_comp ground_vehicle_gear_sound__path : Object;
                              is_watched_sound : bool;
                              sound_tags : Object;
                              transform : float3x4)
  if ground_vehicle_gear_sound__gear != int(vehicle_net_phys.phys.currentState.currentGear) && ground_vehicle_gear_sound__gear >= 0
    var handle = play_path(ground_vehicle_gear_sound__path, sound_tags, is_watched_sound, transform[3], false)
    attach_to_vehicle_blob(handle, eid)
    abandon(handle)
  ground_vehicle_gear_sound__gear = int(vehicle_net_phys.phys.currentState.currentGear)
