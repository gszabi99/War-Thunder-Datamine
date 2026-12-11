from "dagor.workcycle" import defer
import "%scripts/sqDagui/framework/progressMsg.nut" as progressMsg
import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/missions/misListType.nut" import getMislistTypeByName
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/genericOptions.nut" import GenericOptionsModal
from "%scripts/briefing.nut" import getBriefingOptions, applyMissionOptions
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID
from "%scripts/missions/missionType.nut" import getMissionGroup, getMissionGroupName
from "%scripts/tutorials/tutorialsData.nut" import saveTutorialToCheckReward
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/matchingRooms/matchingGameModesUtils.nut" import isGameModeCoop
from "%scripts/unlocks/unlocksState.nut" import getFullUnlockDescByName
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/options/optionsExtNames.nut" import USEROPT_DIFFICULTY
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom, isSessionLobbyCoop
from "%scripts/missions/missionsUtils.nut" import getDynamicLayouts, getNotPurchasedCampaigns, getMissionAllowedUnittypesMask, getMaxPlayersForGamemode, canPlayGamemodeBySquad, isSquadGamemode, getLevelMapBackgroundColors
from "%scripts/missions/missionDescConfig.nut" import getMissionDescConfig
from "%scripts/missions/mapPreview.nut" import setMapPreview
from "%scripts/onlineShop/onlineShopModel.nut" import openBrowserForFirstFoundEntitlement
from "%scripts/matchingRooms/sessionLobbyManager.nut" import guiStartMpLobby
from "%scripts/missions/startMissionsList.nut" import guiStartDynamicSummary, briefingOptionsApply, guiStartCdOptions, guiStartFlight
from "%scripts/missions/missionsStates.nut" import isRemoteMissionVar, currentCampaignId, currentCampaignMission, get_current_campaign, get_mission_settings, set_mission_settings, is_user_mission, isUrlMission
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getMisListType
from "%scripts/options/options.nut" import getOptionsMode
from "%scripts/clientState/contentPacks.nut" import checkDiffPkg, checkPackageAndAskDownloadByTimes
from "%scripts/squads/squadUtils.nut" import canJoinFlightMsgBox
from "%scripts/missions/missionProgress.nut" import MIS_PROGRESS
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/missions/missionsScreenState.nut" import missionsScreen, setMissionsField, setMissionsItem, resetMissionsScreen
from "eventbus" import eventbus_send
from "string" import format
from "guiOptions" import get_gui_option
from "dynamicMission" import dynamicGetVisual
from "gameplayBinding" import isInFlight
from "guiMission" import select_mission, select_mission_full
from "mission" import get_game_mode, get_game_type
from "%sqstd/string.nut" import split, utf8ToLower
from "dagor.workcycle" import setTimeout, clearTimer
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import add_video_seen, was_video_seen, get_game_mode_name, is_mouse_last_time_used, play_movie
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/charActionConsts.nut" import *

let { g_url_missions } = require("%scripts/missions/urlMissionsList.nut")
let { g_mislist_type } = require("%scripts/missions/misListType.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { isFirstGeneration } = require("%scripts/missions/dynCampaingState.nut")

const SAVEDATA_PROGRESS_MSG_ID = "SAVEDATA_IO_OPERATION"

let MODIFICATION_TUTORIAL_CHAPTERS = ["tutorial_aircraft_modification", "tutorial_tank_modification"]

let lockedView = freeze({ itemType = "locked", icon = "#ui/gameuiskin#locked.svg" })
let unlockedView = freeze({ itemType = "", icon = "" })
let progressViews = freeze(["arcade", "realistic", "simulator"]
  .map(@(d) { itemType = "completed", icon = $"#ui/gameuiskin#mission_complete_{d}" }).append(unlockedView))
let getProgressView = @[pure] (progress) progressViews?[progress] ?? lockedView

function showWaitAnimation(isVisible) {
  if (isVisible)
    progressMsg.create(SAVEDATA_PROGRESS_MSG_ID, { text = loc("wait/missionListLoading") })
  else
    progressMsg.destroy(SAVEDATA_PROGRESS_MSG_ID)
}


let CampaignChapter = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  shouldBlurSceneBgFn = needUseHangarDof
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  applyAtClose = false

  missions = []
  visibleMissions = null
  visibleMissionsIdxs = null
  curMission = null
  curMissionIdx = -1
  curVisibleMissionIdx = -1
  scrollSeq = 0
  mapPreviewObj = null

  hoveredIdx = -1
  isMouseMode = true

  misListType = g_mislist_type.BASE
  canSwitchMisListType = false

  isOnlyFavorites = false

  gm = GM_SINGLE_MISSION
  missionName = null
  missionBlk = null
  isRestart = false

  canCollapseCampaigns = false
  canCollapseChapters = false

  showAllCampaigns = false

  collapsedCamp = []

  filterDataArray = []
  filterText = ""

  needCheckDiffAfterOptions = false
  applyFilterTimer = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "missions" }]

  constructor(guiScene, params = {}) {
    BaseGuiHandlerWT.constructor.call(this, guiScene, params)
    if ("misListTypeName" in params)
      this.misListType = getMislistTypeByName(params.misListTypeName)
    this.mainGameMode = params?.returnGameMode ?? this.mainGameMode
    this.mainOptionsMode = params?.returnOptionsMode ?? this.mainOptionsMode
  }

  function onSceneActivate(show) {
    let { mainGameMode, mainOptionsMode } = this
    BaseGuiHandlerWT.onSceneActivate.call(this, show)
    if (mainGameMode >= 0)
      this.mainGameMode = mainGameMode
    if (mainOptionsMode >= 0)
      this.mainOptionsMode = mainOptionsMode
  }

  function initChapter() {
    this.gm = get_game_mode()
    this.loadCollapsedChapters()
    this.initCollapsingOptions()

    this.updateMouseMode()
    this.updateWindowTitle()
    this.initMisListTypeSwitcher()
    this.updateFavorites()
    this.initMissionsList()
  }

  function initView() {
    resetMissionsScreen()
    let handler = this
    this.mapPreviewObj = { isValid = @() handler.isValid(), isEqual = @(obj) obj == handler.mapPreviewObj,
      getScene = @() handler.scene.getScene(), getModalCounter = @() handler.scene.getModalCounter(),
      show = @(isShown) setMissionsField("isMapShown", isShown) }
  }

  function initCollapsingOptions() {
    this.canCollapseCampaigns = this.gm != GM_SKIRMISH
    this.canCollapseChapters = this.gm == GM_SKIRMISH
  }

  function loadCollapsedChapters() {
    let collapsedList = loadLocalAccountSettings(this.getCollapseListSaveId(), "")
    this.collapsedCamp = split(collapsedList, ";")
  }

  function saveCollapsedChapters() {
    saveLocalAccountSettings(this.getCollapseListSaveId(), ";".join(this.collapsedCamp, true))
  }

  function getCollapseListSaveId() {
    return $"mislist_collapsed_chapters/{get_game_mode_name(this.gm)}"
  }

  function updateWindowTitle() {
    local title = ""
    if (this.gm == GM_CAMPAIGN)
      title = loc("mainmenu/btnCampaign")
    else if (this.gm == GM_SINGLE_MISSION)
      title = (this.canSwitchMisListType || this.misListType != g_mislist_type.UGM)
              ? loc("mainmenu/btnSingleMission")
              : loc("mainmenu/btnUserMission")
    else if (this.gm == GM_SKIRMISH)
      title = loc("mainmenu/btnSkirmish")
    else if (this.gm == GM_DYNAMIC) {
      let info = DataBlock()
      dynamicGetVisual(info)
      let l_file = info.getStr("layout", "")
      let dynLayouts = getDynamicLayouts()
      for (local i = 0; i < dynLayouts.len(); i++)
        if (dynLayouts[i].mis_file == l_file) {
          title = loc($"dynamic/{dynLayouts[i].name}")
          break
        }
    }
    else
      title = loc($"chapters/{currentCampaignId.get()}")

    setMissionsField("title", title)
  }

  function initMissionsList() {
    showWaitAnimation(true)
    let customChapterId = (this.gm == GM_DYNAMIC) ? currentCampaignId.get() : null
    local customChapters = null
    if (!this.showAllCampaigns && (this.gm == GM_CAMPAIGN || this.gm == GM_SINGLE_MISSION))
      customChapters = get_current_campaign()

    this.misListType.requestMissionsList(this.showAllCampaigns,
      Callback(this.updateMissionsList, this),
      customChapterId, customChapters)
  }

  function updateMissionsList(new_missions) {
    this.missions = new_missions
    if (this.missions.len() <= 0 && !this.canSwitchMisListType && !this.misListType.canBeEmpty) {
      showWaitAnimation(false)
      scene_msg_box("no_missions", null, loc("missions/no_missions_msgbox"), [["ok"]], "ok", { saved = true })
      this.goBack()
      return
    }

    this.fillMissionsList()
  }

  function getMissionView(mission) {
    let res = { id = mission.id, text = mission.getNameText(), isCollapsable = false, isCollapsed = false }
    if (mission.isHeader) {
      let isCollapsable = this.filterText.len() == 0
        && ((mission.isCampaign && this.canCollapseCampaigns) || this.canCollapseChapters)
      return res.__update({ itemType = mission.isCampaign ? "campaign" : "chapterUnlocked", icon = "", isCollapsable,
        isCollapsed = isCollapsable && isInArray(mission.id, this.collapsedCamp) })
    }
    let gm = this.gm
    let isFavoriteView = isUrlMission(mission) || (!MODIFICATION_TUTORIAL_CHAPTERS.contains(mission.chapter)
      && (gm == GM_DOMINATION || gm == GM_SKIRMISH))
    return res.__update(isFavoriteView ? { itemType = "",
        icon = this.misListType.isMissionFavorite(mission) ? "#ui/gameuiskin#favorite" : "" }
      : MODIFICATION_TUTORIAL_CHAPTERS.contains(mission.chapter) || (mission.isUnlocked
          && gm != GM_CAMPAIGN && gm != GM_SINGLE_MISSION && gm != GM_TRAINING) ? unlockedView
      : gm == GM_CAMPAIGN || gm == GM_SINGLE_MISSION || gm == GM_TRAINING ? getProgressView(mission.progress)
      : lockedView)
  }

  updateRows = @() setMissionsField("rows", this.visibleMissions.map(this.getMissionView.bindenv(this)))
  
  scrollToRow = @(idx) setMissionsField("scrollTo", { idx, seq = this.scrollSeq++ })

  function getPreferredMission() {
    let selMisConfig = this.curMission || this.misListType.getCurMission()
    local selIdx = -1
    local hasVideoToPlay = false
    local missionData = null
    let missionsCount = this.missions.len()
    for (local idx = 0; idx < missionsCount; idx++) {
      let mission = this.missions?[idx]
      if (mission == null || mission.isHeader)
        continue

      if (selIdx == -1)
        selIdx = idx

      local isCurrent = false
      if (this.gm == GM_TRAINING
          || (this.gm == GM_CAMPAIGN && !selMisConfig))
        isCurrent = (mission?.progress ?? -1) == MIS_PROGRESS.UNLOCKED
      else
        isCurrent = selMisConfig == null || selMisConfig.id == mission.id

      if (isCurrent) {
        selIdx = idx
        missionData = mission
        if (this.gm == GM_CAMPAIGN && (mission?.progress ?? -1) == MIS_PROGRESS.UNLOCKED)
          hasVideoToPlay = true
        break
      }
    }
    return {selIdx, hasVideoToPlay, mission = missionData}
  }

  function fillMissionsList() {
    let isFirstInit = this.visibleMissions == null
    this.createFilterDataArray()
    this.applyMissionFilter()

    let preferredMission = this.getPreferredMission()
    this.updateCollapsedItems(preferredMission.selIdx)
    showWaitAnimation(false)

    if (isFirstInit && !is_mouse_last_time_used())
      setMissionsField("cursorTo", { idx = this.curVisibleMissionIdx })

    if (preferredMission.hasVideoToPlay && this.gm == GM_CAMPAIGN
        && this.visibleMissions?[this.curVisibleMissionIdx] == preferredMission.mission)
      this.playChapterVideo(preferredMission.mission.chapter, true)
  }

  function createFilterDataArray() {
    this.filterDataArray = []
    foreach (mission in this.missions) {
      let locText = mission.getNameText()
      let locString = utf8ToLower(locText)
      this.filterDataArray.append({
        locString = locString.replace("\t", "") 
        mission = mission
        isHeader = mission.isHeader
        isCampaign = mission.isHeader && mission.isCampaign
        filterCheck = true
      })
    }
  }

  function playChapterVideo(chapterName, checkSeen = false) {
    let videoName = $"video/{chapterName}"
    if (checkSeen && was_video_seen(videoName))
      return

    let playVideo = @() defer(function() {
      play_movie(videoName, false, true, true)
      add_video_seen(videoName)
    })

    checkPackageAndAskDownloadByTimes("hc_pacific", playVideo, this, null, true)
  }

  function updateDesc(config) {
    let previewBlk = config?.previewBlk
    setMapPreview(this.mapPreviewObj, previewBlk)
    let level = previewBlk?.mission_settings.mission.level ?? ""
    if (level != "")
      setMissionsField("mapBgColor", getLevelMapBackgroundColors(level).customMapBackColorInBriefing)
    setMissionsField("desc", config.filter(@(_, k) k != "previewBlk").__update({ hasUrlRefresh = isUrlMission(this.curMission) }))
  }

  function selectMission(mission) {
    let oldMissionTextId = this.curMission?.id
    this.curVisibleMissionIdx = this.visibleMissions.indexof(mission) ?? -1
    this.curMissionIdx = this.curVisibleMissionIdx >= 0
      ? this.visibleMissionsIdxs[this.curVisibleMissionIdx]
      : -1
    this.curMission = this.curVisibleMissionIdx >= 0
      ? mission
      : null
    setMissionsField("selected", this.curVisibleMissionIdx)

    if (this.curMission?.id == oldMissionTextId)
      return

    let previewBlk = this.gm == GM_DYNAMIC ? get_mission_settings().dynlist?[this.curMissionIdx] : null
    this.updateDesc(getMissionDescConfig(this.curMission, this.gm, previewBlk))
    this.updateButtons()
  }

  function onItemSelect(idx) {
    this.selectMission(this.visibleMissions?[idx])
  }

  function onItemDblClick() {
    if (showConsoleButtons.get())
      return
    this.onStart()
  }

  function onItemHover(idx, isHover) {
    if (!showConsoleButtons.get())
      return
    if (isHover == (this.hoveredIdx == idx))
      return
    this.hoveredIdx = isHover ? idx : -1
    this.updateMouseMode()
    this.updateButtons()
  }

  function onHoveredItemSelect() {
    if (this.hoveredIdx != -1)
      this.onItemSelect(this.hoveredIdx)
  }

  function updateMouseMode() {
    this.isMouseMode = !showConsoleButtons.get() || is_mouse_last_time_used()
  }

  function onEventSquadDataUpdated(_params) {
    if (this.gm == GM_SINGLE_MISSION)
      this.doWhenActiveOnce("initMissionsList")
  }

  function onEventUrlMissionChanged(_params) {
    this.doWhenActiveOnce("initMissionsList")
  }

  function onEventUrlMissionAdded(_params) {
    this.doWhenActiveOnce("initMissionsList")
  }

  function onEventUrlMissionLoaded(params) {
    if (params.mission != this.curMission.urlMission)
      return
    this.curMission.blk = params.mission.getMetaInfo()
    this.updateDesc(getMissionDescConfig(this.curMission, this.gm))
  }

  function getFavoritesSaveId() {
    return $"wnd/isOnlyFavoriteMissions/{this.misListType.id}"
  }

  function updateFavorites() {
    if (!this.misListType.canMarkFavorites()) {
      this.isOnlyFavorites = false
      return
    }

    this.isOnlyFavorites = loadLocalByAccount(this.getFavoritesSaveId(), false)
    setMissionsItem("favorite_missions_switch", "shown", true)
    setMissionsItem("favorite_missions_switch", "value", this.isOnlyFavorites)
  }

  function onOnlyFavoritesSwitch(value) {
    setMissionsItem("favorite_missions_switch", "value", value)
    if (value == this.isOnlyFavorites)
      return

    this.isOnlyFavorites = value
    saveLocalByAccount(this.getFavoritesSaveId(), this.isOnlyFavorites)
    this.applyFilterImpl()
  }

  function onFav() {
    if (!this.curMission || this.curMission.isHeader)
      return

    this.misListType.toggleFavorite(this.curMission)
    this.updateButtons()
    this.updateRows()
  }

  function goForward(startFunc, needFade = true) {
    if (this.wndType == handlerType.BASE
        && (startFunc == guiStartFlight || startFunc == guiStartDynamicSummary || startFunc == guiStartMpLobby)) {
      this.mainGameMode = -1
      this.mainOptionsMode = -1
    }
    BaseGuiHandlerWT.goForward.call(this, startFunc, needFade)
  }

  function onDestroy() {
    if (this.wndType == handlerType.BASE && !isInFlight() && !isInSessionRoom.get())
      this.restoreMainOptions()
  }

  function goBack() {
    if (! this.filterText.len())
      this.saveCollapsedChapters()
    let gt = get_game_type()
    if ((this.gm == GM_DYNAMIC) && (gt & GT_COOPERATIVE) && isInSessionRoom.get()) {
      isFirstGeneration.value = false
      this.goForward(guiStartDynamicSummary)
      return
    }
    BaseGuiHandlerWT.goBack.call(this)
  }

  function checkStartBlkMission(showMsgbox = false) {
    if (!("blk" in this.curMission))
      return true

    if (!this.curMission.isUnlocked && ("mustHaveUnit" in this.curMission)) {
      if (showMsgbox) {
        let unitNameLoc = colorize("activeTextColor", getUnitName(this.curMission.mustHaveUnit))
        let requirements = loc("conditions/char_unit_exist/single", { value = unitNameLoc })
        showInfoMsgBox($"{loc("charServer/needUnlock")}\n\n{requirements}")
      }
      return false
    }
    if ((this.gm == GM_SINGLE_MISSION) && (this.curMission.progress >= 4)) {
      if (showMsgbox) {
        let unlockId = $"{this.curMission.blk.chapter}/{this.curMission.blk.name}"
        let msg = $"{loc("charServer/needUnlock")}\n\n{getFullUnlockDescByName(unlockId, 1)}"
        showInfoMsgBox(msg, "in_demo_only_singlemission_unlock")
      }
      return false
    }
    if ((this.gm == GM_CAMPAIGN) && (this.curMission.progress >= 4)) {
      if (showMsgbox)
        showInfoMsgBox(loc("campaign/unlockPrevious"))
      return false
    }
    if ((this.gm != GM_CAMPAIGN) && !this.curMission.isUnlocked) {
      if (showMsgbox) {
        local msg = loc("ui/unavailable")
        if ("mustHaveUnit" in this.curMission)
          msg = format("%s\n%s", loc("unlocks/need_to_unlock"), getUnitName(this.curMission.mustHaveUnit))
        showInfoMsgBox(msg)
      }
      return false
    }
    return true
  }

  function onStart() {
    if (!this.curMission)
      return

    if (this.curMission.isHeader) {
      if ((this.curMission.isCampaign && this.canCollapseCampaigns) || this.canCollapseChapters)
        if (this.filterText.len() == 0)
          return this.collapse(this.curMission.id)
        else
          return

      if (this.gm != GM_CAMPAIGN)
        return

      if (this.curMission.isUnlocked)
        this.playChapterVideo(this.curMission.id)
      else
        showInfoMsgBox(loc("campaign/unlockPreviousChapter"))
      return
    }

    if (!canJoinFlightMsgBox({
           isLeaderCanJoin = canPlayGamemodeBySquad(this.gm)
           checkSquadReady = !isSquadGamemode(this.gm) 
           showOfflineSquadMembersPopup = true
           maxSquadSize = getMaxPlayersForGamemode(this.gm)
         }))
      return

    if (! this.filterText.len())
      this.saveCollapsedChapters()

    if (this.curMission?.blk == null && isUrlMission(this.curMission)) {
      let misBlk = this.curMission.urlMission.getMetaInfo()
      if (misBlk)
        this.curMission.blk <- misBlk
      else {
        g_url_missions.loadBlk(this.curMission, Callback(this.onUrlMissionLoaded, this))
        return
      }
    }

    if (!this.checkStartBlkMission(true))
      return

    this.setMission()
  }

  function setMission() {
    set_mission_settings("postfix", null)
    currentCampaignId.set(this.curMission.chapter)
    currentCampaignMission.set(this.curMission.id)
    if (this.gm == GM_DYNAMIC)
      set_mission_settings("currentMissionIdx", this.curMissionIdx)

    this.openMissionOptions(this.curMission)
    if (this.gm == GM_TRAINING && ("blk" in this.curMission) && !MODIFICATION_TUTORIAL_CHAPTERS.contains(this.curMission.chapter))
      saveTutorialToCheckReward(this.curMission.blk)
  }

  function onUrlMissionLoaded(success, mission) {
    if (!success || !this.checkStartBlkMission(true))
      return

    this.curMission = mission
    this.curMission.blk <- this.curMission.urlMission.getMetaInfo()
    this.setMission()
  }

  function setNavButton(id, isShown, value = null) {
    setMissionsItem(id, "shown", isShown)
    if (value != null)
      setMissionsItem(id, "value", value)
  }

  function updateButtons() {
    let hoveredMission = this.hoveredIdx >= 0 && !this.isMouseMode ? this.visibleMissions?[this.hoveredIdx] : null
    let isCurItemInFocus = this.isMouseMode || (hoveredMission != null && hoveredMission == this.curMission)

    this.setNavButton("btn_select_console", !isCurItemInFocus && hoveredMission != null)

    let isHeader  = this.curMission?.isHeader ?? false
    let isMission = this.curMission != null && !isHeader

    let isShowFavoritesBtn = isCurItemInFocus && isMission && this.misListType.canMarkFavorites()
    this.setNavButton("btn_favorite", isShowFavoritesBtn, !isShowFavoritesBtn ? null
      : this.misListType.isMissionFavorite(this.curMission) ? loc("mainmenu/btnFavoriteUnmark")
      : loc("mainmenu/btnFavorite"))

    local startText = ""
    if (isCurItemInFocus && (isMission || isHeader)) {
      if (isMission)
        startText = loc("multiplayer/btnStart")
      else if (this.filterText.len() == 0 && ((this.curMission?.isCampaign && this.canCollapseCampaigns) || (isHeader && this.canCollapseChapters)))
        startText = loc(this.collapsedCamp.contains(this.curMission.id) ? "mainmenu/btnExpand" : "mainmenu/btnCollapse")
      else if (this.gm == GM_CAMPAIGN)
        startText = loc("mainmenu/btnWatchMovie")
    }

    let isShowStartBtn = startText != ""
    this.setNavButton("btn_start", isShowStartBtn, isShowStartBtn ? startText : null)
    if (isShowStartBtn)
      setMissionsItem("btn_start", "isActive", isHeader || (isMission && this.checkStartBlkMission()))

    local isShowSquadBtn = isCurItemInFocus && isMission &&
      isGameModeCoop(this.gm) && canPlayGamemodeBySquad(this.gm) && g_squad_manager.canInviteMember()
    if (this.gm == GM_SINGLE_MISSION)
      isShowSquadBtn = isShowSquadBtn
                       && (!("blk" in this.curMission)
                          || (this.curMission.blk.getBool("gt_cooperative", false) && !is_user_mission(this.curMission.blk)))
    this.setNavButton("btn_inviteSquad", isShowSquadBtn)

    this.setNavButton("btn_refresh", this.misListType.canRefreshList)
    this.setNavButton("btn_refresh_console", this.misListType.canRefreshList && showConsoleButtons.get())
    this.setNavButton("btn_add_mission", this.misListType.canAddToList)
    this.setNavButton("btn_modify_mission", isCurItemInFocus && isMission && this.misListType.canModify(this.curMission))
    this.setNavButton("btn_delete_mission", isCurItemInFocus && isMission && this.misListType.canDelete(this.curMission))

    let linkData = this.misListType.getInfoLinkData()
    this.setNavButton("btn_user_missions_info_link", linkData != null, linkData?.text)
    if (linkData != null)
      setMissionsItem("btn_user_missions_info_link", "tooltip", linkData.tooltip)

    if (this.gm == GM_CAMPAIGN)
      this.setNavButton("btn_purchase_campaigns", hasFeature("OnlineShopPacks") && getNotPurchasedCampaigns().len() > 0)
  }

  function getEmptyListMsg() {
    return g_squad_manager.isNotAloneOnline() ? loc("missions/noCoopMissions") : loc("missions/emptyList")
  }

  function updateCollapsedItems(preferredIdx = -1) {
    local collapsed = false
    let wasIdx = preferredIdx >= 0 ? preferredIdx : this.curMissionIdx
    let isFilteredMissions = this.filterText.len() > 0
    local currentChapterIdx = -1

    this.visibleMissions = []
    this.visibleMissionsIdxs = []

    local firstVisibleMissionIdx = -1
    local visibleChapterIdx = -1
    local visibleSelIdx = -1
    local visibleMissionsCount = 0

    foreach (idx, m in this.missions) {
      local isVisible = true
      if ((m.isHeader && this.canCollapseChapters) || (m.isCampaign && this.canCollapseCampaigns)) {
        collapsed = !isFilteredMissions && isInArray(m.id, this.collapsedCamp)
        currentChapterIdx = idx
        visibleChapterIdx = visibleMissionsCount
      }
      else
        isVisible = !collapsed

      let filterData = this.filterDataArray[idx]
      isVisible = isVisible && filterData.filterCheck

      if (!isVisible && (idx == wasIdx) && (visibleChapterIdx >= 0))
        visibleSelIdx = visibleChapterIdx

      if (isVisible) {
        this.visibleMissionsIdxs.append(idx)
        this.visibleMissions.append(m)

        if (firstVisibleMissionIdx < 0 && currentChapterIdx != idx)
          firstVisibleMissionIdx = visibleMissionsCount

        if (visibleSelIdx < 0 || wasIdx == idx)
          visibleSelIdx = visibleMissionsCount

        visibleMissionsCount++
      }
    }

    setMissionsField("emptyText", visibleMissionsCount > 0 ? "" : this.getEmptyListMsg())
    visibleSelIdx = (visibleSelIdx >= 0 && visibleSelIdx < visibleMissionsCount)
      ? visibleSelIdx
      : firstVisibleMissionIdx
    this.updateRows()
    if (preferredIdx >= 0 && visibleSelIdx >= 0)
      this.scrollToRow(visibleSelIdx)
    this.selectMission(this.visibleMissions?[visibleSelIdx])
  }

  function collapse(campId, forceOpen = false, shouldUpdate = true) {
    local hide = !forceOpen
    foreach (idx, camp in this.collapsedCamp)
      if (camp == campId) {
        this.collapsedCamp.remove(idx)
        hide = false
        break
      }
    if (hide)
      this.collapsedCamp.append(campId)

    if (!shouldUpdate)
      return

    this.updateCollapsedItems()
    this.updateButtons()
  }

  function openMissionOptions(mission) {
    let campaignName = currentCampaignId.get()

    this.missionName = currentCampaignMission.get()

    if (campaignName == null || this.missionName == null)
      return

    this.missionBlk = DataBlock()
    this.missionBlk.setFrom(mission.blk)

    let isMissionByUrl = isUrlMission(mission)
    if (isMissionByUrl)
      this.missionBlk.url = mission.urlMission.url

    let coopAvailable = isGameModeCoop(this.gm) && canPlayGamemodeBySquad(this.gm) && !is_user_mission(this.missionBlk)
    set_mission_settings("coop", this.missionBlk.getBool("gt_cooperative", false) && coopAvailable)

    this.missionBlk.setInt("_gameMode", this.gm)

    if ((isSessionLobbyCoop() && isInSessionRoom.get()) || isGameModeCoop(this.gm)) {
      set_mission_settings("players", 4)
      this.missionBlk.setInt("_players", 4)
      this.missionBlk.setInt("maxPlayers", 4)
      this.missionBlk.setBool("gt_use_lb", false)
      this.missionBlk.setBool("gt_use_replay", true)
      this.missionBlk.setBool("gt_use_stats", true)
      this.missionBlk.setBool("gt_sp_restart", false)
      this.missionBlk.setBool("isBotsAllowed", true)
      this.missionBlk.setBool("autoBalance", false)
    }

    if (isMissionByUrl)
      select_mission_full(this.missionBlk, mission.urlMission.fullMissionBlk)
    else
      select_mission(this.missionBlk, this.gm != GM_DOMINATION && this.gm != GM_SKIRMISH)

    let gt = get_game_type()
    let optionItems = getBriefingOptions(this.gm, gt, this.missionBlk)
    let diffOption = u.search(optionItems, function(item) { return item?[0] == USEROPT_DIFFICULTY })
    this.needCheckDiffAfterOptions = diffOption != null

    let cb = Callback(this.afterMissionOptionsApply, this)
    let misBlk = this.missionBlk
    this.createModalOptions(optionItems, function(optionsHandler) {
      applyMissionOptions(optionsHandler, misBlk)
      cb()
    })
  }

  function afterMissionOptionsApply() {
    let diffCode = get_mission_settings().diff
    if (!checkDiffPkg(diffCode))
      return

    this.checkedNewFlight(function() {
      if (this.needCheckDiffAfterOptions && get_gui_option(USEROPT_DIFFICULTY) == "custom")
        guiStartCdOptions(briefingOptionsApply, this)
      else
        briefingOptionsApply()
    })
  }

  function createModalOptions(optionItems, applyFunc) {
    let params = this.getModalOptionsParam(optionItems, applyFunc)
    let handler = handlersManager.loadHandler(GenericOptionsModal, params)

    if (!optionItems.len())
      handler.applyOptions()
  }

  function getModalOptionsParam(optionItems, applyFunc) {
    return {
      options = optionItems
      optionsConfig = {
        missionName = this.curMission?.id
        gm = this.gm
        forbiddenDifficulty = this.missionBlk?.forbiddenDifficulty
      }
      applyAtClose = false
      wndOptionsMode = getOptionsMode(this.gm)
      owner = this
      applyFunc = applyFunc
    }
  }

  function onRefresh() {
    if (this.misListType.canRefreshList)
      this.initMissionsList()
  }

  function initMisListTypeSwitcher() {
    if (!this.canSwitchMisListType)
      return

    local curMisListType = g_mislist_type.BASE
    if (isInSessionRoom.get())
      curMisListType = getMisListType()
    else {
      let typeName = loadLocalByAccount("wnd/chosenMisListType", "")
      curMisListType = getMislistTypeByName(typeName)
    }

    let typesList = []
    local selIdx = 0
    foreach (mlType in g_mislist_type.types)
      if (mlType.canCreate(this.gm)) {
        typesList.append(mlType)
        if (mlType == curMisListType)
          selIdx = typesList.len() - 1
      }

    if (typesList.len())
       this.misListType = typesList[selIdx]

    if (typesList.len() < 2) {
      this.canSwitchMisListType = false
      return
    }

    setMissionsField("tabs", typesList.map(@(mlType) { id = mlType.id, tabName = mlType.getTabName() }))
    setMissionsField("curTab", selIdx)
  }

  function onChapterSelect(idx) {
    let typeId = missionsScreen.get().tabs?[idx].id
    if (!this.canSwitchMisListType || typeId == null)
      return

    setMissionsField("curTab", idx)
    this.misListType = getMislistTypeByName(typeId)
    saveLocalByAccount("wnd/chosenMisListType", this.misListType.id)
    this.updateFavorites()
    this.initMissionsList()
  }

  function onFilterEditBoxChangeValue(text) {
    setMissionsField("searchText", text)
    clearTimer(this.applyFilterTimer)
    if (utf8ToLower(text) == "") {
      this.applyFilterImpl()
      return
    }

    let applyCallback = Callback(@() this.applyFilterImpl(), this)
    this.applyFilterTimer = setTimeout(0.8, @() applyCallback())
  }

  function applyFilterImpl() {
    this.applyMissionFilter()
    this.updateCollapsedItems()
    this.scrollToRow(this.curVisibleMissionIdx)
    this.updateButtons()
  }

  function onFilterEditBoxCancel() {
    this.goBack()
  }

  function checkFilterData(filterData) {
    local res = !this.filterText.len()
      || filterData.locString.indexof(this.filterText) != null
      || utf8ToLower(filterData.mission.blk?.name ?? "").indexof(this.filterText) != null
    if (res && this.isOnlyFavorites)
      res = this.misListType.isMissionFavorite(filterData.mission)
    return res
  }

  function applyMissionFilter() {
    if (!missionsScreen.get().hasSearch)
      return

    this.filterText = utf8ToLower(missionsScreen.get().searchText)

    local showChapter = false
    local showCampaign = false
    for (local idx = this.filterDataArray.len() - 1; idx >= 0; --idx) {
      let filterData = this.filterDataArray[idx]
      
      local filterCheck = filterData.isHeader || this.checkFilterData(filterData)
      if (!filterData.isHeader) {
        if (filterCheck) {
          showChapter = true
          showCampaign = true
        }
      }
      else if (filterData.isCampaign) {
        filterCheck = showCampaign
        showCampaign = false
      }
      else {
        filterCheck = showChapter
        showChapter = false
      }

      filterData.filterCheck = filterCheck
    }
  }

  function onAddMission() {
    if (this.misListType.canAddToList)
      this.misListType.addToList()
  }

  function onModifyMission() {
    if (this.curMission && this.misListType.canModify(this.curMission))
      this.misListType.modifyMission(this.curMission)
  }

  function onDeleteMission() {
    if (this.curMission && this.misListType.canDelete(this.curMission))
      this.misListType.deleteMission(this.curMission)
  }

  function onBuyCampaign() {
    openBrowserForFirstFoundEntitlement(getNotPurchasedCampaigns())
  }

  function onInfoLink() {
    let { link = "", forceExternal = false } = this.misListType.getInfoLinkData()
    if (link != "")
      eventbus_send("open_url", { baseUrl = link.startswith("#") ? loc(link.slice(1)) : link,
        biqQueryKey = "user_missions_window", forceExternal })
  }

  function onUrlMissionRefresh() {
    if (isUrlMission(this.curMission))
      g_url_missions.loadBlk(this.curMission)
  }

  function onEventProfileUpdated(p) {
    if (p.transactionType == EATT_UPDATE_ENTITLEMENTS)
      this.initMissionsList()
  }
}

let SingleMissionsModal = class (CampaignChapter) {
  owner = null

  filterMask = {}

  function initScreen() {
    this.initView()
    setMissionsItem("btn_inviteSquad", "shown", true)
    if (this.wndGameMode == GM_SKIRMISH || this.wndGameMode == GM_SINGLE_MISSION)
      setMissionsField("hasSearch", true)
    this.initChapter()
  }

  function getFilterMask() {
    let mask = this.filterMask?[this.misListType.id]
    if (mask)
      return mask

    this.filterMask[this.misListType.id] <- { unit = -1, group = -1 }
    return this.filterMask[this.misListType.id]
  }

  function checkFilterData(filterData) {
    if (!CampaignChapter.checkFilterData.call(this, filterData))
      return false

    if (this.wndGameMode != GM_SKIRMISH || this.misListType == g_mislist_type.URL)
      return true

    let mask = this.getFilterMask()
    return (filterData.allowedUnitTypesMask & mask.unit) != 0
      && (filterData.group & mask.group) != 0
  }

  function createFilterDataArray() {
    CampaignChapter.createFilterDataArray.call(this)

    if (this.wndGameMode != GM_SKIRMISH)
      return

    let isFilterVisible = this.misListType != g_mislist_type.URL && this.filterDataArray.len() != 0
    if (!isFilterVisible) {
      setMissionsField("filterView", null)
      return
    }

    foreach (v in this.filterDataArray) {
      if (v.isHeader)
        continue

      let allowedMask = getMissionAllowedUnittypesMask(v.mission.blk)
      v.allowedUnitTypesMask <- allowedMask == 0 ? -1 : allowedMask
      v.group <- getMissionGroup(v.mission)
    }
    this.updateFilterView()
  }

  getAvailableMissionGroups = @() this.filterDataArray
    .reduce(@(acc, v) !v?.group || acc.contains(v.group) ? acc : acc.append(v.group), []) 
    .sort()

  getAvailableUnitTypes = @() unitTypes.types
    .filter(@(unitType) unitType.isAvailable())
    .sortby("visualSortOrder")

  function getFiltersView() {
    let availableUnitTypes = this.getAvailableUnitTypes()
    let availableMissionGroups = this.getAvailableMissionGroups()
    let mask = this.getFilterMask()

    let unitColumnView = availableUnitTypes.map(@(unitType) {
      id    = $"unit_{unitType.bit}"
      image = unitType.testFlightIcon
      text  = unitType.getArmyLocName()
      value = !!(unitType.bit & mask.unit)
    })

    let groupColumnView = availableMissionGroups.map(@(g) {
      id    = $"group_{g}"
      text  = getMissionGroupName(g)
      value = !!(g & mask.group)
    })

    return [
      { typeName = "group", checkbox = groupColumnView }
      { typeName = "unit", checkbox = unitColumnView }
    ]
  }

  updateFilterView = @() setMissionsField("filterView", this.getFiltersView())

  function onFilterCbChange(objId, typeName, value) {
    let mask = this.getFilterMask()
    if (objId == RESET_ID)
      mask[typeName] = 0
    else if (objId == SELECT_ALL_ID)
      mask[typeName] = -1
    else if (objId == "group_favorite") {
      if (value == this.isOnlyFavorites)
        return

      this.isOnlyFavorites = value
      saveLocalByAccount(this.getFavoritesSaveId(), this.isOnlyFavorites)
    }
    else {
      let bit = objId.split("_")[1].tointeger()
      mask[typeName] = mask[typeName] ^ bit
    }
    this.updateFilterView()
    this.applyFilterImpl()
  }

  function afterModalDestroy() {
    this.restoreMainOptions()
  }
}

let RemoteMissionModalHandler = class (CampaignChapter) {
  sceneBlkName = "%gui/empty.blk"
  needVoiceChat = true
  getWidgetsList = @() []

  mission = null

  function initScreen() {
    if (this.mission == null)
      return this.goBack()

    this.gm = get_game_mode()
    this.curMission = this.mission
    this.setMission()
  }

  function getModalOptionsParam(optionItems, applyFunc) {
    return {
      options = optionItems
      applyAtClose = false
      wndOptionsMode = getOptionsMode(this.gm)
      owner = this
      applyFunc = applyFunc
      cancelFunc = Callback(function() {
                                isRemoteMissionVar.set(false)
                                this.goBack()
                              }, this)
    }
  }
}
register_gui_handler("RemoteMissionModalHandler", RemoteMissionModalHandler)
register_gui_handler("SingleMissionsModal", SingleMissionsModal)

let SingleMissionsFullscreen = class (SingleMissionsModal) {
  wndType = handlerType.BASE
}
register_gui_handler("SingleMissionsFullscreen", SingleMissionsFullscreen)

let buttonActions = freeze({ btn_back = @(h) h.goBack(), btn_start = @(h) h.onStart(), btn_favorite = @(h) h.onFav(),
  btn_refresh = @(h) h.onRefresh(), btn_refresh_console = @(h) h.onRefresh(), btn_add_mission = @(h) h.onAddMission(),
  btn_inviteSquad = @(h) h.onInviteSquad(null), btn_modify_mission = @(h) h.onModifyMission(),
  btn_delete_mission = @(h) h.onDeleteMission(), btn_purchase_campaigns = @(h) h.onBuyCampaign(),
  btn_select_console = @(h) h.onHoveredItemSelect(), btn_user_missions_info_link = @(h) h.onInfoLink(),
  btn_url_mission_refresh = @(h) h.onUrlMissionRefresh() })

let missionsScreenActions = freeze({ select = @(h, p) h.onItemSelect(p.idx), dblClick = @(h, _) h.onItemDblClick(),
  collapse = @(h, p) h.collapse(p.id), tab = @(h, p) h.onChapterSelect(p.idx),
  searchCancel = @(h, _) h.onFilterEditBoxCancel(), onlyFavorites = @(h, p) h.onOnlyFavoritesSwitch(p.value),
  filter = @(h, p) h.onFilterCbChange(p.id, p.typeName, p.value), button = @(h, p) buttonActions?[p.id](h)
}.map(whenNoModals).__update({ hover = @(h, p) h.onItemHover(p.idx, p.isHover),
  search = @(h, p) h.onFilterEditBoxChangeValue(p.text) }))

subscribeScreenActions("missionsScreen.action", SingleMissionsModal, missionsScreenActions)
subscribeScreenActions("missionsScreen.action", SingleMissionsFullscreen, missionsScreenActions)

return freeze({ CampaignChapter, missionsScreenActions, getProgressView })
