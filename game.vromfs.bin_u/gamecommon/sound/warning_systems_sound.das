require ecs
require Unit
require soundEvent
require WTHangar
require Sound
require %game.events
require %game.sound.sound_events


[es(tag=sound, on_appear, REQUIRE=(controlledHero, unit__ref))]
def warning_systems_sound_appear_es(evt : Event;
                                    eid : EntityId)
  if is_in_hangar() || has(eid, "warning_systems_sound__state")
    return
  addSubTemplate(eid, "warning_systems_sound")


def private get_warning_system_sound_name(eid : EntityId; sfx : WarningSystemSfx; path : das_string) : string
  let name = get_warning_system_sfx_name(eid, sfx)
  return name != "" && has(name, string(path)) ? name : ""


[es(tag=sound, on_appear, on_event=EventWarningSystemsSfxReload)]
def warning_systems_sound_init_es(evt : Event;
                                  eid : EntityId;
                                  warning_systems_sound__path : das_string;
                                  var warning_systems_sound__rwrName : das_string&;
                                  var warning_systems_sound__lwsName : das_string&;
                                  var warning_systems_sound__mlwsName : das_string&;
                                  var warning_systems_sound__rwrEvent : SoundEvent&;
                                  var warning_systems_sound__lwsEvent : SoundEvent&;
                                  var warning_systems_sound__mlwsEvent : SoundEvent&)
  warning_systems_sound__rwrName := get_warning_system_sound_name(eid, WarningSystemSfx.RWR, warning_systems_sound__path)
  warning_systems_sound__lwsName := get_warning_system_sound_name(eid, WarningSystemSfx.LWS, warning_systems_sound__path)
  warning_systems_sound__mlwsName := get_warning_system_sound_name(eid, WarningSystemSfx.MLWS, warning_systems_sound__path)
  abandon(warning_systems_sound__rwrEvent)
  abandon(warning_systems_sound__lwsEvent)
  abandon(warning_systems_sound__mlwsEvent)


[es(tag=sound, on_disappear, REQUIRE=(controlledHero, warning_systems_sound__state))]
def warning_systems_sound_disappear_es(evt : Event;
                                       eid : EntityId)
  removeSubTemplate(eid, "warning_systems_sound")


def private update_warning_system_sound(var event : SoundEvent&; path, name : das_string; volume : float) : bool
  if volume <= 0.0
    abandon(event)
    return false
  if !is_playing(event)
    if name == ""
      return false
    event.abandonOnReset = true
    event |> play("{path}/{name}")
    if !is_playing(event)
      return false
  event |> set_var_optional("volume", volume)
  return true


[es(tag=sound, after=update_unit_sensors_es, REQUIRE=controlledHero)]
def warning_systems_sound_update_es(act : ParallelUpdateFrameDelayed;
                                    unit__ref : UnitRef;
                                    var warning_systems_sound__state : WarningSystemsSfxState&;
                                    warning_systems_sound__path : das_string;
                                    warning_systems_sound__rwrName : das_string;
                                    warning_systems_sound__lwsName : das_string;
                                    warning_systems_sound__mlwsName : das_string;
                                    var warning_systems_sound__rwrEvent : SoundEvent&;
                                    var warning_systems_sound__lwsEvent : SoundEvent&;
                                    var warning_systems_sound__mlwsEvent : SoundEvent&)
  let unit = unit__ref.unit
  let isActive = unit != null && unit.isAlive && !unit.isDelayed
  let rwrVolume = isActive ? warning_systems_sound__state.rwrVolume : 0.0
  let lwsVolume = isActive ? warning_systems_sound__state.lwsVolume : 0.0
  let mlwsVolume = isActive ? warning_systems_sound__state.mlwsVolume : 0.0
  warning_systems_sound__state.rwrVolume = 0.0
  warning_systems_sound__state.lwsVolume = 0.0
  warning_systems_sound__state.mlwsVolume = 0.0

  if update_warning_system_sound(warning_systems_sound__rwrEvent, warning_systems_sound__path, warning_systems_sound__rwrName, rwrVolume)
    warning_systems_sound__rwrEvent |> set_var_optional("track", warning_systems_sound__state.rwrTrack ? 1.0 : 0.0)
    warning_systems_sound__rwrEvent |> set_var_optional("launch", warning_systems_sound__state.rwrLaunch ? 1.0 : 0.0)
    warning_systems_sound__rwrEvent |> set_var_optional("new", warning_systems_sound__state.rwrNew ? 1.0 : 0.0)

  update_warning_system_sound(warning_systems_sound__lwsEvent, warning_systems_sound__path, warning_systems_sound__lwsName, lwsVolume)
  update_warning_system_sound(warning_systems_sound__mlwsEvent, warning_systems_sound__path, warning_systems_sound__mlwsName, mlwsVolume)
