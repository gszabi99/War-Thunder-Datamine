from "dagor.workcycle" import defer
from "json" import object_to_json_string
import "%scripts/time.nut" as time
import "%scripts/items/workshop/workshopPreview.nut" as workshopPreview
import "%scripts/matchingRooms/lobbyStates.nut" as lobbyStates
import "%scripts/unlocks/unlockGroupWnd.nut" as showUnlocksGroupWnd
import "%scripts/matchingRooms/destroySessionScripted.nut" as destroySessionScripted
import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
import "%sqstd/math.nut" as stdMath
from "%scripts/userLog/userlogConsts.nut" import USERLOG_POPUP
from "%scripts/missions/missionsUtilsModule.nut" import getSessionLobbyMissionName
from "%scripts/events/eventsManager.nut" import events
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/mainmenu/benchmarkResultModal.nut" import BenchmarkResultModal
from "%scripts/statistics/mpStatistics.nut" import MPStatistics
from "%scripts/money.nut" import Cost
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/dargScreenBridge.nut" import locText, subscribeScreenActions, whenNoModals, isDargModalOverShell
from "%appGlobals/debriefing/debriefScreenState.nut" import debriefScreen, debriefItems, claimDebriefScreen,
  ownsDebriefScreen, setDebriefField, setDebriefItem, clearDebriefScreen, AwardGroupId
from "%scripts/debriefing/debriefTasksData.nut" import mkDebriefTask
from "%scripts/debriefing/debriefPlayersData.nut" import mkDebriefPlayers, getDebriefPlayerKey
from "%scripts/debriefing/debriefRewardItemData.nut" import mkDebriefRewardItem
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%appGlobals/debriefing/debriefGiftPreview.nut" import DEBRIEF_GIFT_PREVIEW_LIMIT
from "%appGlobals/debriefing/debriefLogLinks.nut" import splitLogLinks
from "%scripts/debriefing/debriefAwardsView.nut" import mkDebriefAwardsView, mkDebriefAward
from "%scripts/debriefing/debriefWwCasualtiesData.nut" import mkWwCasualtiesData
from "%scripts/onlineShop/entitlements.nut" import getEntitlementConfig, getEntitlementName
from "%scripts/onlineShop/onlineShopState.nut" import getShopPriceBlk
from "%scripts/onlineShop/url.nut" import openUrl
from "%scripts/weaponry/modificationInfo.nut" import isModResearched, getModificationByName, findAnyNotResearchedMod
from "%scripts/weaponry/weaponryVisual.nut" import getWeaponItemViewParams
import "%scripts/weaponry/weaponryCellModel.nut" as getWeaponryCellModel
from "%sqStdLibs/helpers/daguiString.nut" import stripTags
from "%sqstd/platform.nut" import isSony
from "%scripts/login/logout.nut" import needLogoutAfterSession, startLogout, checkLogoutScheduled
from "%scripts/items/boosterEffect.nut" import getBoostersEffects, getActiveBoostersDescription
from "%scripts/viewUtils/interfaceCustomization.nut" import getToBattleLocId
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/user/suggestionRateGame.nut" import setNeedShowRate
from "%scripts/ranks.nut" import minValuesToShowRewardPremium, maxCountryRank
from "%scripts/debriefing/debriefingFull.nut" import getDebriefingResult, getDynamicResult, isDebriefingResultFull, gatherDebriefingResult, getCountedResultId, debriefingAddVirtualPremAcc, getTableNameById, updateDebriefingResultGiftItemsInfo, setDebriefingResult, getDebriefingUserLogsList
from "%scripts/missions/missionsUtils.nut" import isMissionExtrByName, selectNextAvailCampaignMission, addMissionListFull
from "%scripts/missions/missionsText.nut" import locCurrentMissionName
from "%scripts/missions/startMissionsList.nut" import needCheckForVictory, guiStartMenuCampaign, guiStartMenuSingleMissions, guiStartMenuUserMissions, guiStartDynamicSummary, guiStartDynamicSummaryF
from "%scripts/userLog/userlogUtils.nut" import getTournamentRewardData, getUserLogsList
from "%scripts/debriefing/toBattleAction.nut" import goToBattleAction, openLastTournamentWnd
from "%scripts/debriefing/checkRankUpWindow.nut" import checkRankUpWindow
from "%scripts/user/premium.nut" import havePremium, getRemainingPremiumTime
from "%scripts/items/everyDayLoginAward.nut" import hasEveryDayLoginAward
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/battlePass/battlePassWnd.nut" import openBattlePassWnd
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient, getFakeUnlockData, combineSimilarAwards
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/missionBuilder/testFlightBQInfo.nut" import sendFinishTestFlightToBq
from "%scripts/unlocks/battleTasksState.nut" import getBattleTaskNameById
from "%scripts/unlocks/battleTasks.nut" import isSpecialBattleTask, isBattleTasksAvailable, isBattleTaskDone, getBattleTaskRerollCost, getCurBattleTasksByGm, requestBattleTaskReward, rerollBattleTask, rerollSpecialTask
from "%scripts/unlocks/battleTasksView.nut" import mkUnlockConfigByBattleTask
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/sqDagui/guiBhv/guiBhvUtils.nut" import blendProp
from "dagor.time" import get_time_msec
from "%scripts/unit/unitInfo.nut" import getUnitName, image_for_air
from "%scripts/unit/unitStatus.nut" import isUnitInResearch
from "%scripts/contacts/contactsInfo.nut" import colorizeWhitePsnIcon
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom, sessionLobbyStatus, hasSessionInLobby, getSessionLobbyMissionData
from "%scripts/user/profileStates.nut" import userIdInt64
from "%scripts/user/userInfoStats.nut" import getPlayerRankByCountry, getPlayerExpByCountry
from "%scripts/events/eventInfo.nut" import getEventEconomicName
from "%scripts/items/trophyRewardList.nut" import openTrophyRewardsList
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/onlineShop/onlineShopModel.nut" import launchOnlineShop
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView
from "%scripts/firstChoice/firstChoice.nut" import isCountryAvailable, unlockCountry
from "%scripts/missionBuilder/testFlightState.nut" import get_last_called_gui_testflight
from "%scripts/myStats.nut" import isNewbieInited, getMissionsComplete, isMeNewbie, markStatsReset
from "%scripts/items/itemsManagerModule.nut" import findItemByUid, findItemById
from "%scripts/items/itemsManagerGetters.nut" import getInventoryItemById
from "%scripts/unlocks/unlocksState.nut" import buildConditionsConfig
from "%scripts/mainmenu/guiStartMainmenu.nut" import gui_start_mainmenu, gui_start_mainmenu_reload
from "%scripts/customization/contentPreview.nut" import gui_start_decals
from "%scripts/items/startItemsShop.nut" import gui_start_items_list
from "%scripts/wheelmenu/voiceMessages.nut" import closeCurVoicemenu
from "%scripts/replays/replayScreen.nut" import autosaveReplay, guiModalNameAndSaveReplay
from "%scripts/items/trophyRewardWnd.nut" import guiStartOpenTrophy
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/slotbar/crewsList.nut" import invalidateCrewsList
from "%scripts/dmViewer/hitsAnalysis.nut" import canOpenHitsAnalysisWindow, openHitsAnalysisWindow
from "%scripts/leaderboard/leaderboardHelpers.nut" import getLbDiff, getLeaderboardItemView
from "%scripts/globalWorldWarScripts.nut" import saveLastPlayed
from "%scripts/globalWorldwarUtils.nut" import updateOperationPreviewAndDo, openOperationsOrQueues, openWWMainWnd
from "%scripts/worldWar/worldWarState.nut" import isLastFlightWasWwBattle
from "%scripts/missions/missionsStates.nut" import currentCampaignId, currentCampaignMission, get_mission_settings, get_mutable_mission_settings, set_mission_settings, is_user_mission, isCustomMissionFlight
from "%scripts/researches/researchActions.nut" import checkNonApprovedResearches
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import haveLobby
from "%scripts/matchingRooms/sessionLobbyMembersInfo.nut" import isUsedPlayersOwnUnit
from "%scripts/statistics/mpStatisticsUtil.nut" import getCurMpTitle, getLocalTeamForMpStats
from "%scripts/statistics/mpStatisticsUtil.nut" import colsWithWishlistContextMenu
from "%scripts/wndLib/wndConsts.nut" import RCLICK_MENU_ORIENT
from "%scripts/unlocks/showUnlockWnd.nut" import showUnlockWnd
from "%scripts/items/prizeUtils.nut" import getWPIcon
from "%scripts/items/prizesView.nut" import getPrizeImageByConfig
from "%scripts/unlocks/unlocks.nut" import buildLogUnlockData
from "%scripts/user/playerContextMenu.nut" import showSessionPlayerRClickMenu
from "%scripts/queue/queueState.nut" import isAnyQueuesActive
from "%scripts/userLog/userlogData.nut" import checkNewNotificationUserlogs
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/matchingRooms/sessionLobbyManager.nut" import guiStartMpLobby, goForwardSessionLobbyAfterDebriefing, checkLeaveRoomInDebriefing
from "%scripts/squads/squadUtils.nut" import updateMyCountryData
from "%scripts/missions/missionProgress.nut" import MIS_PROGRESS
from "%scripts/replays/backFromReplaysFn.nut" import getBackFromReplaysFn, setBackFromReplaysFn
from "%scripts/user/newbieTutorialDisplay.nut" import needShowTutorial
from "%appGlobals/ranks_common_shared.nut" import get_pve_trophy_name, get_mission_mode
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%appGlobals/login/loginState.nut" import hasFullLoginState, isProfileReceived
from "%globalScripts/clientState/initialState.nut" import disableNetwork
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import deferOnce
from "string" import format
from "math" import ceil
from "app" import is_dev_version
from "multiplayer" import is_mplayer_host
from "replays" import is_replay_turned_on, is_replay_saved, is_replay_present, on_save_replay, on_view_replay
from "mission" import is_benchmark_game_mode, get_game_mode, get_cur_game_mode_name, GET_MPLAYERS_LIST
from "guiMission" import MISSION_STATUS_RUNNING, select_mission_full, stat_get_benchmark
from "dynamicMission" import dynamicGetLayout, dynamicGetList
from "%sqstd/string.nut" import capitalize
from "blkGetters" import get_current_mission_info_cached, get_warpoints_blk, get_ranks_blk, get_game_settings_blk
from "%globalScripts/unlockConsts.nut" import *
from "%globalScripts/gameTypeConsts.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_natives.nut" import stop_gui_sound, show_highlights, get_premium_reward_wp, is_online_available, start_gui_sound, set_presence_to_player, get_session_warpoints
  , set_char_cb, is_highlights_inited, get_premium_reward_xp, purchase_entitlement_and_get_award, get_mission_progress
from "%scripts/dagui_library.nut" import *
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%globalScripts/battleMetaConsts.nut" import *
from "%globalScripts/playerStateConsts.nut" import *
from "%scripts/teamsConsts.nut" import Team
from "%scripts/debriefing/debriefingConsts.nut" import debrState
from "%scripts/debriefing/debriefingPlayerRows.nut" import appendDebriefingPlayerRows
from "%scripts/items/itemsConsts.nut" import itemsTab, itemType
from "chard" import save_profile

let { HudBattleLog } = require("%scripts/hud/hudBattleLog.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let workshop = require("%scripts/items/workshop/workshop.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { MODIFICATION } = require("%scripts/weaponry/weaponryTooltips.nut")
let { boosterEffectType } = require("%scripts/items/boosterEffectTypes.nut")
let { sourcesConfig } = require("%scripts/debriefing/rewardSources.nut")
let { debriefingRows, rewardsBonusTypes } = require("%scripts/debriefing/debriefingFull.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")
let { playerRankByCountries } = require("%scripts/user/userInfoStats.nut")
let { WwBattleResults } = require("%scripts/worldWar/inOperation/model/wwBattleResults.nut")
let { eventsTableConfig } = require("%scripts/leaderboard/leaderboardCategoryType.nut")
let { isFirstGeneration } = require("%scripts/missions/dynCampaingState.nut")
require("%scripts/debriefing/debriefTooltipCards.nut")

let costText = @(key, v) (key.startswith("exp") ? Cost().setRp(v) : Cost(v)).toStringWithParams({ needIcon = false })
let totalsTexts = @(values) values?.map(@(v, key) costText(key, v))

const DEBR_MYSTATS_TOP_BAR_GAP_MAX = 6
const DEBR_MYSTATS_TOP_BAR_SLOTS = 4
const KG_TO_TONS = 0.001
const NOTIFY_EXPIRE_PREMIUM_ACCOUNT = 15

function topBarLayout(visible) {
  let isSingleRow = visible < 3
  let gapMax = 1.0 * (isSingleRow ? 3 : DEBR_MYSTATS_TOP_BAR_GAP_MAX)
  let gap = clamp(stdMath.lerp(DEBR_MYSTATS_TOP_BAR_SLOTS, isSingleRow ? 1 : 2, 1.0, gapMax, visible), 1.0, gapMax)
  return { isSingleRow, gap = $"{gap}@{isSingleRow ? "debrBarContentPad" : "debrPad"}" }
}

enum DEBR_THEME {
  WIN       = "win"
  LOSE      = "lose"
  PROGRESS  = "progress"
}

let statTooltipColumnParamByType = {
  time = @(rowConfig) {
    pId = rowConfig.hideUnitSessionTimeInTooltip ? "" : "sessionTime"
    paramType = "tim"
    showEmpty = !rowConfig.hideUnitSessionTimeInTooltip
  }
  value = @(rowConfig) {
    pId = rowConfig.customValueName ?? $"{rowConfig.rowType}{rowConfig.id}"
    paramType = rowConfig.rowType
  }
  reward = @(rowConfig) {
    pId = $"{rowConfig.rewardType}{rowConfig.id}"
    paramType = rowConfig.rewardType
  }
  info = @(rowConfig) {
    pId = rowConfig?.infoName ?? ""
    paramType = rowConfig?.infoType ?? ""
  }
}

let viewByRowType = {
   wp = {
     image = "#ui/gameuiskin#item_type_warpoints.svg"
     getText = @(value) Cost(value).toStringWithParams({ isWpAlwaysShown = true, needIcon = false })
   }
   gold = {
     image = "#ui/gameuiskin#item_type_eagles.svg"
     getText = @(value) Cost(0, value).toStringWithParams({ isGoldAlwaysShown = true, needIcon = false })
   }
   exp = {
     image = "#ui/gameuiskin#item_type_RP.svg"
     getText = @(value) Cost().setRp(value).toStringWithParams({ needIcon = false })
   }
   frp = {
     image = "#ui/gameuiskin#item_type_Free_RP.svg"
     getText = @(value) Cost().setFrp(value).toStringWithParams({ needIcon = false })
   }
   num = {
     getText = @(value) value.tostring()
   }
   sec = {
     getText = @(value) $"{value}{loc("debriefing/timeSec")}"
   }
   mul = {
     getText = @(value) $"x{value}"
   }
   pct = {
     getText = @(value) $"{(100.0 * value + 0.5).tointeger()}%"
   }
   tim = {
     getText = @(value) time.secondsToString(value, false)
   }
   ptm = {
     getText = @(value) time.getRaceTimeFromSeconds(value)
   }
   tnt = {
     getText = @(value) stdMath.roundToDigits(value * KG_TO_TONS, 3).tostring()
   }
}

function getViewByType(value, paramType, showEmpty = false) {
  if (!showEmpty && (value == 0 || (value == 1 && paramType == "mul")))
    return {
      text = ""
      image = ""
    }

  let text = viewByRowType?[paramType].getText(value) ?? ""
  return {
    text
    image = text == "" ? "" : viewByRowType?[paramType].image ?? ""
  }
}

function checkRemnantPremiumAccount() {
  if (!isProfileReceived.get() || !hasFeature("EnablePremiumPurchase")
      || !hasFeature("SpendGold"))
    return

  let currDays = time.getUtcDays()
  let expire = getRemainingPremiumTime()
  if (expire > 0)
    saveLocalByAccount("premium/lastDayHavePremium", currDays)
  if (expire >= NOTIFY_EXPIRE_PREMIUM_ACCOUNT)
    return

  let lastDaysReminder = loadLocalByAccount("premium/lastDayBuyPremiumReminder", 0)
  if (lastDaysReminder == currDays)
    return

  let lastDaysHavePremium = loadLocalByAccount("premium/lastDayHavePremium", 0)
  local msgText = ""
  if (expire > 0)
    msgText = loc("msgbox/ending_premium_account")
  else if (lastDaysHavePremium != 0) {
    let deltaDaysReminder = currDays - lastDaysReminder
    let deltaDaysHavePremium = currDays - lastDaysHavePremium
    let gmBlk = get_game_settings_blk()
    let daysCounter = gmBlk?.reminderBuyPremiumDays ?? 7
    if (2 * deltaDaysReminder >= deltaDaysHavePremium || deltaDaysReminder >= daysCounter)
      msgText = loc("msgbox/ended_premium_account")
  }

  if (msgText != "") {
    saveLocalByAccount("premium/lastDayBuyPremiumReminder", currDays)
    scene_msg_box("no_premium", null,  msgText,
          [
            ["ok", @() launchOnlineShop(null, "premium")],
            ["cancel", @() null ]
          ], "ok",
          { saved = true })
  }
}

local goDebriefingNextFunc = null

let debriefNavActions = freeze({
  btn_view_replay = @(handler) handler.onViewReplay(null)
  btn_save_replay = @(handler) handler.onSaveReplay(null)
  btn_parse_replay = @(handler) handler.onParseReplay(null)
  btn_view_highlights = @(handler) handler.onViewHighlights()
})

let guiStartDebriefingFull = @(params = {}) loadHandler(get_gui_handler("DebriefingModal"), params)

function gui_start_debriefing(_) {
  if (needLogoutAfterSession.get()) {
    setDebriefingResult(null)
    destroySessionScripted("on needLogoutAfterSession from gui_start_debriefing")
    
    deferOnce(startLogout)
    return
  }

  let gm = get_game_mode()
  let backFromReplaysFn = getBackFromReplaysFn()
  if (backFromReplaysFn != null) {
     setDebriefingResult(null)
     log("gui_nav gui_start_debriefing backFromReplaysFn");
     let temp_func = backFromReplaysFn
     log("gui_nav backFromReplaysFn = null");
     setBackFromReplaysFn(null)
     temp_func()
     updateGamercards()
     return
  }
  else
    log("gui_nav gui_start_debriefing backFromReplaysFn is null");

  if (is_benchmark_game_mode()) {
    setDebriefingResult(null)
    let title = locCurrentMissionName()
    let benchmark_data = stat_get_benchmark()
    gui_start_mainmenu()
    loadHandler(BenchmarkResultModal, { title = title benchmark_data = benchmark_data })
    return
  }
  if (gm == GM_CREDITS || gm == GM_TRAINING) {
     setDebriefingResult(null)
     gui_start_mainmenu()
     return
  }
  if (gm == GM_TEST_FLIGHT) {
    setDebriefingResult(null)
    sendFinishTestFlightToBq()
    if (get_last_called_gui_testflight() != null)
      handlersManager.callStartFunc(get_last_called_gui_testflight())
    else
      gui_start_decals()
    updateGamercards()
    return
  }
  if (isCustomMissionFlight.get()) {
    setDebriefingResult(null)
    isCustomMissionFlight.set(false)
    gui_start_mainmenu()
    return
  }

  if (needShowTutorial("takeUnit", 1)) {
    let unlockGained = getDebriefingUserLogsList({
      show = [EULT_NEW_UNLOCK]
      unlocks = [UNLOCKABLE_AIRCRAFT]
      filters = { popupInDebriefing = [true] }
    })
    if (unlockGained.len() > 0) {
      gui_start_mainmenu()
      showUnlockWnd(buildLogUnlockData(unlockGained[0]))
      return
    }
  }

  guiStartDebriefingFull()
}

eventbus_subscribe("gui_start_debriefing", gui_start_debriefing)

let DebriefingModal = class (MPStatistics) {
  sceneBlkName = "%gui/debriefing/debriefingDarg.blk"
  shouldBlurSceneBgFn = needUseHangarDof

  static awardsListsConfig = {
    streaks = {
      filter = {
          show = [EULT_NEW_STREAK]
          unlocks = [UNLOCKABLE_STREAK]
          filters = { popupInDebriefing = [false, null] }
        }
      listObjId = AwardGroupId.streaks
    }
    challenges = {
      filter = {
        show = [EULT_NEW_UNLOCK]
        unlocks = [UNLOCKABLE_CHALLENGE, UNLOCKABLE_ACHIEVEMENT]
        filters = { popupInDebriefing = [false, null] }
        checkFunc = function(userlog) { return getUnlockById(userlog.unlockId)?.battlePassSeason != null }
      }
      listObjId = AwardGroupId.challenges
    }
    unlocks = {
      filter = {
        show = [EULT_NEW_UNLOCK]
        unlocks = [UNLOCKABLE_AIRCRAFT, UNLOCKABLE_SKIN, UNLOCKABLE_DECAL, UNLOCKABLE_ATTACHABLE,
                   UNLOCKABLE_WEAPON, UNLOCKABLE_DIFFICULTY, UNLOCKABLE_ENCYCLOPEDIA, UNLOCKABLE_PILOT, UNLOCKABLE_FRAME,
                   UNLOCKABLE_MEDAL, UNLOCKABLE_CHALLENGE, UNLOCKABLE_ACHIEVEMENT, UNLOCKABLE_TITLE, UNLOCKABLE_AWARD]
        filters = { popupInDebriefing = [false, null] }
        checkFunc = function(userlog) { return getUnlockById(userlog.unlockId)?.battlePassSeason == null }
      }
      listObjId = AwardGroupId.unlocks
    }
  }

  isTeamplay = false
  isSpectator = false
  gameType = null
  gm = null
  roomEvent = null
  playersInfo = null 

  pveRewardInfo = null
  battleTasksConfigs = {}

  giftItems = null
  isAllGiftItemsKnown = false

  debugUnlocks = 0  
  debriefingResult = null

  callbackOnDebriefingClose = null

  dargToken = null
  dargPlayerById = null

  function getWidgetsList() {
    let widgets = BaseGuiHandlerWT.getWidgetsList.call(this)
    widgets.insert(0, { widgetId = DargWidgets.SCREEN, screen = "debriefScreen" })
    return widgets
  }

  function initScreen() {
    this.debriefingResult = getDebriefingResult()
    if (this.debriefingResult == null) {
      script_net_assert_once("not inited debriefing result", "try to get debriefing data")
      gatherDebriefingResult()
      this.debriefingResult = getDebriefingResult()
    }
    this.gm = this.debriefingResult.gm
    this.roomEvent = this.debriefingResult.roomEvent
    this.gameType = this.debriefingResult.gameType
    this.isTeamplay = this.debriefingResult.isTeamplay
    this.isSpectator = this.debriefingResult.isSpectator
    this.playersInfo = this.debriefingResult.playersInfo
    this.isMp = this.debriefingResult.isMp
    this.isReplay = this.debriefingResult.isReplay
    this.isCurMissionExtr = isMissionExtrByName(this.debriefingResult?.roomEvent.name ?? "")

    if (disableNetwork) 
      updateGamercards()

    this.showTab("") 

    set_presence_to_player("menu")
    this.initStatsMissionParams()
    checkLeaveRoomInDebriefing()
    closeCurVoicemenu()

    
    
    defer(function() { handlersManager.updateSceneBgBlur(true) })

    if (this.isInited)
      this.scene.findObject("debriefing_timer").setUserData(this)

    this.numberOfWinningPlaces = (this.debriefingResult?.numberOfWinningPlaces ?? -1)
    this.pveRewardInfo = this.debriefingResult?.pveRewardInfo
    this.giftItems = this.groupGiftsById(this.debriefingResult?.giftItemsInfo)
    foreach (idx, row in debriefingRows)
      if (row.show) {
        this.curStatsIdx = idx
        break
      }

    
    local resTitle = ""
    let resReward = {
      title = ""
      textWp = ""
      textRp = ""
    }
    local resTheme = DEBR_THEME.PROGRESS

    if (this.isMp) {
      let mpResult = this.debriefingResult.exp.result
      resTitle = loc("MISSION_IN_PROGRESS")

      if (this.isSpectator
           && (this.gameType & GT_VERSUS)
           && (mpResult == STATS_RESULT_SUCCESS
                || mpResult == STATS_RESULT_FAIL)) {
        if (this.isTeamplay) {
          local myTeam = Team.A
          foreach (player in this.debriefingResult.mplayers_list)
            if ((player?.isLocal ?? false)) {
              myTeam = player.team
              break
            }
          let winner = ((myTeam == Team.A) == this.debriefingResult.isSucceed) ? "A" : "B"
          resTitle = "".concat(loc("multiplayer/team_won"), loc("ui/colon"),
            loc($"multiplayer/team{winner}"))
          resTheme = DEBR_THEME.WIN
        }
        else {
          resTitle = loc("MISSION_FINISHED")
          resTheme = DEBR_THEME.WIN
        }
      }
      else if (mpResult == STATS_RESULT_SUCCESS) {
        resTitle = this.isCurMissionExtr ? loc("MISSION_FINISHED") : loc("MISSION_SUCCESS")
        resTheme = DEBR_THEME.WIN

        let victoryBonus = (!this.isCurMissionExtr && this.isMp && isDebriefingResultFull())
          ? this.getMissionBonus() : {}
        if ((victoryBonus?.textWp ?? "") != "" || (victoryBonus?.textRp ?? "") != "") {
          resReward.__update(victoryBonus)
          resReward.title = "".concat(loc("debriefing/MissionWinReward"), loc("ui/colon"))
        }
      }
      else if (mpResult == STATS_RESULT_FAIL) {
        resTitle = this.isCurMissionExtr ? loc("MISSION_FINISHED") : loc("MISSION_FAIL")
        resTheme = DEBR_THEME.LOSE

        let loseBonus = (!this.isCurMissionExtr && this.isMp && isDebriefingResultFull()) ? this.getMissionBonus() : {}
        if ((loseBonus?.textWp ?? "") != "" || (loseBonus?.textRp ?? "") != "") {
          resReward.__update(loseBonus)
          resReward.title = "".concat(loc("debriefing/MissionLoseReward"), loc("ui/colon"))
        }
      }
      else if (mpResult == STATS_RESULT_ABORTED_BY_KICK) {
        resReward.title = colorize("badTextColor", loc("MISSION_ABORTED_BY_KICK"))
        resTheme = DEBR_THEME.LOSE
      }
      else if (mpResult == STATS_RESULT_ABORTED_BY_ANTICHEAT) {
        resReward.title = colorize("badTextColor", this.getKickReasonLocText())
        resTheme = DEBR_THEME.LOSE
      }
    }
    else {
      resTitle = this.isCurMissionExtr
        ? loc("MISSION_FINISHED")
        : loc(this.debriefingResult.isSucceed ? "MISSION_SUCCESS" : "MISSION_FAIL")
      resTheme = this.debriefingResult.isSucceed ? DEBR_THEME.WIN : DEBR_THEME.LOSE
    }

    this.needPlayersTbl = this.isMp && !(this.gameType & GT_COOPERATIVE) && isDebriefingResultFull()
    this.dargToken = {}
    claimDebriefScreen(this.dargToken)
    setDebriefField(this.dargToken, "header", {
      mission = getCurMpTitle() ?? ""
      outcome = resTitle
      isExtraction = this.isCurMissionExtr
      hasRewardColumn = this.debriefingResult.needRewardColumn
      reward = resReward
      sessionId = this.debriefingResult?.sessionId ?? ""
    })
    this.gatherAwardsLists()
    this.handleActiveWager()
    this.handlePveReward()
    this.publishDargDebrief()

    if (!this.isReplay) {
      this.setGoNext()
      if (this.gm == GM_DYNAMIC) {
        save_profile(true)
        if (getDynamicResult() > MISSION_STATUS_RUNNING)
          destroySessionScripted("on iniScreen debriefing on finish dynCampaign")
        else
          g_squad_manager.setReadyFlag(true)
      }
    }
    isFirstGeneration.value = false 
    this.isInited = false
    checkLogoutScheduled()

    updateMyCountryData() 

    this.handleNoAwardsCaption()

    if (!this.isSpectator && !this.isReplay)
      sendBqEvent("CLIENT_BATTLE_2", "show_debriefing_screen", {
        gm = this.gm
        economicName = getEventEconomicName(this.roomEvent)
        difficulty = this.roomEvent?.difficulty ?? getSessionLobbyMissionData()?.difficulty ?? ""
        sessionId = this.debriefingResult?.sessionId ?? ""
        sessionTime = this.debriefingResult?.exp.sessionTime ?? 0
        originalMissionName = getSessionLobbyMissionName(true)
        missionsComplete = getMissionsComplete()
        result = resTheme
      })

    markStatsReset()
  }

  function publishDargDebrief() {
    let token = this.dargToken
    let isDone = this.state == debrState.done
    setDebriefField(token, "isDone", isDone)
    setDebriefField(token, "canShowAwardTooltips", this.skipAnim || isDone)
    let cur = this.totalCurValues
    if (cur != null && !u.isEqual(debriefScreen.get()?.totals?.values, cur))
      setDebriefField(token, "totals", { values = clone cur, texts = totalsTexts(cur) })
  }

  function onDestroy() {
    MPStatistics.onDestroy.call(this)
    if (clearDebriefScreen(this.dargToken))
      this.playCountSound(false)
  }

  function gatherAwardsLists() {
    this.awardsList = []

    this.streakAwardsList = this.getAwardsList(this.awardsListsConfig.streaks.filter)

    let wpBattleTrophy = (this.debriefingResult.exp?.wpBattleTrophy ?? 0)
    if (wpBattleTrophy > 0)
      this.streakAwardsList.append(this.getFakeUnlockDataByWpBattleTrophy(wpBattleTrophy))

    this.challengesAwardsList = this.getAwardsList(this.awardsListsConfig.challenges.filter)
    this.unlocksAwardsList = this.getAwardsList(this.awardsListsConfig.unlocks.filter)

    this.awardsList.extend(this.streakAwardsList)
    this.awardsList.extend(this.challengesAwardsList)
    this.awardsList.extend(this.unlocksAwardsList)

    this.awardsData = []
    if (this.streakAwardsList.len() > 0)
      this.awardsData.append({
        list = this.streakAwardsList
        config = this.awardsListsConfig.streaks
      })

    if (this.unlocksAwardsList.len() > 0)
      this.awardsData.append({
        list = this.unlocksAwardsList
        config = this.awardsListsConfig.unlocks
      })

    if (this.challengesAwardsList.len() > 0)
      this.awardsData.append({
        list = this.challengesAwardsList
        config = this.awardsListsConfig.challenges
      })

    if (this.awardsData.len() == 0)
      return

    let awardsItem = this.awardsData.pop()
    this.currentAwardsList = awardsItem.list
    this.currentAwardsListConfig = awardsItem.config
  }

  getFakeUnlockDataByWpBattleTrophy = @(wpBattleTrophy) getFakeUnlockData({
    iconStyle = getWPIcon(wpBattleTrophy)
    title = loc("debriefing/BattleTrophy"),
    desc = loc("debriefing/BattleTrophy/desc"),
    rewardText = Cost(wpBattleTrophy).toStringWithParams({ isWpAlwaysShown = true }),
  })

  function getAwardsList(filter) {
    let res = []
    local logsList = getDebriefingUserLogsList(filter)
    logsList = combineSimilarAwards(logsList)
    for (local i = logsList.len() - 1; i >= 0; i--)
      res.append(buildLogUnlockData(logsList[i]))

    
    if (!is_dev_version() || this.debugUnlocks <= res.len())
      return res

    logsList = getUserLogsList(filter)
    if (!logsList.len()) {
      dlog("Not found any unlocks in userlogs for debug") 
      return res
    }

    let addAmount = this.debugUnlocks - res.len()
    for (local i = 0; i < addAmount; i++)
      res.append(buildLogUnlockData(logsList[i % logsList.len()]))

    return res
  }

  function handleNoAwardsCaption() {
    local text = ""
    local color = ""
    local showInfo = false

    if ((this.debriefingResult?.haveTeamkills ?? false)) {
      text = loc("debriefing/noAwardsCaption")
      color = "bad"
    }
    else if (this.debriefingResult?.exp.eacKickMessage != null) {
      text = "".concat(this.getKickReasonLocText(), "\n",
        loc("multiplayer/reason"), loc("ui/colon"),
        colorize("activeTextColor", this.debriefingResult.exp.eacKickMessage))

      showInfo = hasFeature("AllowExternalLink")
      if (!showInfo)
        text = "".concat(text, "\n",
          loc("msgbox/error_link_format_game"), loc("ui/colon"), loc("url/support/easyanticheat"))

      color = "bad"
    }
    else if (this.pveRewardInfo && this.pveRewardInfo.warnLowActivity) {
      text = loc("debriefing/noAwardsCaption/noMinActivity")
      color = "userlog"
    }
    else if (this.debriefingResult?.exp.kickMessage != null) {
      let kickMessage = this.debriefingResult.exp.kickMessage
      text = "".concat(loc("multiplayer/reason"), loc("ui/colon"),
        colorize("activeTextColor", loc("".concat("multiplayer/", kickMessage), kickMessage)))
    }

    if (text == "")
      return

    setDebriefField(this.dargToken, "no_awards", { text, color, showInfo })
  }

  function getKickReasonLocText() {
    return loc("MISSION_ABORTED_BY_KICK/AC")
  }

  function onNoAwardsInfoBtn() {
    if (this.debriefingResult?.exp.eacKickMessage != null && !(this.debriefingResult?.haveTeamkills ?? false)
        && hasFeature("AllowExternalLink"))
      openUrl(loc("url/support/easyanticheat/kick_reasons"), false, false, "support_eac")
  }

  function reinitTotal() {
    if (this.isCurMissionExtr)
      return

    if (!this.is_show_my_stats())
      return

    if (this.state != debrState.showMyStats && this.state != debrState.showBonuses)
      return

    
    this.totalRow = this.getDebriefingRowById("Total")
    if (!this.totalRow)
      return

    let premTeaser = this.getPremTeaserInfo()

    this.totalCurValues = this.totalCurValues ?? {}
    this.totalTarValues = {}

    foreach (currency in [ "exp", "wp" ]) {
      foreach (suffix in [ "", "Teaser" ]) {
        let finalName = $"{currency}{suffix}"
        if (!(finalName in this.totalCurValues))
          this.totalCurValues[finalName] <- 0
      }

      let totalKey = getCountedResultId(this.totalRow, this.state, currency)
      this.totalCurValues[currency] <- (this.totalCurValues?[currency] ?? 0)
      this.totalTarValues[currency] <- (this.debriefingResult.counted_result_by_debrState?[totalKey] ?? 0)
      this.totalCurValues[$"{currency}Teaser"] <- (this.totalCurValues?[$"{currency}Teaser"] ?? 0)
      this.totalTarValues[$"{currency}Teaser"] <- premTeaser[currency]
    }

    let canSuggestPrem = this.canSuggestBuyPremium()
    let showTeaser = canSuggestPrem && premTeaser.isPositive

    local tooltip = ""
    if (canSuggestPrem) {
      let currencies = []
      if (premTeaser.exp > 0)
        currencies.append(Cost().setRp(premTeaser.exp).tostring())
      if (premTeaser.wp  > 0)
        currencies.append(Cost(premTeaser.wp).tostring())
      tooltip = "".concat(loc("debriefing/PremiumNotEarned"), loc("ui/colon"), "\n",
        loc("ui/comma").join(currencies, true))
    }

    setDebriefField(this.dargToken, "premiumTeaser", showTeaser ? { tooltip } : null)
    return this.updateTotal(0.0)

  }

  function handleActiveWager() {
    let activeWagerData = this.debriefingResult?.activeWager
    if (!activeWagerData)
      return

    let wager = findItemByUid(activeWagerData.wagerInventoryId, itemType.WAGER) ||
      findItemById(activeWagerData.wagerShopId)
    if (wager == null) 
      return

    let wagerResult = activeWagerData.wagerResult
    let isWagerEnded = wagerResult == "WagerWin" || wagerResult == "WagerFail"
    let resultText = isWagerEnded ? activeWagerData.wagerText : ""
    let winsText = isWagerEnded
      ? loc("items/wager/numWins", { numWins = activeWagerData.wagerNumWins, maxWins = wager.maxWins }) : ""
    let failsText = isWagerEnded
      ? loc("items/wager/numFails", { numFails = activeWagerData.wagerNumFails, maxFails = wager.maxFails }) : ""

    setDebriefField(this.dargToken, "wager", {
      item = mkDebriefRewardItem(wager)
      result = wagerResult
      resultText
      winsText
      failsText
    })
    return this.updateMyStatsTopBarArrangement()

  }

  function handlePveReward() {
    let isVisible = !!this.pveRewardInfo && this.pveRewardInfo.isVisible

    if (isVisible) {
      let info = this.pveRewardInfo
      let received = findItemById(info.receivedTrophyName)
      let prize = this.getTrophyPrizeMarkup(received)
      let prizeLayer = prize == "" ? null
        : LayersIcon.findLayerCfg($"{received.iconStyle}_item_place_container") ?? LayersIcon.findLayerCfg("item_place_container")
      setDebriefField(this.dargToken, "pve_reward", {
        goal = info.victoryStageTime
        stages = this.getPveRewardStages().map(@(stage) {
          at = stage.at
          text = stage.text
          item = stage.trophy?.getNameView(0, false)
          received = stage.isReceived
        })
        reachedItem = mkDebriefRewardItem(findItemById(info.reachedTrophyName), { openedPicture = true })
        rewardItem = prize == "" ? null : mkDebriefRewardItem(received,
          { overrideLayeredImage = LayersIcon.genDataFromLayer(prizeLayer, prize) })
        receivedEarlier = info.isRewardReceivedEarlier
      })
      setDebriefField(this.dargToken, "pve_progress", 0)
    }
  }

  function hasGiftItem() {
    if (!this.giftItems)
      return false

    foreach (itemData in this.giftItems) {
      let item = findItemById(itemData.item)
      if (item)
        return true
    }

    return false
  }

  function handleGiftItems() {
    if (this.isAllGiftItemsKnown)
      return

    if (this.giftItems == null && !this.isCurMissionExtr)
      return
    let entries = this.giftItems ?? []
    let isExtraction = this.isCurMissionExtr
    let paneId = isExtraction ? "extraction_resources" : "gifts"
    let previous = debriefScreen.get()?[paneId]
    let openedTrophy = previous?.openedTrophy
    let items = entries.map(function(data) {
      let item = findItemById(data.item)
      if (item == null || (!isExtraction && item.isHiddenItem()))
        return null
      let layers = data.item == openedTrophy?.itemId ? openedTrophy?.layers : null
      return mkDebriefRewardItem(item, {
        giftItemId = data.item
        count = data.count
        bigPicture = isExtraction, border = isExtraction, overrideLayeredImage = layers
        hasCraftTimer = isExtraction, shouldHideAdditionalAmmount = !isExtraction
        enableBackground = !isExtraction && layers == null && (data?.enableBackground ?? false)
      })
    })
    this.isAllGiftItemsKnown = this.giftItems != null && !items.contains(null)
    let view = isExtraction ? { items = items.filter(@(item) item != null), hasGifts = entries.len() > 0, openedTrophy } : {
      items
      openedTrophy
      canShowAll = entries.len() > DEBRIEF_GIFT_PREVIEW_LIMIT
      workshopItemId = previous?.workshopItemId
      isSmall = this.challengesAwardsList.len() > 0
    }
    setDebriefField(this.dargToken, paneId, view)
  }

  function onEventItemsShopUpdate(_p) {
    if (!ownsDebriefScreen(this.dargToken))
      return
    if (this.state >= debrState.showMyStats)
      this.handleGiftItems()
    if (this.state >= debrState.done)
      this.updateInventoryButton()
    if (debriefScreen.get()?.wager == null)
      this.handleActiveWager()
  }

  function onViewRewards() {
    openTrophyRewardsList({ rewardsArray = this.giftItems })
  }

  function groupGiftsById(items) {
    if (!items || items.len() == 0)
      return null

    let res = [clone items[0]]
    for (local i = 1; i < items.len(); i++) {
      local isRepeated = false
      foreach (r in res)
        if (items[i].item == r.item) {
          r.count += items[i].count
          isRepeated = true
        }

      if (!isRepeated)
        res.append(clone items[i])
    }
    return res
  }

  function openGiftTrophy() {
    if (!this.giftItems?[0]?.needOpen)
      return

    let trophyItemId = this.giftItems[0].item
    let filteredLogs = getDebriefingUserLogsList({
      show = [EULT_OPEN_TROPHY]
      checkFunc = function(userlog) { return trophyItemId == userlog.id }
    })

    if (filteredLogs.len() == 0)
      return

    guiStartOpenTrophy({ [trophyItemId] = filteredLogs })
    this.skipRoulette = true
  }

  function onEventTrophyContentVisible(params) {
    let trophyItem = params?.trophyItem
    if (!trophyItem?.id || this.giftItems?[0].item != trophyItem.id)
      return
    if (!ownsDebriefScreen(this.dargToken))
      return

    let paneId = this.isCurMissionExtr ? "extraction_resources" : "gifts"
    let pane = debriefScreen.get()?[paneId] ?? {}
    let index = pane?.items.findindex(@(item) item?.giftItemId == trophyItem.id)
    let prize = index == null ? "" : this.getTrophyPrizeMarkup(trophyItem)
    let openedTrophy = pane?.openedTrophy
    if (index != null && prize != "" && (openedTrophy?.itemId != trophyItem.id || openedTrophy?.layers != prize)) {
      let items = clone pane.items
      items[index] = items[index].__merge({ layered_image = prize, enableBackground = false })
      setDebriefField(this.dargToken, paneId, pane.__merge({ items, openedTrophy = { itemId = trophyItem.id, layers = prize } }))
    }
  }

  function getPveRewardStages() {
    let { receivedTrophyName, stagesTime, isRewardReceivedEarlier, victoryStageTime } = this.pveRewardInfo
    let stage = []

    foreach (val in stagesTime) {
      let isVictoryStage = val == victoryStageTime

      let text = isVictoryStage ? loc("debriefing/victory")
       : time.secondsToString(val, true, true)

      let trophyName = get_pve_trophy_name(val, isVictoryStage)
      let isReceivedInLastBattle = trophyName && trophyName == receivedTrophyName
      let trophy = !isRewardReceivedEarlier && trophyName ?
        findItemById(trophyName) : null

      stage.append({
        at = val
        text = text
        trophy
        isReceived = isReceivedInLastBattle
      })
    }

    return stage
  }

  function getTrophyPrizeMarkup(trophyItem) {
    if (trophyItem == null)
      return ""
    let filteredLogs = getDebriefingUserLogsList({
      show = [EULT_OPEN_TROPHY]
      checkFunc = function(userlog) { return trophyItem.id == userlog.id }
    })

    foreach (logObj in filteredLogs) {
      let layer = getPrizeImageByConfig(logObj, false)
      if (layer != "")
        return layer
    }
    return ""
  }

  function updatePvEReward(dt) {
    if (!this.pveRewardInfo)
      return
    let current = debriefScreen.get()?.pve_progress
    if (current != null) {
      let value = this.getPveRewardProgress(current, dt)
      if (value != current)
        setDebriefField(this.dargToken, "pve_progress", value)
    }
  }

  getPveRewardProgress = @(value, dt) this.skipAnim ? this.pveRewardInfo.sessionTime
    : blendProp(value, this.pveRewardInfo.sessionTime, this.statsTime, dt).tointeger()

  function showTab(tabName) {
    if (this.curTab == tabName)
      return
    this.curTab = tabName
    return setDebriefField(this.dargToken, "tab", tabName)
  }

  function onUpdate(_obj, dt) {
    this.needPlayCount = false
    if (this.isSceneActiveNoModals() && this.debriefingResult) {
      if (this.state != debrState.done && !this.updateState(dt))
        this.switchState()
      this.updateTotal(dt)
      this.publishDargDebrief()
    }
    this.playCountSound(this.needPlayCount)
  }

  function playCountSound(play) {
    if (isSony)
      return

    play = play && !this.isInProgress
    if (play != this.isCountSoundPlay) {
      if (play)
        start_gui_sound("deb_count")
      else
        stop_gui_sound("deb_count")
      this.isCountSoundPlay = play
    }
  }

  function updateState(dt) {
    let state = this.state
    if (state == debrState.showPlayers)
      return this.updatePlayersTable(dt)

    if (state == debrState.showAwards)
      return this.updateAwards(dt)

    if (state == debrState.showMyStats)
      return this.updateMyStats(dt)

    if (state == debrState.showBonuses)
      return this.updateBonusStats(dt)

    return false
  }

  function updateMyStatObjects() {
    if (this.state != debrState.done)
      this.showTab("my_stats")

    if (this.isCurMissionExtr)
      this.showCollectedResourcesTitle()
    else
      this.showMyPlaceInTable()

    this.updateMyStatsTopBarArrangement()
    this.handleGiftItems()
  }

  function switchState() {
    if (this.state >= debrState.done)
      return

    this.state++
    this.statsTimer = 0
    this.reinitTotal()

    if (this.state == debrState.showPlayers) {
      this.loadAwardsList()
      this.loadBattleTasksList()

      if (!this.needPlayersTbl)
        return this.switchState()

      this.showTab("players_stats")
      if (!this.skipAnim)
        this.guiScene.playSound("deb_players_on")
      this.initPlayersTable()
      this.loadBattleLog()
      this.loadChatHistory()
      this.loadWwCasualtiesHistory()
    }
    else if (this.state == debrState.showAwards) {

      if (!this.is_show_my_stats() || !this.is_show_awards_list())
        return this.switchState()

      if (this.awardDelay * this.awardsList.len() > this.awardsAppearTime)
        this.awardDelay = this.awardsAppearTime / this.awardsList.len()
    }
    else if (this.state == debrState.showMyStats) {
      if (!this.is_show_my_stats())
        return this.switchState()

      this.updateMyStatObjects()
    }
    else if (this.state == debrState.showBonuses) {
      this.statsTimer = this.statsBonusDelay

      if (!this.is_show_my_stats())
        return this.switchState()
      if (!this.totalRow)
        return this.switchState()

      
      let textArray = []

      if (this.debriefingResult.mulsList.len())
        textArray.append(loc("bonus/xpFirstWinInDayMul/tooltip"))

      let bonusNames = {
        premAcc = "charServer/chapter/premium"
        premMod = "modification/premExpMul"
        booster = "itemTypes/booster"
      }
      let tblTotal = (this.debriefingResult.exp?.tblTotal ?? {})
      let bonusesTotal = []
      foreach (bonusType in [ "premAcc", "premMod", "booster" ]) {
        let bonusExp = (tblTotal?[$"{bonusType}Exp"] ?? 0)
        let bonusWp  = (tblTotal?[$"{bonusType}Wp"] ?? 0)
        if (!bonusExp && !bonusWp)
          continue
        bonusesTotal.append("".concat(loc((bonusNames?[bonusType] ?? "")), loc("ui/colon"),
          Cost(bonusWp, 0, bonusExp).tostring()))
      }
      if (!u.isEmpty(bonusesTotal))
        textArray.append("\n".join(bonusesTotal, true))

      let boostersText = this.getBoostersText()
      if (!u.isEmpty(boostersText))
        textArray.append(boostersText)

      if (u.isEmpty(textArray)) 
        return this.switchState()

      if (!isDebriefingResultFull() &&
          !((this.gameType & GT_RACE) &&
            this.debriefingResult.exp.result == STATS_RESULT_IN_PROGRESS))
        textArray.append(loc("debriefing/most_award_after_battle"))

      textArray.insert(0, loc("charServer/chapter/bonuses"))
      setDebriefField(this.dargToken, "bonus", { text = "\n\n".join(textArray, true),
        startMsec = this.skipAnim ? null : get_time_msec(), flyTime = this.statsBonusTime,
        image = havePremium.get() ? "#ui/gameuiskin#medal_premium.svg" : "#ui/gameuiskin#medal_bonus.svg" })
      if (!this.skipAnim)
        this.guiScene.playSound("deb_medal")
      return this.updateMyStatsTopBarArrangement()

    }
    else if (this.state == debrState.done) {
      this.skipAnim = true
      this.fillLeaderboardChanges()
      this.updateInfoText()
      this.fillResearchingMods()
      this.fillResearchingUnits()
      this.updateStartButton()
      this.updateBuyPremiumAwardButton()
      this.updateInventoryButton()
      this.showDargTabs()
      this.updateListsButtons()
      this.publishDargDebrief()
      this.checkPopupWindows()
      this.throwBattleEndEvent()
    }
  }

  function updateMyStats(dt) {
    if (this.curStatsIdx < 0)
      return false 

    this.statsTimer -= dt

    this.updatePvEReward(dt)

    local haveChanges = false
    let upTo = min(this.curStatsIdx, debriefingRows.len() - 1)
    for (local i = 0; i <= upTo; i++)
      if (debriefingRows[i].show)
        haveChanges = !this.updateStat(debriefingRows[i], this.skipAnim ? 10 * dt : dt, i == upTo) || haveChanges

    if (haveChanges || this.curStatsIdx < debriefingRows.len()) {
      if ((this.statsTimer < 0 || this.skipAnim) && this.curStatsIdx < debriefingRows.len()) {
        do
          this.curStatsIdx++
        while (this.curStatsIdx < debriefingRows.len() && !debriefingRows[this.curStatsIdx].show)
        this.statsTimer += this.statsNextTime
      }
      return true
    }
    return false
  }

  function updateBonusStats(dt) {
    this.statsTimer -= dt
    if (this.statsTimer < 0 || this.skipAnim) {
      local haveChanges = false
      foreach (row in debriefingRows)
        if (row.show)
          haveChanges = !this.updateStat(row, this.skipAnim ? 10 * dt : dt, false) || haveChanges
      return haveChanges
    }
    return true
  }

  function updateStat(row, dt, needScroll) {
    local finished = true
    let rowId =$"row_{row.id}"
    let token = this.dargToken
    let justCreated = row.id not in debriefItems.get()
    if (justCreated) {
      let titleTooltip = "tooltip" in row ? loc(row.tooltip) : null
      let tooltipId = titleTooltip != null || row.hideTooltip || this.debriefingResult?.exp.aircrafts == null
        ? null : object_to_json_string({ ttype = "DEBRIEF_STAT_ROW", id = row.id })
      let props = u.isFunction(row?.rowProps) ? row.rowProps() : row?.rowProps
      foreach (field, value in { label = row.getName(), labelIcon = row.getNameIcon?(), titleTooltip, tooltipId, props })
        setDebriefItem(token, row.id, field, value)
      setDebriefField(token, "rowIds", [...debriefScreen.get()?.rowIds, row.id])
    }

    if (!("curValues" in row) || justCreated)
      row.curValues <- { value = 0, reward = 0 }
    let curValues = row.curValues
    if (needScroll)
      setDebriefField(token, "scrollTarget", rowId)

    foreach (p in ["value", "reward"]) {
      if (!this.debriefingResult.needRewardColumn && p == (row.canShowRewardAsValue ? "value" : "reward"))
        continue

      local targetValue = 0
      if (p != "value" || isInArray(row.rowType, ["wp", "exp", "gold"])) {
        let tblKey = getCountedResultId(row, this.state, p == "value" ? row.rowType : row.rewardType)
        targetValue = (this.debriefingResult.counted_result_by_debrState?[tblKey] ?? 0)
      }

      if (targetValue == 0)
        targetValue = this.getStatValue(row, p)

      if (targetValue == null || (!justCreated && targetValue == curValues[p]))
        continue

      local nextValue = 0
      if (!this.skipAnim) {
        nextValue = blendProp(curValues[p], targetValue, row.isOverall ? this.totalStatsTime : this.statsTime, dt)
        if (nextValue != targetValue)
          finished = false
        if (p != "value" || !isInArray(row.rowType, ["mul", "tim", "pct", "ptm", "tnt"]))
          nextValue = nextValue.tointeger()
      }
      else
        nextValue = targetValue

      curValues[p] = nextValue
      let showEmpty = ((p == "value") != row.isOverall) && row.isVisibleWhenEmpty()
      local paramType = p == "value" ? row.rowType : row.rewardType

      if (row.isFreeRP && paramType == "exp")
        paramType = "frp" 

      let { text, image } = getViewByType(nextValue, paramType, showEmpty)
      setDebriefItem(token, row.id, p, { text, image })
    }
    this.needPlayCount = this.needPlayCount || !finished
    return finished
  }

  function getStatValue(row, name, tgtName = null) {
    if (!tgtName)
      tgtName = "base"
    return !u.isTable(row[name]) ? row[name] : row[name]?[tgtName]
  }

  function updateTotal(dt) {
    if (!this.isInited && (!this.totalCurValues || u.isEqual(this.totalCurValues, this.totalTarValues)))
      return

    if (this.isInited) {
      let country = this.getDebriefingCountry()
      if (country in playerRankByCountries && playerRankByCountries[country] >= maxCountryRank.get()) {
        this.totalTarValues.exp = this.getStatValue(this.totalRow, "exp", "prem")
        dt = 1000 
      }
    }

    foreach (p in [ "exp", "wp", "expTeaser", "wpTeaser" ])
      if (this.totalCurValues[p] != this.totalTarValues[p]) {
        this.totalCurValues[p] = this.skipAnim ? this.totalTarValues[p] :
          blendProp(this.totalCurValues[p], this.totalTarValues[p], this.totalStatsTime, dt).tointeger()

        this.needPlayCount = true
      }
  }

  function getModExp(airData) {
    if ((airData?.expModuleCapped ?? false))
      return airData.expInvestModule
    return airData.expModsTotal 
  }

  function fillResearchingMods() {
    if (!isDebriefingResultFull())
      return

    let usedUnitsList = []
    foreach (unitId, unitData in this.debriefingResult.exp.aircrafts) {
      let unit = getAircraftByName(unitId)
      if (unit && this.isShowUnitInModsResearch(unitId))
        usedUnitsList.append({ unit = unit, unitData = unitData })
    }

    usedUnitsList.sort(function(a, b) {
      let haveInvestA = a.unitData.investModuleName == ""
      let haveInvestB = b.unitData.investModuleName == ""
      if (haveInvestA != haveInvestB)
        return haveInvestA ? 1 : -1
      let expA = a.unitData.expTotal
      let expB = b.unitData.expTotal
      if (expA != expB)
        return (expA > expB) ? -1 : 1
      return 0
    })

    let handler = this
    setDebriefField(this.dargToken, "modifications", usedUnitsList.map(@(data) handler.getDargResearchMod(data.unit, data.unitData)))
  }

  function fillResearchingUnits() {
    let handler = this
    if (!isDebriefingResultFull()) {
      let aircrafts = this.debriefingResult?.exp.aircrafts
      let hasResearch = (aircrafts != null && (this.getExpInvestUnitTotal() > 0
          || aircrafts.findvalue(@(_, id) handler.isShowUnitInModsResearch(id)) != null))
        || unitTypes.types.findvalue(@(ut) handler.getResearchUnitInfo(ut.name) != null) != null
      setDebriefField(this.dargToken, "research_units", hasResearch ? { isPending = true } : null)
      return
    }

    let list = unitTypes.types.map(@(ut) handler.getResearchUnitMarkupData(ut.name))
      .filter(@(item) item != null)
      .map(@(item) {
        id = $"research_{item.id}"
        slot = getUnitSlotView(item.unit, item.params)
      })
    let expInvest = this.getExpInvestUnitTotal()
    let hint = list.len() == 0 && expInvest > 0
      ? stripTags(format(loc("debriefing/all_units_researched"), Cost().setRp(expInvest).tostring())) : null
    setDebriefField(this.dargToken, "research_units", list.len() > 0 || hint != null ? { units = list, hint } : null)
  }

  function onEventUnitBought(_p) {
    this.fillResearchingUnits()
  }

  function onEventUnitRented(_p) {
    this.fillResearchingUnits()
  }

  function isShowUnitInModsResearch(unitId) {
    let unitData = this.debriefingResult.exp.aircrafts?[unitId]
    return unitData?.expTotal && unitData?.sessionTime &&
      ((unitData?.investModuleName ?? "") != "" ||
      isUsedPlayersOwnUnit(this.playersInfo?[userIdInt64.get()], unitId))
  }

  function hasAnyFinishedResearch() {
    if (!this.debriefingResult)
      return false
    foreach (ut in unitTypes.types) {
      let unit = this.getResearchUnitInfo(ut.name)?.unit
      if (unit && !isUnitInResearch(unit))
        return true
    }
    foreach (unitId, unitData in this.debriefingResult.exp.aircrafts) {
      let modName = (unitData?.investModuleName ?? "")
      if (modName == "")
        continue
      let unit = getAircraftByName(unitId)
      let mod = unit && getModificationByName(unit, modName)
      if (unit && mod && isModResearched(unit, mod))
        return true
    }
    return false
  }

  function getExpInvestUnitTotal() {
    local res = 0
    foreach (_unitId, unitData in this.debriefingResult.exp.aircrafts)
      res += unitData?.expInvestUnitTotal ?? 0
    return res
  }

  function getResearchUnitInfo(unitTypeName) {
    let unitId = this.debriefingResult?.exp[$"investUnitName{unitTypeName}"] ?? ""
    let unit = getAircraftByName(unitId)
    if (!unit)
      return null
    local expInvest = this.debriefingResult?.exp[$"expInvestUnit{unitTypeName}"] ?? 0
    expInvest = this.applyItemExpMultiplicator(expInvest)
    if (expInvest <= 0)
      return null
    return { unit = unit, expInvest = expInvest }
  }

  function getResearchUnitMarkupData(unitTypeName) {
    let info = this.getResearchUnitInfo(unitTypeName)
    if (!info)
      return null

    return {
      id = info.unit.name
      unit = info.unit
      params = {
        diffExp = info.expInvest
        tooltipParams = {
          researchExpInvest = info.expInvest
          boosterEffects = this.getBoostersTotalEffects()
        }
      }
    }
  }

  function applyItemExpMultiplicator(itemExp) {
    local multBonus = 0
    if (this.debriefingResult.mulsList.len() > 0)
      foreach (_idx, table in this.debriefingResult.mulsList)
        multBonus += (table?.exp ?? 0)

    itemExp = multBonus == 0 ? itemExp : itemExp * multBonus
    return itemExp
  }

  function getResearchModFromAirData(air, airData) {
    let curResearch = airData.investModuleName
    if (curResearch != "")
      return getModificationByName(air, curResearch)
    return null
  }

  function getResearchModTooltipIds(unit, mod, diffExp) {
    return {
      unitTooltipId = getTooltipType("UNIT").getTooltipId(unit.name, { boosterEffects = this.getBoostersTotalEffects() })
      modTooltipId = mod != null
        ? MODIFICATION.getTooltipId(unit.name, mod.name, { diffExp, curEdiff = this.getCurrentEdiff() })
        : ""
    }
  }

  isResearchModCompleted = @(unit, mod, airData) mod != null
    && ((airData?.expModuleCapped ?? false) || isModResearched(unit, mod))

  function getDargResearchMod(unit, airData) {
    let mod = this.getResearchModFromAirData(unit, airData)
    let diffExp = this.getModExp(airData)
    let row = {
      ...this.getResearchModTooltipIds(unit, mod, diffExp)
      id = $"modifications_{unit.name}"
      title = getUnitName(unit).replace(nbsp, " ")
      image = image_for_air(unit)
    }
    if (mod == null) {
      let msg = findAnyNotResearchedMod(unit)
        ? "debriefing/but_not_any_research_active" : "debriefing/but_all_mods_researched"
      return row.__update({ detail = format(loc(msg), Cost().setRp(diffExp || airData.expTotal).tostring()) })
    }

    let view = getWeaponItemViewParams($"mod_{unit.name}", unit, mod,
      { diffExp, limitedName = false, curEdiff = this.getCurrentEdiff(), showButtons = false })
    let cell = getWeaponryCellModel(unit, mod, view, { hasBestMark = false, hasUnseenMark = false }, null, false)
    return row.__update({
      cell
      completed = this.isResearchModCompleted(unit, mod, airData)
      oldProgress = view.hideProgressBlock || view.hideOldResearchProgress ? 0 : view.oldResearchProgress
    })
  }

  function getCurrentEdiff() {
    let ediff = this.roomEvent ? events.getEDiffByEvent(this.roomEvent) : -1
    return ediff != -1 ? ediff : get_mission_mode()
  }

  onEventModBought = @(_p) this.fillResearchingMods()
  onEventUnitModsRecount = @(_p) this.fillResearchingMods()

  function fillLeaderboardChanges() {
    let logs = getDebriefingUserLogsList({ show = [EULT_SESSION_RESULT] })
    if (logs.len() == 0)
      return

    let { tournamentResult = null, eventId = null } = logs[0]
    if (tournamentResult == null || events.getEvent(eventId)?.leaderboardEventTable != null)
      return

    let { newStat, oldStat } = tournamentResult
    let lbDiff = getLbDiff(newStat, oldStat)
    let items = eventsTableConfig
      .filter(@(field) field.field in newStat && events.checkLbRowVisibility(field, { eventId }))
      .map(@(field) getLeaderboardItemView(field, newStat[field.field], lbDiff?[field.field]))
    setDebriefField(this.dargToken, "leaderboard_changes", items.map(@(item) item.__merge({ name = locText(item.name) })))
    setDebriefField(this.dargToken, "scrollTarget", "leaderbord_stats")
  }

  function onSkip() {
    this.skipAnim = true
  }

  function canShowStatRowTooltip(id) {
    return this.curTab == "my_stats" && this.state == debrState.done && ownsDebriefScreen(this.dargToken)
      && this.isSceneActiveNoModals() && !isDargModalOverShell()
      && this.debriefingResult != null && debriefItems.get()?[id]?.tooltipId != null
  }

  function getTrTooltipView(id) {
    if (this.debriefingResult?.exp?.aircrafts == null)
      return null
    let tRow = this.getDebriefingRowById(id)
    if (!tRow || tRow.hideTooltip)
      return null
    if (tRow?.getBattleRewardView != null) {
      let battleReward = tRow.getBattleRewardView(this.debriefingResult)
      return battleReward == null ? null : { battleReward = battleReward.__update({ allowToCopy = false }) }
    }
    let rowsCfg = []
    if (!tRow.joinRows) {
      if (tRow.isCountedInUnits) {
        foreach (unitId, unitData in this.debriefingResult.exp.aircrafts)
          rowsCfg.append({
            row     = tRow
            name    = getUnitName(unitId)
            expData = unitData
            unitId  = unitId
          })
      }
      else {
        rowsCfg.append({
          row     = tRow
          name    = tRow.getName()
          expData = this.debriefingResult.exp
        })
      }
    }

    if (tRow.joinRows || tRow.tooltipExtraRows) {
      let extraRows = []
      if (tRow.joinRows)
        extraRows.extend(tRow.joinRows)
      if (tRow.tooltipExtraRows)
        extraRows.extend(tRow.tooltipExtraRows())

      foreach (extId in extraRows) {
        let extraRow = this.getDebriefingRowById(extId)
        if (extraRow.show || extraRow.showInTooltips)
          rowsCfg.append({
            row     = extraRow
            name    = extraRow.getName()
            expData = this.debriefingResult.exp
          })
      }
    }

    if (!rowsCfg.len())
      return null

    return { statRow = {
      rows = this.getTrTooltipRowsView(rowsCfg, tRow)
      tooltipComment = tRow.tooltipComment ? tRow.tooltipComment() : null
      commentMaxWidth = tRow?.commentMaxWidth
    } }
  }

  function getTrTooltipRowsView(rowsCfg, tRow) {
    let view = []

    let boosterEffects = this.getBoostersTotalEffects()

    foreach (cfg in rowsCfg) {
      let rowView = {
        name = cfg.name
      }

      let rowTbl = cfg.expData?[getTableNameById(cfg.row)]

      foreach (currency in [ "exp", "wp" ]) {
        if (cfg.row.rowType != currency && cfg.row.rewardType != currency)
          continue
        let currencySourcesView = []
        foreach (source in rewardsBonusTypes) {
          let val = rowTbl?[$"{source}{capitalize(currency)}"] ?? 0
          if (val <= 0)
            continue
          local extra = ""
          if (source == "booster") {
            let effect = boosterEffects?[$"{currency == "exp" ? "xp" : currency}Rate"] ?? 0
            if (effect)
              extra = colorize("fadedTextColor", loc("ui/parentheses", { text = $"{effect.tointeger()}%" }))
          }
          let { text, image } = getViewByType(val, currency)
          currencySourcesView.append((sourcesConfig?[source] ?? {}).__merge({
            text = $"{text}{extra}"
            currencyImg = image
          }))
        }
        if (currencySourcesView.len() > 1) {
          if (!("bonuses" in rowView))
            rowView.bonuses <- []
          rowView.bonuses.append({ sources = currencySourcesView })
        }
      }

      let extraBonuses = tRow.tooltipRowBonuses(cfg?.unitId, cfg.expData)
      if (extraBonuses) {
        if (!("bonuses" in rowView))
          rowView.bonuses <- []
        rowView.bonuses.append(extraBonuses)
      }

      foreach (p in ["time", "value", "reward", "info"]) {
        let { paramType, pId, showEmpty = false } = statTooltipColumnParamByType[p](cfg.row)
        let { text, image } = getViewByType(cfg.expData?[pId] ?? 0, paramType, showEmpty)
        rowView[p] <- text
        if (image != "")
          rowView[$"{p}_image"] <- image
      }

      view.append(rowView)
    }

    let showColumns = { time = false, value = false, reward = false, info = false }
    foreach (rowView in view)
      foreach (col, _isShow in showColumns)
        if (!u.isEmpty(rowView[col]))
          showColumns[col] = true
    foreach (rowView in view)
      foreach (col, isShow in showColumns)
        if (isShow && u.isEmpty(rowView[col]))
          rowView[col] = nbsp

    let headerRow = { name = colorize("fadedTextColor", loc("options/unit")) }
    foreach (col, isShow in showColumns) {
      local title = ""
      if (isShow)
        title = col == "value" ? tRow.getIcon()
          : col == "time" ? loc("icon/timer")
          : ""
      headerRow[col] <- colorize("fadedTextColor", title)
    }
    view.insert(0, headerRow)

    return view
  }

  function getDebriefingRowById(id) {
    return u.search(debriefingRows, @(row) row.id == id)
  }

  function getPremTeaserInfo() {
    let totalWp = this.debriefingResult.exp?.wpTotal  ?? 0
    let totalRp = this.debriefingResult.exp?.expTotal ?? 0
    let virtPremAccWp = this.debriefingResult.exp?.tblTotal.virtPremAccWp  ?? 0
    let virtPremAccRp = this.debriefingResult.exp?.tblTotal.virtPremAccExp ?? 0

    let totalWithPremWp = (totalWp <= 0 || virtPremAccWp <= 0) ? 0 : (totalWp + virtPremAccWp)
    let totalWithPremRp = (totalRp <= 0 || virtPremAccRp <= 0) ? 0 : (totalRp + virtPremAccRp)

    return {
      exp  = totalWithPremRp
      wp   = totalWithPremWp
      isPositive = totalWithPremRp > 0 || totalWithPremWp > 0
    }
  }

  function canSuggestBuyPremium() {
    return !havePremium.get() && hasFeature("SpendGold") && hasFeature("EnablePremiumPurchase")
  }

  getBqEventPremBtnParams = @() {
    sessionId = this.debriefingResult?.sessionId ?? ""
    premiumRewardWp = get_premium_reward_wp()
    entitelmentId = this.getEntitlementWithAward()
  }

  canShowBuyPremiumAward = @() this.canSuggestBuyPremium() && this.gm == GM_DOMINATION && this.checkPremRewardAmount()

  function updateBuyPremiumAwardButton() {
    let isShow = this.canShowBuyPremiumAward()
    let awardText = isShow ? this.getCurAwardText() : null
    if (debriefScreen.get()?.premium_award == awardText)
      return
    setDebriefField(this.dargToken, "premium_award", awardText)

    if (isShow)
      sendBqEvent("CLIENT_GAMEPLAY_1", "debriefing_premium_button_discovery", this.getBqEventPremBtnParams())
    return this.updateMyStatsTopBarArrangement()
  }

  function getEntitlementWithAward() {
    let priceBlk = getShopPriceBlk()
    let l = priceBlk.blockCount()
    for (local i = 0; i < l; i++)
      if (priceBlk.getBlock(i)?.allowBuyWithAward)
        return priceBlk.getBlock(i).getBlockName()
    return null
  }

  function checkPremRewardAmount() {
    if (!this.getEntitlementWithAward())
      return false
    if (get_premium_reward_wp() >= minValuesToShowRewardPremium.get().wp)
      return true
    let exp = get_premium_reward_xp()
    return exp >= minValuesToShowRewardPremium.get().exp
  }

  function onDargBuyPremiumAward() {
    if (this.state == debrState.done && this.curTab == "my_stats" && !this.isInProgress
        && debriefScreen.get()?.premium_award != null && this.canShowBuyPremiumAward())
      this.onBuyPremiumAward()
  }

  function onBuyPremiumAward() {
    sendBqEvent("CLIENT_GAMEPLAY_1", "debriefing_premium_button_activation", this.getBqEventPremBtnParams())

    if (havePremium.get())
      return
    let entName = this.getEntitlementWithAward()
    if (!entName) {
      assert(false, "Error: not found entitlement with premium award")
      return
    }

    let ent = getEntitlementConfig(entName)
    let entNameText = getEntitlementName(ent)
    let price = Cost(0, ent?.goldCost ?? 0)
    let cb = Callback(this.onBuyPremiumAward, this)

    let msgText = format(loc("msgbox/EarnNow"), entNameText, this.getCurAwardText(), price.getTextAccordingToBalance())
    this.msgBox("not_all_mapped", msgText,
    [
      ["ok", function() {
        if (!checkBalanceMsgBox(price, cb))
          return false

        let bqEventPremBtnParams = this.getBqEventPremBtnParams()
        this.taskId = purchase_entitlement_and_get_award(entName)
        if (this.taskId >= 0) {
          set_char_cb(this, this.slotOpCb)
          this.showTaskProgressBox()
          this.afterSlotOp = function() {
            sendBqEvent("CLIENT_GAMEPLAY_1", "debriefing_premium_purchase_confirmation", bqEventPremBtnParams)
            this.addPremium()
          }
        }
      }],
      ["cancel", @() null]
    ], "ok", { cancel_fn = @() null })
  }

  function addPremium() {
    if (!havePremium.get() || !ownsDebriefScreen(this.dargToken))
      return

    debriefingAddVirtualPremAcc()

    let shownIds = debriefingRows.filter(@(row) row.show).map(@(row) row.id)
    setDebriefField(this.dargToken, "rowIds", (debriefScreen.get()?.rowIds ?? []).filter(@(id) shownIds.contains(id)))

    this.updateBuyPremiumAwardButton()
    this.reinitTotal()
    this.skipAnim = false
    this.state = debrState.showBonuses - 1
    this.switchState()
    updateGamercards()
  }

  function updateAwards(dt) {
    this.statsTimer -= dt

    if (this.statsTimer < 0 || this.skipAnim) {
      if (this.awardsList && this.curAwardIdx < this.awardsList.len()) {
        if (this.currentAwardsListIdx >= this.currentAwardsList.len()) {
          if (this.awardsData.len() == 0)
            return false

          let awardsItem = this.awardsData.pop()
          this.currentAwardsList = awardsItem.list
          this.currentAwardsListConfig = awardsItem.config

          if (this.challengesAwardsList.len() > 0) {
            setDebriefField(this.dargToken, "hasChallenges", true)
          }

          this.currentAwardsListIdx = 0
        }

        let giftsCount = this.giftItems?.len() ?? 0
        local awardSize = null
        if(this.currentAwardsListConfig == this.awardsListsConfig.challenges
          && this.currentAwardsList.len() == 1 && giftsCount == 0)
            awardSize = "2@debriefingUnlockIconSize"

        this.addAward(awardSize)
        this.statsTimer += this.awardDelay
        this.curAwardIdx++
        this.currentAwardsListIdx++
      }
      else if (this.curAwardIdx == this.awardsList.len()) {
        
        this.statsTimer += this.nextWndDelay
        this.curAwardIdx++
      }
      else
        return false
    }
    return true
  }

  function addAward(awardSize = null) {
    let config = this.currentAwardsList[this.currentAwardsListIdx]
    let award = mkDebriefAward(config, this.curAwardIdx, {
      groupId = this.currentAwardsListConfig.listObjId, groupTotal = this.currentAwardsList.len(),
      isLarge = awardSize != null, flyTime = this.skipAnim ? 0 : this.awardFlyTime,
      hasBothColumns = this.streakAwardsList.len() > 0 && this.unlocksAwardsList.len() > 0
    })
    setDebriefField(this.dargToken, "my_awards", [...debriefScreen.get()?.my_awards, award])
    if (!this.skipAnim)
      this.guiScene.playSound("deb_achivement")
  }

  function onGotoChallenge() {
    this.goBack()
    openBattlePassWnd({ currSheet = "challenges_sheet" })
  }

  function buildPlayersTable() {
    this.playersTbl = []
    this.curPlayersTbl = [[], []]
    if (this.isTeamplay) {
      for (local t = 0; t < 2; t++) {
        let tbl = this.getMplayersList(t + 1)
        this.sortTable(tbl)
        this.playersTbl.append(tbl)
      }
    }
    else {
      this.sortTable(this.debriefingResult.mplayers_list)
      this.playersTbl.append([])
      this.playersTbl.append([])
      foreach (i, player in this.debriefingResult.mplayers_list) {
        let tblIdx = i >= this.numMaxPlayers ? 1 : 0
        this.playersTbl[tblIdx].append(player)
      }
    }

    foreach (tbl in this.playersTbl)
      foreach (player in tbl) {
        player.state = PLAYER_IN_FLIGHT 
        player.isDead = false
      }
  }

  function initPlayersTable() {
    if (!this.isTeamplay && this.needPlayersTbl) {
      this.curPlayersTbl = [[], []]
      this.statsTimer = 0.5
      this.publishPlayersTable()
      return
    }
    if (this.needPlayersTbl)
      this.buildPlayersTable()

    this.updatePlayersTable(0.0)
  }

  function onDargPlayersViewport(rows) {
    if (this.state != debrState.showPlayers || this.playersTbl != null || rows <= 0)
      return
    this.numMaxPlayers = rows
    this.statsTimer = 0
    this.updatePlayersTable(0.0)
  }

  function publishPlayersTable() {
    let { teams, playerById } = mkDebriefPlayers(this)
    this.dargPlayerById = playerById
    setDebriefField(this.dargToken, "players_stats", {
      teams
      measureRows = this.playersTbl == null
      centerSingleColumn = !this.isTeamplay && !(teams?[1].isVisible ?? false)
      selected = debriefScreen.get()?.players_stats?.selected
    })
  }

  function updatePlayersTable(dt) {
    if (!this.needPlayersTbl || !this.debriefingResult)
      return false

    this.statsTimer -= dt
    if (this.playersTbl == null) {
      if (this.statsTimer > 0)
        return true
      this.buildPlayersTable()
    }
    this.minPlayersTime -= dt
    if (this.statsTimer <= 0 || this.skipAnim) {
      if (this.playersTblDone)
        return this.minPlayersTime > 0

      this.playersTblDone = appendDebriefingPlayerRows(this.playersTbl, this.curPlayersTbl)
      this.publishPlayersTable()
      this.statsTimer += this.playersRowTime
    }
    return true
  }

  function getMyPlace() {
    local place = 0
    if (this.playersTbl)
      foreach (t, tbl in this.playersTbl)
        foreach (i, player in tbl)
          if (("isLocal" in player) && player.isLocal) {
            place = i + 1
            if (!this.isTeamplay && t)
              place += this.playersTbl[0].len()
            break
          }

    return place
  }

  function showCollectedResourcesTitle() {
    let label = loc(this.hasGiftItem() ? "debriefing/collectedResources" : "debriefing/noCollectedResources")
    return setDebriefField(this.dargToken, "my_place", { label, place = "" })
  }

  function showMyPlaceInTable() {
    if (this.isCurMissionExtr)
      return

    if (!this.is_show_my_stats())
      return

    let place = this.getMyPlace()
    let hasPlace = place != 0

    let placeLabel = !hasPlace ? null : this.isTeamplay ? loc("debriefing/placeInMyTeam")
      : "".concat(loc("mainmenu/btnMyPlace"), loc("ui/colon"))
    let label = placeLabel ?? (!isDebriefingResultFull() ? loc("debriefing/preliminaryResults")
      : loc(this.debriefingResult.isSucceed ? "debriefing/victory" : "debriefing/defeat"))
    setDebriefField(this.dargToken, "my_place", { label, place = hasPlace ? place.tostring() : "",
      startMsec = !this.skipAnim && hasPlace ? get_time_msec() : null, flyTime = this.myPlaceTime })
  }

  function updateMyStatsTopBarArrangement() {
    if (!this.is_show_my_stats())
      return
    
    let s = debriefScreen.get()
    let visible = 1 + [s?.premium_award, s?.wager, s?.bonus].filter(@(v) v != null).len()
    
    let lastGap = s?.totalsMeasure?.gap
    let { gap, isSingleRow } = topBarLayout(visible)
    return setDebriefField(this.dargToken, "totalsMeasure", { texts = totalsTexts(this.totalCurValues),
      gap = to_pixels(gap), isSingleRow
      measuredGaps = lastGap == null ? (visible - 1) * to_pixels("1@debrPad") : visible * lastGap })

  }

  function loadBattleLog(filterIdx = null) {
    if (!this.needPlayersTbl)
      return
    let filters = HudBattleLog.getFilters()

    let selected = filters?[filterIdx ?? loadLocalByAccount("wnd/battleLogFilterDebriefing", 0)] ?? filters[0]
    setDebriefField(this.dargToken, "battle_log", {
      selectedFilterId = selected.id
      ...splitLogLinks(HudBattleLog.getText(selected.id, 0, colorizeWhitePsnIcon))
    })
  }

  function loadChatHistory() {
    if (!this.needPlayersTbl)
      return
    let logText = (this.debriefingResult?.chatLog ?? "")
    if (logText == "")
      return
    setDebriefField(this.dargToken, "chat_history", splitLogLinks(logText))
  }

  function loadAwardsList() {
    let awards = mkDebriefAwardsView(this.challengesAwardsList, this.unlocksAwardsList, this.streakAwardsList)
    setDebriefField(this.dargToken, "awards_list", { awards })
  }

  function loadBattleTasksList() {
    if (!this.is_show_battle_tasks_list(false) || !this.roomEvent)
      return

    let tasks = getCurBattleTasksByGm(this.roomEvent?.name)
      .filter(@(t) !isBattleTaskDone(t))
      .map(@(t) mkUnlockConfigByBattleTask(t))

    let currentBattleTasksConfigs = {}
    foreach (config in tasks)
      currentBattleTasksConfigs[config.id] <- config

    if (!u.isEqual(currentBattleTasksConfigs, this.battleTasksConfigs)) {
      this.battleTasksConfigs = currentBattleTasksConfigs
      setDebriefField(this.dargToken, "battle_tasks_list", tasks.map(mkDebriefTask))
    }
  }

  function onTaskReroll(obj) {
    let config = this.battleTasksConfigs?[obj?.task_id]
    if (!config)
      return

    let task = config?.originTask
    if (!task)
      return

    if (checkBalanceMsgBox(getBattleTaskRerollCost()))
      this.msgBox("reroll_perform_action",
             loc("msgbox/battleTasks/reroll",
                  { cost = getBattleTaskRerollCost().tostring(),
                    taskName = getBattleTaskNameById(task)
                  }),
      [
        ["yes", @() isSpecialBattleTask(task)
          ? rerollSpecialTask(task)
          : rerollBattleTask(task) ],
        ["no", @() null ]
      ], "yes", { cancel_fn = @() null })
  }

  function onGetRewardForTask(obj) {
    requestBattleTaskReward(obj?.task_id)
  }

  function onViewBattleTaskRequirements(obj) {
    let config = this.battleTasksConfigs?[obj.task_id]
    if (!config)
      return

    let cfgNames = config?.names ?? []
    if (cfgNames.len() == 0)
      return

    let awards = cfgNames.map(@(id) buildLogUnlockData(
      buildConditionsConfig(
        getUnlockById(id)
    )))

    showUnlocksGroupWnd(awards, loc("unlocks/requirements"))
  }

  function updateBattleTasks() {
    this.loadBattleTasksList()
    if (this.state == debrState.done) {
      this.showDargTabs(this.curTab)
      this.updateListsButtons()
      this.publishDargDebrief()
    }
  }

  function onEventBattleTasksIncomeUpdate(_p) { this.updateBattleTasks() }
  function onEventBattleTasksTimeExpired(_p)  { this.updateBattleTasks() }
  function onEventBattleTasksFinishedUpdate(_p) { this.updateBattleTasks() }

  function getWwBattleResults() {
    if (!this.is_show_ww_casualties())
      return null

    let logs = getDebriefingUserLogsList({ show = [ EULT_SESSION_RESULT ] })
    if (!logs.len())
      return null

    return WwBattleResults().updateFromUserlog(logs[0])
  }

  function loadWwCasualtiesHistory() {
    if (!this.debriefingResult?.isWorldWarEnabled)
      return

    let wwBattleResults = this.getWwBattleResults()
    if (!wwBattleResults)
      return

    let token = this.dargToken
    let result = this.debriefingResult
    let taskCallback = Callback(function() {
      if (ownsDebriefScreen(token) && this.debriefingResult == result)
        setDebriefField(token, "ww_casualties", mkWwCasualtiesData(wwBattleResults.getView()))
    }, this)

    let operationId = wwBattleResults.operationId
    if (operationId)
      updateOperationPreviewAndDo(operationId, taskCallback)
  }

  function showDargTabs(keepTab = null) {
    let tabs = this.tabsList.filter(function(tabName) {
      let checkName = $"is_show_{tabName}"
      return !(checkName in this) || this[checkName]()
    }.bindenv(this)).map(function(id) {
      let title = this.tabsTitles?[id]
      return { id, title = loc(title?.slice(1) ?? $"debriefing/{id}") }
    }.bindenv(this))
    setDebriefField(this.dargToken, "tabs", tabs)
    let defaultTab = this.is_show_ww_casualties() ? "ww_casualties" : tabs?[0].id ?? ""
    this.showTab(tabs.findvalue(@(tab) tab.id == keepTab) != null ? keepTab : defaultTab)
  }

  function onDargTab(id) {
    if (this.state != debrState.done || this.curTab == id
        || !debriefScreen.get()?.tabs?.findvalue(@(tab) tab.id == id))
      return
    this.showTab(id)
    this.updateListsButtons()
  }

  function onDargTaskAction(action, id) {
    if (this.state != debrState.done || (this.curTab != "battle_tasks_list"
        && !(this.curTab == "my_stats" && action == "taskReward")))
      return
    let task = debriefScreen.get()?.battle_tasks_list?.findvalue(@(item) item.id == id)
    if (task == null)
      return
    let args = { task_id = id }
    if (action == "taskReward" && task.canGetReward)
      this.onGetRewardForTask(args)
    else if (action == "taskReroll" && task.canReroll)
      this.onTaskReroll(args)
    else if (action == "taskRequirements" && task.canViewRequirements)
      this.onViewBattleTaskRequirements(args)
  }

  function getSelectedPlayer() {
    let selected = debriefScreen.get()?.players_stats?.selected
    return selected == null ? null : this.dargPlayerById?[getDebriefPlayerKey(selected.slot, selected.row)].player
  }

  function onDargPlayerAction(action, args) {
    if (this.state != debrState.done || this.curTab != "players_stats")
      return
    let { slot = null, row = null } = args
    let entry = this.dargPlayerById?[getDebriefPlayerKey(slot, row)]
    if (entry == null)
      return
    let pane = debriefScreen.get()?.players_stats ?? {}
    if (pane?.selected?.slot != slot || pane?.selected?.row != row) {
      setDebriefField(this.dargToken, "players_stats", pane.__merge({ selected = { slot, row } }))
      this.updateListsButtons()
    }
    if (action == "playerCard")
      this.onUserCard(null)
    else if (action == "playerMenu") {
      let { columnId = null, rect = null, cellRect = null, tooltipId = null } = args
      let isRight = entry.slot == 0
      let orientation = isRight ? RCLICK_MENU_ORIENT.RIGHT : RCLICK_MENU_ORIENT.LEFT
      if (tooltipId != null && columnId != null && columnId in colsWithWishlistContextMenu)
        this.showAddToFavRClickMenu(cellRect == null ? null : [isRight ? cellRect.r : cellRect.l, cellRect.b],
          orientation)
      else
        showSessionPlayerRClickMenu(this, entry.player, {
          chatLog = this.getChatLog()
          position = rect == null ? null : [isRight ? rect.r : rect.l, rect.b]
          orientation
        })
    }
  }

  function is_show_my_stats() {
    return !this.isSpectator  && this.gm != GM_SKIRMISH
  }
  function is_show_players_stats() {
    return this.needPlayersTbl
  }
  function is_show_battle_log() {
    return this.needPlayersTbl && HudBattleLog.getLength() > 0
  }
  function is_show_chat_history() {
    return this.needPlayersTbl && (this.debriefingResult?.chatLog ?? "") != ""
  }
  function is_show_awards_list() {
    return !u.isEmpty(this.awardsList)
  }
  function is_show_ww_casualties() {
    return this.needPlayersTbl && this.debriefingResult?.isWorldWarEnabled && getCurMissionRules().isWorldWar
  }

  function is_show_battle_tasks_list(isNeedBattleTasksList = true) {
    return (hasFeature("DebriefingBattleTasks") && isBattleTasksAvailable()) &&
      (!isNeedBattleTasksList || this.battleTasksConfigs.len() > 0)
  }

  function updateListsButtons() {
    if (!this.skipAnim)
      this.skipAnim = this.state == debrState.done
    let isReplayReady = hasFeature("ClientReplay") && is_replay_present() && is_replay_turned_on()
    let buttonsList = {
      btn_view_replay = this.skipAnim && isReplayReady
      btn_save_replay = this.skipAnim && isReplayReady && !is_replay_saved()
      btn_parse_replay = this.skipAnim && isReplayReady && canOpenHitsAnalysisWindow()
      btn_view_highlights = this.skipAnim && is_highlights_inited()
    }
    let player = this.getSelectedPlayer()
    buttonsList.btn_user_options <- this.skipAnim && this.curTab == "players_stats"
      && player && !player.isBot && showConsoleButtons.get()
    return setDebriefField(this.dargToken, "nav", buttonsList)
  }

  function onDargBattleLogFilter(id) {
    if (this.state != debrState.done || this.curTab != "battle_log")
      return
    let idx = HudBattleLog.getFilters().findindex(@(filter) filter.id == id)
    if (idx == null)
      return
    saveLocalByAccount("wnd/battleLogFilterDebriefing", idx)
    this.loadBattleLog(idx)
    this.publishDargDebrief()
  }

  function onDargLogAction(action, args) {
    if (this.state != debrState.done || (this.curTab != "battle_log" && this.curTab != "chat_history"))
      return
    let { link = "", rect = null } = args
    let entry = debriefScreen.get()?[this.curTab]?.links.findvalue(@(item) item.token == link)
    if (entry == null)
      return
    if (action == "logPlayerCard")
      gui_modal_userCard({ name = entry.playerName })
    else {
      let player = this.dargPlayerById?.findvalue(@(item) item.player.name == entry.playerName)?.player
      if (player != null)
        showSessionPlayerRClickMenu(this, player, {
          chatLog = this.getChatLog()
          position = rect == null ? null : [rect.l, rect.b]
        })
    }
  }

  function onViewReplay(_obj) {
    if (this.isInProgress)
      return

    set_presence_to_player("replay")
    reqUnlockByClient("view_replay")
    autosaveReplay()
    on_view_replay("")
    this.isInProgress = true
    setBackFromReplaysFn(@() goForwardSessionLobbyAfterDebriefing() || goDebriefingNextFunc?())
  }

  function onDargNavAction(id) {
    if (this.state == debrState.done && debriefScreen.get()?.nav?[id])
      debriefNavActions?[id](this)
  }

  function onSaveReplay(_obj) {
    if (this.isInProgress)
      return
    if (is_replay_saved() || !is_replay_present())
      return

    let afterFunc = function(newName) {
      let result = on_save_replay(newName);
      if (!result) {
        this.msgBox("save_replay_error", loc("replays/save_error"),
          [
            ["ok", function() { } ]
          ], "ok")
      }
      this.updateListsButtons()
    }
    guiModalNameAndSaveReplay(this, afterFunc)
  }

  function onParseReplay(_obj) {
    if (this.isInProgress || !is_replay_present())
      return

    handlersManager.setLastBaseHandlerStartParams({
      handlerName = "DebriefingModal"
      params = {
        skipAnim  =  this.skipAnim
        skipRoulette = this.skipRoulette
        callbackOnDebriefingClose = this.callbackOnDebriefingClose
      }
    })
    defer(@() openHitsAnalysisWindow())
  }

  function onViewHighlights() {
    if (!is_highlights_inited())
      return

    show_highlights()
  }

  function setGoNext() {
    goDebriefingNextFunc = gui_start_mainmenu 
    if (this.needShowWorldWarOperationBtn()) {
      if (!g_squad_manager.isInSquad() || g_squad_manager.isSquadLeader())
        goDebriefingNextFunc = function() {
          handlersManager.setLastBaseHandlerStartParams({ eventbusName = "gui_start_mainmenu" }) 
          openOperationsOrQueues(true)
        }
      return
    }

    let isMpMode = (this.gameType & GT_COOPERATIVE) || (this.gameType & GT_VERSUS)

    if (sessionLobbyStatus.get() == lobbyStates.IN_DEBRIEFING && haveLobby())
      return
    if (isMpMode && !is_online_available())
      return

    if (isMpMode && this.needGoLobbyAfterStatistics() && this.gm != GM_DYNAMIC) {
      goDebriefingNextFunc = guiStartMpLobby
      return
    }

    if (this.gm == GM_CAMPAIGN) {
      if (this.debriefingResult.isSucceed) {
        let currentCampId = currentCampaignId.get()
        let currentCampMission = currentCampaignMission.get()
        log($"VIDEO: campaign = {currentCampId} mission = {currentCampMission}")
        if ((currentCampMission == "jpn_guadalcanal_m4")
            || (currentCampMission == "us_guadalcanal_m4"))
          needCheckForVictory.set(true)
        selectNextAvailCampaignMission(currentCampId, currentCampMission)
      }
      goDebriefingNextFunc = guiStartMenuCampaign
      return
    }

    if (this.gm == GM_TEST_FLIGHT) {
      goDebriefingNextFunc = @() gui_start_mainmenu_reload({ showShop = true})
      return
    }

    if (this.gm == GM_DYNAMIC) {
      if (isMpMode) {
        if (isInSessionRoom.get() && getDynamicResult() == MISSION_STATUS_RUNNING) {
          goDebriefingNextFunc = guiStartDynamicSummary
          if (is_mplayer_host())
            this.recalcDynamicLayout()
        }
        else
          goDebriefingNextFunc = guiStartDynamicSummaryF
        return
      }

      if (getDynamicResult() == MISSION_STATUS_RUNNING) {
        let settings = DataBlock();
        set_mission_settings("dynlist", dynamicGetList(settings, false))

        let add = []
        for (local i = 0; i < get_mission_settings().dynlist.len(); i++) {
          let misblk = get_mutable_mission_settings().dynlist[i].mission_settings.mission
          misblk.setStr("mis_file", get_mission_settings().layout)
          misblk.setStr("chapter", get_cur_game_mode_name())
          misblk.setStr("type", get_cur_game_mode_name())
          add.append(misblk)
        }
        addMissionListFull(GM_DYNAMIC, add, get_mission_settings().dynlist)
        goDebriefingNextFunc = guiStartDynamicSummary
      }
      else
        goDebriefingNextFunc = guiStartDynamicSummaryF

      return
    }

    if (this.gm == GM_SINGLE_MISSION) {
      let mission = get_mission_settings()?.mission ?? get_current_mission_info_cached()
      goDebriefingNextFunc = is_user_mission(mission)
        ? guiStartMenuUserMissions
        : guiStartMenuSingleMissions

      return
    }

    if (this.roomEvent?.chapter == "competitive")
      goDebriefingNextFunc = @() openLastTournamentWnd(this.roomEvent)
    else
      goDebriefingNextFunc = gui_start_mainmenu
  }

  function needGoLobbyAfterStatistics() {
    return !((this.gameType & GT_COOPERATIVE) || (this.gameType & GT_VERSUS))
  }

  function recalcDynamicLayout() {
    set_mission_settings("layout", dynamicGetLayout())
    
    if (get_mission_settings().layout) {
      let settings = DataBlock();
      set_mission_settings("dynlist", dynamicGetList(settings, false))

      let add = []
      for (local i = 0; i < get_mission_settings().dynlist.len(); i++) {
        let misblk = get_mutable_mission_settings().dynlist[i].mission_settings.mission
        misblk.setStr("mis_file", get_mutable_mission_settings().layout)
        misblk.setStr("chapter", get_cur_game_mode_name())
        misblk.setStr("type", get_cur_game_mode_name())
        misblk.setBool("gt_cooperative", true)
        add.append(misblk)
      }
      addMissionListFull(GM_DYNAMIC, add, get_mission_settings().dynlist)
      set_mission_settings("currentMissionIdx", 0)
      let misBlk = get_mutable_mission_settings().dynlist[get_mission_settings().currentMissionIdx].mission_settings.mission
      misBlk.setInt("_gameMode", GM_DYNAMIC)
      set_mission_settings("missionFull", get_mutable_mission_settings().dynlist[get_mission_settings().currentMissionIdx])
      select_mission_full(misBlk, get_mission_settings().missionFull);
    }
    else {
      log("no mission_settings.layout, destroy session")
      destroySessionScripted("on unable to recalc dynamic layout")
    }
  }

  function afterSave() {
    this.applyReturn()
  }

  function applyReturn() {
    if (goDebriefingNextFunc != guiStartDynamicSummary)
      destroySessionScripted("on leave debriefing")

    if (this.is_show_my_stats())
      setNeedShowRate(this.debriefingResult, this.getMyPlace())

    clearDebriefScreen(this.dargToken)
    this.debriefingResult = null
    setDebriefingResult(null)
    this.playCountSound(false)
    this.isInProgress = false

    HudBattleLog.reset()

    if (!goForwardSessionLobbyAfterDebriefing())
      this.goForward(goDebriefingNextFunc)
    this.callbackOnDebriefingClose?()
  }

  function goBack() {
    if (this.state != debrState.done && !this.skipAnim) {
      this.onSkip()
      return
    }

    if (this.isInProgress)
      return

    if (this.needShowWorldWarOperationBtn())
      this.switchWwOperationToCurrent()

    this.isInProgress = true

    autosaveReplay()

    if (!goDebriefingNextFunc)
      goDebriefingNextFunc = gui_start_mainmenu

    invalidateCrewsList()

    if (this.isReplay)
      this.applyReturn()
    else {  
      this.save()
      checkRemnantPremiumAccount()
    }
    this.playCountSound(false)
  }

  function onNext() {
    if (this.state != debrState.done) {
      this.onSkip()
      return
    }

    let needGoToBattle = this.isToBattleActionEnabled()
    this.switchWwOperationToCurrent()
    this.goBack()

    if (needGoToBattle)
      goToBattleAction(this.roomEvent)
  }

  function isToBattleActionEnabled() {
    return (this.skipAnim || this.state == debrState.done)
      && !(needShowTutorial("toBattle", 1) || needShowTutorial("takeUnit", 1))
      && (this.gm == GM_DOMINATION) && !!(this.gameType & GT_VERSUS)
      && !isAnyQueuesActive()
      && !(g_squad_manager.isSquadMember() && g_squad_manager.isMeReady())
      && !hasSessionInLobby()
      && !this.hasAnyFinishedResearch()
      && !this.isSpectator
      && goDebriefingNextFunc == gui_start_mainmenu
      && !checkNonApprovedResearches(true, false)
      && !(isNewbieInited() && !isMeNewbie() && hasEveryDayLoginAward())
  }

  function needShowWorldWarOperationBtn() {
    return this.debriefingResult?.isWorldWarEnabled && isLastFlightWasWwBattle.get()
  }

  function switchWwOperationToCurrent() {
    if (!this.needShowWorldWarOperationBtn())
      return

    let wwBattleRes = this.getWwBattleResults()
    if (wwBattleRes)
      saveLastPlayed(wwBattleRes.getOperationId(), wwBattleRes.getPlayerCountry())
    else {
      let missionRules = getCurMissionRules()
      let operationId = missionRules?.missionParams.customRules.operationId
      if (!operationId)
        return

      saveLastPlayed(operationId.tointeger(), profileCountrySq.get())
    }

    goDebriefingNextFunc = function() {
      handlersManager.setLastBaseHandlerStartParams({ eventbusName = "gui_start_mainmenu" })
      openWWMainWnd()
    }
  }

  function updateStartButton() {
    if (this.state != debrState.done)
      return

    let showWorldWarOperationBtn = this.needShowWorldWarOperationBtn()
    let isToBattleBtnVisible = this.isToBattleActionEnabled() && !showWorldWarOperationBtn

    let btnNextLocId = showWorldWarOperationBtn ? "worldWar/stayInOperation"
      : !isToBattleBtnVisible ? "mainmenu/btnOk"
      : g_squad_manager.isSquadMember() ? "mainmenu/btnReady"
      : getToBattleLocId()

    setDebriefField(this.dargToken, "footer", {
      next = loc(btnNextLocId)
      back = isToBattleBtnVisible ? loc("mainmenu/toHangar") : null
    })
  }

  function onEventSquadSetReady(_p) {
    this.updateStartButton()
  }

  function onEventSquadStatusChanged(_p) {
    this.updateStartButton()
  }

  function onEventQueueChangeState(_params) {
    this.updateStartButton()
  }

  onEventToBattleLocChanged = @(_params) this.updateStartButton()

  function onEventMatchingDisconnect(_p) {
    goDebriefingNextFunc = startLogout
  }

  function isDelayedLogoutOnDisconnect() {
    goDebriefingNextFunc = startLogout
    return true
  }

  function throwBattleEndEvent() {
    let eventId = this.debriefingResult?.eventId
    if (eventId)
      broadcastEvent("EventBattleEnded", { eventId = eventId })
    broadcastEvent("BattleEnded", { battleResult = this.debriefingResult?.exp.result })
  }

  function checkPopupWindows() {
    let country = this.getDebriefingCountry()

    
    let wnd_unlock_gained = getDebriefingUserLogsList({
      show = [EULT_NEW_UNLOCK]
      unlocks = [UNLOCKABLE_AIRCRAFT, UNLOCKABLE_AWARD]
      filters = { popupInDebriefing = [true] }
    })
    foreach (logObj in wnd_unlock_gained)
      showUnlockWnd(buildLogUnlockData(logObj))

    
    let new_rank = getPlayerRankByCountry(country)
    local old_rank = playerRankByCountries?[country] ?? new_rank

    if (country != "" && country != "country_0" &&
        !isCountryAvailable(country) && getPlayerExpByCountry(country) > 0) {
      unlockCountry(country)
      old_rank = -1 
    }

    if (new_rank > old_rank) {
      let gained_ranks = [];

      for (local i = old_rank + 1; i <= new_rank; i++)
        gained_ranks.append(i);
      checkRankUpWindow(country, old_rank, new_rank);
    }

    
    let country_unlock_gained = getDebriefingUserLogsList({
      show = [EULT_NEW_UNLOCK]
      unlocks = [UNLOCKABLE_COUNTRY]
    })
    foreach (logObj in country_unlock_gained) {
      showUnlockWnd(buildLogUnlockData(logObj))
      if (("unlockId" in logObj) && logObj.unlockId != country && isInArray(logObj.unlockId, shopCountriesList))
        unlockCountry(logObj.unlockId)
    }

    
    let tornament_special_rewards = getDebriefingUserLogsList({
      show = [EULT_CHARD_AWARD]
      filters = { rewardType = ["TournamentReward"] }
    })

    let rewardsArray = []
    foreach (logObj in tornament_special_rewards)
      rewardsArray.extend(getTournamentRewardData(logObj))

    foreach (rewardConfig in rewardsArray)
      showUnlockWnd(rewardConfig)

    if (!this.skipRoulette)
      this.openGiftTrophy()
  }

  function updateInfoText() {
    if (this.debriefingResult == null)
      return
    local infoText = ""
    local infoColor = "active"

    let wpdata = get_session_warpoints()

    if (this.debriefingResult.exp?.noActivityPlayer ?? false) {
      infoText = loc("MISSION_NO_ACTIVITY")
      infoColor = "bad"
    }
    else if (this.debriefingResult.exp.result == STATS_RESULT_ABORTED_BY_KICK) {
      infoText = loc("MISSION_ABORTED_BY_KICK")
      infoColor = "bad"
    }
    else if (this.debriefingResult.exp.result == STATS_RESULT_ABORTED_BY_ANTICHEAT) {
      infoText = this.getKickReasonLocText()
      infoColor = "bad"
    }
    else if ((this.gm == GM_DYNAMIC || this.gm == GM_BUILDER) && wpdata.isRewardReduced)
      infoText = loc("debriefing/award_reduced")
    else {
      local hasAnyReward = false
      foreach (source in [ "Total", "Mission" ])
        foreach (currency in [ "exp", "wp", "gold" ])
          if ((this.debriefingResult.exp?[$"{currency}{source}"] ?? 0) > 0)
            hasAnyReward = true

      if (!hasAnyReward) {
        if (this.gm == GM_SINGLE_MISSION || this.gm == GM_CAMPAIGN || this.gm == GM_TRAINING) {
          if (this.debriefingResult.isSucceed) {
            let isCompletedBefore = get_mission_progress(locCurrentMissionName()) < MIS_PROGRESS.UNLOCKED
            infoText = isCompletedBefore ? loc("debriefing/award_already_received")
              : loc("debriefing/no_award")
          }
        }
        else if (this.isMp && !isDebriefingResultFull() && this.gm == GM_DOMINATION) {
          infoText = loc("debriefing/most_award_after_battle")
          infoColor = "userlog"
        }
        else if (this.isMp && this.debriefingResult.exp.result == STATS_RESULT_IN_PROGRESS && !(this.gameType & GT_RACE))
          infoText = loc("debriefing/exp_and_reward_will_be_later")
      }

      if (infoText == "" && this.isMp) {
        let endSessionLog = getDebriefingUserLogsList({
          show = [
            EULT_SESSION_RESULT
            EULT_EARLY_SESSION_LEAVE
          ]
        })
        let containsEndSessionLog = (endSessionLog.len() != 0)

        
        if (!containsEndSessionLog)
          infoText = loc("debriefing/servers_are_busy_so_reward_is_delayed")
      }
    }

    setDebriefField(this.dargToken, "info", { text = infoText, color = infoColor })
    if (infoText != "")
      setDebriefField(this.dargToken, "scrollTarget", "stat_info_text")
  }

  function getBoostersText() {
    let textsList = []
    let activeBoosters = (this.debriefingResult?.activeBoosters ?? [])
    if (activeBoosters.len() > 0)
      foreach (effectType in boosterEffectType) {
        let boostersArray = []
        foreach (_idx, block in activeBoosters) {
          let item = findItemById(block.itemId)
          if (item && effectType.checkBooster(item))
            boostersArray.append(item)
        }

        if (boostersArray.len())
          textsList.append(getActiveBoostersDescription(boostersArray, effectType))
      }
    return "\n\n".join(textsList, true)
  }

  function getBoostersTotalEffects() {
    let activeBoosters = (this.debriefingResult?.activeBoosters ?? [])
    let boostersArray = []
    foreach (block in activeBoosters) {
      let item = findItemById(block.itemId)
      if (item)
        boostersArray.append(item)
    }
    return getBoostersEffects(boostersArray)
  }

  function getInvetoryGiftActionData() {
    if (!this.giftItems)
      return null

    let itemDefId = this.giftItems?[0]?.item
    let wSet = workshop.getSetByItemId(itemDefId)
    if (wSet && wSet.isVisible())
      return {
        btnText = loc("items/workshop")
        action = @() wSet.needShowPreview() ? workshopPreview.open(wSet)
          : gui_start_items_list(itemsTab.WORKSHOP, {
              curSheet = { id = wSet.getShopTabId() },
              curItem = getInventoryItemById(itemDefId)
              initSubsetId = wSet.getSubsetIdByItemId(itemDefId)
            })
      }

    return null
  }

  function updateInventoryButton() {
    if (this.isCurMissionExtr)
      return
    let actionData = this.getInvetoryGiftActionData()
    let pane = debriefScreen.get()?.gifts
    let workshopItemId = actionData == null ? null : this.giftItems?[0].item?.tostring()
    if (pane != null && pane.workshopItemId != workshopItemId)
      setDebriefField(this.dargToken, "gifts", pane.__merge({ workshopItemId }))
  }

  function onInventoryGiftAction() {
    let actionData = this.getInvetoryGiftActionData()
    if (actionData)
      actionData.action()
  }

  function onDargGiftAction(showAll, itemId = null) {
    if (this.state != debrState.done || this.curTab != "my_stats" || this.isCurMissionExtr)
      return
    let pane = debriefScreen.get()?.gifts
    if (showAll && pane?.canShowAll)
      this.onViewRewards()
    else if (!showAll && itemId != null && itemId == pane?.workshopItemId)
      this.onInventoryGiftAction()
  }

  getUserlogsMask = @() this.state == debrState.done && this.isSceneActiveNoModals()
    ? USERLOG_POPUP.OPEN_TROPHY
    : USERLOG_POPUP.NONE

  function onEventModalWndDestroy(p) {
    MPStatistics.onEventModalWndDestroy.call(this, p)
    if (this.state == debrState.done && this.isSceneActiveNoModals())
      checkNewNotificationUserlogs()
  }

  function onEventProfileUpdated(_p) {
    if (this.debriefingResult == null || this.giftItems != null
        || !ownsDebriefScreen(this.dargToken))
      return

    updateDebriefingResultGiftItemsInfo()
    this.giftItems = this.groupGiftsById(this.debriefingResult?.giftItemsInfo)
    if (this.state >= debrState.showMyStats && this.is_show_my_stats())
      this.updateMyStatObjects()
    if (this.state == debrState.done)
      this.updateInventoryButton()
  }

  function getChatLog() {
    return this.debriefingResult?.logForBanhammer
  }

  function getDebriefingCountry() {
    if (this.debriefingResult)
      return this.debriefingResult.country
    return ""
  }

  function getMissionBonus() {
    if (this.gm != GM_DOMINATION)
      return {}

    let isWin = this.debriefingResult.isSucceed

    let bonusWp = (isWin ? get_warpoints_blk()?.winK : get_warpoints_blk()?.defeatK) ?? 0.0
    let wp = (bonusWp > 0) ? ceil(bonusWp * 100) : 0
    let textWp = (wp > 0) ? $"+{wp}%" : ""

    let mis = get_current_mission_info_cached()
    let useTimeAwardingExp = mis?.useTimeAwardingEconomics ?? false
    local textRp = ""
    if (!useTimeAwardingExp) {
      let rBlk = get_ranks_blk()
      let missionRp = (isWin ? rBlk?.expForVictoryVersusPerSec : rBlk?.expForPlayingVersusPerSec) ?? 0.0
      let baseRp = rBlk?.expBaseVersusPerSec ?? 0
      if (missionRp > 0 && baseRp > 0) {
        let rp = ceil((missionRp.tofloat() / baseRp - 1.0) * 100)
        textRp = $"+{rp}%"
      }
    }
    return {
      textWp
      textRp
    }
  }

  function getCurAwardText() {
    return Cost(get_premium_reward_wp(), 0, get_premium_reward_xp()).tostring()
  }

  getLocalTeam = @() getLocalTeamForMpStats(this.debriefingResult.localTeam)
  getMplayersList = @(team = GET_MPLAYERS_LIST) team == GET_MPLAYERS_LIST
    ? this.debriefingResult.mplayers_list
    : this.debriefingResult.mplayers_list.filter(@(player) player.team == team)
  getOverrideCountryIconByTeam = @(team) this.debriefingResult.overrideCountryIconByTeam[team]

  function initStatsMissionParams() {
    this.gameMode = this.debriefingResult.gm
    this.isOnline = hasFullLoginState.get()

    this.isTeamsRandom = !this.isTeamplay || this.gameMode == GM_DOMINATION
    if (this.debriefingResult.isInRoom || this.isReplay)
      this.isTeamsWithCountryFlags = this.isTeamplay &&
        (this.debriefingResult.missionDifficultyInt > 0 || !this.debriefingResult.isSymmetric)

    this.missionObjectives = this.debriefingResult.missionObjectives
  }

  isInited = true
  state = 0
  skipAnim = false
  skipRoulette = false
  isMp = false
  isReplay = false
  isCurMissionExtr = false

  tabsList = [ "my_stats", "players_stats", "ww_casualties", "awards_list", "battle_tasks_list", "battle_log", "chat_history" ]
  tabsTitles = { awards_list = "#profile/awards", battle_tasks_list = "#userlog/page/battletasks" }
  curTab = ""
  nextWndDelay = 1.0

  needPlayersTbl = false
  playersTbl = null
  curPlayersTbl = null
  playersRowTime = 0.05
  playersTblDone = false
  myPlaceTime = 0.7
  minPlayersTime = 0.7

  isCountSoundPlay = false
  needPlayCount = false
  statsTimer = 0.0
  statsTime = 0.3
  statsNextTime = 0.15
  totalStatsTime = 0.6
  statsBonusTime = 0.3
  statsBonusDelay = 0.2
  curStatsIdx = -1

  totalRow = null
  totalCurValues = null
  totalTarValues = null

  awardsList = null
  curAwardIdx = 0

  streakAwardsList = null
  challengesAwardsList = null
  unlocksAwardsList = null

  currentAwardsList = null
  currentAwardsListConfig = null
  currentAwardsListIdx = 0

  awardsData = null

  awardsAppearTime = 2.0 
  awardDelay = 0.25
  awardFlyTime = 0.5

  isInProgress = false
}
register_gui_handler("DebriefingModal", DebriefingModal)
let hasDargDebrief = @(h) h.debriefingResult != null && ownsDebriefScreen(h.dargToken)
let ifDarg = @(action) whenNoModals(@(h, p) hasDargDebrief(h) ? action(h, p) : null)
subscribeScreenActions("debriefScreen.action", DebriefingModal, {
  noAwardsInfo = ifDarg(@(h, _) h.curTab == "my_stats"
    && (debriefScreen.get()?.no_awards?.showInfo ?? false) ? h.onNoAwardsInfoBtn() : null)
  tab = ifDarg(@(h, p) h.onDargTab(p?.id))
  battlePassChallenges = ifDarg(@(h, _) h.state == debrState.done && h.curTab == "my_stats"
    && h.challengesAwardsList.len() > 0 ? h.onGotoChallenge() : null)
  taskReward = ifDarg(@(h, p) h.onDargTaskAction("taskReward", p?.id))
  taskReroll = ifDarg(@(h, p) h.onDargTaskAction("taskReroll", p?.id))
  taskRequirements = ifDarg(@(h, p) h.onDargTaskAction("taskRequirements", p?.id))
  playerSelect = ifDarg(@(h, p) h.onDargPlayerAction("playerSelect", p))
  playerViewport = @(h, p) hasDargDebrief(h) ? h.onDargPlayersViewport(p?.rows ?? 0) : null
  playerMenu = ifDarg(@(h, p) h.onDargPlayerAction("playerMenu", p))
  playerCard = ifDarg(@(h, p) h.onDargPlayerAction("playerCard", p))
  battleLogFilter = ifDarg(@(h, p) h.onDargBattleLogFilter(p?.id))
  logPlayerCard = ifDarg(@(h, p) h.onDargLogAction("logPlayerCard", p))
  logPlayerMenu = ifDarg(@(h, p) h.onDargLogAction("logPlayerMenu", p))
  nav = ifDarg(@(h, p) h.onDargNavAction(p?.id))
  giftAction = ifDarg(@(h, p) h.onDargGiftAction(false, p?.itemId))
  giftShowAll = ifDarg(@(h, _) h.onDargGiftAction(true))
  premiumAward = ifDarg(@(h, _) h.onDargBuyPremiumAward())
  skip = ifDarg(@(h, _) h.onSkip())
  ok = ifDarg(@(h, _) h.state == debrState.done ? h.onNext() : null)
  back = ifDarg(@(h, _) h.goBack())
})

return {
  guiStartDebriefingFull
}
