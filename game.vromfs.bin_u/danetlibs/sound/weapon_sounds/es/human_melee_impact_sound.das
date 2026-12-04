require ecs
require soundSystem
require soundEvent
require weapon_sounds.modules.weapon_sounds_events
require sound_utils.modules.sound_physmat_common
require sound_utils.modules.sound_occlusion_common


[es(tag=sound)]
def human_melee_impact_sound(evt : CmdStartActionSfx;
                             human_melee_impact_sound__path : string;
                             human_weap__gunEids : EidList const?;
                             human_weap__currentGunSlot = -1;
                             human_sound_occlusion__blob : SoundOcclusionBlob const?)
  if has(evt.targetEid, "humanHitSound") || has(evt.targetEid, "human")
    return
  var smid = get_human_melee_impact_sound_material_id(evt.pmid)
  query(evt.targetEid) <| $ [es] (melee_impact_sound_material : string)
    smid = get_human_melee_impact_sound_material_id(melee_impact_sound_material)
  var path = human_melee_impact_sound__path
  if human_weap__gunEids != null && human_weap__currentGunSlot >= 0 && human_weap__currentGunSlot < length(*human_weap__gunEids)
    let gunEid = (*human_weap__gunEids)[human_weap__currentGunSlot]
    query(gunEid) <| $ [es] (meleeImpactSoundPath : string)
      path = meleeImpactSoundPath
  var handle = play("[mat={max(0, smid)}]{path}", "", prevent_wall_sound_occlusion(evt.pos, evt.norm, get_listener_pos()))
  if human_sound_occlusion__blob != null && is_valid_handle_value(*human_sound_occlusion__blob)
    attach_to_blob(handle, *human_sound_occlusion__blob)
  abandon(handle)
