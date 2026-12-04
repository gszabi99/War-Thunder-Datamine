module vehicle_sound_occlusion_common shared

require ecs
require soundEvent


def update_vehicle_sound_occlusion_blob(transform : float3x4;
                                        is_watched_sound : bool;
                                        is_alive : bool;
                                        blob_radius : float;
                                        var blob : SoundOcclusionBlob&)

  let shouldPlay = !is_watched_sound && is_alive
  if shouldPlay
    let pos = transform[3] + transform[1] * blob_radius
    if is_valid_handle_value(blob)
      set_pos(blob, pos)
    else
      blob |> create_blob(pos, blob_radius)
  elif is_valid_handle_value(blob)
    blob |> delete_blob()


def attach_to_vehicle_blob(handle : auto&; vehicle_eid : EntityId)
  query(vehicle_eid) <| $ [es] (transform : float3x4;
                                is_watched_sound : bool;
                                vehicle_sound_occlusion__radius : float;
                                var vehicle_sound_occlusion__blob : SoundOcclusionBlob&;
                                isAlive : bool = true)
    update_vehicle_sound_occlusion_blob(transform, is_watched_sound, isAlive, vehicle_sound_occlusion__radius, vehicle_sound_occlusion__blob)
    if is_valid_handle_value(vehicle_sound_occlusion__blob)
      attach_to_blob(handle, vehicle_sound_occlusion__blob)
