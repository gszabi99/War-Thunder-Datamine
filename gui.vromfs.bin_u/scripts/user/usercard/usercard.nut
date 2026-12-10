import "%scripts/user/externalIdsService.nut" as externalIDsService
import "%scripts/utils/getNavigationImagesText.nut" as getNavigationImagesText
import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/leaderboard/leaderboard.nut" import LeaderboardWindow
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/user/userInfoStats.nut" import fillProfileSummary, getPlayerStatsFromBlk, getPlayerSummary
from "%scripts/unlocks/unlocksState.nut" import getUnlockNameText
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/contacts/customNicknames.nut" import getCustomNick
from "%scripts/user/userCard/userCardActions.nut" import getUserCardButtons, getAchievementsUrlText, userCardActions
from "%scripts/viewUtils/objectTextUpdate.nut" import setDoubleTextToButton
from "%scripts/breadcrumb.nut" import setBreadcrumbGoBackParams
from "%scripts/clientState/clientStates.nut" import isInBattleState
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/contacts/contactsInfo.nut" import colorizeWhitePsnIcon
from "%scripts/user/usersInfoManager.nut" import forceRequestUserInfoData, getUserInfo
from "%scripts/user/profileShowcase.nut" import getShowcaseTitleViewData, getShowcaseViewData
from "%scripts/user/userCard/userCardView.nut" import getShowcaseScaleParams, mkUserCardTerseInfo,
  getCurrentWndDifficulty, setCurrentWndDifficulty
from "%scripts/gamercard/fillGamercard.nut" import fillGamercard
from "%scripts/gamercard/gamercardHelpers.nut" import addGamercardScene
from "%scripts/clans/clanTextInfo.nut" import checkClanTagForDirtyWords, amendUGCText, checkUGCAllowed
from "%scripts/user/medals/medalsHandler.nut" import openMedalsPage
from "%scripts/user/serviceRecords/serviceRecordsHandler.nut" import openServiceRecordsPage
from "%scripts/user/clanName.nut" import getMyClanTag, getMyClanName
from "mission" import get_local_mplayer
from "dagor.workcycle" import setTimeout, defer
from "%globalScripts/unlockConsts.nut" import *
from "%globalScripts/loc_helpers.nut" import locByVendor, getVendorLocId
from "%scripts/dagui_library.nut" import *
from "%globalScripts/difficultyConsts.nut" import *
from "%globalScripts/battleMetaConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_nicks_find_result_blk, req_player_public_statinfo, find_nicks_by_prefix, set_char_cb, get_player_public_stats, req_player_public_statinfo_by_player_id
from "%scripts/user/profileAppearance.nut" import getProfileAvatarFrameCfg
let { g_difficulty } = require("%scripts/difficulty.nut")

let UserCardHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneTplName = "%gui/profile/userCard.tpl"
  isOwnStats = false

  info = null
  sheetsList = ["UserCard", "Records", "Statistics", "Medal"]

  tabImageNameTemplate = "#ui/gameuiskin#sh_%s.svg"
  tabLocalePrefix = "mainmenu/btn"

  showLbPlaces = 0

  profileInited = false

  statsType = ETTI_VALUE_INHISORY
  statsMode = ""

  player = null
  searchPlayerByNick = false
  infoReady = false

  curMode = DIFFICULTY_ARCADE
  lbMode  = ""
  lbModesList = null

  curPlayerExternalIds = null
  isProfileInited = false

  isMyPage = false
  terseInfo = null
  scaleParams = { scale = 1, isSmallSize = false }
  currentHeaderBackgroundId = null
  currentAvatarFrameId = null
  currentAvatarId = null
  medalsPageHandlerWeak = null
  serviceRecordsPageHandlerWeak = null
  filterCountryName = ""
  ugcAllowed = false

  function getSceneTplView() {
    this.scaleParams = getShowcaseScaleParams()
    return this.scaleParams.__merge({
      profileLocId = getVendorLocId("mainmenu/btnProfile")
      friendAddLocId = getVendorLocId("contacts/friendlist/add")
      friendRemoveLocId = getVendorLocId("contacts/friendlist/remove")
    })
  }

  getScaleParams = @() this.scaleParams

  function initScreen() {
    let callback = Callback(function(isUgcAllowed) {
      this.ugcAllowed = isUgcAllowed
      this.actualInitScreen()
    }, this)
    checkUGCAllowed(callback)
  }

  function actualInitScreen() {
    if (isInBattleState.get())
      this.scene.findObject("back_scene_name").setValue(loc("mainmenu/btnBack"))
    else
      setBreadcrumbGoBackParams(this)

    if (!this.scene || !this.info || !(("uid" in this.info) || ("id" in this.info) || ("name" in this.info)))
      return this.goBack()

    addGamercardScene(this.scene) 
    let needShortSeparators = to_pixels("sw") > to_pixels("1@maxProfileFrameWidth + 2@framePadding")
    let frame = this.scene.findObject("wnd_frame")
    frame.needShortSeparators = needShortSeparators ? "yes" : "no"

    this.player = getPlayerStatsFromBlk(this.info)
    foreach (pName in ["name", "uid", "id"])
      if (pName in this.info && this.info[pName] != "")
        this.player[pName] <- this.info[pName]

    let customNick = getCustomNick(this.player)
    let profileName = colorizeWhitePsnIcon(customNick == null
      ? getPlayerName(this.player.name)
      : $"{getPlayerName(this.player.name)}{loc("ui/parentheses/space", { text = customNick })}")
    this.scene.findObject("profile-name").setValue(profileName)
    this.scene.findObject("usercard-container").show(false)
    let breadCrumbTitle = this.scene.findObject("breadcrumb_title")
    breadCrumbTitle.setValue(" ".concat(locByVendor("mainmenu/btnProfile"), profileName))

    this.scene.findObject("profile_header").show(false)
    this.initTabs()
    this.initStatsParams()
    this.updateCurrentStatsMode(this.curMode)

    this.taskId = -1
    if ("uid" in this.player) {
      this.taskId = req_player_public_statinfo(this.player.uid)
      if (userIdStr.get() == this.player.uid)
        this.isMyPage = true
      else
        externalIDsService.reqPlayerExternalIDsByUserId(this.player.uid)
    }
    else if ("id" in this.player) {
      this.taskId = req_player_public_statinfo_by_player_id(this.player.id)
      let selfPlayerId = get_local_mplayer()?.uid
      if (selfPlayerId != null && selfPlayerId == this.player.id)
        this.isMyPage = true
      else
        externalIDsService.reqPlayerExternalIDsByPlayerId(this.player.id)
    }
    else {
      this.searchPlayerByNick = true
      this.taskId = find_nicks_by_prefix(this.player.name, 1, false)
    }

    if (this.isMyPage)
      this.updateExternalIdsData(externalIDsService.getSelfExternalIds())

    if (this.taskId < 0)
      return this.notFoundPlayerMsg()

    set_char_cb(this, this.slotOpCb)
    this.afterSlotOp = this.tryFillUserStats
    this.afterSlotOpError = function(_result) {  this.goBack() }

    this.fillGamercard()
    this.updateButtons()
  }

  getTabLocText = @(tabId) $"#{getVendorLocId($"{this.tabLocalePrefix}{tabId}")}"

  function initTabs() {
    let view = { tabs = [] }
    foreach (idx, sheet in this.sheetsList) {
      view.tabs.append({
        id = sheet
        tabName = this.getTabLocText(sheet)
        navImagesText = getNavigationImagesText(idx, this.sheetsList.len())
      })
    }

    let data = handyman.renderCached("%gui/frameHeaderTabs.tpl", view)
    let sheetsListObj = this.scene.findObject("profile_sheet_list")
    this.guiScene.replaceContentFromText(sheetsListObj, data, data.len(), this)
    sheetsListObj.setValue(0)
    sheetsListObj.show(false)
  }

  function initStatsParams() {
    this.curMode = getCurrentWndDifficulty()
    this.statsType = loadLocalByAccount("leaderboards_type", ETTI_VALUE_INHISORY)
  }

  function notFoundPlayerMsg() {
    this.msgBox("incorrect_user", loc("chat/error/item-not-found", { nick = ("name" in this.player) ? this.player.name : "" }),
        [
          ["ok", function() { this.goBack() } ]
        ], "ok")
  }

  function onSearchResult() {
    this.searchPlayerByNick = false

    local searchRes = DataBlock()
    searchRes = get_nicks_find_result_blk()
    foreach (uid, nick in searchRes)
      if (nick == this.player.name) {
        this.player.uid <- uid
        this.taskId = req_player_public_statinfo(this.player.uid)
        if (this.taskId < 0)
          return this.notFoundPlayerMsg()
        set_char_cb(this, this.slotOpCb)
        return
      }
    return this.notFoundPlayerMsg()
  }

  function tryFillUserStats() {
    if (this.searchPlayerByNick)
      return this.onSearchResult()

    if (!checkObj(this.scene))
      return;

    let blk = DataBlock()
    get_player_public_stats(blk)

    if (!blk?.nick || blk.nick == "") { 
      this.msgBox("user_not_played", loc("msg/player_not_played_our_game"),
        [
          ["ok", function() { this.goBack() } ]
        ], "ok")
      return
    }

    this.player = getPlayerStatsFromBlk(blk)
    if ("uid" in this.player) {
      externalIDsService.reqPlayerExternalIDsByUserId(this.player.uid)
      forceRequestUserInfoData(this.player.uid)
    }

    this.infoReady = true
    this.scene.findObject("usercard-container").show(true)
    this.scene.findObject("profile_sheet_list").show(true)
    this.scene.findObject("profile_header").show(true)
    this.onSheetChange(null)
    this.updateShowcase()
  }

  function showSheetDiv(name) {
    local divObj = null
    local showed_div = null
    foreach (div in ["usercard", "records", "stats", "medals"]) {
      let show = div == name
      divObj = this.scene.findObject($"{div}-container")
      if (checkObj(divObj)) {
        divObj.show(show)
        if (show) {
          this.updateDifficultySwitch(divObj)
          showed_div = divObj
        }
      }
    }
    return showed_div
  }

  function isPageHasProfileHandler(sheet) {
    return (sheet == "UserCard") || (sheet == "Records")
  }

  function onSheetChange(_obj) {
    if (!this.infoReady)
      return

    let curSheet = this.getCurSheet()
    let pageHasProfileHeader = this.isPageHasProfileHandler(curSheet)
    showObjById("profile_header", pageHasProfileHeader, this.scene)

    let accountImage = this.scene.findObject("profile_header_picture")
    accountImage.height = pageHasProfileHeader ? "@maxAccountHeaderHeight" : "@minAccountHeaderHeight"

    if (pageHasProfileHeader && !this.isProfileInited)
      this.fillProfile()

    if (curSheet == "UserCard")
      this.showSheetDiv("usercard")
    else if (curSheet == "Records") {
      this.showSheetDiv("stats")
      this.fillModeListBox(this.scene.findObject("stats-container"), this.curMode)
    }
    else if (curSheet == "Statistics")
      this.showServiceRecordsSheet()
    else if (curSheet == "Medal")
      this.showMedalsSheet()

    this.updateButtons()
  }

  function fillProfile() {
    if (!checkObj(this.scene))
      return

    this.fillTitleName(this.player.title, false)
    this.fillClanInfo(this.player)
    this.fillModeListBox(this.scene.findObject("profile-container"), this.curMode)
    fillGamercard(this.player, "profile-", this.scene)
    this.scene.findObject("profile_loading").show(false)
    this.isProfileInited = true
  }

  function onEventContactsUpdated(_p) {
    if (this.isMyPage)
      return
    fillGamercard(this.player, "profile-", this.scene)
  }

  function fillTitleName(name, setEmpty = true) {
    if (name == "") {
      if (!setEmpty)
        return

      name = "empty_title"
    }
    this.fillAdditionalName(getUnlockNameText(UNLOCKABLE_TITLE, name), "title")
    this.scene.findObject("profile-currentUser-title")["inactive"] = this.isOwnStats ? "no" : "yes"
  }

  function onProfileStatsModeChange(obj) {
    if (!checkObj(this.scene))
      return
    let value = obj.getValue()

    this.curMode = value
    this.setCurrentWndDifficulty(this.curMode)
    this.updateCurrentStatsMode(this.curMode)
    fillProfileSummary(this.scene.findObject("stats_table"), getPlayerSummary(this.player), this.curMode)
  }

  setCurrentWndDifficulty = @(value) setCurrentWndDifficulty(value)

  function onEventContactsGroupUpdate(_p) {
    this.updateButtons()
  }

  function onEventUpdateExternalsIDs(params) {
    let { uid = null, playerId = null } = params?.request ?? {}
    let matchesPlayer = uid != null ? uid == this.player?.uid : playerId != null && playerId == this.player?.id
    if (params?.externalIds == null || !matchesPlayer)
      return

    this.updateExternalIdsData(params.externalIds)
  }

  function updateExternalIdsData(externalIdsData) {
    this.curPlayerExternalIds = externalIdsData
    this.fillAdditionalName(this.curPlayerExternalIds?.steamName ?? "", "steamName")
    this.updateButtons()
  }

  function fillAdditionalName(name, link) {
    if (!checkObj(this.scene))
      return

    let nameObj = this.scene.findObject($"profile-currentUser-{link}")
    if (!checkObj(nameObj))
      return

    nameObj.setValue(name == "" ? "" : $"{link == "title" ? "" : loc($"profile/{link}")}{name}")
  }

  function fillClanInfo(playerData) {
    let clanTagObj = this.scene.findObject("clanTag")
    if (clanTagObj) {
      let text = this.isMyPage ? getMyClanTag() : checkClanTagForDirtyWords(playerData.clanTag)
      clanTagObj.setValue(text)
      clanTagObj.tooltip = amendUGCText(this.isMyPage ? getMyClanName() : playerData.clanName, !this.ugcAllowed)
    }
  }

  function updateCurrentStatsMode(value) {
    this.statsMode = g_difficulty.getDifficultyByDiffCode(value).egdLowercaseName
  }

  function updateDifficultySwitch(parentObj) {
    if (!checkObj(parentObj))
      return

    let switchObj = parentObj.findObject("modes_list")
    if (!checkObj(switchObj))
      return

    let childrenCount = switchObj.childrenCount()
    if (childrenCount <= 0)
      return

    switchObj.setValue(clamp(this.curMode, 0, childrenCount - 1))
  }

  function getPlayerStats() {
    return this.player
  }

  function onStatsTypeChange(obj) {
    if (!obj)
      return
    this.statsType = obj.getValue() ? ETTI_VALUE_INHISORY : ETTI_VALUE_TOTAL
    saveLocalByAccount("leaderboards_type", this.statsType)
  }

  function onChangePilotIcon(_obj) {}
  function openChooseTitleWnd() {}

  function getCurSheet() {
    let obj = this.scene.findObject("profile_sheet_list")
    let sheetIdx = obj.getValue()
    if ((sheetIdx < 0) || (sheetIdx >= obj.childrenCount()))
      return ""

    return obj.getChild(sheetIdx).id
  }

  function updateButtons() {
    if (!checkObj(this.scene) || this.player == null)
      return

    let sheet = this.getCurSheet()
    let showProfBar = this.infoReady && sheet == "UserCard"
    
    let buttons = getUserCardButtons(this.player, this.curPlayerExternalIds, this.isMyPage)
      .map(@(isShown, id) isShown && (showProfBar || id == "btn_xbox_profile" || id == "btn_psn_profile"))
    showObjectsByTable(this.scene, buttons.__update({
      wnd_paginator_place = this.infoReady && sheet == "Statistics"
      btn_leaderboard = sheet == "Records"
    }))
    if (buttons.btn_achievements_url)
      setDoubleTextToButton(this.scene, "btn_achievements_url", getAchievementsUrlText())
  }

  onBlacklistBan = @() userCardActions.btn_moderatorBan(this.player, null)
  onFriendChangeNick = @() userCardActions.btn_friendChangeNick(this.player, null)
  onFriendAdd = @() userCardActions.btn_friendAdd(this.player, null)
  onFriendRemove = @() userCardActions.btn_friendRemove(this.player, null)
  onBlacklistAdd = @() userCardActions.btn_blacklistAdd(this.player, null)
  onBlacklistRemove = @() userCardActions.btn_blacklistRemove(this.player, null)
  onComplain = @() this.infoReady ? userCardActions.btn_complain(this.player, null) : null
  onOpenXboxProfile = @() userCardActions.btn_xbox_profile(this.player, this.curPlayerExternalIds)
  onOpenPSNProfile = @() userCardActions.btn_psn_profile(this.player, this.curPlayerExternalIds)
  onOpenAchievementsUrl = @() userCardActions.btn_achievements_url(this.player, null)

  function showMedalsSheet() {
    let holder = this.showSheetDiv("medals")
    if (this.medalsPageHandlerWeak != null)
      return

    let medalsPageHandler = openMedalsPage({
      scene = holder
      parent = this
      player = this.player
      isOwnStats = this.isOwnStats
      openParams = {
        initCountry = this.filterCountryName
      }
    })
    this.registerSubHandler(medalsPageHandler)
    this.medalsPageHandlerWeak = medalsPageHandler.weakref()
  }

  function showServiceRecordsSheet() {
    let holder = this.showSheetDiv("records")
    if (this.serviceRecordsPageHandlerWeak != null)
      return

    let serviceRecordsPageHandler = openServiceRecordsPage({
      scene = holder
      parent = this
      player = this.player
      isOwnStats = this.isOwnStats
      paginatorHolder = this.scene.findObject("wnd_paginator_place")
    })
    this.registerSubHandler(serviceRecordsPageHandler)
    this.serviceRecordsPageHandlerWeak = serviceRecordsPageHandler.weakref()
  }

  function updateUnlockFav(_name, containerObj) {
    showObjById("checkbox_favorites", false, containerObj)
  }

  function unlockToFavorites(_obj = null) {}

  function onLeaderboard() {
    let userId = (this.player?.uid ?? "-1").tointeger()
    if (userId >= 0)
      loadHandler(LeaderboardWindow, { userId })
  }

  function fillShowcaseMid(terseInfo, userStats) {
    let data = getShowcaseViewData(userStats, terseInfo, this.getScaleParams())
    let midNest = this.scene.findObject("showcase_mid_nest")
    this.guiScene.replaceContentFromText(midNest, data, data.len(), this)
  }

  function fillShowcaseTitle(terseInfo) {
    let nest = this.scene.findObject("showcase_title_nest")
    let data = getShowcaseTitleViewData(terseInfo, this.getScaleParams())
    this.guiScene.replaceContentFromText(nest, data, data.len(), this)
  }

  function fillShowcase(terseInfo, userStats) {
    this.fillShowcaseTitle(terseInfo)
    this.fillShowcaseMid(terseInfo, userStats)
  }

  function updateUserCardTerseInfo(responce, stats = null) {
    stats = stats ?? this.getPageProfileStats()
    let infos = responce?.usersInfo[stats?.uid ?? ""]
    if (infos == null)
      return

    this.terseInfo = mkUserCardTerseInfo(infos, stats)
    this.fillShowcase(this.terseInfo, stats)

    this.currentHeaderBackgroundId = this.terseInfo.background != "" ? this.terseInfo.background : "profile_header_default"
    this.currentAvatarFrameId = this.terseInfo.frame != "" ? this.terseInfo.frame : ""
    this.currentAvatarId = this.terseInfo.pilotIcon != "" ? this.terseInfo.pilotIcon : "cardicon_default"
    this.setCurrentHeaderBackground()
    this.setCurrentAvatarFrame()
    this.setCurrentAvatar()
  }

  function updateShowcase() {
    let userStats = this.getPageProfileStats()
    if (userStats == null)
      return

    if (this.terseInfo != null) {
      this.fillShowcase(this.terseInfo, userStats)
      return
    }

    let userInfo = getUserInfo(userStats.uid)
    if (userInfo == null)
      return

    this.updateUserCardTerseInfo({usersInfo = { [userStats.uid] = userInfo }}, userStats)
  }

  onEventUserInfoManagerDataUpdated = @(param) this.updateUserCardTerseInfo(param)

  function getPageProfileStats() {
    return this.player
  }

  function changeHeaderBackgroundImage(image) {
    let newImage = $"!ui/images/profile_headers/{image}"
    let profileHeaderBackground = this.scene.findObject("profileHeaderBackground")
    if (profileHeaderBackground["background-image"] == newImage)
      return

    if (profileHeaderBackground["background-image"] == "") {
      profileHeaderBackground["background-image"] = newImage
      return
    }

    profileHeaderBackground["headerAnim"] = "hide"

    let cb = Callback(function() {
      profileHeaderBackground["background-image"] = newImage
      profileHeaderBackground["headerAnim"] = "show"
    }, this)

    setTimeout(0.25, @() cb())
  }

  function changeFrameImage(image) {
    let { frameImagePath, framesCount } = getProfileAvatarFrameCfg(image ?? "")
    let hasAvatarFrame = frameImagePath != null
    let avatarFrameObj = showObjById("avatarFrame", hasAvatarFrame, this.scene)
    if (!hasAvatarFrame || avatarFrameObj == null)
      return

    avatarFrameObj["background-frames"] = framesCount
    avatarFrameObj["background-image"] = frameImagePath
  }

  function changeAvatarImage(image) {
    let avatarImage = this.scene.findObject("profile-icon")
    if (!avatarImage?.isValid() || image == null)
      return
    avatarImage.setValue(image)
  }

  setCurrentHeaderBackground = @() this.changeHeaderBackgroundImage(this.currentHeaderBackgroundId)

  setCurrentAvatarFrame = @() this.changeFrameImage(this.currentAvatarFrameId)

  setCurrentAvatar = @() this.changeAvatarImage(this.currentAvatarId)

  function onUnitImageClick(_obj) {}

  function onDeleteUnitClick(_obj) {}

  function onSelectFavUnitDiff(_obj) {}

  function onShowcaseCustomFunc(_obj) {}

  function onDestroy() {
    defer(@() get_cur_gui_scene().discardUnusedPicture())
  }
}
register_gui_handler("UserCardHandler", class (UserCardHandler) { multipleInstances = true })

return freeze({ UserCardHandler })
