from "%scripts/langUtils/textFormat.nut" import decimalFormat
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unlocks/unlocksModule.nut" import getMultiStageLocId
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_HUD_VISIBLE_STREAKS
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/options/options.nut" import get_gui_option_in_mode
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "string" import format
from "loading" import loading_play_voice
from "replays" import is_replay_playing
from "eventbus" import eventbus_subscribe
from "dagor.time" import get_time_msec
from "math" import max
from "%scripts/dagui_library.nut" import *
from "%globalScripts/battleMetaConsts.nut" import *
from "%appGlobals/hud/topCenterState.nut" import streakView, isStreakSlotOpen

const STREAK_LIFE_TIME = 5.0
const STREAK_DELAY_TIME = 0.5
const STREAK_QUEUE_TIME_FACTOR = 3.0

enum hudStreakState {
  EMPTY
  ACTIVE
  DELAY_BETWEEN_STREAKS
}

local stateTimeLeft = 0
let streakQueue = []
local streakState = hudStreakState.EMPTY
local viewShownMsec = 0

function getTimeMultiplier() {
  return streakQueue.len() > 0 ? STREAK_QUEUE_TIME_FACTOR : 1.0
}


function speedUpStreakFade() {
  if (streakState != hudStreakState.ACTIVE)
    return
  let view = streakView.get()
  
  let now = get_time_msec()
  let shownSec = (now - viewShownMsec) / 1000.0
  let shownPart = shownSec >= view.fadeSec ? 1.0 : shownSec / view.fadeSec
  viewShownMsec = now
  streakView.set({
    ...view
    id = view.id + 1
    fadeFrom = view.fadeFrom * (1.0 - shownPart * shownPart * shownPart)
    fadeSec = max(view.fadeSec - shownSec, 0.0) / getTimeMultiplier()
  })
}

function isStreaksAvailable() {
  return !is_replay_playing()
}

function streakPlaySound(streakId) {
  if (!hasFeature("streakVoiceovers"))
    return
  let unlockBlk = getUnlockById(streakId)
  if (!unlockBlk)
    return

  if (unlockBlk?.isAfterFlight)
    get_cur_gui_scene()?.playSound("streak_mission_complete")
  else if (unlockBlk?.sound)
    loading_play_voice(unlockBlk.sound, true)
}

function showNextStreak() {
  if (!streakQueue.len())
    return false

  let streak = streakQueue.remove(0)
  viewShownMsec = get_time_msec()
  streakView.set({
    id = 1
    header = streak.header
    score = streak.score
    iconLayers = LayersIcon.getIconLayers($"streak_{streak.id}")
    fadeFrom = 1.0
    fadeSec = STREAK_LIFE_TIME / getTimeMultiplier()
  })
  streakPlaySound(streak.id)
  return true
}

function updateStreakView() {
  if (streakState != hudStreakState.ACTIVE)
    streakView.set(null)
  isStreakSlotOpen.set(streakState == hudStreakState.ACTIVE
    || (streakState == hudStreakState.DELAY_BETWEEN_STREAKS && streakQueue.len() > 0))
}

function clearStreaks() {
  stateTimeLeft = 0
  streakState = hudStreakState.EMPTY
  streakQueue.clear()
  updateStreakView()
}

function checkNextState() {
  if (stateTimeLeft > 0)
    return

  let wasState = streakState
  if (streakState == hudStreakState.ACTIVE) {
    streakState = hudStreakState.DELAY_BETWEEN_STREAKS
    stateTimeLeft = STREAK_DELAY_TIME
  }
  else if (streakState == hudStreakState.EMPTY || streakState == hudStreakState.DELAY_BETWEEN_STREAKS) {
    if (showNextStreak()) {
      streakState = hudStreakState.ACTIVE
      stateTimeLeft = STREAK_LIFE_TIME
    }
    else
      streakState = hudStreakState.EMPTY
  }

  if (wasState != streakState)
    updateStreakView()
}

function addStreak(id, header, score) {
  if (!isStreaksAvailable())
    return
  if (!get_gui_option_in_mode(USEROPT_HUD_VISIBLE_STREAKS, OPTIONS_MODE_GAMEPLAY, true)) {
    streakQueue.clear()
    return
  }

  streakQueue.append({ id = id, header = header, score = score })
  checkNextState()

  if (streakQueue.len() == 1)
    speedUpStreakFade()
}

function onUpdateStreaks(dt) {
  if (stateTimeLeft <= 0)
    return

  stateTimeLeft -= dt * getTimeMultiplier()

  if (stateTimeLeft <= 0)
    checkNextState()
}

function getLocForStreak(StreakNameType, name, stageparam, playerNick = "", colorId = 0) {
  let stageId = getMultiStageLocId(name, stageparam)
  let isMyStreak = StreakNameType == SNT_MY_STREAK_HEADER
  local text = ""
  if (isMyStreak)
    text = loc($"streaks/{stageId}")
  else { 
    text = loc($"streaks/{stageId}/other")
    if (text == "")
      text = format(loc("streaks/default/other"), loc($"streaks/{stageId}"))
  }

  if (stageparam)
    text = format(text, stageparam)
  if (!isMyStreak && colorId != 0)
    text = format("\x1b%03d%s\x1b %s", colorId, getPlayerName(playerNick), text)
  return text
}





function add_streak_message(data) { 
  let { header, wp, exp, id = "" } = data
  let messageArr = []
  if (wp)
    messageArr.append(loc("warpoints/received/by_param", {
      sign  = "+"
      value = decimalFormat(wp)
    }))
  if (exp)
    messageArr.append(loc("exp_received/by_param", { value = decimalFormat(exp) }))

  broadcastEvent("StreakArrived", { id })
  addStreak(id, header, loc("ui/comma").join(messageArr, true))
}

eventbus_subscribe("add_streak_message", @(p) add_streak_message(p))


clearStreaks()

registerForNativeCall("get_loc_for_streak", getLocForStreak)

return freeze({
  add_streak_message
  getLocForStreak
  clearStreaks
  onUpdateStreaks
})