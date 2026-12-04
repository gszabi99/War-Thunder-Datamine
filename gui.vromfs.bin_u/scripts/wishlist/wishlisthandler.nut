from "dagor.workcycle" import defer
import "%scripts/openCrossPromoWnd.nut" as openCrossPromoWnd
import "%scripts/unit/takeUnitInSlotbar.nut" as takeUnitInSlotbar
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/money.nut" import Cost
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/wishlist/wishlistManager.nut" import requestRemoveFromWishlist
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagForUnitTooltip
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitCountry, getUnitCost
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit
from "%scripts/unit/unitInfoTexts.nut" import getUnitTooltipImage, getUnitItemStatusText, getUnitRarity
from "%scripts/unit/unitInfoRoles.nut" import getUnitRoleIcon, getFullUnitRoleText, getUnitClassColor
from "%scripts/time.nut" import buildDateTimeStr
from "%scripts/shop/shopSearchCore.nut" import isUnitLocNameMatchSearchStr
from "%scripts/wishlist/wishlistFilter.nut" import getFiltersView, applyFilterChange, getSelectedFilters
from "%scripts/unit/unitInfoView.nut" import decodeUnitInfoParams, getUnitInfoView, getUnitInfoTimersView
from "%scripts/unit/unitBitStatus.nut" import getBitStatus
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView
from "%scripts/unit/unitSupportPlane.nut" import hasSupportPlane, getUnitSupportPlaneData
from "%scripts/unit/unitStatus.nut" import isUnitResearched, canBuyNotResearched
from "%scripts/unit/unitEvents.nut" import isUnitOnlyFromEvent
from "%scripts/wishlist/filterUtils.nut" import getUnitBuyTypes, isIntersects, isFullyIncluded, getUnitAvailabilityForBuyType
from "%scripts/customization/contentPreview.nut" import canStartPreviewScene
from "%scripts/items/itemsManagerModule.nut" import findItemById, getInventoryListByShopMask
from "%scripts/onlineShop/onlineShopModel.nut" import showUnitGoods
from "%scripts/onlineShop/onlineShopState.nut" import searchEntitlementsByUnit
from "%scripts/onlineShop/onlineBundles.nut" import getBundleId
from "%scripts/onlineShop/url.nut" import openUrl
from "%sqstd/platform.nut" import is_console, is_gdk
from "%appGlobals/clientState/platform.nut" import isXBoxPlayerName, isPS4PlayerName
from "%scripts/user/playerCountry.nut" import switchProfileCountry
from "%scripts/user/suggestionEmailRegistration.nut" import canEmailRegistration
from "%scripts/discounts/discountsState.nut" import getUnitDiscount
from "%scripts/unit/unitActions.nut" import buyUnit
from "%scripts/contacts/contacts.nut" import getContact
from "%appGlobals/wishlist/wishlistScreenState.nut" import setWishlistField, resetWishlistScreen
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/mainmenu/topMenuStates.nut" import topMenuShopActive
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%sqStdLibs/helpers/u.nut" import isEqual
from "string" import format
from "chard" import getWishList, getMaxWishListSize
from "dagor.workcycle" import setTimeout, setInterval, clearTimer
from "url" import get_url_for_purchase
from "steam" import steam_is_running
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import itemType

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let unitButtonTypes = {
  hasMarketPlaceButton = false
  hasUseCouponButton = false
  hasShopButton = false
  hasBuyButton = false
  hasGiftButton = false
  hasConditionsButton = false
  hasGoToVechicleButton = true
  unitPrice = Cost()
}

let unitCoupons = {}

function cacheUnitCoupons() {
  unitCoupons.clear()
  let items = getInventoryListByShopMask(itemType.VEHICLE)
  unitCoupons.__update(items.filter(@(it) it.metaBlk?.unit != null && it.canConsume())
    .reduce(function(res, it) {
      res[it.metaBlk.unit] <- it
      return res
    }, {})
  )
}

function getUnitButtonType(unit, friendUid) {
  let isFriendWishList = friendUid != null
  let buyTypes = getUnitBuyTypes(unit, isFriendWishList)

  if(!unit.isVisibleInShop())
    return unitButtonTypes.__merge({
      hasGoToVechicleButton = false
    })

  let hasConditionsButton = unit.isCrossPromo && !isFriendWishList
  if(hasConditionsButton)
    return unitButtonTypes.__merge({
      hasConditionsButton
    })

  if(isFriendWishList) {
    let contact = getContact(friendUid.tostring())
    let isHideGiftButton = contact == null || isXBoxPlayerName(contact.name) || isPS4PlayerName(contact.name)

    let isShopVehicle = isIntersects(buyTypes, ["shop"])
    
    

    let hasGiftButton = isShopVehicle && !isHideGiftButton && !is_console && !is_gdk

    return unitButtonTypes.__merge({
      hasGiftButton
    })
  }

  let canBuyNotResearchedUnit = canBuyNotResearched(unit)
  let unitPrice = canBuyNotResearchedUnit ? unit.getOpenCost() : getUnitCost(unit)

  let hasUseCouponButton = unit.name in unitCoupons
  let hasMarketPlaceButton = !hasUseCouponButton && buyTypes.contains("marketPlace")
  let hasShopButton = buyTypes.contains("shop")
  let hasBuyButton = !isUnitOnlyFromEvent(unit)
    && (isEqual(buyTypes, ["squadron"]) || isEqual(buyTypes, ["premium"])
      || (isIntersects(buyTypes, ["researchable", "conditionToReceive"])
        && (canBuyNotResearchedUnit || canBuyUnit(unit))))
  return unitButtonTypes.__merge({
    hasUseCouponButton
    hasMarketPlaceButton
    hasShopButton
    hasBuyButton
    unitPrice
  })
}

function isShowFriendWishlistUnit(unitName, friendUid) {
  let buyTypes = getUnitBuyTypes(getAircraftByName(unitName), true)
  let contact = getContact(friendUid.tostring())
  let isHideGiftButton = contact == null || isXBoxPlayerName(contact.name) || isPS4PlayerName(contact.name)
  let isShopVehicle = isIntersects(buyTypes, ["shop"])
  return isShopVehicle && !isHideGiftButton && !is_console
}

function filterUnitsListFunc(item, nameFilter, fuid) {
  let unit = getAircraftByName(item.unit)
  let isFriendWishlist = fuid != null

  
  if(nameFilter != "" && !isUnitLocNameMatchSearchStr(unit, nameFilter))
    return false

  let selectedFilters = getSelectedFilters()

  
  let countries = selectedFilters.country
  if(countries.len() > 0 && !countries.contains(getUnitCountry(unit)))
    return false

  
  let unitTypes = selectedFilters.unitType
  if(unitTypes.len() > 0 && !unitTypes.contains(getEsUnitType(unit)))
    return false

  
  let ranks = selectedFilters.rank
  if(ranks.len() > 0 && !ranks.contains(unit.rank))
    return false

  if(isFriendWishlist)
    return true

  
  let buyTypes = selectedFilters?.buyType ?? []
  if(buyTypes.len() > 0 && !isIntersects(buyTypes, getUnitBuyTypes(unit, isFriendWishlist)))
    return false

  
  let availability = selectedFilters?.availability ?? []
  let unitAvailabilityType = getUnitAvailabilityForBuyType(unit, isFriendWishlist)
  if(availability.len() > 0 && !isFullyIncluded(unitAvailabilityType, availability))
    return false

  return true
}

function getDiscountText(unit) {
  let value = getUnitDiscount(unit)
  return value <= 0 ? null : $"-{value}%"
}


let getBuyDiscountText = @(unit) unit.isSquadronVehicle() && !isUnitResearched(unit) ? null : getDiscountText(unit)


function getButtonsView(unit, friendUid) {
  let buttons = getUnitButtonType(unit, friendUid)
  let { unitPrice, hasShopButton, hasBuyButton } = buttons
  let costText = unitPrice.toStringWithParams({ needCheckBalance = true })
  return buttons.__merge({
    unitPrice = null
    hasTrashBin = friendUid == null
    shopDiscount = hasShopButton ? getDiscountText(unit) : null
    buyDiscount = hasBuyButton ? getBuyDiscountText(unit) : null
    rowPriceText = $"{loc("mainmenu/btnOrder")} ({costText})"
    navPriceText = unitPrice.isZero() ? loc("mainmenu/btnOrder") : $"{loc("mainmenu/btnOrder")} ({costText})"
  })
}

function createUnitViewData(unitData, friendUid) {
  let { unit, time, comment = "" } = unitData
  let air = getAircraftByName(unit)
  let fonticon = getUnitRoleIcon(air)
  let typeText = getFullUnitRoleText(air)
  let ediff = getCurrentGameModeEdiff()
  return {
    unitName = unit
    unitFullName = getUnitName(unit, false)
    unitType = (typeText != "") ? colorize(getUnitClassColor(air), $"{fonticon} {typeText}") : ""
    unitAge = get_roman_numeral(air.rank)
    unitRating = format("%.1f", air.getBattleRating(ediff))
    countryImage = getCountryFlagForUnitTooltip(air.getOperatorCountry())
    unitImage = getUnitTooltipImage(air)
    comment
    time = $"{loc("clan/bannedDate")}{loc("ui/colon")} {buildDateTimeStr(time, true)}"
  }.__update(getButtonsView(air, friendUid))
}

class WishListWnd (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  sceneBlkName = "%gui/wishlist/wishlistDargShell.blk"
  shouldBlurSceneBgFn = needUseHangarDof
  unitName = null
  friendUid = null
  friendUnits = null
  itemsList = null
  selectedUnit = null
  unitTimers = null

  applyFilterTimer = null
  unitNameFilter = ""
  filteredUnits = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "wishlist" }]

  function initScreen() {
    this.backSceneParams = { eventbusName = "gui_start_mainmenu" }
    setInterval(1, (@() this.isValid() ? this.onTimer() : clearTimer(this)).bindenv(this), this)
    resetWishlistScreen()
    cacheUnitCoupons()
    setWishlistField("filterView", getFiltersView(this.friendUid != null))
    setWishlistField("maxCountText", $"/{getMaxWishListSize()}")
    setWishlistField("title", this.friendUid == null ? loc("mainmenu/wishlist")
      : loc("mainmenu/friendWishlist", { name = getContact(this.friendUid.tostring())?.getName() ?? "" }))
    this.updateItemsList()
  }

  function updateItemsList() {
    let fuid = this.friendUid
    this.itemsList = this.friendUid == null ? getWishList().units
      : (this.friendUnits ?? []).filter(@(v) isShowFriendWishlistUnit(v.unit, fuid))

    setWishlistField("hasFilter", this.itemsList.len() > 0)
    setWishlistField("countText", this.friendUid != null ? null
      : $"{loc("mainmenu/itemsList")}{loc("ui/colon")} {this.itemsList.len()}")
    this.refill(this.selectedUnit ?? this.unitName)
  }

  function refill(unitName) {
    let nameFilter = this.unitNameFilter
    let fuid = this.friendUid
    this.filteredUnits = this.itemsList.filter(@(unitData) filterUnitsListFunc(unitData, nameFilter, fuid))
    setWishlistField("rows", this.filteredUnits.map(@(unitData) createUnitViewData(unitData, fuid)))
    setWishlistField("emptyText", this.filteredUnits.len() > 0 ? null
      : this.itemsList.len() > 0 ? loc("wishlist/filter/filterStrong")
      : this.friendUid == null ? loc("wishlist/filter/emptyList")
      : loc("wishlist/filter/noGifts"))
    this.selectUnit(unitName)
  }

  isUnitInList = @(unitName) this.filteredUnits.findindex(@(v) v.unit == unitName) != null

  function selectUnit(unitName) {
    this.selectedUnit = unitName != null && this.isUnitInList(unitName) ? unitName : this.filteredUnits?[0].unit
    setWishlistField("selected", this.selectedUnit)
    this.updateUnitInfo()
  }

  function updateUnitInfo() {
    hideDargTooltip(this)
    this.onTimer()
    let unit = getAircraftByName(this.selectedUnit)
    if (unit == null)
      return setWishlistField("unitInfo", null)
    let params = { needShopInfo = true, needShowExpiredMessage = true, inHangar = true }
    let view = getUnitInfoView(unit, decodeUnitInfoParams(unit, params), getCurrentGameModeEdiff())
    setWishlistField("unitInfo", view.__update({
      shopStatus = getUnitItemStatusText(getBitStatus(unit, params), false)
      unitRarity = getUnitRarity(unit)
      prevUnitSlotView = view?.prevUnitSlot == null ? null : getUnitSlotView(getAircraftByName(view.prevUnitSlot))
      supportPlane = hasSupportPlane(unit.name) ? getUnitSupportPlaneData(unit.name) : null
    }))
  }

  function onTimer() {
    let unit = getAircraftByName(this.selectedUnit)
    let timers = unit == null ? null : getUnitInfoTimersView(unit, true, true)
    if (isEqual(timers, this.unitTimers))
      return
    this.unitTimers = timers
    setWishlistField("unitTimers", timers)
  }

  function onEventProfileUpdated(_p) {
    this.updateItemsList()
  }

  function onEventInventoryUpdate(_p) {
    cacheUnitCoupons()
    this.updateItemsList()
  }

  function onFilterChange(objId, tName, value) {
    applyFilterChange(objId, tName, value)
    setWishlistField("filterView", getFiltersView(this.friendUid != null))
    this.refill(null)
  }

  function applyNameFilter(text) {
    clearTimer(this.applyFilterTimer)
    this.unitNameFilter = text
    if(this.unitNameFilter == "") {
      this.refill(this.selectedUnit)
      return
    }

    let applyCallback = Callback(@() this.refill(this.selectedUnit), this)
    this.applyFilterTimer = setTimeout(0.8, @() applyCallback())
  }

  function onFilterCancel(text) {
    if (text != "")
      this.applyNameFilter("")
    else
      defer(function() { this?.goBack() }.bindenv(this))
  }

  getSelectedUnit = @(unitName = null) getAircraftByName(unitName ?? this.selectedUnit)

  function onUseCoupon(unitName) {
    let unit = this.getSelectedUnit(unitName)
    if(unit == null)
      return

    let coupon = unitCoupons[unit.name]

    coupon.consume(Callback(function(result) {
      if (this == null || !result?.success)
        return
      this.updateItemsList()
    }, this), null)
  }

  function onMarketplaceFindUnit(unitName) {
    let unit = this.getSelectedUnit(unitName)
    if(unit == null)
      return
    let item = findItemById(unit.marketplaceItemdefId)
    if (!(item?.hasLink() ?? false))
      return
    item.openLink()
  }

  function onShopBuy(unitName) {
    let unit = this.getSelectedUnit(unitName)
    if(unit == null)
      return
    showUnitGoods(unit.name, "wish_list")
  }

  function onBuy(unitName) {
    let unit = this.getSelectedUnit(unitName)
    if(unit == null)
      return
    buyUnit(unit)
  }

  function onGiftBuy(unitName) {
    if(steam_is_running()) {
      let url = $"<url={loc("url/steamBindingEmailInfoUrl")}>{loc("mainmenu/steamBindinEmail")}</url>"
      let msg = !canEmailRegistration() ? loc("mainmenu/noSteamGift") : "".concat(loc("mainmenu/noSteamGiftBindEmail"), url)
      scene_msg_box("wishlist_steam", null, msg, [["ok", @() null]], null)
      return
    }

    let name = unitName ?? this.selectedUnit
    if(name == null || this.friendUid == null)
      return

    let searchResult = searchEntitlementsByUnit(name)
    foreach (goodsName in searchResult) {
      let bundleId = getBundleId(goodsName)
      if (bundleId != "") {
        let url = $"auto_local auto_login {get_url_for_purchase(bundleId)}&for={this.friendUid}&popupId=buy-gift-popup"
        openUrl(url, false, false, "wish_list_window")
        break
      }
    }
  }

  function onItemRemove(unitName) {
    let name = unitName ?? this.selectedUnit
    if(name == null)
      return

    scene_msg_box("wishlist_item_remove", null, loc("mainmenu/remove_from_wishlist"),
    [
      ["ok", @() requestRemoveFromWishlist(name)],
      ["cancel", @() null]
    ], null)
  }

  function onItemPreview() {
    if (!this.isValid())
      return
    let unit = this.getSelectedUnit()
    if(unit == null)
      return
    if (canStartPreviewScene(true, true))
      unit.doPreview()
  }

  function onEventUnitBought(params) {
    if (!this.isValid())
      return

    let { unitName = null, needSelectCrew = false } = params
    if (!needSelectCrew)
      return

    let unit = unitName ? getAircraftByName(unitName) : null
    if (!unit)
      return

    takeUnitInSlotbar(unit, {
      isNewUnit = true
    })
  }

  function onShowUnit() {
    if (!this.isValid())
      return
    let unit = this.getSelectedUnit()
    if(unit == null)
      return

    switchProfileCountry(getUnitCountry(unit))
    get_gui_handler("ShopViewWnd")?.open({
      curAirName = unit.name
      forceUnitType = unit.unitType
      needHighlight = true
    })
  }

  function onShowConditions() {
    let unit = this.getSelectedUnit()
    if(unit == null)
      return

    openCrossPromoWnd(unit.crossPromoBanner)
  }

  function getHandlerRestoreData() {
    let data = {
      openData = {
        friendUid = this.friendUid
        friendUnits = this.friendUnits
      }
      stateData = {
        unitName = this.selectedUnit
      }
    }
    return data
  }

  function restoreHandler(stateData) {
    this.unitName = stateData.unitName
    this.selectUnit(this.unitName)
  }

  function onEventBeforeStartShowroom(_p) {
    handlersManager.requestHandlerRestore(this, get_gui_handler("MainMenu"))
  }

  function onEventDiscountsDataUpdated(_) {
    if ((this.filteredUnits?.len() ?? 0) == 0)
      return
    this.refill(this.selectedUnit)
  }

  function onEventUnitModsRecount(params) {
    if (this.selectedUnit == params.unit.name)
      this.updateUnitInfo()
  }

  onEventSecondWeaponModsUpdated = @(params) this.onEventUnitModsRecount(params)

  function onDestroy() {
    clearTimer(this.applyFilterTimer)
    clearTimer(this)
    hideDargTooltip(this)
    BaseGuiHandlerWT.onDestroy.call(this)
  }
}

subscribeScreenActions("wishlist.action", WishListWnd, {
  select = @(h, p) h.selectUnit(p.unitName)
  filter = @(h, p) h.onFilterChange(p.id, p.typeName, p.value)
  search = @(h, p) h.applyNameFilter(p.text)
  searchCancel = @(h, p) h.onFilterCancel(p.text)
  remove = @(h, p) h.onItemRemove(p?.unitName)
  preview = @(h, _) h.onItemPreview()
  goToUnit = @(h, _) h.onShowUnit()
  shop = @(h, p) h.onShopBuy(p?.unitName)
  buy = @(h, p) h.onBuy(p?.unitName)
  marketplace = @(h, p) h.onMarketplaceFindUnit(p?.unitName)
  coupon = @(h, p) h.onUseCoupon(p?.unitName)
  gift = @(h, p) h.onGiftBuy(p?.unitName)
  conditions = @(h, _) h.onShowConditions()
  back = @(h, _) h.goBack()
}.map(whenNoModals).__update({
  tooltip = @(h, p) p?.tooltipId == null ? hideDargTooltip(h) : showDargTooltip(h, p.tooltipId, p?.rect)
}))

register_gui_handler("WishListWnd", WishListWnd)

function openWishlist(params = {}) {
  
  if (!topMenuShopActive.get())
    handlersManager.markfullReloadOnSwitchScene(false)
  handlersManager.loadHandler(WishListWnd, params)
}

return freeze({
  openWishlist
})
