import "%appGlobals/user/profileWndState.nut" as profile
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import setTimeout, clearTimer
from "%sqstd/string.nut" import utf8ToLower
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv, broadcastEvent
from "%appGlobals/login/loginState.nut" import isProfileReceived
import "%appGlobals/user/decalsPageState.nut" as decalsPageView
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%scripts/customization/decoratorGetters.nut" import getCachedDataByType
from "%scripts/customization/decoratorFavoritesStorage.nut" import FAVORITE_CATEGORY_ID
from "%scripts/customization/decoratorUtils.nut" import filterDecorators
from "%scripts/customization/decoratorAcquire.nut" import askPurchaseDecorator, askConsumeDecoratorCoupon,
  findDecoratorCouponOnMarketplace
from "%scripts/unlocks/favoriteUnlocks.nut" import isUnlockFav, toggleUnlockFav
from "%scripts/user/skins/decoratorGroupsTree.nut" import getTreeSelection, getTreeRows
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/user/decals/decalsView.nut" import getDecalsCache, getFavoriteDecalsList, getDecalsTreeData,
  getShownTreeIds, getDecalItemsView, getDecalInfoView, getDecalButtonsView, getFavoriteBtnText, loadDecalSelection,
  saveDecalSelection, useDecal, getFilteredDamageDecals, getDamageDecalInfoView,
  getDamageDecalButtonsView, useDamageDecal, previewDamageDecal, toggleFavoriteDecalId
from "%scripts/customization/damageDecals.nut" import getDamageDecalTypeById, askPurchaseDamageDecal
from "%scripts/dagui_library.nut" import *

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")

const FILTER_DELAY_SEC = 0.8

function selectCategory(p, id) {
  p.selectedCategory = id
  let [categoryId, groupId = "other"] = id.split("/")
  p.tiles = getDecalItemsView(p.decals, categoryId, groupId, p.filterOptions)
  if (p.tiles.len() == 0)
    return
  p.selectedDecal = (p.tiles.findvalue(@(v) v.id == p.selectedDecal) ?? p.tiles[0]).id
  p.isDecalShown = true
}

function selectRow(p, itemId, isForced) {
  let { openedGroup, index } = getTreeSelection(p.treeData, itemId)
  let rowId = index == null ? null : p.treeData[index].id
  p.rows = getTreeRows(p.treeData, openedGroup)
  if (rowId == null || (!isForced && rowId == p.selectedRow))
    return
  p.selectedRow = rowId
  selectCategory(p, rowId)
}

function refreshTree(p) {
  let { decals, filterOptions, treeData } = p
  let filteredDecals = filterDecorators(decals, decoratorTypes.DECALS, filterOptions)
  let filteredDamageDecals = getFilteredDamageDecals(filterOptions)
  let hasDamageDecals = filteredDamageDecals.len() > 0
  p.hasDecals = filteredDecals.len() > 0 || hasDamageDecals
  if (!p.hasDecals)
    return
  let favorites = decoratorTypes.DECALS.getFavorites()
  let favoritesCount = filterDecorators(getFavoriteDecalsList(), decoratorTypes.DECALS, filterOptions).len()
    + getFilteredDamageDecals(filterOptions, favorites).len()
  let shownIds = getShownTreeIds(filteredDecals, favoritesCount > 0, hasDamageDecals)
  treeData.each(@(item) item.hidden = !shownIds.contains(item.id))
  selectRow(p, p.selectedRow ?? p.selectedCategory, true)
}

function mkDecalsPageState(openId, decalsCache, treeData, selection) {
  let p = {
    openId
    decals = decalsCache.decals
    totalReceived = decalsCache.totalReceived
    treeData
    filterOptions = { searchName = "", onlyRecieved = false }
    selectedCategory = selection?.category ?? ""
    selectedDecal = selection?.decal ?? ""
    selectedRow = null
    isDecalShown = false
    hasDecals = false
    rows = []
    tiles = []
    isShown = true
  }
  refreshTree(p)
  return p
}

let getShownDecal = @(p) !p.isDecalShown ? null
  : p.decals.findvalue(@(v) v.decal.id == p.selectedDecal)?.decal
let getShownDamageDecalType = @(p) !p.isDecalShown ? null : getDamageDecalTypeById(p.selectedDecal)

function getButtonsView(decal, damageDecalType) {
  let { canBuy, canFav, cost, unlockId, favoriteId, shown } = damageDecalType != null
    ? getDamageDecalButtonsView(damageDecalType)
    : getDecalButtonsView(decal)
  let isFav = canFav && isUnlockFav(unlockId)
  let buyText = !canBuy ? ""
    : "".concat(loc("mainmenu/btnOrder"), " (", cost.getTextAccordingToBalance(), ")")
  return [
    canBuy ? { id = "btn_buy_decorator", text = resolveColorTags(buyText) } : null
    shown.btn_use_decorator ? { id = "btn_use_decorator", text = loc("decorator/use/decal") } : null
    shown.btn_preview ? { id = "btn_preview", text = loc("mainmenu/btnPreview") } : null
    shown.btn_go_to_collection ? { id = "btn_go_to_collection", text = loc("collection/go_to_collection") } : null
    shown.btn_marketplace_find_coupon
      ? { id = "btn_marketplace_find_coupon", text = loc("msgbox/btn_find_on_marketplace") }
      : null
    shown.btn_marketplace_consume_coupon
      ? { id = "btn_marketplace_consume_coupon", text = loc("item/consume/coupon") }
      : null
    !canFav ? null : {
      id = "checkbox_favorites"
      text = loc(isFav ? "preloaderSettings/untrackProgress" : "preloaderSettings/trackProgress")
      tooltip = locByVendor(isFav ? "mainmenu/UnlockAchievementsRemoveFromFavorite/hint"
        : "mainmenu/UnlockAchievementsToFavorite/hint")
    }
    shown.btn_add_favorite ? { id = "btn_add_favorite", text = getFavoriteBtnText(favoriteId) } : null
  ].filter(@(b) b != null)
}

function getInfoView(decal, damageDecalType) {
  let view = damageDecalType != null ? getDamageDecalInfoView(damageDecalType) : getDecalInfoView(decal)
  let { image, title, desc, hasProgress, progress, mainCond, multDesc, conds, price } = view
  return {
    image
    progress = hasProgress ? progress / 1000.0 : null
  }.__update({ title, desc, mainCond, multDesc, conds, price }.map(@(text) resolveColorTags(text)))
}

function getDecalsPageView(p) {
  let decal = getShownDecal(p)
  let damageDecalType = decal == null ? getShownDamageDecalType(p) : null
  return {
    openId = p.openId
    totalText = loc("profile/decals/totalReceived", { count = p.totalReceived })
    onlyReceived = p.filterOptions.onlyRecieved
    hasDecals = p.hasDecals
    rows = p.rows
    selectedRow = p.selectedRow
    tiles = p.tiles
    selectedDecal = p.selectedDecal
    info = decal == null && damageDecalType == null ? null : getInfoView(decal, damageDecalType)
    buttons = decal == null && damageDecalType == null ? [] : getButtonsView(decal, damageDecalType)
  }
}

local page = null
local currentOpen = null
local openCategory = ""

function publish() {
  if (page == null)
    return

  if (page.selectedRow != null)
    saveDecalSelection(page.selectedCategory, page.selectedDecal)
  decalsPageView.set(getDecalsPageView(page))
}

function refreshShownPage(...) {
  if (!(page?.isShown ?? false))
    return
  refreshTree(page)
  publish()
}

function showPage(openId) {
  if (page?.openId == openId) {
    page.isShown = true
    refreshShownPage()
    return
  }
  require("%scripts/customization/decoratorDescription.nut")
  clearTimer(refreshShownPage)
  let selection = openCategory != "" ? { category = openCategory, decal = "" } : loadDecalSelection()
  page = mkDecalsPageState(openId, getDecalsCache(), getDecalsTreeData(getCachedDataByType(decoratorTypes.DECALS)),
    selection)
  publish()
}

let decalButtonActions = freeze({
  btn_buy_decorator = @(decal) askPurchaseDecorator(decal, null)
  btn_use_decorator = @(decal) useDecal(decal)
  btn_preview = @(decal) decal.doPreview()
  btn_go_to_collection = @(decal) broadcastEvent("GotoCollection", decal.id)
  btn_marketplace_find_coupon = @(decal) findDecoratorCouponOnMarketplace(decal)
  btn_marketplace_consume_coupon = @(decal) askConsumeDecoratorCoupon(decal, null)
  checkbox_favorites = @(decal) toggleUnlockFav(decal.unlockId)
  btn_add_favorite = @(decal) toggleFavoriteDecalId(decal.id)
})

let damageDecalButtonActions = freeze({
  btn_buy_decorator = @(ddType) askPurchaseDamageDecal(ddType)
  btn_use_decorator = @(ddType) useDamageDecal(ddType)
  btn_preview = @(ddType) previewDamageDecal(ddType)
  checkbox_favorites = @(ddType) toggleUnlockFav(ddType?.unlockId)
  btn_add_favorite = @(ddType) toggleFavoriteDecalId(ddType.decalType)
})

let pageActions = freeze({
  function hide(_) {
    page.isShown = false
  }
  function filter(params) {
    clearTimer(refreshShownPage)
    page.filterOptions.searchName = utf8ToLower(params.text)
    if (page.filterOptions.searchName == "")
      refreshShownPage()
    else
      setTimeout(FILTER_DELAY_SEC, refreshShownPage)
  }
  function onlyReceived(params) {
    page.filterOptions.onlyRecieved = params.value
    refreshShownPage()
  }
  function row(params) {
    selectRow(page, params.id, false)
    publish()
  }
  function decal(params) {
    if (page.tiles.findvalue(@(t) t.id == params.id) == null)
      return
    page.selectedDecal = params.id
    page.isDecalShown = true
    publish()
  }
  function button(params) {
    let decal = getShownDecal(page)
    let damageDecalType = decal == null ? getShownDamageDecalType(page) : null
    if (decal == null && damageDecalType == null)
      return
    if (getButtonsView(decal, damageDecalType).findvalue(@(b) b.id == params.id) == null)
      return
    if (decal != null)
      decalButtonActions[params.id](decal)
    else
      damageDecalButtonActions[params.id](damageDecalType)
    publish()
  }
})

eventbus_subscribe("decalsPage.action", function(params) {
  let { openId = null, action = null } = params
  if (openId == null || openId != currentOpen)
    return
  if (action == "show")
    showPage(openId)
  else if ((page?.isShown ?? false) && page.openId == openId && (action == "hide" || profile.get()?.inputBlocked == false))
    pageActions?[action]?(params)
})

addListenersWithoutEnv({
  ItemsShopUpdate = refreshShownPage
  InventoryUpdate = refreshShownPage
  UnlocksCacheInvalidate = @(p) isProfileReceived.get() ? refreshShownPage(p) : null
  function UpdateFavoriteDecorators(p) {
    if (!(page?.isShown ?? false) || p?[decoratorTypes.DECALS.resourceType] == null)
      return
    if (page.selectedCategory == FAVORITE_CATEGORY_ID) {
      let favorites = decoratorTypes.DECALS.getFavorites()
      let idx = page.tiles.findindex(@(t) t.id == page.selectedDecal) ?? 0
      page.selectedDecal = favorites?[min(idx, favorites.len() - 1)]
    }
    refreshShownPage()
  }
})

function setDecalsOpenParams(openId, category) {
  clearTimer(refreshShownPage)
  currentOpen = openId
  openCategory = category
  page = null
  decalsPageView.set(null)
}

return freeze({ setDecalsOpenParams })
