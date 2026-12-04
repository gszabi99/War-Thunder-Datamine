from "%scripts/sqDagui/framework/gui_handlers.nut" import is_gui_handler_instance
from "%appGlobals/replays/replaySystemState.nut" import setReplaySystemField, setReplaySystemItem, resetReplaySystemScreen
from "%appGlobals/hud/spectatorState.nut" import isReplaySystemWindowOpened
from "math" import floor
from "string" import format
from "replays" import restartReplay, getReplayTotalTime, getCameraFov, setCameraFov, getFreeCameraInertia, setFreeCameraInertia, getFreeCameraZoomSpeed
  , setFreeCameraZoomSpeed, getFreeCameraMaxSpeed, setFreeCameraMaxSpeed, getFreeCameraMaxOrientSpeed, setFreeCameraMaxOrientSpeed, resetCameraRoll, turnOnFreeCamera
  , getEnabledDepthofField, setEnabledDepthofField, getNearDistance, getNearFadeDistance, getNearBlur, setNearDistances, setLinearBlend
  , getFarDistance, getFarFadeDistance, getFarBlur, setFarDistances, trackEditorLoadKeyTrack, trackEditorAddKey, trackEditorRemoveLastKey
  , trackEditorClearAllKeys, trackEditorJumpPrevKey, trackEditorJumpNextKey, trackEditorGetCurEditTime, trackEditorGetKeyNumber, trackEditorGetCurKeyTime, trackEditorGetCurKeyFov
  , trackEditorGetCurKeyRoll, getPlayKeysPosition, setPlayKeysPosition, getPlayKeysRotation, setPlayKeysRotation, getPlayKeysRoll, setPlayKeysRoll
  , getPlayKeysFov, setPlayKeysFov, is_replay_paused
from "%scripts/dagui_library.nut" import *
from "app" import pauseGame, isGamePaused, is_app_loaded
from "eventbus" import eventbus_subscribe
from "modules" import on_module_unload

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

local replayWindow = null
isReplaySystemWindowOpened.set(false)
let replayControlsMask = CtrlsInGui.CTRL_ALLOW_FLIGHT_MENU | CtrlsInGui.CTRL_ALLOW_MP_CHAT

on_module_unload(function(isClosing) {
  if (!isClosing) {
    isReplaySystemWindowOpened.set(false)
    return
  }
  let window = replayWindow
  replayWindow = null
  if (window?.tookPause && is_app_loaded())
    pauseGame(false)
})


let sliders = {
  rewind_slider = { getMax = @() floor(getReplayTotalTime() / 0.1), precision = 0.1 }
  free_camera_inertia_slider = { max = 1000, precision = 0.001, get = getFreeCameraInertia, set = setFreeCameraInertia }
  camera_fov_slider = { min = 1, max = 180, get = getCameraFov, set = setCameraFov }
  free_camera_zoom_speed_slider = { min = 1, max = 200, get = getFreeCameraZoomSpeed, set = setFreeCameraZoomSpeed }
  camera_max_speed_slider = { max = 1000000, precision = 0.001, get = getFreeCameraMaxSpeed, set = setFreeCameraMaxSpeed }
  camera_max_orient_speed_slider = { max = 2000, precision = 0.001, get = getFreeCameraMaxOrientSpeed,
    set = setFreeCameraMaxOrientSpeed }
  neardof_distance_slider = { max = 2500, get = getNearDistance }
  neardof_fade_distance_slider = { max = 50, get = getNearFadeDistance }
  neardof_blur_slider = { max = 1000, precision = 0.001, get = getNearBlur }
  fardof_distance_slider = { max = 2500, get = getFarDistance }
  fardof_fade_distance_slider = { max = 50, get = getFarFadeDistance }
  fardof_blur_slider = { max = 1000, precision = 0.001, get = getFarBlur }
}


let values = { rewind_slider = 0 }
local isSoftRender = false

let near_dof_ids = ["neardof_distance_slider", "neardof_fade_distance_slider", "neardof_blur_slider", "soft_render_checkbox"]
let far_dof_ids = ["fardof_distance_slider", "fardof_fade_distance_slider", "fardof_blur_slider"]

let checkboxes = {
  enable_dof_checkbox = { get = getEnabledDepthofField, set = setEnabledDepthofField }
  soft_render_checkbox = { get = @() isSoftRender, set = @(val) isSoftRender = val }
  linear_blend_checkbox = { get = @() true, set = setLinearBlend }
  play_keys_position = { get = getPlayKeysPosition, set = setPlayKeysPosition }
  play_keys_rotation = { get = getPlayKeysRotation, set = setPlayKeysRotation }
  play_keys_roll = { get = getPlayKeysRoll, set = setPlayKeysRoll }
  play_keys_fov = { get = getPlayKeysFov, set = setPlayKeysFov }
}

function updateCurKeyValues() {
  setReplaySystemField("trackTime", format("%.3f", trackEditorGetCurEditTime()))
  setReplaySystemField("keyIndex", trackEditorGetKeyNumber().tostring())
  setReplaySystemField("keyTime", format("%.3f", trackEditorGetCurKeyTime()))
  setReplaySystemField("keyFov", format("%.3f", trackEditorGetCurKeyFov()))
  setReplaySystemField("keyRoll", format("%.3f", trackEditorGetCurKeyRoll()))
}

let withKeyValues = @(action) function() {
  action()
  updateCurKeyValues()
}

let buttons = {
  rewind_button = @() restartReplay(values.rewind_slider)
  reset_camera_roll_button = resetCameraRoll
  add_key_button = withKeyValues(function() {
    trackEditorLoadKeyTrack()
    trackEditorAddKey()
  })
  remove_last_key_button = withKeyValues(trackEditorRemoveLastKey)
  clear_all_key_button = withKeyValues(trackEditorClearAllKeys)
  jump_prev_key = withKeyValues(trackEditorJumpPrevKey)
  jump_next_key = withKeyValues(trackEditorJumpNextKey)
}

let changeNearDistances = @() setNearDistances(values.neardof_distance_slider, values.neardof_fade_distance_slider,
  values.neardof_blur_slider, isSoftRender)
let changeFarDistances = @() setFarDistances(values.fardof_distance_slider, values.fardof_fade_distance_slider,
  values.fardof_blur_slider)

function publishSlider(id) {
  setReplaySystemItem(id, "value", floor(values[id] / (sliders[id]?.precision ?? 1) + 0.5))
  setReplaySystemItem(id, "text", values[id].tostring())
}

function onSlider(id, pos) {
  let slider = sliders?[id]
  if (slider == null)
    return
  values[id] <- pos * (slider?.precision ?? 1)
  slider?.set(values[id])
  publishSlider(id)
  if (near_dof_ids.contains(id))
    changeNearDistances()
  if (far_dof_ids.contains(id))
    changeFarDistances()
}

function onCheckbox(id, value) {
  let checkbox = checkboxes?[id]
  if (checkbox == null)
    return
  checkbox.set(value)
  setReplaySystemItem(id, "value", value)
  if (near_dof_ids.contains(id))
    changeNearDistances()
}

function initReplaySystemWindow() {
  let window = replayWindow
  turnOnFreeCamera()
  resetReplaySystemScreen()
  foreach (id, slider in sliders) {
    let maxPos = slider?.getMax() ?? slider.max
    
    values[id] <- slider?.get != null ? slider.get() : min(values[id], maxPos * slider.precision)
    setReplaySystemItem(id, "min", slider?.min ?? 0)
    setReplaySystemItem(id, "max", maxPos)
    publishSlider(id)
  }
  window.tookPause = !isGamePaused()
  pauseGame(true)

  
  setLinearBlend(true)
  foreach (id, checkbox in checkboxes)
    setReplaySystemItem(id, "value", checkbox.get())

  updateCurKeyValues()
}

function releaseReplaySystemWindow(explicitClose = false) {
  let window = replayWindow
  replayWindow = null
  isReplaySystemWindowOpened.set(false)
  if (is_app_loaded() && !is_replay_paused() && (explicitClose || (window?.tookPause && isGamePaused())))
    pauseGame(false)
}

let isReplaySystemHostedBy = @(host) replayWindow?.host == host

function releaseReplaySystemHost(host) {
  if (isReplaySystemHostedBy(host))
    releaseReplaySystemWindow()
}

let actions = freeze({
  slider = @(p) onSlider(p.id, p.value)
  checkbox = @(p) onCheckbox(p.id, p.value)
  button = @(p) buttons?[p.id]()
})

eventbus_subscribe("replaySystemScreen.action", function(p) {
  let host = replayWindow?.host
  if (isReplaySystemWindowOpened.get() && host == handlersManager.getActiveBaseHandler() && host?.isSceneActive())
    actions?[p.action](p)
})

function closeReplaySystemWindow(explicitClose) {
  if (replayWindow == null)
    return
  releaseReplaySystemWindow(explicitClose)
  handlersManager.onActiveHandlersChanged()
}

function closeReplaySystemForSpectator(spectator) {
  if (replayWindow?.spectator == spectator)
    closeReplaySystemWindow(false)
}

function toggleReplaySystemWindow(spectator) {
  if (replayWindow != null) {
    closeReplaySystemWindow(true)
    return
  }

  let host = handlersManager.getActiveBaseHandler()
  if (!is_gui_handler_instance(host, "BattleBase") || !host.isSceneActive())
    return
  let window = { host, spectator, tookPause = false }
  replayWindow = window
  try {
    initReplaySystemWindow()
  }
  catch (initializationError) {
    if (replayWindow == window)
      releaseReplaySystemWindow()
    throw initializationError
  }

  isReplaySystemWindowOpened.set(true)
  handlersManager.onActiveHandlersChanged()
}

return freeze({
  replayControlsMask
  isReplaySystemHostedBy
  releaseReplaySystemHost
  closeReplaySystemForSpectator
  toggleReplaySystemWindow
})
