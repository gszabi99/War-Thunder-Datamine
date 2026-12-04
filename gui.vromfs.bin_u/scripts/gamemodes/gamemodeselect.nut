from "dagor.workcycle" import defer, setInterval, clearTimer
from "eventbus" import eventbus_send
import "%scripts/missions/mapPreferencesModal.nut" as mapPreferencesModal
import "%scripts/missions/mapPreferencesParams.nut" as mapPreferencesParams
import "%scripts/clusterSelect.nut" as clustersModule
import "%scripts/social/crossplay.nut" as crossplayModule
import "%scripts/onlineInfo/clustersMenuWnd.nut" as openClustersMenuWnd
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/events/eventsManager.nut" import events
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/user/xboxFeatures.nut" import checkAndShowMultiplayerPrivilegeWarning, checkAndShowCrossplayWarning, isMultiplayerPrivilegeAvailable
from "%scripts/user/balanceFeatures.nut" import isShowGoldBalanceWarning
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/events/eventInfo.nut" import getEventPVETrophyName, isEventPlatformOnlyAllowed
from "%scripts/squads/squadUtils.nut" import checkSquadUnreadyAndDo, checkCanChangeGameModeAndDo
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/myStats.nut" import isMeNewbie
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/events/eventsHandler.nut" import guiStartModalEvents
from "%scripts/mainmenu/guiStartMainmenu.nut" import guiStartMainmenuWithoutChecks
from "%scripts/mainmenu/backToMainScene.nut" import backToMainMenuWithoutChecks
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeId, setCurrentGameModeById, getCurrentGameMode, getGameModeById, getGameModesPartitions, getFeaturedGameModes, getDebugGameModes
  , getPveBattlesGameModes, getClanBattlesGameModes, markShowingGameModeAsSeen, isGameModeSeen, getFeaturedModesConfig, getRequiredUnitTypes, getGameModeItemId
  , getGameModeEvent
from "%scripts/gameModes/gameModeManagerView.nut" import getGameModeStartFunction, getGameModeCrossplayTooltip, getGameModeUnlockTooltipText, getGameModeDescrAndUnlockTooltipText, getGameModeUnlockFullText
from "%scripts/slotbar/crewsList.nut" import getCrewsList
from "%scripts/clientState/contentPacks.nut" import checkPackageAndAskDownload
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/dargScreenBridge.nut" import locText, subscribeScreenActions, whenNoModals
from "%appGlobals/gameModes/gameModeSelectState.nut" import gameModeSelectScreen, setGameModeSelectField,
  setGameModeSelectItem, resetGameModeSelectScreen, moveGameModeSelectPointer
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%globalScripts/difficultyConsts.nut" import *
from "%scripts/dagui_natives.nut" import can_receive_pve_trophy, is_mouse_last_time_used

let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const FULL_WIDTH = "fullWidth"
const HALF_WIDTH = "halfWidth"
const THIRD_WIDTH = "thirdWidth"

let toText = @(v) type(v) == "function" ? (v() ?? "") : (v ?? "")

const SHELL_FIELDS = ["gameMode", "modeId", "hasContent", "hasNewIcon", "crossplayTooltip", "textDescription",
  "isCrossPlayRequired"]


function mkScreenView(gmView) {
  if (!gmView?.hasContent)
    return gmView
  let v = gmView.map(@(f, k) type(f) != "function" || k == "textDescription" ? f : f())
  let crossplayTooltip = v.crossplayTooltip ?? ""
  return v.filter(@(_, k) !SHELL_FIELDS.contains(k)).__update({
    kind = "mode"
    text = crossplayModule.getTextWithCrossplayIcon(v.isCrossPlayRequired, v.text ?? "")
    tooltip = crossplayTooltip != "" ? $"{crossplayTooltip}\n{v.tooltip}" : v.tooltip
  })
}

let GameModeSelect = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"
  shouldBlurSceneBgFn = needUseHangarDof
  needAnimatedSwitchScene = false

  gameModesWithTimer = {}

  prevSelectedId = null
  filledGameModes = []

  categories = [
    {
      id = "general_game_modes"
      separator = false
      modesGenFunc = "createGameModesView"
      textWhenEmpty = "#mainmenu/gamemodesNotLoaded/desc"
    }
    {
      id = "featured_game_modes"
      separator = true
      modesGenFunc = "createFeaturedModesView"
    }
    {
      id = "debug_game_modes"
      separator = false
      modesGenFunc = "createDebugGameModesView"
    }
  ]

  static basePanelConfig = [
    ES_UNIT_TYPE_AIRCRAFT,
    ES_UNIT_TYPE_TANK,
    ES_UNIT_TYPE_SHIP
  ]

  static function open() {
    handlersManager.releaseMainMenuUnlessResearchOpen()
    loadHandler(get_gui_handler("GameModeSelect"))
  }

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "gameModeSelect" }]

  function initScreen() {
    resetGameModeSelectScreen()
    this.backSceneParams = backToMainMenuWithoutChecks()
    this.updateContent()
    setInterval(1, this.onTimerUpdate.bindenv(this), this)
  }

  onDestroy = @() clearTimer(this)

  function fillModesList() {
    this.filledGameModes.clear()

    foreach (cat in this.categories) {
      let modes = this[cat.modesGenFunc]()
      if (modes.len() == 0) {
        if ("textWhenEmpty" in cat)
          this.filledGameModes.append({ kind = "empty", text = locText(cat.textWhenEmpty) })
        continue
      }

      if (cat?.separator)
        this.filledGameModes.append({ kind = "separator" })
      this.filledGameModes.extend(modes)
    }

    foreach (gmView in this.filledGameModes)
      if (gmView?.hasContent) {
        setGameModeSelectItem(gmView.id, "isNew", gmView.hasNewIcon)
        setGameModeSelectItem(gmView.id, "description", toText(gmView.textDescription))
      }
    setGameModeSelectField("modes", this.filledGameModes.map(mkScreenView))
  }

  function updateContent() {
    this.gameModesWithTimer.clear()
    this.fillModesList()
    this.updateClusters()
    this.updateButtons()
    this.updateEventDescriptionConsoleButton(getCurrentGameMode())
    this.updateSelection()
  }

  function updateSelection() {
    let curGM = getCurrentGameMode()
    if (curGM == null)
      return

    let index = !!this.prevSelectedId ? this.prevSelectedId
      : this.filledGameModes.findindex(@(gm) gm?.hasContent && gm.modeId == curGM.id) ?? -1
    this.onGameModeFocus(index)
    if (!is_mouse_last_time_used())
      moveGameModeSelectPointer()
  }

  function createFeaturedModesView() {
    let view = []
    view.extend(this.getViewArray(getPveBattlesGameModes()))
    view.extend(this.getViewArray(getFeaturedGameModes()))
    view.extend(this.createFeaturedLinksView())
    view.extend(this.getViewArray(getClanBattlesGameModes()))
    return view
  }

  function getViewArray(gameModesArray) {
    let view = []
    foreach (gameMode in gameModesArray)
      view.append(this.createGameModeView(gameMode))

    this.sortByWidthAndUnitType(view)

    
    let numNonWideGameModes = gameModesArray.filter(@(gameMode) !gameMode.displayWide).len()
    if ((numNonWideGameModes & 1) == 1)
      view.append(this.createGameModeView(null))
    return view
  }

  function sortByWidthAndUnitType(gameModeViews) {
    gameModeViews.sort(function(a, b) {
      let isAWide = a.widthType == FULL_WIDTH
      let isBWide = b.widthType == FULL_WIDTH
      if (isAWide != isBWide)
        return isBWide <=> isAWide
      foreach (unitType in unitTypes.types) {
        let isAContainsType = a.gameMode.unitTypes.indexof(unitType.esUnitType) != null
        let isBContainsType = b.gameMode.unitTypes.indexof(unitType.esUnitType) != null
        if (!isAContainsType && !isBContainsType)
          continue
        if (isAContainsType != isBContainsType)
          return isBContainsType <=> isAContainsType
        return b.gameMode.unitTypes.len() <=> a.gameMode.unitTypes.len()
      }
      return 0
    })
  }

  function createDebugGameModesView() {
    let view = []
    let debugGameModes = getDebugGameModes()
    foreach (gameMode in debugGameModes)
      view.append(this.createGameModeView(gameMode))
    return view
  }

  function createFeaturedLinksView() {
    let res = []
    let visibleModes = getFeaturedModesConfig().filter(@(mode) mode.isVisible())
    let lastIdx = visibleModes.len() - 1
    let isLastWide = (visibleModes.len() & 1) == 1
    foreach (idx, mode in visibleModes) {
      let isWide = isLastWide && idx == lastIdx
      let id = getGameModeItemId(mode.modeId)
      res.append({
        id = id
        modeId = mode.modeId
        hasContent = true
        text  = mode.getText
        textDescription = mode.textDescription
        widthType = isWide ? FULL_WIDTH : HALF_WIDTH
        image = mode.image(isWide)
        gameMode = mode
        checkBox = false
        linkIcon = true
        hasNewIcon = mode.hasNewIconWidget && !isGameModeSeen(id)
        inactiveColor = mode?.inactiveColor ?? @() false
        crossPlayRestricted = mode?.crossPlayRestricted ?? @() false
        crossplayTooltip = getGameModeCrossplayTooltip(mode.modeId)
        isCrossPlayRequired = mode?.isCrossPlayRequired ?? @() false
        tooltip = mode?.inactiveColor() ? getGameModeUnlockTooltipText(mode) : ""
      })
      if (type(mode.textDescription) == "function")
        this.gameModesWithTimer[id] <- mode.textDescription
    }
    return res
  }

  function createGameModesView() {
    let gameModesView = []
    let partitions = getGameModesPartitions()
    foreach (partition in partitions) {
      let partitionView = this.createGameModesPartitionView(partition)
      if (partitionView)
        gameModesView.extend(partitionView)
    }
    return gameModesView
  }

  function createGameModeView(gameMode, isNarrow = false) {
    let widthType = gameMode?.displayWide ? FULL_WIDTH
      : isNarrow ? THIRD_WIDTH
      : HALF_WIDTH

    if (gameMode == null)
      return { kind = "dummy", widthType }

    let isLink = gameMode.displayType.showInEventsWindow
    let event = getGameModeEvent(gameMode)
    let trophyName = getEventPVETrophyName(event)
    let id = getGameModeItemId(gameMode.id)
    let crossPlayRestricted = isMultiplayerPrivilegeAvailable.get() && !this.isCrossPlayEventAvailable(event)
    let inactiveColor = !isMultiplayerPrivilegeAvailable.get() || crossPlayRestricted

    let settingsButtons = []
    if (this.isShowMapPreferences(event))
      settingsButtons.append({
        settingsButtonClick = "onMapPreferences"
        settingsButtonTooltip = mapPreferencesParams.getPrefTitle(event)
        settingsButtonImg = "#ui/gameuiskin#btn_like_dislike.svg"
      })
    if (!isLink && events.isEventNeedInfoButton(event))
      settingsButtons.append({
        settingsButtonClick = "onEventDescription"
        settingsButtonTooltip = loc("mainmenu/titleEventDescription")
        settingsButtonImg = "#ui/gameuiskin#country_0.svg"
      })

    return {
      id = id
      modeId = gameMode.id
      hasContent = true
      text = gameMode.getText
      textDescription = gameMode?.textDescription
      tooltip = getGameModeDescrAndUnlockTooltipText(gameMode) ?? ""
      countries = this.createGameModeCountriesView(gameMode)
      isCurrentGameMode = gameMode.id == getCurrentGameModeId()
      widthType
      image = gameMode.image
      videoPreview = gameMode.videoPreview
      checkBox = !isLink
      linkIcon = isLink
      hasNewIcon = !isGameModeSeen(id)
      
      gameMode = gameMode
      inactiveColor = (gameMode?.inactiveColor ?? @() false)() || inactiveColor
      crossPlayRestricted = crossPlayRestricted
      crossplayTooltip = getGameModeCrossplayTooltip(gameMode?.modeId ?? gameMode?.id) ?? this.getRestrictionTooltipText(event)
      isCrossPlayRequired = crossplayModule.needShowCrossPlayInfo() && !isEventPlatformOnlyAllowed(event)
      trophy = this.getTrophyView(trophyName)
      settingsButtons
    }
  }

  function getRestrictionTooltipText(event) {
    if (!isMultiplayerPrivilegeAvailable.get())
      return loc("xbox/noMultiplayer")

    if (!crossplayModule.needShowCrossPlayInfo()) 
      return null

    
    
    if (crossplayModule.isCrossPlayEnabled())
      return locByVendor("xbox/crossPlayEnabled")

    
    if (isEventPlatformOnlyAllowed(event))
      return null

    
    return locByVendor("xbox/crossPlayRequired")
  }

  function isCrossPlayEventAvailable(event) {
    return crossplayModule.isCrossPlayEnabled()
           || isEventPlatformOnlyAllowed(event)
  }

  function getTrophyView(trophyName) {
    if (u.isEmpty(trophyName))
      return null

    let trophyItem = findItemById(trophyName)
    if (!trophyItem)
      return null

    return {
      icon = trophyItem.getSmallIconName()
      tooltipId = getTooltipType("ITEM").getTooltipId(trophyItem.id,
        { isDisguised = trophyItem.isDisguised, withPrizes = true, noDaguiFallback = true })
      isReceived = !can_receive_pve_trophy(-1, trophyName)
    }
  }

  function createGameModeCountriesView(gameMode) {
    let res = []
    local countries = gameMode.countries
    if (!countries.len() || countries.len() >= getCrewsList().len())
      return res

    local needShowLocked = false
    if (countries.len() >= 0.7 * getCrewsList().len()) {
      let lockedCountries = []
      foreach (countryData in getCrewsList()) {
        let country = countryData.country
        if (!isInArray(country, countries))
          lockedCountries.append(country)
      }

      needShowLocked = true
      countries = lockedCountries
    }

    foreach (country in countries)
      res.append({ img = getCountryIcon(country), needShowLocked })
    return res
  }

  function createGameModesPartitionView(partition) {
    if (partition.gameModes.len() == 0)
      return null

    let gameModes = partition.gameModes
    let needEmptyGameModeBlocks = !!u.search(gameModes, @(gm) !gm.displayWide)
    let view = []
    foreach (_idx, esUnitType in this.basePanelConfig) {
      let gameMode = this.chooseGameModeEsUnitType(gameModes, esUnitType, this.basePanelConfig)
      if (gameMode)
        view.append(this.createGameModeView(gameMode, true))
      else if (needEmptyGameModeBlocks)
        view.append(this.createGameModeView(null, true))
    }

    return view
  }

  



  function chooseGameModeEsUnitType(gameModes, esUnitType, esUnitTypesFilter) {
    return this.getGameModeByCondition(gameModes,
      @(gameMode) u.max(getRequiredUnitTypes(gameMode).filter(
        @(esUType) isInArray(esUType, esUnitTypesFilter))) == esUnitType)
  }

  function getGameModeByCondition(gameModes, conditionFunc) {
    return u.search(gameModes, conditionFunc)
  }

  function onGameModeSelect(gameModeView) {
    if (!gameModeView?.hasContent)
      return
    this.markGameModeSeen(gameModeView.id)
    this.trySelectGameMode(gameModeView)
  }

  function performGameModeSelect(gameMode) {
    if (!isMultiplayerPrivilegeAvailable.get()) {
      checkAndShowMultiplayerPrivilegeWarning()
      return
    }

    if (isShowGoldBalanceWarning())
      return

    if (gameMode?.diffCode == DIFFICULTY_HARDCORE &&
        !checkPackageAndAskDownload(["pkg_main"]))
      return

    let event = getGameModeEvent(gameMode)
    if (event && !this.isCrossPlayEventAvailable(event)) {
      checkAndShowCrossplayWarning(@() showInfoMsgBox(locByVendor("xbox/actionNotAvailableCrossNetworkPlay")))
      return
    }

    defer(function() {
      if (!this?.isValid())
        return
      guiStartMainmenuWithoutChecks()

      let startFunction = getGameModeStartFunction(gameMode?.id ?? gameMode?.modeId)
      if (startFunction != null)
        startFunction(gameMode)
      else if (gameMode?.displayType.showInEventsWindow)
        guiStartModalEvents({ event = event?.name })
      else
        setCurrentGameModeById(gameMode.modeId, true)
    }.bindenv(this))
  }

  function markGameModeSeen(id) {
    if (id == null || isGameModeSeen(id))
      return
    markShowingGameModeAsSeen(id)
    setGameModeSelectItem(id, "isNew", false)
  }

  function onGameModeFocus(idx) {
    let gmView = this.filledGameModes?[idx]
    if (!gmView?.hasContent)
      return
    this.prevSelectedId = idx
    setGameModeSelectField("selectedIdx", idx)
    this.markGameModeSeen(gmView.id)
    this.updateEventDescriptionConsoleButton(gmView.gameMode)
  }

  function backPointerToPrevHoveredItem() {
    if (!is_mouse_last_time_used())
      moveGameModeSelectPointer()
  }

  function onOpenClusterSelect(rect) {
    let { l, t, r, b } = rect
    openClustersMenuWnd({ pos = [l, t], size = [r - l, b - t] },
      { callbackOnClose = Callback(@() this.backPointerToPrevHoveredItem(), this) })
  }

  function onEventClusterChange(_params) {
    this.updateClusters()
  }

  function updateClusters() {
    let view = clustersModule.getClusterButtonView()
    foreach (field, value in { shown = view != null, value = view?.text, hasWarning = view?.hasWarning, tooltip = view?.tooltip })
      setGameModeSelectItem("cluster_select_button", field, value)
  }

  function trySelectGameMode(gameModeView) {
    if (gameModeView?.gameMode.inactiveColor()) {
      showInfoMsgBox(getGameModeUnlockFullText(gameModeView.gameMode))
      return
    }
    checkCanChangeGameModeAndDo(@() this.performGameModeSelect(gameModeView.gameMode))
  }

  function openEventDescription(gameMode) {
    let event = getGameModeEvent(gameMode)
    if (event != null)
      events.openEventInfo(event)
  }

  function updateEventDescriptionConsoleButton(gameMode) {
    setGameModeSelectItem("event_description_console_button", "shown", gameMode != null
      && gameMode?.forClan
      && showConsoleButtons.get()
      && isMultiplayerPrivilegeAvailable.get())

    let curEvent = gameMode?.getEvent()
    let isMapPreferencesShown = this.isShowMapPreferences(curEvent) && showConsoleButtons.get()
    setGameModeSelectItem("map_preferences_console_button", "shown", isMapPreferencesShown)
    setGameModeSelectItem("map_preferences_console_button", "value",
      isMapPreferencesShown ? mapPreferencesParams.getPrefTitle(curEvent) : null)
  }

  function onEventCurrentGameModeIdChanged(_p) { this.updateContent() }
  function onEventGameModesUpdated(_p) { this.updateContent() }
  function onEventWWLoadOperation(_p) { this.updateContent() }
  function onEventWWStopWorldWar(_p) { this.updateContent() }
  function onEventWWGlobalStatusChanged(_p) { this.updateContent() }
  function onEventCrossPlayOptionChanged(_p) { this.updateContent() }
  function onEventXboxMultiplayerPrivilegeUpdated(_p) { this.updateContent() }

  function updateButtons() {
    setGameModeSelectItem("wiki_link", "shown", hasFeature("AllowExternalLink"))
  }

  function onWikiLink() {
    eventbus_send("open_url", {
      baseUrl = getCurCircuitOverride("wikiMatchmakerURL", loc("url/wiki_matchmaker"))
      biqQueryKey = "wiki_link"
      forceExternal = false
    })
  }

  function onTimerUpdate() {
    foreach (gameModeId, getDescription in this.gameModesWithTimer)
      setGameModeSelectItem(gameModeId, "description", getDescription() ?? "")
  }

  function isShowMapPreferences(curEvent) {
    return hasFeature("MapPreferences") && !isMeNewbie()
      && isMultiplayerPrivilegeAvailable.get()
      && mapPreferencesParams.hasPreferences(curEvent)
      && ((curEvent?.maxDislikedMissions ?? 0) > 0 || (curEvent?.maxBannedMissions ?? 0) > 0)
  }

  function onMapPreferences(modeId) {
    let curEvent = modeId != null
      ? getGameModeById(modeId)?.getEvent()
      : getCurrentGameMode()?.getEvent()

    handlersManager.setLastBaseHandlerStartParams({
      handlerName = "GameModeSelect"
      params = {
        prevSelectedId = this.prevSelectedId
      }
    })
    checkSquadUnreadyAndDo(
      Callback(@() mapPreferencesModal.open({ curEvent = curEvent }), this),
      null, this.shouldCheckCrewsReady)
  }
}
register_gui_handler("GameModeSelect", GameModeSelect)


let viewOf = @(h, id) h.filledGameModes.findvalue(@(v) v?.id == id)
let selectedView = @(h) h.filledGameModes?[gameModeSelectScreen.get().selectedIdx]

subscribeScreenActions("gameModeSelect.action", GameModeSelect, {
  select = @(h, p) h.onGameModeSelect(viewOf(h, p.id))
  focus = @(h, p) h.onGameModeFocus(p.idx)
  hover = @(h, p) h.markGameModeSeen(p.id)
  onMapPreferences = @(h, p) h.onMapPreferences(viewOf(h, p.id)?.modeId)
  onEventDescription = @(h, p) h.openEventDescription(viewOf(h, p.id)?.gameMode)
  map_preferences_console_button = @(h, _) h.onMapPreferences(selectedView(h)?.modeId)
  event_description_console_button = @(h, _) h.openEventDescription(selectedView(h)?.gameMode)
  cluster_select_button = @(h, p) h.onOpenClusterSelect(p.rect)
  wiki_link = @(h, _) h.onWikiLink()
  back_button = @(h, _) h.goBack()
}.map(whenNoModals))

return { GameModeSelect }
