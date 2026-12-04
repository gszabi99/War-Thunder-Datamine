options no_aot
options persistent_heap
require ecs
require DagorImgui
require %gameLibs.anim.motionMatching.debug.das.modules.mm_ui_common
require %gameLibs.anim.motionMatching.debug.das.modules.mm_ui_play_clips
require %gameLibs.anim.motionMatching.das.mm_events
require gameLibs.pufd_events.pufd_events
require imgui

require imgui/imgui_node_editor_boost
require daslib/safe_addr

[imgui_window(name="motion matching", group="Anim")]
def motion_matching_imgui_es()
  if IsWindowCollapsed()
    return

  if getSingletonEntity("motion_matching_imgui_state") == INVALID_ENTITY_ID
    createEntity("motion_matching_imgui_state")

  query() <| $ [es] (eid : EntityId; mm_imguiAnimcharEid : EntityId)
    restore_mm_game_state(eid, mm_imguiAnimcharEid)
    if mm_imguiAnimcharEid != INVALID_ENTITY_ID
      motion_matching_imgui(mm_imguiAnimcharEid, eid)
    else
      imgui::Text("Select any entity with MM component")

[es(tag=dev)]
def mm_choose_imgui_selected_entity(act : ParallelUpdateFrameDelayed;
                                    var mm_imguiAnimcharEid : EntityId&;
                                    var mm_clips_history : IPoint2List;
                                    var mm_clips_historyIndex : int2&;
                                    var mm_clips__pausedHistoryIdx : int&)
  var mmEntity = INVALID_ENTITY_ID
  query() <| $ [es(REQUIRE=(watchedByPlr, motion_matching__controller))] (eid : EntityId)
    mmEntity = eid
  
  query() <| $ [es(REQUIRE=(daeditor__selected, motion_matching__controller))] (eid : EntityId)
    mmEntity = eid
  if mmEntity != mm_imguiAnimcharEid
    clear_clips_history(mm_clips_history, mm_clips_historyIndex, mm_clips__pausedHistoryIdx)
  mm_imguiAnimcharEid = mmEntity

[es(tag=dev, before=(motion_matching_job_es, disable_mm_for_debug_lock_anim_state))]
def mm_enable_for_animation_player(act : ParallelUpdateFrameDelayed;
                                   mm_imguiAnimcharEid : EntityId;
                                   mm_clips_animationPlayMode : int;
                                   var mm_clips__presetForcedEid : EntityId&)
  let characterEid = mm_clips_animationPlayMode != int(AnimationPlayMode.DISABLED) ? mm_imguiAnimcharEid : INVALID_ENTITY_ID
  if mm_clips__presetForcedEid != characterEid
    query(mm_clips__presetForcedEid) <| $ [es] (var motion_matching__presetIdx : int&)
      motion_matching__presetIdx = -1 
    mm_clips__presetForcedEid = characterEid
  query(characterEid) <| $ [es] (var motion_matching__enabled : bool&;
                                 var motion_matching__presetIdx : int&)
    motion_matching__enabled = true
    motion_matching__presetIdx = 0 

[es(tag=dev, on_event=InvalidateAnimationDataBase)]
def mm_clear_clips_progress_and_history(evt : Event;
                                        var mm_clips_clipProgress : IntList;
                                        var mm_clips_history : IPoint2List;
                                        var mm_clips_historyIndex : int2&;
                                        var mm_clips__pausedHistoryIdx : int&)
  resize(mm_clips_clipProgress, 0)
  clear_clips_history(mm_clips_history, mm_clips_historyIndex, mm_clips__pausedHistoryIdx)

[es(REQUIRE=animchar__lockAnimStateChange)]
def disable_mm_for_debug_lock_anim_state(evt : ParallelUpdateFrameDelayed; var motion_matching__enabled : bool&)
  motion_matching__enabled = false
