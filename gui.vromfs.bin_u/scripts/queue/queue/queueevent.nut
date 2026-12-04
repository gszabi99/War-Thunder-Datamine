import "%scripts/missions/mapPreferencesParams.nut" as mapPreferencesParams
import "%scripts/social/crossplay.nut" as crossplayModule
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/queue/queueBattleData.nut" import needActualizeQueueData, queueProfileJwt, actualizeQueueData
from "%scripts/matching/serviceNotifications/match.nut" import enqueueInSession
from "%scripts/matching/api.nut" import checkMatchingError
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_QUEUE_EVENT_CUSTOM_MODE, USEROPT_QUEUE_JIP, USEROPT_DISPLAY_MY_REAL_NICK, USEROPT_AUTO_SQUAD, USEROPT_CAN_QUEUE_TO_NIGHT_BATLLES, USEROPT_CAN_QUEUE_TO_SMALL_TEAMS_BATTLES
  , USEROPT_CAN_QUEUE_TO_BULLET_HELL_BATTLES, USEROPT_DISPLAY_MY_REAL_CLAN
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/events/eventInfo.nut" import hasNightGameModes, hasSmallTeamsGameModes, getEventEconomicName
from "%scripts/events/secondGameModesUtils.nut" import isBulletHellAvailable, hasBulletHellGameModes, getJoinBlockReason, getGmsTagRequests
from "%scripts/matching/matchingGameModes.nut" import getGameModeIdsByEconomicName, getGameModeIdsByEconomicNameWithoutTags, getGameModeIdsByEconomicNameWithOnlyTags, getModeById, NIGHT_GAME_MODE_TAG_PREFIX, SMALL_TEAMS_GAME_MODE_TAG_PREFIX, BULLET_HELL_GAME_MODE_TAG_PREFIX
from "%scripts/user/antiAddictSystem.nut" import markToShowMultiplayerLimitByAasMsg
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/events/eventsManager.nut" import events
from "%scripts/battleRating.nut" import getRecentSquadMrank
from "%scripts/unit/unitMrankSelectionState.nut" import getEffectiveMrank
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/options/options.nut" import get_gui_option_in_mode
from "%scripts/queue/queue/queueClasses.nut" import registerQueueClass, getQueueClass
from "%scripts/options/optionsExt.nut" import get_option_in_mode
from "%scripts/queue/queueState.nut" import getShouldEventQueueCustomMode, setShouldEventQueueCustomMode, requestLeaveQueue, findQueueByName
from "%scripts/queue/queueInfo.nut" import getQueueCountry, getQueueSlots
from "%scripts/queue/queueManager.nut" import leaveAllQueuesSilent, joinQueueImpl
from "chardConst" import EASTE_ERROR_DENIED_DUE_TO_AAS_LIMITS
from "dagor.workcycle" import defer
from "%scripts/dagui_library.nut" import *
from "%scripts/queue/queueConsts.nut" import queueStates

let { mainModePairs } = require("%scripts/events/secondGameModesUtils.nut")
let BaseQueue = require("%scripts/queue/queue/queueBase.nut")

function getCustomMgmImpl(eventName) {
  return events.getCustomGameMode(events.getEvent(eventName))
}

let ADDITIVE_GMS_TAG_PREFIXES = [ SMALL_TEAMS_GAME_MODE_TAG_PREFIX, BULLET_HELL_GAME_MODE_TAG_PREFIX ]

function hasCustomModeByEventName(eventName) {
  return hasFeature("QueueCustomEventRoom") && !!getCustomMgmImpl(eventName)
}

function hasOptionsImpl(eventName) {
  return hasCustomModeByEventName(eventName)
    && getQueueClass("Event").isAllowedToSwitchCustomMode()
    && !findQueueByName(eventName, true)
}

function getOptionsImpl(eventName) {
  if (!hasOptionsImpl(eventName))
    return null
  return {
    options = [[USEROPT_QUEUE_EVENT_CUSTOM_MODE]]
    context = { eventName = eventName }
  }
}

let Event = class (BaseQueue) {
  shouldQueueCustomMode = false

  isQueueLeaved = false
  isCustomModeInTransition = false
  leaveQueueData = null

  function init() {
    this.name = (this.params?.mode ?? "")
    this.shouldQueueCustomMode = getShouldEventQueueCustomMode(this.name)

    this.params.clusters <- clone (this.params?.clusters ?? [])
  }

  function addQueueByParams(qParams) {
    if ("mrank" in qParams)
      this.params.mrank <- qParams.mrank

    let cluster = qParams?.cluster
    if (cluster != null && !isInArray(cluster, this.params.clusters))
      this.params.clusters.append(cluster)

    this.addQueueByUid(qParams?.queueId, this.getQueueData(qParams))
  }

  function removeQueueByParams(leaveData) {
    let queueUid = leaveData?.queueId
    if (queueUid == null || (queueUid in this.queueUidsList && this.queueUidsList.len() == 1)) { 
      this.clearAllQueues()
      return true
    }

    if (!(queueUid in this.queueUidsList))
      return false

    this.removeQueueByUid(queueUid)
    return true
  }

  function clearAllQueues() {
    this.params.clusters.clear()
    BaseQueue.clearAllQueues.call(this)
  }

  static function getCustomMgm(eventName) {
    return getCustomMgmImpl(eventName)
  }

  static function hasOptions(eventName) {
    return hasOptionsImpl(eventName)
  }

  static function getOptions(eventName) {
    return getOptionsImpl(eventName)
  }

  function join(successCallback, errorCallback) {
    log("enqueue into event session")
    debugTableData(this.params)
    let blockReason = getJoinBlockReason(events.getEvent(this.name), mainModePairs)
    if (blockReason != null) {
      defer(function() {
        showInfoMsgBox(blockReason)
        errorCallback(null)
      })
      return
    }
    this._joinQueueImpl(this.getQueryParams(true), successCallback, errorCallback)
  }

  function _joinQueueImpl(queryParams, successCallback, errorCallback, needShowError = true) {
    enqueueInSession(
      queryParams,
      function(response) {
        if (checkMatchingError(response, needShowError)) {
          if (this && this.shouldQueueCustomMode)
            this.switchCustomMode(this.shouldQueueCustomMode, true)
          successCallback(response)
        }
        else
          errorCallback(response)
      }.bindenv(this)
    )
  }

  function leave(successCallback, errorCallback, needShowError = false) {
    if (this.isCustomModeInTransition) {
      this.leaveQueueData = {
        successCallback = successCallback
        errorCallback = errorCallback
        needShowError = needShowError
      }
      return
    }
    requestLeaveQueue(this.getQueryParams(false), successCallback, errorCallback, needShowError)
  }

  static function leaveAll(successCallback, errorCallback, needShowError = false) {
    requestLeaveQueue({}, successCallback, errorCallback, needShowError)
  }

  function getCurRank(event) {
    if (g_squad_manager.isInSquad())
      return getRecentSquadMrank()

    let unit = getPlayerCurUnit()
    return getEffectiveMrank(unit, events.getEDiffByEvent(event))
  }

  getExcludedGmsTags = @(event) {
    [NIGHT_GAME_MODE_TAG_PREFIX] = hasNightGameModes(event)
      && (!get_gui_option_in_mode(USEROPT_CAN_QUEUE_TO_NIGHT_BATLLES, OPTIONS_MODE_GAMEPLAY, false)
      || this.getCurRank(event) < event.minMRankForNightBattles),

    [SMALL_TEAMS_GAME_MODE_TAG_PREFIX] = hasSmallTeamsGameModes(event)
      && (!get_gui_option_in_mode(USEROPT_CAN_QUEUE_TO_SMALL_TEAMS_BATTLES, OPTIONS_MODE_GAMEPLAY, false)
      || this.getCurRank(event) < event.minMRankForSmallTeamsBattles),

    [BULLET_HELL_GAME_MODE_TAG_PREFIX] = hasBulletHellGameModes(event)
      && (!get_gui_option_in_mode(USEROPT_CAN_QUEUE_TO_BULLET_HELL_BATTLES, OPTIONS_MODE_GAMEPLAY, false)
      || !isBulletHellAvailable(event))
  }.filter(@(v) v)
   .keys()

  function getQueryParams(isForJoining, customMgm = null) {
    let qp = {}
    let event = events.getEvent(this.name)
    let eventName = getEventEconomicName(event)
    let tagRequests = getGmsTagRequests(event, mainModePairs)
    let excludedTags = this.getExcludedGmsTags(event).extend(tagRequests.exclude)
    let onlyTags = tagRequests.only
    if (onlyTags.len() > 0)
      onlyTags.extend(ADDITIVE_GMS_TAG_PREFIXES.filter(@(prefix) !isInArray(prefix, excludedTags)))
    let gameModesList = onlyTags.len() > 0
      ? getGameModeIdsByEconomicNameWithOnlyTags(eventName, onlyTags)
      : (event?.forceBatchRequest ?? false) ? getGameModeIdsByEconomicName(eventName)
      : excludedTags.len() > 0 ? getGameModeIdsByEconomicNameWithoutTags(eventName, excludedTags)
      : []

    if (!crossplayModule.isCrossPlayEnabled()) {
      qp.mode <- this.name
    }
    else {
      if (gameModesList.len() > 0)
        qp.game_modes_list <- gameModesList
      else if (customMgm)
        qp.game_mode_id <- customMgm.gameModeId
      else
        qp.mode <- this.name
    }

    if (isForJoining) {
      local sent = $"mode={qp?.mode}"
      if (qp?.game_modes_list != null) {
        let tags = ", ".join(qp.game_modes_list.map(@(id) $"{id}({getModeById(id)?.tag ?? "?"})"))
        sent = $"game_modes=[{tags}]"
      }
      else if (qp?.game_mode_id != null)
        sent = $"game_mode_id={qp.game_mode_id}"
      log($"[queue] join event={this.name} forceBatch={event?.forceBatchRequest ?? false} excludedTags=[{", ".join(excludedTags)}] {sent}")
    }

    if (!isForJoining)
      return qp

    qp.team <- this.getTeamCode()

    qp.clusters <- this.params.clusters

    let prefParams =  mapPreferencesParams.getParams(event)
    let members = this.params?.members
    let needAddJwtProfile = queueProfileJwt.get() != null
      && (members == null || members.findvalue(@(m) (m?.queueProfileJwt ?? "") == "") == null)
    qp.players <- {
      [userIdStr.get()] = {
        country = getQueueCountry(this)
        slots = getQueueSlots(this)
        dislikedMissions = prefParams.dislikedMissions
        bannedMissions = prefParams.bannedMissions
        fakeName = !get_option_in_mode(USEROPT_DISPLAY_MY_REAL_NICK, OPTIONS_MODE_GAMEPLAY).value
        hideClan = !get_option_in_mode(USEROPT_DISPLAY_MY_REAL_CLAN, OPTIONS_MODE_GAMEPLAY).value
      }
    }
    if (needAddJwtProfile)
      qp.players[userIdStr.get()].profileJwt <- queueProfileJwt.get()

    if (members)
      foreach (uid, m in members) {
        qp.players[uid] <- {
          country = ("country" in m) ? m.country : getQueueCountry(this)
          dislikedMissions = m?.dislikedMissions ?? []
          bannedMissions = m?.bannedMissions ?? []
          fakeName = m?.fakeName ?? false
          hideClan = m?.hideClan ?? false
        }
        if ("slots" in m)
          qp.players[uid].slots <- m.slots
        if (needAddJwtProfile)
          qp.players[uid].profileJwt <- m.queueProfileJwt
      }
    qp.jip <- get_option_in_mode(USEROPT_QUEUE_JIP, OPTIONS_MODE_GAMEPLAY).value
    qp.auto_squad <- get_option_in_mode(USEROPT_AUTO_SQUAD, OPTIONS_MODE_GAMEPLAY).value

    if (this.params)
      foreach (key in ["team", "roomId", "gameQueueId"])
        if (key in this.params)
          qp[key] <- this.params[key]

    return qp
  }

  function getQueueData(qParams) {
    return {
      gameModeId = (qParams?.gameModeId ?? -1)
    }
  }

  function getBattleName() {
    let event = events.getEvent(this.name)
    if (!event)
      return ""

    return events.getEventNameText(event)
  }

  function hasCustomMode() {
    return hasCustomModeByEventName(this.name)
  }

  function isCustomModeQUeued() {
    let customMgm = getCustomMgmImpl(this.name)
    if (!customMgm)
      return false
    return !!u.search(this.queueUidsList, @(q) q.gameModeId == customMgm.gameModeId)
  }

  function isCustomModeSwitchedOn() {
    return this.shouldQueueCustomMode
  }

  function switchCustomMode(shouldQueue, needForceRequest = false) {
    if (!this.isAllowedToSwitchCustomMode()
      || (!needForceRequest && shouldQueue == this.shouldQueueCustomMode))
      return

    this.shouldQueueCustomMode = shouldQueue
    setShouldEventQueueCustomMode(this.name, this.shouldQueueCustomMode)

    if (this.isCustomModeInTransition)
      return

    let queue = this
    let cb = function(_res) {
      queue.isCustomModeInTransition = false
      queue.afterCustomModeQueueChanged(shouldQueue)
    }
    this.isCustomModeInTransition = true
    if (this.shouldQueueCustomMode)
      this._joinQueueImpl(this.getQueryParams(true, getCustomMgmImpl(this.name)), cb, cb, false)
    else
      requestLeaveQueue(this.getQueryParams(false, getCustomMgmImpl(this.name)), cb, cb, false)
  }

  function afterCustomModeQueueChanged(wasShouldQueue) {
    if (this.leaveQueueData) {
      this.leave(this.leaveQueueData.successCallback, this.leaveQueueData.errorCallback, this.leaveQueueData.needShowError)
      return
    }

    if (wasShouldQueue != this.shouldQueueCustomMode)
      this.switchCustomMode(this.shouldQueueCustomMode, true)
  }

  hasActualQueueData = @() !needActualizeQueueData.get()
  function actualizeData() {
    let queue = this
    actualizeQueueData(function(res) {
      if (queue.state != queueStates.ACTUALIZE)
        return
      if (res == EASTE_ERROR_DENIED_DUE_TO_AAS_LIMITS) {
        leaveAllQueuesSilent()
        markToShowMultiplayerLimitByAasMsg()
        return
      }
      joinQueueImpl(queue)
    })
  }
}

registerQueueClass("Event", Event)
