module human_sound_geomtree_nodes_common shared

require ecs
require AnimV20
require soundSystem
require GeomNodeTree
require DagorMath
require sound_utils.modules.sound_occlusion_common


def get_human_voice_3d_pos(is_watched_sound : bool; transform : float3x4; head_node_id  : int; animchar : AnimcharBaseComponent const?)
  if is_watched_sound
    return get_listener_pos()
  let pos = head_node_id >= 0 && animchar != null ? geomtree_getNodeWpos(*(*animchar).nodeTree, head_node_id) : transform[3]
  return prevent_wall_sound_occlusion(pos, transform[1])


def get_human_voice_local_pos(transform : float3x4; head_node_id : int; animchar : AnimcharBaseComponent const?)
  if head_node_id >= 0 && animchar != null
    return inverse(transform) * geomtree_getNodeWpos(*(*animchar).nodeTree, head_node_id)
  return float3()


def get_human_pelvis_pos(transform : float3x4; pelvis_node_id : int; animchar : AnimcharBaseComponent&; fallback_up_offset : float = 0.)
  if pelvis_node_id >= 0
    return geomtree_getNodeWpos(*animchar.nodeTree, pelvis_node_id)
  return transform[3] + transform[1] * fallback_up_offset


def get_human_voice_3d_pos(is_watched_sound : bool; transform : float3x4; head_node_id  : int; animchar : AnimcharBaseComponent&)
  if is_watched_sound
    return get_listener_pos()
  let pos = head_node_id >= 0 ? geomtree_getNodeWpos(*animchar.nodeTree, head_node_id) : transform[3]
  return prevent_wall_sound_occlusion(pos, transform[1])
