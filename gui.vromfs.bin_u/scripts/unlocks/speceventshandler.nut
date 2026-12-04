from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/mainmenu/mainMenuHandler.nut" import MainMenu
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/breadcrumb.nut" import setBreadcrumbGoBackParams, getBackSceneName
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById, getAllUnlocksWithBlkOrder
from "%scripts/time.nut" import getTimestampFromStringUtc, buildDateStr
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/unlocks/unlocksAction.nut" import openUnlockManually, buyUnlock
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/items/trophyRewardList.nut" import openUnlockPrizesList
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID
from "%scripts/unlocks/favoriteUnlocks.nut" import toggleUnlockFav, isUnlockFav
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/unlocks/unlocksState.nut" import buildConditionsConfig, getUnlockMainCondDescByCfg, getUnlockNameText, getUnlockCondsDescByCfg, getUnlockMultDescByCfg
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockTitle, getUnlockImageConfig, getProgressBarViewData,
  canPreviewUnlockPrize, doPreviewUnlockPrize
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%appGlobals/config/specEventsCfg.nut" import eventsCfg, eventsFilters
from "%scripts/unlocks/specEventsState.nut" import getEventsCfgChapters, getSpecEventKeyByUnlockId
from "%appGlobals/unlocks/specEventsState.nut" import setSpecEventsField, resetSpecEventsScreen
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "%scripts/unlocks/personalUnlocks.nut" import getSpecEventCanClaimRewardManualUnlocks
from "dagor.time" import get_local_unixtime
from "dagor.workcycle" import deferOnce
from "%scripts/unlocks/unlocksModule.nut" import getUnlockCost, findUnusableUnitForManualUnlock, canClaimUnlockReward,
  isUnlockComplete, isUnlockOpened, getUnlockCompletedVal, isUnlockVisibleByTime
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let getUnclaimedRewardsEventKeys = @()
  getSpecEventCanClaimRewardManualUnlocks().map(@(u) getSpecEventKeyByUnlockId(u.id))

function getEventActive(data) {
  let { beginTs, endTs } = data
  let currTs = get_local_unixtime()
  return beginTs < currTs && endTs > currTs
}

function getEventStatusText(data) {
  let { beginTs, endTs } = data
  let currTs = get_local_unixtime()
  if (currTs > endTs)
    return loc("mainmenu/dataFinishedTimeShort", { time = buildDateStr(endTs) })

  if (currTs < beginTs)
    return loc("mainmenu/dataStartTimeShort", { time = buildDateStr(beginTs) })

  return loc("mainmenu/dataRemaningTimeShort", { time = buildDateStr(endTs) })
}

function getOrderStatusText(data, isCompleted) {
  if (isCompleted)
    return loc("mainmenu/taskCompleted")

  let { beginTs, endTs } = data
  let currTs = get_local_unixtime()
  if (currTs > endTs)
    return loc("mainmenu/taskOverdueTime", { time = buildDateStr(endTs) })

  if (currTs < beginTs)
    return loc("mainmenu/taskStartTime", { time = buildDateStr(beginTs) })

  return loc("mainmenu/taskRemaningTime", { time = buildDateStr(endTs) })
}

function getUnlockIcon(cfg) {
  let { style, image, ratio, params, effect } = getUnlockImageConfig(cfg)
  return { effect, markup = cfg?.iconData ?? LayersIcon.getIconData(style, image, ratio, null, params) }
}

function getRewardTooltipId(unlockCfg) {
  let userLogId = unlockCfg?.userLogId ?? ""
  let itemId = unlockCfg?.trophyId ?? (findItemById(userLogId) != null ? userLogId : null)
  return itemId != null ? getTooltipType("ITEM").getTooltipId(itemId)
    : getTooltipType("UNLOCK").getTooltipId(unlockCfg.id)
}


function getPurchaseCost(cfg) {
  let { id } = cfg
  let cost = getUnlockCost(id)
  let canBuy = (cost.gold == 0 || hasFeature("SpendGold")) && (cfg?.stages ?? []).len() <= 1 && !isUnlockOpened(id)
    && !(cfg.manualOpen && canClaimUnlockReward(id)) && !cost.isZero() && isUnlockVisibleByTime(id, false)
  return canBuy ? cost : null
}

function getOrderView(order, currTs) {
  let { unlockCfg, beginTs, endTs } = order
  let unlockId = unlockCfg.id
  let isActive = (beginTs == -1 || beginTs <= currTs) && (endTs == -1 || endTs > currTs)
  let isCompleted = isUnlockComplete(unlockCfg) || isUnlockOpened(unlockId)
  let progress = unlockCfg.getProgressBarData()
  let markersView = progress.show && !isCompleted ? getProgressBarViewData(unlockCfg) : null
  let cost = getPurchaseCost(unlockCfg)
  let isFav = isUnlockFav(unlockId)
  return {
    unlockId
    icon = getUnlockIcon(unlockCfg)
    title = getUnlockTitle(unlockCfg)
    statusText = getOrderStatusText(order, isCompleted)
    mainCondText = getUnlockMainCondDescByCfg(unlockCfg)
    tooltip = "{0}\n{1}".subst(getUnlockCondsDescByCfg(unlockCfg, ["timeRange"]), getUnlockMultDescByCfg(unlockCfg))
    progress = !progress.show ? null : isCompleted ? 1000 : progress.value
    markers = markersView?.markers ?? []
    markersTooltip = markersView?.tooltip ?? ""
    canFav = isActive && !isCompleted
    isFav
    favHint = locByVendor(isFav ? "mainmenu/UnlockAchievementsRemoveFromFavorite/hint"
      : "mainmenu/UnlockAchievementsToFavorite/hint")
    costText = cost == null ? null
      : "".concat(loc("mainmenu/btnBuyInstantly"), " (", cost.getTextAccordingToBalance(), ")")
  }
}

let SpecEvents = class (BaseGuiHandlerWT) {
  wndType         = handlerType.BASE
  sceneBlkName    = "%gui/unlocks/specEventsDargShell.blk"

  chaptersCache = null
  eventsCache = null
  eventsCacheFiltered = null
  selectedEventKey = null
  selectedFilters = null
  scrollSeq = 0

  
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "specEvents" }]

  function initScreen() {
    resetSpecEventsScreen()
    this.prepareEventsUnlocks()
    
    
    let isFakeSelectedEvent = this.selectedEventKey != null
      && ((this.selectedEventKey not in this.eventsCache)
        || (this.eventsCache[this.selectedEventKey]?.isFake ?? false))
    if (isFakeSelectedEvent)
      this.selectedEventKey = null
    this.applyEventsFilter()
    this.updateNavBar()
    this.updateEventsScreen()
  }

  function prepareEventsUnlocks() {
    if (this.eventsCache != null)
      return

    let { eventKeyByChapter, eventKeyByGroup } = getEventsCfgChapters()
    this.chaptersCache = eventKeyByChapter.map(@(_) [])
    this.eventsCache = {}

    foreach (unlockBlk in getAllUnlocksWithBlkOrder()) {
      let { chapter = "", group = ""} = unlockBlk
      let eventId = $"{chapter}/{group}"
      if (chapter in this.chaptersCache && group == "")
        this.chaptersCache[chapter].append(unlockBlk)
      else if (eventId in eventKeyByGroup) {
        let eventKey = eventKeyByGroup[eventId]
        if (eventKey not in this.eventsCache)
          this.eventsCache[eventKey] <- {
            eventKey
            beginTs = -1
            endTs = -1
            orders = []
          }

        let { id, locId = null, mode = null } = unlockBlk
        let { beginDate = null, endDate = null } = mode == null ? null
          : mode.getAllByName("condition").findvalue(@(v) v?.type == "timeRange")
              ?? mode.getAllByName("hostCondition").findvalue(@(v) v?.type == "timeRange")

        let beginTs = beginDate == null ? -1 : getTimestampFromStringUtc(beginDate)
        let endTs = endDate == null ? -1 : getTimestampFromStringUtc(endDate)

        if (this.eventsCache[eventKey].beginTs == -1 || this.eventsCache[eventKey].beginTs > beginTs)
          this.eventsCache[eventKey].beginTs = beginTs
        if (this.eventsCache[eventKey].endTs == -1 || this.eventsCache[eventKey].endTs < endTs)
          this.eventsCache[eventKey].endTs = endTs

        let unlockCfg = buildConditionsConfig(unlockBlk)
        this.eventsCache[eventKey].orders.append({
          id, locId, beginTs, endTs, unlockCfg
        })
      }
    }

    foreach (eventKey, eventCfg in eventsCfg)
      if (eventKey not in this.eventsCache) {
        let { beginTs = 0, endTs = 0 } = eventCfg
        this.eventsCache[eventKey] <- {
          eventKey
          beginTs
          endTs = max(beginTs, endTs)
          orders = []
          isFake = true
        }
      }
  }

  function applyEventsFilter() {
    let filters = this.selectedFilters ?? {}
    this.eventsCacheFiltered = this.eventsCache
      .filter(function(_event, id) {
        let { unitType = null } = eventsCfg[id]
        return unitType == null
          || filters.len() == 0
          || (filters?[$"unitType_{unitType}"] ?? false)
      })
  }

  function updateNavBar() {
    setBreadcrumbGoBackParams(this)
    setSpecEventsField("backSceneName", this.selectedEventKey == null ? getBackSceneName() : loc("mainmenu/btnBack"))
  }

  function updateEventsScreen(fromGoBack = false) {
    if (this.selectedEventKey == null) {
      setSpecEventsField("filterView", this.getFilterView())
      this.updateEventsList(!fromGoBack)
    }
    else
      this.updateOrdersList()
  }

  function updateEventsList(autoScrollToEvent = true) {
    let currTs = get_local_unixtime()
    let eventsList = this.eventsCacheFiltered.values().sortby("endTs")

    let rewardsList = this.chaptersCache
    let unclaimedRewardsEventKeys = getUnclaimedRewardsEventKeys()
    setSpecEventsField("events", eventsList.map(function(event) {
      let { eventKey, beginTs } = event
      let chapter = eventKey.split("/")?[0]
      let rewards = rewardsList?[chapter] ?? []
      return {
        eventKey
        total = rewards.len()
        completed = rewards.filter(@(unlockBlk) isUnlockComplete(buildConditionsConfig(unlockBlk))).len()
        isActive = getEventActive(event)
        bgImage = eventsCfg?[eventKey].bgImage
        nameText = loc(eventsCfg?[eventKey].eventLocId ?? "")
        statusText = getEventStatusText(event)
        isLocked = currTs < beginTs
        hasUnclaimedRewards = unclaimedRewardsEventKeys.contains(eventKey)
      }
    }))
    
    if (autoScrollToEvent)
      setSpecEventsField("scrollTo", { seq = ++this.scrollSeq, idx = eventsList.findindex(@(v)
        (v.beginTs == -1 || v.beginTs <= currTs) && (v.endTs == -1 || v.endTs > currTs)) ?? eventsList.len() - 1 })
    setSpecEventsField("orders", null)
  }

  function applyFilter(objId, value) {
    if (this.selectedFilters == null)
      this.selectedFilters = {}

    if (objId == RESET_ID)
      this.selectedFilters = {}
    else if (objId == SELECT_ALL_ID) {
      foreach (filterData in eventsFilters)
        this.selectedFilters[filterData.id] <- true
    }
    else if (value)
      this.selectedFilters[objId] <- value
    else
      this.selectedFilters.$rawdelete(objId)

    this.applyEventsFilter()
    this.updateEventsScreen()
  }

  function getFilterView() {
    let { selectedFilters } = this
    return [{ typeName = "unitType", checkbox = eventsFilters.map(@(filterData) {
      text = loc(filterData.locId)
      id = filterData.id
      value = selectedFilters?[filterData.id] ?? false
    }) }]
  }

  function updateOrdersList() {
    let currTs = get_local_unixtime()
    let rewardsList = this.chaptersCache?[this.selectedEventKey.split("/")?[0]] ?? []
    local bigRewardIdx = rewardsList.findindex(@(r) r?.isMainReward ?? false)
      ?? rewardsList.findindex(@(r, i) i == rewardsList.len() - 1
        || (findItemById(r?.userLogId ?? "")?.getContent() ?? []).findindex(@(c) (c?.unit ?? "") != "") != null)

    setSpecEventsField("rewards", rewardsList.map(function(unlockBlk, i) {
      let unlockCfg = buildConditionsConfig(unlockBlk)
      let hasCompleted = isUnlockComplete(unlockCfg)
      let { num = "" } = unlockBlk?.mode
      return {
        unlockId = unlockCfg.id
        icon = getUnlockIcon(unlockCfg)
        isBig = i == bigRewardIdx
        hasCompleted
        hasFinished = hasCompleted && !canClaimUnlockReward(unlockCfg.id)
        canManualOpen = unlockCfg.manualOpen && canClaimUnlockReward(unlockCfg.id)
        num = num.tostring()
        marksTooltip = loc("mainmenu/taskMarksReceived", { completed = getUnlockCompletedVal(unlockCfg), total = num })
        canPreview = canPreviewUnlockPrize(unlockCfg)
        trophyId = unlockCfg?.trophyId
        tooltipId = getRewardTooltipId(unlockCfg)
      }
    }))
    setSpecEventsField("orders", (this.eventsCacheFiltered?[this.selectedEventKey].orders ?? [])
      .map(@(order) getOrderView(order, currTs)))
  }

  function onEventClick(eventKey) {
    if ((this.eventsCache?[eventKey] ?? { isFake = true })?.isFake ?? false)
      return

    this.selectedEventKey = eventKey
    this.updateNavBar()
    this.updateEventsScreen()
  }

  function onBuyUnlock(unlockId) {
    let cost = getUnlockCost(unlockId)
    let text = warningIfGold(loc("onlineShop/needMoneyQuestion", {
      purchase = colorize("unlockHeaderColor", getUnlockNameText(-1, unlockId))
      cost = cost.getTextAccordingToBalance()
    }), cost)

    let onSuccessCb = Callback(@() this.updateOrdersList(), this)
    let callbackYes = @() buyUnlock(unlockId, function() {
      broadcastEvent("UpdateGamercard")
      onSuccessCb()
    })
    purchaseConfirmation({ id = "question_buy_unlock", text, callbackYes }, cost)
  }

  function onToggleFavorite(unlockId) {
    toggleUnlockFav(unlockId)
    this.updateOrdersList()
  }

  function onManualOpenUnlock(unlockId) {
    let unit = findUnusableUnitForManualUnlock(unlockId)
    if (unit) {
      this.msgBox("cantClaimReward", loc("msgbox/cantClaimManualUnlockPrize",
        { unitname = getUnitName(unit) }), [["ok"]], "ok")
      return
    }

    let onSuccessCb = Callback(@() this.updateOrdersList(), this)
    openUnlockManually(unlockId, function() {
      broadcastEvent("UpdateGamercard")
      onSuccessCb()
    })
  }

  function onPrizePreview(unlockId) {
    let unlockCfg = buildConditionsConfig(getUnlockById(unlockId))
    deferOnce(@() doPreviewUnlockPrize(unlockCfg))
  }

  function goBack() {
    if (this.scene?.isValid())
      hideDargTooltip(this)
    if (this.selectedEventKey == null)
      BaseGuiHandlerWT.goBack.call(this)
    else {
      this.selectedEventKey = null
      this.updateNavBar()
      this.updateEventsScreen(true)
    }
  }

  function getHandlerRestoreData() {
    return {
      openData = {
        selectedEventKey = this.selectedEventKey
      }
    }
  }

  function onEventBeforeStartShowroom(_p) {
    handlersManager.requestHandlerRestore(this, MainMenu)
  }

  function onEventUnlocksCacheInvalidate(_p) {
    if (isProfileReceived.get()) {
      this.eventsCache = null
      this.initScreen()
    }
  }

  function onEventRegionalUnlocksChanged(_p) {
    this.eventsCache = null
    this.initScreen()
  }

  function onEventUnlockMarkersCacheInvalidate(_p) {
    if (isProfileReceived.get()) {
      this.eventsCache = null
      this.initScreen()
    }
  }

  function onEventInventoryUpdate(_p) {
    if (this.selectedEventKey != null)
      this.updateOrdersList()
  }
}

register_gui_handler("SpecEvents", SpecEvents)

subscribeScreenActions("specEvents.action", SpecEvents, {
  event = @(h, p) h.onEventClick(p.eventKey)
  filter = @(h, p) h.applyFilter(p.id, p.value)
  buy = @(h, p) h.onBuyUnlock(p.unlockId)
  favorite = @(h, p) h.onToggleFavorite(p.unlockId)
  manualOpen = @(h, p) h.onManualOpenUnlock(p.unlockId)
  preview = @(h, p) h.onPrizePreview(p.unlockId)
  prizes = @(_, p) openUnlockPrizesList(p.trophyId)
  back = @(h, _) h.goBack()
}.map(whenNoModals).__update({
  tooltip = @(h, p) p?.tooltipId == null ? hideDargTooltip(h) : showDargTooltip(h, p.tooltipId, p.rect)
}))

function openSpecEventsWnd(eventKey = null) {
  handlersManager.releaseMainMenuUnlessResearchOpen()
  handlersManager.loadHandler(SpecEvents, { selectedEventKey = eventKey })
}

return freeze({
  openSpecEventsWnd
})
