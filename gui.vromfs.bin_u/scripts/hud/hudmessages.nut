import "%scripts/time.nut" as time
from "%scripts/hud/hudBattleLog.nut" import isValidKillLogMsg, getKillLogMsgText
from "%scripts/money.nut" import Cost
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_HUD_VISIBLE_REWARDS_MSG, USEROPT_SHOW_MESSAGE_MISSILE_EVADE
from "%scripts/missions/missionsUtils.nut" import isMissionExtr
from "%scripts/options/options.nut" import get_gui_option_in_mode
from "%scripts/hud/killerCardUtils.nut" import getKillerCardView, isKillerCardData
from "%scripts/user/usersInfoManager.nut" import getUserInfo
from "%scripts/hud/hudState.nut" import isPlayerAlive
from "%sqStdLibs/helpers/enums.nut" import enumsAddTypes
from "guiMission" import GO_NONE, GO_FAIL, GO_WIN, GO_EARLY, GO_WAITING_FOR_RESULT, MISSION_CAPTURED_ZONE, MISSION_TEAM_LEAD_ZONE
from "dagor.workcycle" import resetTimeout
from "mission" import get_game_mode, get_game_type, get_mplayer_by_id
from "hudState" import getHudUnitType
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "hudMessages" import *
from "%globalScripts/expEventConsts.nut" import *
from "%scripts/hud/hudConsts.nut" import REWARD_PRIORITY, HUD_VIS_PART
from "%appGlobals/hud/hudMessageStacks.nut" import killFeed, tankNotifications, shipNotifications, playerDamage, missionResult,
  zoneCaptures, raceStanding, raceTimeMessages, mainNotifications, deathReasons
from "%appGlobals/hud/topCenterState.nut" import rewardMessage, killerCard, REWARD_SHOW_SEC
from "%appGlobals/hud/capZonesSectorState.nut" import capturingCapZoneSector


let { g_hud_vis_mode } = require("%scripts/hud/hudVisMode.nut")
let { g_hud_reward_message } = require("%scripts/hud/hudRewardMessage.nut")
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

let g_hud_messages = {
  types = []
}
let misResultsMap = {
  [ GO_NONE ] = "",
  [ GO_WIN ] = "MISSION_SUCCESS",
  [ GO_FAIL ] = "MISSION_FAIL",
  [ GO_EARLY ] = "MISSION_IN_PROGRESS",
  [ GO_WAITING_FOR_RESULT ] = "FINALIZING",
}
const raceRowIds = ["leader", "beforePlayer", "player", "afterPlayer"]

g_hud_messages.template <- {
  stack = null
  messageEvent = ""
  hudEvents = null

  clearStack = @() null
  onMessage = function() {}

  subscribeHudEvents = function() {
    g_hud_event_manager.subscribe(this.messageEvent, this.onMessage, this)
    if (this.hudEvents)
      foreach (name, func in this.hudEvents)
        g_hud_event_manager.subscribe(name, func, this)
  }
}

enumsAddTypes(g_hud_messages, {
  MAIN_NOTIFICATIONS = {
    messageEvent = "HudMessage"

    onMessage = function(messageData) {
      if (messageData.type != HUD_MSG_OBJECTIVE)
        return
      let { id, text = "", show = true, alwaysShow = false } = messageData
      
      let msgId = id == -1 ? "noId" : id
      if (show)
        mainNotifications.push(text, msgId, alwaysShow)
      else
        mainNotifications.hide(msgId)
    }

    clearStack = @() mainNotifications.clear()
  }

  TANK_HUD_NOTIFICATION = {
    messageEvent = "HudMessage"
    hudEvents = {
      LocalPlayerAlive  = @(_ed) this.clearStack()
      LocalPlayerDead  = @(_ed) this.clearStack()
    }

    onMessage = function (messageData) {
      if (isPlayerAlive.get() && messageData.type == HUD_MSG_EVENT
        && HUD_UNIT_TYPE.TANK == getHudUnitType())
        tankNotifications.push(messageData.text, messageData.id)
    }

    clearStack = @() tankNotifications.clear()
  }

  SHIP_HUD_NOTIFICATION = {
    messageEvent = "HudMessage"
    hudEvents = {
      LocalPlayerAlive  = @(_ed) this.clearStack()
      LocalPlayerDead  = @(_ed) this.clearStack()
    }

    onMessage = function (messageData) {
      if (messageData.type == HUD_MSG_EVENT
        && [HUD_UNIT_TYPE.SHIP, HUD_UNIT_TYPE.SHIP_EX].contains(getHudUnitType()))
        shipNotifications.push(messageData.text, messageData.id)
    }

    clearStack = @() shipNotifications.clear()
  }

  PLAYER_DAMAGE = {
    messageEvent = "HudMessage"
    hudEvents = {
      LocalPlayerAlive  = @(_ed) this.clearStack()
      LocalPlayerDead  = @(_ed) this.clearStack()
    }

    onMessage = function (messageData) {
      if (messageData.type != HUD_MSG_DAMAGE && messageData.type != HUD_MSG_EVENT)
        return
      let supportedHudTypes = [
        HUD_UNIT_TYPE.AIRCRAFT, HUD_UNIT_TYPE.HELICOPTER,
        HUD_UNIT_TYPE.HUMAN_DRONE, HUD_UNIT_TYPE.HUMAN_DRONE_HELI
      ]

      if(supportedHudTypes.contains(getHudUnitType()))
        playerDamage.push(messageData.text, messageData.id)
    }

    clearStack = @() playerDamage.clear()
  }

  KILL_LOG = {
    messageEvent = "HudMessage"
    clearStack = @() killFeed.clear()

    onMessage = function (messageData) {
      if (isValidKillLogMsg(messageData))
        killFeed.push(getKillLogMsgText(messageData))
    }
  }

  ZONE_CAPTURE = {
    messageEvent = "zoneCapturingEvent"

    onMessage = function (eventData) {
      let { zoneName = "", captureProgress = 0, presenceCount = null } = eventData
      let isHeroZoneEvent = !("isMyTeam" in eventData) || eventData?.isHeroInZone
      if (isHeroZoneEvent) {
        let prev = capturingCapZoneSector.get()
        let isCompletion = eventData.eventId == MISSION_CAPTURED_ZONE
          || eventData.eventId == MISSION_TEAM_LEAD_ZONE
        let isSectorSource = presenceCount != null
        let isStrongpointMarker = !isSectorSource
          && prev != null
          && prev?.numCapturersTeamA == null
          && prev?.numCapturersTeamB == null
        capturingCapZoneSector.set({
          zoneName
          captureProgress
          numCapturersTeamA = presenceCount?[1]
          numCapturersTeamB = presenceCount?[2]
          captureCompletedSeq = isCompletion && (isSectorSource || isStrongpointMarker)
            ? (prev?.captureCompletedSeq ?? 0) + 1
            : (prev?.captureCompletedSeq ?? 0)
        })
      }

      if (eventData.isHeroAction
        && eventData.eventId != MISSION_CAPTURED_ZONE
        && eventData.eventId != MISSION_TEAM_LEAD_ZONE)
        return

      if (!g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.CAPTURE_ZONE_INFO))
        return

      if ("isMyTeam" not in eventData || "text" not in eventData)
        return

      let teamColor = get_main_gui_scene().getConstantValue(eventData.isMyTeam ? "hudColorBlue" : "hudColorRed")
      zoneCaptures.push(colorize(teamColor, eventData.text))
    }

    clearStack = function() {
      zoneCaptures.clear()
      capturingCapZoneSector.set({})
    }
  }

  REWARDS = {
    messageEvent = "InBattleReward"
    hudEvents = {
      ReinitHud        = @(_ed) this.clearRewardMessage()
    }

    rewardWp = 0.0
    rewardXp = 0.0
    curRewardPriority = REWARD_PRIORITY.noPriority
    lastRewardId = 0

    onMessage = function (messageData) {
      if (!get_gui_option_in_mode(USEROPT_HUD_VISIBLE_REWARDS_MSG, OPTIONS_MODE_GAMEPLAY, true))
        return
      if (messageData?.messageCode == EXP_EVENT_MISSILE_EVADE
        && !get_gui_option_in_mode(USEROPT_SHOW_MESSAGE_MISSILE_EVADE, OPTIONS_MODE_GAMEPLAY, true))
        return
      if (messageData?.messageCode == EXP_EVENT_HIT && [HUD_UNIT_TYPE.SHIP, HUD_UNIT_TYPE.SHIP_EX].contains(getHudUnitType()))
        return
      let prev = rewardMessage.get()
      this.rewardWp += messageData.warpoints
      this.rewardXp += messageData.experience

      let rewardType = g_hud_reward_message.getMessageByCode(messageData.messageCode)
      local text = prev?.text
      local viewClass = prev?.viewClass
      if (rewardType.priority >= this.curRewardPriority) {
        this.curRewardPriority = rewardType.priority
        let { warpoints, counter, expClass = null, messageModifier = null } = messageData
        text = rewardType.getText(warpoints, counter, expClass, messageModifier)
        viewClass = rewardType.getViewClass(warpoints)
      }
      let total = Cost(this.roundRewardValue(this.rewardWp), 0, this.roundRewardValue(this.rewardXp))
      this.lastRewardId++
      rewardMessage.set({ id = this.lastRewardId, text, viewClass, total = total.getUncoloredText(), isSeries = prev != null })
      resetTimeout(REWARD_SHOW_SEC, this.clearRewardMessage.bindenv(this), "hudRewardMessageClear")
    }

    roundRewardValue = @(val) val > 10 ? (val.tointeger() / 10 * 10) : val.tointeger()

    clearRewardMessage = function () {
      rewardMessage.set(null)
      this.curRewardPriority = REWARD_PRIORITY.noPriority
      this.rewardWp = 0.0
      this.rewardXp = 0.0
    }
  }

  RACE_SEGMENT_UPDATE = {
    messageEvent = "RaceSegmentUpdate"
    clearStack = @() raceStanding.set(null)

    onMessage = function (eventData) {
      if ((get_game_type() & GT_RACE) && g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.RACE_INFO))
        raceStanding.set(this.getStanding(eventData))
    }

    getStanding = function (eventData) {
      let status = eventData.isRaceFinishedByPlayer ? loc("HUD_RACE_FINISH")
        : "".concat(loc("HUD_RACE_CHECKPOINT"), " ",
            eventData.passedCheckpointsInLap, loc("ui/slash"), eventData.checkpointsPerLap, "  ",
            loc("HUD_RACE_LAP"), " ", eventData.currentLap, loc("ui/slash"), eventData.totalLaps)
      let playerTime = eventData.player.time
      let rows = []
      foreach (id in raceRowIds) {
        let data = eventData?[id]
        if (data == null)
          continue
        let isPlayerRow = id == "player"
        let { place, name } = data
        let shownTime = isPlayerRow ? data.time : data.time - playerTime
        rows.append({
          id
          time = "".concat(!isPlayerRow && shownTime > 0 ? loc("keysPlus") : "",
            time.preciseSecondsToString(shownTime, !isPlayerRow))
          place = place > 0 ? place.tostring() : ""
          name = getPlayerName(name)
        })
      }
      return { status, rows }
    }
  }

  RACE_TIME_UPDATE = {
    messageEvent = "RaceTimeUpdate"
    clearStack = @() raceTimeMessages.clear()

    onMessage = function (messageData) {
      if (!(get_game_type() & GT_RACE) || !g_hud_vis_mode.getCurMode().isPartVisible(HUD_VIS_PART.RACE_INFO))
        return
      let { deltaTime } = messageData
      raceTimeMessages.push(loc(deltaTime > 0 ? "hints/penalty_time" : "hints/bonus_time", { timeSec = deltaTime }))
    }
  }

  MISSION_RESULT = {
    messageEvent = "MissionResult"
    hudEvents = {
      MissionContinue = @(_ed) missionResult.set(null)
    }

    clearStack = function () {
      this.stack = {}
      missionResult.set(null)
    }

    onMessage = function (eventData) {
      if (get_game_mode() == GM_TEST_FLIGHT || isMissionExtr())
        return

      let oldResultIdx = (this.stack?.resultIdx ?? GO_NONE)

      let resultIdx = (eventData?.resultNum ?? GO_NONE)
      let checkResending = eventData?.checkResending ?? eventData?.waitingForResult ?? false 

      




      if (checkResending && (oldResultIdx == GO_WIN || oldResultIdx == GO_FAIL))
        return

      let noLives = (eventData?.noLives ?? false)
      let place = (eventData?.place ?? -1)
      let total = (eventData?.total ?? -1)

      let resultLocId = this.getMissionResultLocId(resultIdx, checkResending, noLives)
      local text = loc(resultLocId)
      if (place >= 0 && total >= 0)
        text = "".concat(text, "\n", loc("HUD_RACE_PLACE", { place, total }))

      this.stack = { resultIdx }
      missionResult.set({ text, isMoveIn = resultIdx == GO_WIN || resultIdx == GO_FAIL })
    }

    getMissionResultLocId = function (resultNum, _checkResending, noLives) {
      if (noLives)
        return "MF_NoAttempts"

      return misResultsMap?[resultNum] ?? ""
    }
  }

  HUD_DEATH_REASON_MESSAGE = {
    messageEvent = "HudMessage"
    hudEvents = {
      HudMessageHide = @(_ed) deathReasons.clear()
    }

    onMessage = function (messageData) {
      if (messageData.type != HUD_MSG_UNDER_RADAR && messageData.type != HUD_MSG_DEATH_REASON)
        return
      if (this.hasKillerInfo(messageData)) {
        let killerInfo = g_hud_messages.KILLER_INFO
        if (killerInfo.killerCardView) {
          killerInfo.showKillerCard()
          return
        }
        if (killerCard.get() != null)
          return
      }
      deathReasons.push(messageData.text, this.hasKillerInfo(messageData) ? "killerInfo" : messageData.id)
    }

    hasKillerInfo = @(messageData) messageData.id == -1  
  }

  KILLER_INFO = {
    messageEvent = "HudMessage"
    killerCardView = null

    hudEvents = {
      
      HudMessageHide = @(_ed) killerCard.set(null)
      LocalPlayerAlive  = @(_ed) this.destroy()
    }

    clearStack = @() killerCard.set(null)

    function onMessage(messageData) {
      if (messageData.type != HUD_MSG_MULTIPLAYER_DMG)
        return
      if (!isKillerCardData(messageData))
        return

      let killer = get_mplayer_by_id(messageData.playerId)
      let { userId = -1, isBot = false } = killer
      let killerUserInfo = isBot ? null : getUserInfo(userId)
      this.killerCardView = getKillerCardView(messageData, killerUserInfo)
    }

    function showKillerCard() {
      killerCard.set(this.killerCardView)
      this.killerCardView = null
    }

    function destroy() {
      this.killerCardView = null
      killerCard.set(null)
    }
  }
})

return {
  g_hud_messages
}