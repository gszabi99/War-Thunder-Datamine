require ecs
require app 
require soundEvent




[es(tag=sound, on_event=ParallelUpdateFrameDelayed, after=sound_begin_update_es, before=sound_end_update_es, REQUIRE=soundDetourHintSource)]
def sound_detour_hint_voice_events_occlusion(evt : Event;
                                             sound_detour_hint__delta : float;
                                             sound_detour_hint__sourceMeasurementSeq : uint64;
                                             sound_detour_hint__sourceMeasurementTime : float;
                                             human_speech__event : SoundEvent const?;
                                             human_voice_effect__event : SoundEvent const?;
                                             human_voice_effect__oneshotEvent : SoundEvent const?;
                                             human_death_sound__event : SoundEvent const?)
  let age = get_sync_time() - sound_detour_hint__sourceMeasurementTime
  if human_speech__event != null
    set_blob_detour_hint(*human_speech__event, sound_detour_hint__delta, true, sound_detour_hint__sourceMeasurementSeq, age)
  if human_voice_effect__event != null
    set_blob_detour_hint(*human_voice_effect__event, sound_detour_hint__delta, true, sound_detour_hint__sourceMeasurementSeq, age)
  if human_voice_effect__oneshotEvent != null
    set_blob_detour_hint(*human_voice_effect__oneshotEvent, sound_detour_hint__delta, true, sound_detour_hint__sourceMeasurementSeq, age)
  if human_death_sound__event != null
    set_blob_detour_hint(*human_death_sound__event, sound_detour_hint__delta, true, sound_detour_hint__sourceMeasurementSeq, age)


[es(tag=sound, on_event=ParallelUpdateFrameDelayed, after=sound_begin_update_es, before=sound_end_update_es, REQUIRE=soundDetourHintSource)]
def sound_detour_hint_human_occlusion(evt : Event;
                                      sound_detour_hint__delta : float;
                                      sound_detour_hint__sourceMeasurementSeq : uint64;
                                      sound_detour_hint__sourceMeasurementTime : float;
                                      human_sound_occlusion__blob : SoundOcclusionBlob&)
  set_blob_detour_hint(human_sound_occlusion__blob, sound_detour_hint__delta, true,
    sound_detour_hint__sourceMeasurementSeq, get_sync_time() - sound_detour_hint__sourceMeasurementTime)
