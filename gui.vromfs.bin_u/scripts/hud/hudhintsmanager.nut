import "%scripts/g_listener_priority.nut" as g_listener_priority
import "DataBlock" as DataBlock
from "%scripts/hud/hudElementsAabb.nut" import getHudElementAabb, dmPanelStatesAabb
from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/hud/hudHints.nut" import getHintSeenCount, increaseHintShowCount, resetHintShowCount, getHintSeenTime, getHintByShowEvent
from "%scripts/hud/unitHudController.nut" import getCurrentHud
from "%scripts/hud/hudState.nut" import isPlayerAlive
from "%sqStdLibs/helpers/u.nut" import isNull
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "chard" import get_charserver_time_sec
from "dagor.time" import get_time_msec
from "hudState" import getHudUnitType
from "gameplayBinding" import isInFlight
from "console" import register_command
from "eventbus" import eventbus_subscribe
from "scriptRespondent" import registerRespondent
from "mission" import get_game_mode
from "dagor.workcycle" import deferOnce, resetTimeout, clearTimer
from "%scripts/dagui_natives.nut" import set_hint_options_by_blk, disable_hint, set_option_hint_enabled
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/hud/hudConsts.nut" import HINT_INTERVAL
from "%appGlobals/hud/hudHintsState.nut" import hudHintNests, hudHintNestPlaces, HINT_HIDE_SEC
from "%appGlobals/hud/displayTimerRecord.nut" import mkTimerRing, countdownEnd
from "%appGlobals/hud/actionBarViewState.nut" import actionBarBoxes
from "%scripts/controls/aircraftHelpers.nut" import getCurrentHelpersMode

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { g_hud_hints } = require("%scripts/hud/hudHints.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

enum HintShowState {
  NOT_MATCH = 0
  SHOW_HINT = 1
  DISABLE   = 2
}

let activeHints = persist("activeHints", @() [])
foreach (hintData in activeHints) 
  hintData.hint = g_hud_hints.getByName(hintData.hint.name)

hudHintNests.set(hudHintNests.get().map(@(list) list.filter(@(e) !e?.isHiding)))


const hintNestAnchors = { warning_hints = "unitColumn", naval_top_hints = "unitColumn",
  reward_hints = "unitColumn", actionbar_hints = "hintBlock", common_priority_hints = "hintBlock",
  mission_action_hints = "hintBlock", tutorial_hints = "hintBlock", infantry_crosshair_hints = "hintBlock",
  mission_hints = "hintNest", minor_priority_hints = "hintNest" }

local ownerHandler = null
local hintIdx = 0 
local isSubscribed = false

let lastShowedTimeDict = {} 
let delayedShowTimers = {} 
let filterHints = {}

let actionBarLeft = Computed(@() actionBarBoxes.get()?.bar.pos[0])

function updateWidgets() {
  handlersManager.updateWidgets()
}


let lifeTimerId = @(hint) $"hudHintLife{hint.name}"
let delayTimerId = @(name) $"hudHintDelay{name}"

function resetHintTimers() {
  foreach (hintData in activeHints)
    clearTimer(lifeTimerId(hintData.hint))
  foreach (name, _ in delayedShowTimers)
    clearTimer(delayTimerId(name))
  delayedShowTimers.clear()
}

function isHintDisabledByUnitTags(hint) {
  if (hint.disabledByUnitTags == null)
    return false

  let unit = getPlayerCurUnit()
  if (unit == null)
    return false

  return hint.disabledByUnitTags.findvalue(@(v) unit.tags.contains(v)) != null
}

let findActiveHintFromSameGroup = @(hint)
  activeHints.findvalue(@(hintData) hint.hintType.isSameReplaceGroup(hintData.hint, hint))

function isHintNestEmpty(hint) {
  return activeHints.findvalue(
    @(hintData) hintData.hint != hint && hintData.hint.hintType == hint.hintType) == null
}

function addToList(hint, eventData) {
  activeHints.append({
    hint = hint
    hintObjId = null
    addTime = get_time_msec()
    eventData = eventData
  })

  let addedHint = activeHints?[activeHints.len() - 1]
  return addedHint
}

function removeFromList(hintData) {
  let idx = activeHints.findindex(@(item) item == hintData)
  if (idx != null)
    activeHints.remove(idx)
}

function getUidForSeenCount(hint, e) {
  if (e?.conditionSeenCountType == null)
    return hint.uid
  return (hint.uid << 14) | e.conditionSeenCountType
}


const stoppedLeftTimer = { isLeft = true }

function mkDargHintEntry(hintData) {
  let { hint, eventData, hintObjId } = hintData
  let { style, animation, topImages, hasBackdrop, time, showKeyBoardShortcutsForMouseAim = false,
    hasLeftTimer = false, isVerticalAlignText = false } = hint.getHintMarkupParams(eventData)
  let timeCur = time <= 0 ? 0 : hint.getTimerCurrentTimeSec(eventData, hintData.addTime)
  return {
    id = hintObjId
    text = hint.buildText(eventData)
    style
    isBlinking = animation == "wink"
    isFadeIn = animation == "show"
    topImages
    hasBackdrop
    showWithMap = eventData?.showWithMap ?? false
    isVerticalAlignText
    isOverFade = eventData?.isOverFade ?? false
    
    mouseAimHelpersMode = showKeyBoardShortcutsForMouseAim ? getCurrentHelpersMode() : null
    timer = time > 0
        ? { ring = mkTimerRing(time, timeCur), textEnd = countdownEnd(time - timeCur + 0.5),
            isLeft = hasLeftTimer }
      : hasLeftTimer ? stoppedLeftTimer
      : null
  }
}


function setDargHint(hintData, isNew = true) {
  let nestId = hintData.hint.getHintNestId()
  let list = clone (hudHintNests.get()?[nestId] ?? [])
  let idx = list.findindex(@(e) e.id == hintData.hintObjId)
  if (idx == null && !isNew)
    return false
  if (idx == null)
    list.append(mkDargHintEntry(hintData))
  else
    list[idx] = mkDargHintEntry(hintData)
  hudHintNests.mutate(@(all) all[nestId] <- list)
  return true
}

function removeDargHintById(nestId, id) {
  let list = hudHintNests.get()?[nestId] ?? []
  let rest = list.filter(@(e) e.id != id)
  if (rest.len() < list.len())
    hudHintNests.mutate(@(all) all[nestId] <- rest)
}

let removeDargHint = @(hintData) removeDargHintById(hintData.hint.getHintNestId(), hintData.hintObjId)

function fadeOutDargHint(hintData) {
  let nestId = hintData.hint.getHintNestId()
  let id = hintData.hintObjId
  let list = hudHintNests.get()?[nestId] ?? []
  if (list.findvalue(@(e) e.id == id) == null)
    return
  hudHintNests.mutate(@(all) all[nestId] <- list.map(@(e) e.id == id ? e.__merge({ isHiding = true }) : e))
  resetTimeout(HINT_HIDE_SEC, @() removeDargHintById(nestId, id), $"hudHintHide{id}")
}


function updateHintNestPlaces() {
  if (!(ownerHandler?.isValid() ?? false))
    return
  let columnLeft = to_pixels("1/6@rwHud + 1@bwHud")
  let columnWidth = to_pixels("2/3@rwHud")
  let screenWidth = to_pixels("sw")
  let screenCenterX = screenWidth / 2

  let { pos = [0, 0], size = [0, 0] } = dmPanelStatesAabb.get()
  let dmgPanelOffset = pos[0] < screenCenterX ? size[0] + pos[0] : screenWidth - pos[0]
  let mapAabb = getHudElementAabb("map")
  let mapLeft = mapAabb?.pos[0] ?? 0
  let mapOffset = mapLeft < screenCenterX ? mapLeft + (mapAabb?.size[0] ?? 0) : screenWidth - mapLeft
  let maxOffset = max(dmgPanelOffset, mapOffset, columnLeft)

  let isShip = [HUD_UNIT_TYPE.SHIP, HUD_UNIT_TYPE.SHIP_EX].contains(getHudUnitType())
  let missionActionHints = !isShip ? { width = columnWidth, style = "hudHintCommon" } : {
    left = size[0] + to_pixels("0.015@shHud - 1/6@rwHud")
    width = mapLeft > 0 ? mapLeft - size[0] - to_pixels("0.03@shHud + 1@bwHud") : columnWidth
    style = "hudHintAction"
  }
  let hud = getCurrentHud()
  let hasMinorNest = hud?.hintAnchors?.contains("hintNest") ?? false
  let isCutscene = hud?.layoutType == "cutscene"
  let minorLeft = isCutscene ? to_pixels("1@bwHud") : columnLeft
  let minorWidth = !hasMinorNest ? null : isCutscene ? to_pixels("1@rwHud") : columnWidth
  let barLeft = actionBarLeft.get()
  hudHintNestPlaces.set({
    common_priority_hints = {
      left = maxOffset - columnLeft + to_pixels("0.05@shHud")
      width = screenWidth - 2 * maxOffset - to_pixels("0.1@shHud")
    }
    mission_hints = { width = columnWidth }
    mission_action_hints = missionActionHints
    tutorial_hints = { left = columnLeft, top = to_pixels("1@bhHud + 0.67@shHud"), width = columnWidth }
    minor_priority_hints = { width = minorWidth == null || barLeft == null || barLeft <= screenCenterX ? minorWidth
      : min(minorWidth, barLeft - minorLeft - to_pixels("0.02@shHud")) }
  })
}

let hideHint = @(hintData, isInstant) isInstant || !hintData.hint.hasHideAnim
  ? removeDargHint(hintData)
  : fadeOutDargHint(hintData)


function removeHint(hintData, isInstant) {
  hideHint(hintData, isInstant)
  if (hintData.hint.selfRemove)
    clearTimer(lifeTimerId(hintData.hint))
  removeFromList(hintData)
  deferOnce(updateWidgets)
}

function removeSingleInNestHints(hint) {
  foreach (hintData in activeHints)
    if (hintData.hint != hint &&
        hintData.hint.hintType == hint.hintType &&
        hintData.hint.isSingleInNest)
      removeHint(hintData, true)
}

function checkHintByFilter(hintData) {
  let filter = filterHints[ownerHandler]
  if (!filter.len())
    return true
  foreach(name in filter) {
    if (!hintData.eventData?[name])
      return false
  }
  return true
}

function showHint(hintData) {
  if (!(ownerHandler?.isValid() ?? false))
    return

  if (!(getCurrentHud()?.hintAnchors?.contains(hintNestAnchors[hintData.hint.getHintNestId()]) ?? false))
    return

  if (!checkHintByFilter(hintData))
    return

  removeSingleInNestHints(hintData.hint)

  ++hintIdx
  hintData.hintObjId <- $"{hintData.hint.name}{hintIdx}"
  setDargHint(hintData)

  let uid = getUidForSeenCount(hintData.hint, hintData.eventData)
  lastShowedTimeDict[uid] <- get_time_msec()
  if (!hintData.eventData?.uncounted)
    increaseHintShowCount(uid)
  updateWidgets()
}

function removeDelayedShowTimer(hint) {
  if (delayedShowTimers?[hint.name]) {
    clearTimer(delayTimerId(hint.name))
    delayedShowTimers.$rawdelete(hint.name)
  }
}

function updateHintInList(hintData, eventData) {
  hintData.eventData = eventData
  hintData.addTime = get_time_msec()
}

function removeHintByTimer(hintData) {
  hideHint(hintData, false)
  removeFromList(hintData)
  removeDelayedShowTimer(hintData.hint)
}

function updateRemoveTimer(hintData) {
  if (!hintData.hint.selfRemove)
    return

  let lifeTime = hintData.hint.getLifeTime(hintData.eventData)
  if (lifeTime <= 0)
    clearTimer(lifeTimerId(hintData.hint))
  else
    resetTimeout(lifeTime, @() removeHintByTimer(hintData), lifeTimerId(hintData.hint))
}

function updateHint(hintData) {
  updateRemoveTimer(hintData)
  if (!setDargHint(hintData, false))
    showHint(hintData)
}

function checkHintInterval(hint) {
  let interval = hint.getTimeInterval()
  if (interval == HINT_INTERVAL.ALWAYS_VISIBLE)
    return HintShowState.SHOW_HINT
  else if (interval == HINT_INTERVAL.HIDDEN)
    return HintShowState.DISABLE

  if (!(hint.uid in lastShowedTimeDict)) {
    return HintShowState.SHOW_HINT
  }
  else {
    let ageSec = (get_time_msec() - lastShowedTimeDict[hint.uid]) * 0.001
    return ageSec >= interval ? HintShowState.SHOW_HINT : HintShowState.NOT_MATCH
  }

  return HintShowState.NOT_MATCH
}

function isHintShowCountExceeded(hint, params = {}) {
  let {eventData = null, dontWriteLog = false} = params
  if ( hint.uid == -1 )
    return false
  let uid = getUidForSeenCount(hint, eventData)
  let seenCount = getHintSeenCount(uid)

  if ( !dontWriteLog && (hint.uid >= 0 || hint.totalCount > 0 || hint.totalCountByCondition > 0))
    log(" ".concat(
      $"Hints: {hint.showEvent == "" ? "_" : hint.showEvent}",
      $"uid = {hint.uid}",
      eventData?.conditionSeenCountType != null
        ? $"conditionSeenCountType = {eventData.conditionSeenCountType}"
        : "",
      $"totalCount = {hint.totalCount}",
      $"totalCountByCondition = {hint.totalCountByCondition}",
      $"showedCount = {seenCount}"
    ))

  let isCountExced = hint.totalCount > 0 && seenCount >= hint.totalCount
  let isCountByCondExceed = hint.totalCountByCondition > 0 && seenCount >= hint.totalCountByCondition
  return isCountExced || isCountByCondExceed
}

function isHintShowAllowed(eventName, eventData, params = null) {
  let hint = getHintByShowEvent(eventName)
  if (!hint)
    return false

  if (isHintShowCountExceeded(hint, { eventData, dontWriteLog = true }))
    return false

  if (params?.needCheckCountOnly)
    return true

  if (isHintDisabledByUnitTags(hint))
    return false

  if (eventData && !hint.isCurrent(eventData, false))
    return false

  let res = checkHintInterval(hint)
  if (res != HintShowState.SHOW_HINT) {
    return false
  }

  if (hint.isSingleInNest && !isHintNestEmpty(hint))
    return false

  if (eventData) {
    local hintData = findActiveHintFromSameGroup(hint)
    if (hintData)
      if (!hint.hintType.isReplaceable(hint, eventData, hintData.hint, hintData.eventData))
        return false
  }

  return true
}

function removeAllHints(hintFilterField = "isHideOnDeath") {
  let hints =
    hintFilterField == "isHideOnDeath" ? activeHints.filter(@(hintData) hintData.hint.isHideOnDeath(hintData.eventData))
    : hintFilterField != "" ? activeHints.filter(@(hintData) hintData.hint[hintFilterField])
    : activeHints.filter(@(_hintData) true)

  foreach (hintData in hints)
    removeHint(hintData, true)
}

function onLocalPlayerDead(_) {
  removeAllHints()
}

function onMissionResult(_) {
  removeAllHints("isHideOnMissionEnd")
}

function onWatchedHeroChanged(_) {
  removeAllHints("isHideOnWatchedHeroChanged")
}

function restoreAllHints() {
  foreach (hintData in activeHints)
    updateHint(hintData)
}

function hudHintsManagerReinit(handler) {
  ownerHandler = handler
  restoreAllHints()
  updateHintNestPlaces()
}

function onShowEvent(hint, eventData) {
  if (!hint.isCurrent(eventData, false))
    return
  if (hint.isHideOnDeath(eventData) && !isPlayerAlive.get())
    return
  let res = checkHintInterval(hint)
  if (res == HintShowState.DISABLE) {
    if (hint.secondsOfForgetting == 0)
      disable_hint(hint.mask)
    return
  }
  else if (res == HintShowState.NOT_MATCH)
    return

  if (hint.isSingleInNest && !isHintNestEmpty(hint))
    return

  local hintData = findActiveHintFromSameGroup(hint)

  if (hintData)
    if (!hint.hintType.isReplaceable(hint, eventData, hintData.hint, hintData.eventData))
      return
    else if (hint == hintData.hint) {
      hideHint(hintData, true)
      updateHintInList(hintData, eventData)
    }
    else {
      removeHint(hintData, true)
      hintData = null
    }

  if (!hintData)
    hintData = addToList(hint, eventData)

  showHint(hintData)
  updateHint(hintData)
}

function showDelayed(hint, eventData) {
  if (hint.delayTime <= 0)
    return
  if (delayedShowTimers?[hint.name])
    return

  delayedShowTimers[hint.name] <- true
  
  resetTimeout(hint.delayTime, function() {
    if (!delayedShowTimers?[hint.name])
      return
    delayedShowTimers.$rawdelete(hint.name)
    onShowEvent(hint, eventData)
  }, delayTimerId(hint.name))
}

function subscribe() {
  if (isSubscribed)
    return
  isSubscribed = true

  g_hud_event_manager.subscribe("LocalPlayerDead", onLocalPlayerDead)
  g_hud_event_manager.subscribe("MissionResult", onMissionResult)
  g_hud_event_manager.subscribe("WatchedHeroChanged", onWatchedHeroChanged)

  foreach (hintType in g_hud_hints.types) {
    let isExceeded = isHintShowCountExceeded(hintType, { dontWriteLog=true })
    if (!hintType.isEnabled() || (hintType.totalCount > 0 && isExceeded && hintType.secondsOfForgetting == 0)) {
      log($"Hints: {(hintType?.showEvent ?? "_")} is disabled")
      continue
    }

    let hint = hintType
    if (isHintShowCountExceeded(hint) && hint.secondsOfForgetting > 0) {
      let currentSecond = get_charserver_time_sec()
      let secondsAfterLastShow = currentSecond - getHintSeenTime(hint.uid)
      if (secondsAfterLastShow > hint.secondsOfForgetting) {
        resetHintShowCount(hint.uid)
      }
    }

    if (hint.showEvent != "")
      g_hud_event_manager.subscribe(hint.showEvent, function (eventData) {
        let hintUid = getUidForSeenCount(hint, eventData)
        if (eventData?.hidden) {
          increaseHintShowCount(hintUid)
          return
        }

        if (isHintShowCountExceeded(hint, { eventData })) {
          return
        }

        if (isHintDisabledByUnitTags(hint))
          return

        if (hint.delayTime > 0)
          showDelayed(hint, eventData)
        else
          onShowEvent(hint, eventData)
      })

    if (!isNull(hint.hideEvent))
      g_hud_event_manager.subscribe(hint.hideEvent, function (eventData) {
        if (hint?.hideOnDeath && !isPlayerAlive.get())
          return
        if (!hint.isCurrent(eventData, true))
          return

        removeDelayedShowTimer(hint)

        let hintData = findActiveHintFromSameGroup(hint)
        if (!hintData)
          return
        removeHint(hintData, hintData.hint.isInstantHide(eventData))
      })

    if (hint.toggleHint != null) {
      for (local i = 0; i < hint.toggleHint.len(); i++) {
        g_hud_event_manager.subscribe(hint.toggleHint[i], function (eventData) {
          if (eventData.isVisible) {
            let hintUid = getUidForSeenCount(hint, eventData)
            if (eventData?.hidden) {
              increaseHintShowCount(hintUid)
              return
            }

            if (isHintShowCountExceeded(hint, { eventData })) {
              return
            }

            if (isHintDisabledByUnitTags(hint))
              return

            if (hint.delayTime > 0)
              showDelayed(hint, eventData)
            else
              onShowEvent(hint, eventData)
          }
          else {
            if (!hint.isCurrent(eventData, true))
              return

            removeDelayedShowTimer(hint)

            let hintData = findActiveHintFromSameGroup(hint)
            if (!hintData)
              return
            removeHint(hintData, hintData.hint.isInstantHide(eventData))
          }
        })
      }
    }

    if (hint.updateCbs)
      foreach (eventName, func in hint.updateCbs) {
        let cbFunc = func
        g_hud_event_manager.subscribe(eventName, function (eventData) {
          if (!hint.isCurrent(eventData, false))
            return

          let hintData = findActiveHintFromSameGroup(hint)
          let needUpdate = cbFunc.call(hint, hintData, eventData)
          if (hintData && needUpdate)
            updateHint(hintData)
        })
      }
  }
}

function hudHintsManagerInit(handler, params = {}) {
  let { paramsToCheck = [] } = params
  subscribe()
  ownerHandler = handler
  filterHints[ownerHandler] <- paramsToCheck

  restoreAllHints()
  updateHintNestPlaces()
}


function setHudHintsFilter(handler, paramsToCheck) {
  filterHints[handler] <- paramsToCheck
  hudHintsManagerReinit(handler)
}

registerRespondent("isHintWillBeShown",
  @(event_name) isHintShowAllowed(event_name, null, {needCheckCountOnly = true}))

eventbus_subscribe("onHudHintEvent", function(v) {
  let { eventName, eventData = {} } = v
  g_hud_event_manager.onHudEvent(eventName, eventData)
})

addListenersWithoutEnv({
  function LoadingStateChange(_) {
    if (!isInFlight()) {
      resetHintTimers()
      activeHints.clear()
      hudHintNests.set({})
      isSubscribed = false
      filterHints.clear()
    }
    else {
      let hintOptionsBlk = DataBlock()
      foreach (hint in g_hud_hints.types)
        hint.updateHintOptionsBlk(hintOptionsBlk)
      set_hint_options_by_blk(hintOptionsBlk)
      let gm = get_game_mode()
      set_option_hint_enabled(gm != GM_TRAINING)
    }
  }

  HudEventManagerReset = @(_) isSubscribed = false
}, g_listener_priority.DEFAULT_HANDLER)

dmPanelStatesAabb.subscribe(@(_) updateHintNestPlaces())
actionBarLeft.subscribe(@(_) deferOnce(updateHintNestPlaces))

eventbus_subscribe("update_hud_map_aabb_state", @(_) deferOnce(updateHintNestPlaces))

register_command(@(hintName) isHintShowAllowed(hintName, null), "smart_hints.isHintShowAllowed")

return freeze({
  hudHintsManagerInit
  hudHintsManagerReinit
  setHudHintsFilter
})