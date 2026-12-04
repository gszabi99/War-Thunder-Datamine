options no_aot
module mm_ui_play_clips shared

require ecs
require ECSGlobalTags
require DagorTime
require DagorConsole
require DagorDataBlock
require DagorSystem
require MotionMatching
require imgui
require imgui/imgui_boost
require daslib/safe_addr
require daslib/static_let
require %gameLibs.anim.motionMatching.debug.das.modules.mm_ui_imgui_helpers

enum AnimationPlayMode : int
  DISABLED = 0
  ON_PAUSE = 1
  CONTINUOUS = 2

def restore_mm_game_state(imgui_state_eid : EntityId; still_played_eid : EntityId)
  query(imgui_state_eid) <| $ [es] (var mm_clips__savedCharacterEid : EntityId&;
                                    mm_clips__savedDataBaseEid : EntityId;
                                    mm_clips__savedRootSynchronization : bool;
                                    mm_clips__savedRootClamping : bool;
                                    mm_clips__savedFootLockerEnabled : bool)
    if mm_clips__savedCharacterEid == still_played_eid || mm_clips__savedCharacterEid == INVALID_ENTITY_ID
      return
    query(mm_clips__savedCharacterEid) <| $ [es] (var motion_matching__controller : MotionMatchingController)
      motion_matching__controller.rootSynchronization = mm_clips__savedRootSynchronization
      motion_matching__controller.rootClamping = mm_clips__savedRootClamping
    change_foot_locker_state(mm_clips__savedFootLockerEnabled, mm_clips__savedDataBaseEid)
    mm_clips__savedCharacterEid = INVALID_ENTITY_ID

def change_foot_locker_state(enable : bool; data_base_eid : EntityId)
  query(data_base_eid) <| $ [es] (main_database__footLockerCtrlName : string;
                                  var dataBase : AnimationDataBase)
    if dataBase.footLockerParamId >= 0
      let footLockerPBCIdx = get_post_blend_controller_idx(dataBase, main_database__footLockerCtrlName)
      dataBase |> changePBCWeightOverride(footLockerPBCIdx, enable ? 1f : 0f)
      query() <| $ [es] (var mm_params__footLockerEnabled : bool&)
        mm_params__footLockerEnabled = enable

def history_slider(imgui_state_eid : EntityId; data_base : AnimationDataBase const?; var clip_frame_pair : int2&)
  query(imgui_state_eid) <| $ [es] (mm_clips_history : IPoint2List;
                                    var mm_clips_historyIndex : int2&)
    let historyLen = length(mm_clips_history)
    if historyLen > 0
      imgui::Text("History: ")
      imgui::SameLine()
      let currentIndex = (mm_clips_historyIndex.x + historyLen + mm_clips_historyIndex.y) % historyLen
      let clipId = mm_clips_history[currentIndex].x
      let frameId = mm_clips_history[currentIndex].y
      var v = (mm_clips_historyIndex.x + historyLen) % historyLen + 1
      var playAnim = false
      if imgui::Button("+##history") && v < historyLen
        v++
        playAnim = true
      imgui::SameLine()
      if imgui::Button("-##history") && v > 1
        v--
        playAnim = true
      imgui::SameLine()
      if imgui::SliderInt("##history", safe_addr(v), 1, historyLen)
        playAnim = true
      if playAnim
        mm_clips_historyIndex.x = v - 1
        let newIndex = (mm_clips_historyIndex.x + historyLen + mm_clips_historyIndex.y) % historyLen
        clip_frame_pair = mm_clips_history[newIndex]
      imgui::SameLine()
      imgui::Text("{data_base.clips[clipId].name} frame={frameId}")

def get_clip_id_by_name(data_base : AnimationDataBase const?; name : string)
  for i in range(length(data_base.clips))
    if name == data_base.clips[i].name
      return i
  return -1

def set_time_speed(time_speed : float)
  
  dgs_get_settings() |> datablock_get_block("animReplay") <| $(blk)
    let timeSpeedCommand = blk |> datablock_getStr("timeSpeedCommand", "app.timeSpeed")
    console_command("{timeSpeedCommand} {time_speed}")

def clear_clips_history(var history : IPoint2List; var history_index : int2&; var paused_history_idx : int&)
  clear(history)
  history_index = int2(-1, 0)
  paused_history_idx = -1

def pause_on_transition(imgui_state_eid : EntityId; data_base : AnimationDataBase const?)
  query(imgui_state_eid) <| $ [es] (var mm_clips__pauseOnTransitionFrom : das_string&;
                                    var mm_clips__pauseOnTransitionFromIdx : int&;
                                    var mm_clips__pauseOnTransitionTo : das_string&;
                                    var mm_clips__pauseOnTransitionToIdx : int&;
                                    var mm_clips__pausedOnTransition : bool&;
                                    var mm_clips__pausedHistoryIdx : int&;
                                    var mm_visualization__prevTransitionClipIdx : int&;
                                    var mm_visualization__prevTransitionFrameIdx : int&;
                                    mm_clips_history : IPoint2List;
                                    mm_clips_historyIndex : int2)
    imgui::Text("Pause on transition")
    imgui::Text("From")
    imgui::SameLine()
    imgui_input_text("##From", mm_clips__pauseOnTransitionFrom)
    if data_base != null && !imgui::IsItemActive()
      mm_clips__pauseOnTransitionFromIdx = get_clip_id_by_name(data_base, string(mm_clips__pauseOnTransitionFrom))
    if mm_clips__pauseOnTransitionFromIdx >= 0
      imgui::SameLine()
      TextColored(float4(1., 1., 1., 1.), "Clip idx = {mm_clips__pauseOnTransitionFromIdx}")
    elif !empty(mm_clips__pauseOnTransitionFrom) && !imgui::IsItemActive()
      imgui::SameLine()
      TextColored(float4(1., 0., 0., 1.), "Not found")
    imgui::Text("To")
    imgui::SameLine()
    imgui_input_text("##To", mm_clips__pauseOnTransitionTo)
    if data_base != null && !imgui::IsItemActive()
      mm_clips__pauseOnTransitionToIdx = get_clip_id_by_name(data_base, string(mm_clips__pauseOnTransitionTo))
    if mm_clips__pauseOnTransitionToIdx >= 0
      imgui::SameLine()
      TextColored(float4(1., 1., 1., 1.), "Clip idx = {mm_clips__pauseOnTransitionToIdx}")
    elif !empty(mm_clips__pauseOnTransitionTo) && !imgui::IsItemActive()
      imgui::SameLine()
      TextColored(float4(1., 0., 0., 1.), "Not found")
    if mm_clips__pausedOnTransition && imgui::Button("unpause")
      set_time_speed(1f)
      mm_clips__pausedOnTransition = false
      mm_visualization__prevTransitionClipIdx = -1
      mm_visualization__prevTransitionFrameIdx = -1
    let historyLen = length(mm_clips_history)
    if historyLen < 2 || mm_clips_historyIndex.y == mm_clips__pausedHistoryIdx
      return
    mm_clips__pausedHistoryIdx = -1
    let curClipFrame = mm_clips_history[(mm_clips_historyIndex.y + historyLen - 1) % historyLen]
    let prevClipFrame = mm_clips_history[(mm_clips_historyIndex.y + historyLen - 2) % historyLen]
    if curClipFrame.x == prevClipFrame.x && (prevClipFrame.y + 1) % data_base.clips[curClipFrame.x].tickDuration == curClipFrame.y
      return 
    if ((mm_clips__pauseOnTransitionFromIdx == prevClipFrame.x && mm_clips__pauseOnTransitionToIdx == curClipFrame.x) ||
        (mm_clips__pauseOnTransitionFromIdx == prevClipFrame.x && empty(mm_clips__pauseOnTransitionTo)) ||
        (empty(mm_clips__pauseOnTransitionFrom) && mm_clips__pauseOnTransitionToIdx == curClipFrame.x))
      mm_visualization__prevTransitionClipIdx = prevClipFrame.x
      mm_visualization__prevTransitionFrameIdx = prevClipFrame.y
      set_time_speed(0f)
      mm_clips__pausedOnTransition = true
      mm_clips__pausedHistoryIdx = mm_clips_historyIndex.y

def history_section(imgui_state_eid : EntityId; data_base : AnimationDataBase const?; var clip_frame_pair : int2&)
  if imgui::CollapsingHeader("History")
    history_slider(imgui_state_eid, data_base, clip_frame_pair)
    pause_on_transition(imgui_state_eid, data_base)
    imgui::Separator()

def available_animation_sliders(data_base : AnimationDataBase const?;
                                controller : MotionMatchingController;
                                animation_play_mode : int;
                                var clip_progress : IntList;
                                var anim_play_speed : float&;
                                var clip_frame_pair : int2&)
  static_let <|
    var animationPlaySpeed = 1f
  static_let_finalize <|
    var clipFilter = new ImGuiTextFilter

  if safe_slider("animation play speed", animationPlaySpeed, 0f, 2f) && animation_play_mode == int(AnimationPlayMode.CONTINUOUS)
    anim_play_speed = animationPlaySpeed
    set_time_speed(animationPlaySpeed)
  imgui::Text("Filter:")
  imgui::SameLine()
  *clipFilter |> Draw("##clipFilter")

  imgui::BeginChild("animation_list", float2(0, 0), ImGuiChildFlags.None, ImGuiWindowFlags.None)
  resize(clip_progress, length(data_base.clips))
  let curClipIdx = controller |> hasActiveAnimation() ? controller |> getCurrentClip() : -1
  for clip, clipIdx in data_base.clips, iter_range(data_base.clips)
    if !(*clipFilter |> PassFilter(string(clip.name)))
      continue
    if animation_play_mode != int(AnimationPlayMode.DISABLED) && curClipIdx == clipIdx
      clip_progress[clipIdx] = controller |> getCurrentFrame()
      if !clip.looped && anim_play_speed > 0.0f && int(clip_progress[clipIdx]) == clip.tickDuration - 1
        clip_frame_pair = int2(clipIdx, 0)
    let curProgress = int(clip_progress[clipIdx])
    if imgui::Button("+##{clipIdx}")
      clip_frame_pair = int2(clipIdx, (curProgress + 1) % clip.tickDuration)
      anim_play_speed = 0.0f
    imgui::SameLine()
    if imgui::Button("-##{clipIdx}")
      clip_frame_pair = int2(clipIdx, curProgress - 1 >= 0 ? curProgress - 1 : clip.tickDuration - 1)
      anim_play_speed = 0.0f
    imgui::SameLine()
    if imgui::Button("play##{clipIdx}")
      clip_frame_pair = int2(clipIdx, curProgress)
      anim_play_speed = animationPlaySpeed
    imgui::SameLine()

    var v = int(curProgress)
    SetNextItemWidth(150.f)
    if imgui::SliderInt("{clip.name}", safe_addr(v), 0, clip.tickDuration - 1)
      clip_frame_pair = int2(clipIdx, v)
      anim_play_speed = 0.0f
  imgui::EndChild()

def track_history(imgui_state_eid : EntityId; controller : MotionMatchingController)
  if controller |> hasActiveAnimation()
    query(imgui_state_eid) <| $ [es] (var mm_clips_history : IPoint2List;
                                      var mm_clips_historyIndex : int2&)
      let maxHistorySize = 4096
      var prevValue = int2(-1, -1)
      let historyLen = length(mm_clips_history)
      if historyLen > 0
        prevValue = mm_clips_history[(mm_clips_historyIndex.y + historyLen - 1) % historyLen]
      let value = int2(controller |> getCurrentClip(), controller |> getCurrentFrame())
      if prevValue != value
        if historyLen < maxHistorySize
          mm_clips_history |> push(value)
          mm_clips_historyIndex.y = historyLen + 1
        else
          mm_clips_historyIndex.y = mm_clips_historyIndex.y % maxHistorySize
          mm_clips_history[mm_clips_historyIndex.y] = value
          mm_clips_historyIndex.y++

def play_clips(character_eid : EntityId; data_base_eid : EntityId; imgui_state_eid : EntityId)
  static_let <|
    var lockRootNode = false
    var enableFootLocker = false
  query(character_eid) <| $ [es] (var motion_matching__controller : MotionMatchingController;
                                  var motion_matching__updateProgress : float&)
    query(imgui_state_eid) <| $ [es] (var mm_clips_clipProgress : IntList;
                                      var mm_clips_animationPlaySpeed : float&;
                                      var mm_clips_animationPlayMode : int&;
                                      var mm_clips__savedCharacterEid : EntityId&;
                                      var mm_clips__savedDataBaseEid : EntityId&;
                                      var mm_clips__savedRootSynchronization : bool&;
                                      var mm_clips__savedRootClamping : bool&;
                                      var mm_clips__savedFootLockerEnabled : bool&;
                                      mm_params__footLockerEnabled : bool)
      if imgui::BeginTabItem("clips")
        assume dataBase = motion_matching__controller.dataBase
        if motion_matching__controller |> hasActiveAnimation()
          let currentClip = motion_matching__controller |> getCurrentClip()
          imgui::Text("Current clip: ")
          imgui::SameLine()
          var currentFrame = motion_matching__controller |> getCurrentFrame()
          imgui::SliderInt("{dataBase.clips[currentClip].name}##display", safe_addr(currentFrame), 1, dataBase.clips[currentClip].tickDuration)
          imgui::Separator()

        var clipFramePair = int2(-1, -1)
        history_section(imgui_state_eid, dataBase, clipFramePair)
        if !ecs_has_tag("tools") 
          safe_checkbox("lock root node", lockRootNode)
          imgui::SameLine()
          safe_checkbox("foot locker", enableFootLocker)
        available_animation_sliders(dataBase, motion_matching__controller, mm_clips_animationPlayMode,
                                    mm_clips_clipProgress, mm_clips_animationPlaySpeed, clipFramePair)
        if clipFramePair != int2(-1, -1)
          motion_matching__controller |> clearAnimations()
          motion_matching__controller |> playAnimation(clipFramePair.x, clipFramePair.y, false)
          mm_clips_animationPlayMode = mm_clips_animationPlaySpeed > 0.0f ? int(AnimationPlayMode.CONTINUOUS) : int(AnimationPlayMode.ON_PAUSE)
          set_time_speed(mm_clips_animationPlaySpeed)
          if ecs_has_tag("tools") 
            query(data_base_eid) <| $ [es] (var main_database__perFrameLimit : int&)
              main_database__perFrameLimit = 0
        if mm_clips_animationPlayMode != int(AnimationPlayMode.DISABLED)
          motion_matching__updateProgress = -1.0f 
          if mm_clips__savedCharacterEid != character_eid
            mm_clips__savedCharacterEid = character_eid
            mm_clips__savedDataBaseEid = data_base_eid
            mm_clips__savedRootSynchronization = motion_matching__controller.rootSynchronization
            mm_clips__savedRootClamping = motion_matching__controller.rootClamping
            mm_clips__savedFootLockerEnabled = mm_params__footLockerEnabled
          motion_matching__controller.rootClamping = false
          motion_matching__controller.rootSynchronization = lockRootNode
          change_foot_locker_state(enableFootLocker, data_base_eid)
        imgui::EndTabItem()
      elif mm_clips_animationPlayMode != int(AnimationPlayMode.DISABLED) 
        mm_clips_animationPlayMode = int(AnimationPlayMode.DISABLED)
        restore_mm_game_state(imgui_state_eid, INVALID_ENTITY_ID)
        set_time_speed(1f)
        if ecs_has_tag("tools")
          query(data_base_eid) <| $ [es] (var main_database__perFrameLimit : int&)
            main_database__perFrameLimit = -1

      if mm_clips_animationPlayMode == int(AnimationPlayMode.DISABLED)
        track_history(imgui_state_eid, motion_matching__controller)