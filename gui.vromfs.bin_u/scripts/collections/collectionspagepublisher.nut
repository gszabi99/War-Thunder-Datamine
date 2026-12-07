from "%scripts/dagui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%sqstd/string.nut" import utf8ToLower
from "%scripts/collections/collections.nut" import getCollectionsList
from "%scripts/customization/decoratorDescription.nut" import getDecoratorDescriptionView
from "%scripts/customization/decoratorAcquire.nut" import askPurchaseDecorator, askConsumeDecoratorCoupon,
  findDecoratorCouponOnMarketplace
from "%appGlobals/clientState/localProfile.nut" import loadLocalAccountSettings, saveLocalAccountSettings
from "%scripts/items/itemsManagerGetters.nut" import canGetDecoratorFromTrophy
import "%appGlobals/user/collectionsPageState.nut" as page
import "%appGlobals/user/profileWndState.nut" as profile

const ONLY_UNCOMPLETED = "collections/isOnlyUncompleted"
local openId = null
local nameFilter = ""
local onlyUncompleted = false
local selectedUid = null
local selectedId = null

function acquireAction(decorator) {
  if (decorator.canBuyUnlock(null))
    return "buy"
  if (decorator.canGetFromCoupon(null))
    return "consumeCoupon"
  if (decorator.canBuyCouponOnMarketplace(null))
    return "findCoupon"
  return canGetDecoratorFromTrophy(decorator) ? "store" : null
}

function getInfo(collection, decorator) {
  if (decorator == null)
    return null
  let acquire = acquireAction(decorator)
  let cost = acquire == "buy" ? decorator.getCost() : null
  let order = loc("mainmenu/btnOrder")
  return getDecoratorDescriptionView(decorator.decoratorType, decorator, {
    showAsTrophyContent = acquire == "store"
  }).__update({ acquire, canPreview = decorator.canPreview(),
    buyText = cost == null || cost.isZero() ? order : $"{order} ({cost.getTextAccordingToBalance()})",
    prizes = collection.getPrizesViewFor(decorator.id)?.rows })
}

function refresh() {
  if (openId == null)
    return
  let list = []
  local completed = 0
  foreach (c in getCollectionsList()) {
    let unlocked = c.prize.isUnlocked()
    if (unlocked)
      completed++
    if ((!onlyUncompleted || !unlocked) && (nameFilter == "" || c.searchName.indexof(nameFilter) != null))
      list.append(c)
  }
  let collection = list.findvalue(@(c) c.uid == selectedUid) ?? list?[0]
  selectedUid = collection?.uid
  let decorator = collection?.findDecoratorById(selectedId) ?? collection?.prize
  selectedId = decorator?.id
  page.set({ openId, onlyUncompleted, selectedUid, selectedId, info = getInfo(collection, decorator),
    totalText = loc("profile/collections/totalReceived", { count = completed }),
    collections = list.map(@(c) { uid = c.uid, text = c.getLocName() }),
    tiles = collection?.getTiles()
  })
}

eventbus_subscribe("collectionsPage.action", function(p) {
  if (p.action == "show") {
    if (profile.get()?.openId != p.openId || profile.get()?.sheet != "Collections")
      return
    let all = getCollectionsList()
    let target = p?.decoratorId == null ? null : all.findvalue(@(c) c.findDecoratorById(p.decoratorId) != null)
    openId = p.openId
    selectedUid = target?.uid
    selectedId = p?.decoratorId
    nameFilter = ""
    onlyUncompleted = loadLocalAccountSettings(ONLY_UNCOMPLETED, false) && !(target?.prize.isUnlocked() ?? false)
    return refresh()
  }
  if (openId == null || p.openId != openId)
    return
  if (p.action == "hide") {
    openId = null
    return page.set(null)
  }
  if (profile.get()?.inputBlocked != false)
    return
  if (p.action == "filter" || p.action == "onlyUncompleted") {
    if (p.action == "filter")
      nameFilter = utf8ToLower(p.value)
    else {
      onlyUncompleted = p.value
      saveLocalAccountSettings(ONLY_UNCOMPLETED, onlyUncompleted)
    }
    selectedUid = null
    selectedId = null
    return refresh()
  }
  if (p.action == "collection") {
    selectedUid = p.uid
    selectedId = null
    return refresh()
  }
  if (p.uid != selectedUid || (p.action == "decorator" && p.id == selectedId))
    return
  let collection = getCollectionsList()?[selectedUid]
  let decorator = collection?.findDecoratorById(p.id)
  if (decorator == null)
    return
  if (p.action == "decorator") {
    selectedId = p.id
    page.set(page.get().__merge({ selectedId, info = getInfo(collection, decorator) }))
    return
  }
  if (p.id != selectedId)
    return
  if (p.action == "preview" && decorator.canPreview())
    return decorator.doPreview()
  if (p.action != acquireAction(decorator))
    return
  if (p.action == "buy")
    askPurchaseDecorator(decorator, null)
  else if (p.action == "consumeCoupon")
    askConsumeDecoratorCoupon(decorator, null)
  else if (p.action == "findCoupon")
    findDecoratorCouponOnMarketplace(decorator)
  else if (p.action == "store")
    eventbus_send("gui_start_itemsShop")
})

addListenersWithoutEnv({
  ProfileUpdated = @(_) refresh()
  InventoryUpdate = @(_) refresh()
  CollectionsCacheInvalidate = @(_) refresh()
})
