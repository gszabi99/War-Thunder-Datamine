require ecs
require soundEvent
require vehicle_sounds.modules.vehicle_sound_occlusion_common



[es(tag=sound, on_event=ParallelUpdateFrameDelayed, after=sound_begin_update_es, before=sound_end_update_es)]
def vehicle_sound_occlusion_update(evt : Event;
                                   transform : float3x4;
                                   is_watched_sound : bool;
                                   isAlive : bool = true;
                                   vehicle_sound_occlusion__radius : float;
                                   var vehicle_sound_occlusion__blob : SoundOcclusionBlob&)
  update_vehicle_sound_occlusion_blob(transform, is_watched_sound, isAlive, vehicle_sound_occlusion__radius, vehicle_sound_occlusion__blob)
