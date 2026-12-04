module human_voice_effect_common shared

require ecs
require ecs.safe
require strings
require soundEvent
require sound_utils.modules.sound_player_common


def get_top_active_effect(active_effects : Object; all_ordered_effects : StringList) : string
  for effect in all_ordered_effects
    if active_effects[string(effect)] ?? false
      return string(effect)
  return ""


def has_human_voice_effect(active_effects : Object; effect : string) : bool
  return active_effects[effect] ?? false


def set_human_voice_effect(name : string; enable : bool; var active_effects : Object&; all_ordered_effects : StringList)
  if enable != (active_effects[name] ?? false)
    let isTop = name == get_top_active_effect(active_effects, all_ordered_effects)
    active_effects |> set(name, enable)
    return isTop || name == get_top_active_effect(active_effects, all_ordered_effects)
  return false


def set_human_voice_effect(name : string; enable : bool; var active_effects : Object&)
  if enable != (active_effects[name] ?? false)
    active_effects |> set(name, enable)


def raise_human_voice_effect(name : string; var active_effects : Object&)
  set_human_voice_effect(name, true, active_effects)


def clear_human_voice_effect(name : string; var active_effects : Object&)
  set_human_voice_effect(name, false, active_effects)


def get_voice_priority(desc : Object const?) : int
  return desc?.priority ?? 0


def private is_voice_listed(desc : Object const?; list : string; id : string; group : string) : bool
  if desc == null || empty(id)
    return false
  let ids = (*desc)[list] ?as Object
  return ids != null && (has(*ids, id) || (!empty(group) && has(*ids, group)))


def voice_wins(desc : Object const?; id : string; other : Object const?; other_id : string; other_is_state : bool) : bool
  let otherGroup = other_is_state ? "anyState" : "anyOneshot"
  let descGroup = other_is_state ? "anyOneshot" : ""
  if is_voice_listed(desc, "losesTo", other_id, otherGroup) || is_voice_listed(other, "winsOver", id, descGroup)
    return false
  if is_voice_listed(desc, "winsOver", other_id, otherGroup) || is_voice_listed(other, "losesTo", id, descGroup)
    return true
  return get_voice_priority(desc) > get_voice_priority(other)


def can_start_oneshot_voice(phrase : string;
                            desc : Object const?;
                            descs : Object;
                            state_id : string;
                            cur_oneshot_id : string) : bool
  if !empty(cur_oneshot_id)
    if phrase == cur_oneshot_id
      return false
    if !voice_wins(desc, phrase, get_desc(descs, cur_oneshot_id), cur_oneshot_id, false)
      return false
  return empty(state_id) || voice_wins(desc, phrase, get_desc(descs, state_id), state_id, true)


def get_voice_loc_path(human_voice_sound__path : Object&; locale : string) : Object const?
  return human_voice_sound__path["loc_{locale}"] ?as Object


def play_voice(desc_id : string;
               path_obj : Object;
               descs : Object;
               tags : Object;
               is_watched_sound : bool;
               pos : float3;
               locale : string;
               is_abandon : bool = true)
  let locPath = get_voice_loc_path(path_obj, locale)
  return play(desc_id, locPath != null ? *locPath : path_obj, descs, tags, is_watched_sound, pos, is_abandon)

def play_voice(desc_id : string;
               path_obj : Object;
               descs : Object;
               tags : Object;
               is_watched_sound : bool;
               pos : float3;
               id : uint;
               var group : SoundEventGroup&;
               locale : string)
  let locPath = get_voice_loc_path(path_obj, locale)
  return play(desc_id, locPath != null ? *locPath : path_obj, descs, tags, is_watched_sound, pos, id, group)
