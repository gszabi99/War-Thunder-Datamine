import "%scripts/seen/seenList.nut" as seenList
from "%scripts/user/profileAppearance.nut" import getProfileAvatarFrames, getProfileAvatars
from "%scripts/user/usersInfoManager.nut" import getUserInfo
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/user/avatars.nut" import getAvatarIconIdByUserInfo
from "%scripts/unlocks/favoriteUnlocks.nut" import toggleUnlockFav, isUnlockFav
from "%scripts/unlocks/unlocksConditions.nut" import getUnlockConditions
from "%scripts/unlocks/unlocksState.nut" import buildConditionsConfig
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockTitle
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unlocks/unlocksModule.nut" import getUnlockCost, isUnlockOpened
from "%scripts/unlocks/unlocksAction.nut" import buyUnlock
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/items/itemsManagerGetters.nut" import getInventoryItemById
from "%globalScripts/unlockConsts.nut" import UNLOCKABLE_PILOT, UNLOCKABLE_FRAME
from "%scripts/dagui_library.nut" import *

let mkTab = @(id, unlockType, items, selectedId) {
  id, unlockType, items
  selected = selectedId == null ? 0 : (items.findindex(@(item) item.unlockId == selectedId) ?? 0)
  page = 0
}

function mkImagePicker() {
  let userInfo = getUserInfo(userIdStr.get())
  let tabs = [
    mkTab("pilotIcon", UNLOCKABLE_PILOT, getProfileAvatars(), userInfo == null ? null : getAvatarIconIdByUserInfo(userInfo))
    mkTab("frame", UNLOCKABLE_FRAME, getProfileAvatarFrames(), userInfo?.frame)
  ]
  let totalIcons = tabs[0].items.len()
  local tabIdx = 0
  local perPage = 0
  local pageInfo = null

  let current = @() tabs[tabIdx]
  let selected = @() current().items?[current().selected]
  let markSeen = @(item) item?.seenListId == null ? null : seenList.get(item.seenListId).markSeen(item.seenEntity)

  function setCapacity(value) {
    pageInfo = null
    perPage = max(1, value.tointeger())
    foreach (tab in tabs)
      tab.page = tab.selected / perPage
  }

  function bounds(tab) {
    let start = tab.page * perPage
    return [start, min(tab.items.len(), start + perPage)]
  }

  function seenItems(items) {
    return items.filter(@(item) item?.seenListId != null && item?.seenEntity != null)
  }

  function countUnseen(items) {
    let unseen = seenItems(items)
    return unseen.len() == 0 ? 0 : seenList.get(unseen[0].seenListId).getNewCount(unseen.map(@(item) item.seenEntity))
  }

  function markPage() {
    let tab = current()
    let [start, end] = bounds(tab)
    let unseen = seenItems(tab.items.slice(start, end))
    if (unseen.len())
      seenList.get(unseen[0].seenListId).markSeen(unseen.map(@(item) item.seenEntity))
  }

  function setPage(value) {
    let tab = current()
    if (perPage == 0 || value < 0 || value > (tab.items.len() - 1) / perPage)
      return
    markPage()
    pageInfo = null
    tab.page = value
  }

  function buttonData(option) {
    if (option == null)
      return {}
    if (option.enabled)
      return { label = loc("mainmenu/btnSelect"), padOnly = true }
    let hasCoupon = option?.marketplaceItemdefId != null
    if (hasCoupon && getUnlockCost(option.unlockId).isZero())
      return { label = loc(getInventoryItemById(option.marketplaceItemdefId) == null
        ? "msgbox/btn_find_on_marketplace" : "item/consume/coupon") }
    if (!hasCoupon && getUnlockConditions(getUnlockById(option.unlockId)?.mode).len())
      return { label = loc(isUnlockFav(option.unlockId) ? "preloaderSettings/untrackProgress"
        : "preloaderSettings/trackProgress") }
    return {}
  }

  function getView() {
    if (perPage == 0)
      return { totalIcons }
    let tab = current()
    let [start, end] = bounds(tab)
    let tiles = tab.items.slice(start, end).map(@(item, idx) {
      idx = start + idx
      image = item.image
      framesCount = item?.framesCount
      enabled = item.enabled
      hasCoupon = !item.enabled && item?.marketplaceItemdefId != null
      tooltipId = item?.tooltipId
      unseen = item?.seenListId != null && seenList.get(item.seenListId).hasUnseenItems([item.seenEntity])
    })
    let index = tab.selected >= start && tab.selected < end ? tab.selected : -1
    pageInfo = pageInfo ?? { cur = tab.page, last = max(0, (tab.items.len() - 1) / perPage),
      prevUnseen = countUnseen(tab.items.slice(0, start)), nextUnseen = countUnseen(tab.items.slice(end)) }
    return { tab = tabIdx, tiles, selected = index, totalIcons, page = pageInfo,
      button = buttonData(index < 0 ? null : tab.items[index]) }
  }

  function select(index) {
    let tab = current()
    let [start, end] = bounds(tab)
    if (index < start || index >= end)
      return false
    tab.selected = index
    markSeen(selected())
    return true
  }

  function applyOption(handler, doubleClick, footer = false) {
    let tab = current()
    let item = selected()
    let [start, end] = bounds(tab)
    if (item == null || tab.selected < start || tab.selected >= end)
      return
    let imageType = tab.id
    let draft = handler.draft
    let choose = Callback(@() handler.onIconChosen(draft, imageType, item), handler)
    if (item.enabled || (!doubleClick && !footer))
      return choose()
    let cost = getUnlockCost(item.unlockId)
    if (doubleClick && !cost.isZero()) {
      let name = getUnlockTitle(buildConditionsConfig(getUnlockById(item.unlockId)))
      let text = warningIfGold(loc("onlineShop/needMoneyQuestion",
        { purchase = colorize("unlockHeaderColor", name), cost = cost.getTextAccordingToBalance() }), cost)
      return purchaseConfirmation({ id = "question_buy_unlock", text,
        callbackYes = @() buyUnlock(item.unlockId, choose) }, cost)
    }
    if (item?.marketplaceItemdefId != null) {
      let coupon = getInventoryItemById(item.marketplaceItemdefId)
      if (coupon != null)
        return coupon.consume(Callback(@(res) res?.success ? choose() : null, handler), null)
      let link = findItemById(item.marketplaceItemdefId)
      if (link?.hasLink())
        link.openLink()
    }
    else if (getUnlockConditions(getUnlockById(item.unlockId)?.mode).len())
      toggleUnlockFav(item.unlockId)
  }

  function refreshUnlocks() {
    pageInfo = null
    foreach (tab in tabs)
      foreach (item in tab.items)
        if (!item.enabled && isUnlockOpened(item.unlockId, tab.unlockType))
          item.enabled = true
  }

  return { getView, setCapacity, markPage, setPage, select, applyOption, refreshUnlocks,
    function setTab(idx) {
      if (idx in tabs) {
        pageInfo = null
        tabIdx = idx
      }
    } }
}

return mkImagePicker
