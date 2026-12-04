from "eventbus" import eventbus_send, eventbus_subscribe
from "dagor.workcycle" import defer, setInterval, clearTimer
from "gameplayBinding" import inFlightMenu, getIsInFlightMenu
from "%scripts/items/itemsConsts.nut" import itemsTab
from "%scripts/seen/seenIds.nut" import SEEN
from "%scripts/items/itemsManagerModule.nut" import getItemsSortComparator
from "%scripts/items/itemVisual.nut" import getPlainItemDesc
from "%scripts/items/orders.nut" import getWarningText, checkCurrentMission, orderCanBeActivated
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%appGlobals/items/orderActivationState.nut" import orderActivationScreen, setOrderActivationField,
  resetOrderActivationScreen
from "%sqstd/underscore.nut" import isEqual
from "%scripts/dagui_library.nut" import *
import "%scripts/seen/seenList.nut" as seenList
import "%scripts/items/itemsShopSheets.nut" as sheets




local itemsList = []

let isOpen = @() orderActivationScreen.get().isOpen
let getSelected = @() itemsList?[orderActivationScreen.get().selectedIdx]
let getSeenList = @() seenList.get(SEEN.INVENTORY)
let isTimed = @(item) item?.hasTimer() || item?.hasLifetimeTimer()

function setChangedField(field, value) {
  if (!isEqual(orderActivationScreen.get()[field], value))
    setOrderActivationField(field, value)
}

function updateButtons() {
  let item = getSelected()
  let data = item?.getMainActionData()
  setChangedField("mainAction", data == null ? null : { text = data.btnName })
  setChangedField("warningText", getWarningText(item))
}

let mkCard = @(item) {
  view = item.getViewData({
    isUnseenAlarmIcon = item?.needUnseenAlarmIcon()
    isItemLocked = !checkCurrentMission(item)
    showButtonInactiveIfNeed = true
  })
  isUnseen = getSeenList().isNew(item.getSeenId())
}

function updateCards() {
  setOrderActivationField("items", itemsList.map(mkCard))
  eventbus_send("tooltipCard.refillItems", {})
}

function select(idx) {
  let item = itemsList?[idx]
  setOrderActivationField("selectedIdx", item == null ? null : idx)
  if (item != null && getSeenList().isNew(item.getSeenId())) {
    getSeenList().markSeen(item.getSeenId())
    updateCards()
  }
  setOrderActivationField("desc", getPlainItemDesc(item))
  updateButtons()
}

function fillItems() {
  let lastId = getSelected()?.id
  let prevIdx = orderActivationScreen.get().selectedIdx ?? 0
  itemsList = sheets.ORDERS.getItemsList(itemsTab.INVENTORY)
  itemsList.sort(getItemsSortComparator(getSeenList()))
  updateCards()
  select(itemsList.findindex(@(item) item.id == lastId) ?? clamp(prevIdx, 0, max(itemsList.len() - 1, 0)))
}

function onTick() {
  let shown = orderActivationScreen.get().items
  local cards = shown
  foreach (idx, order in itemsList) {
    if (!isTimed(order))
      continue
    let card = mkCard(order)
    if (isEqual(shown[idx], card))
      continue
    if (cards == shown)
      cards = clone shown
    cards[idx] = card
  }
  if (cards != shown)
    setOrderActivationField("items", cards)
  let item = getSelected()
  if (isTimed(item))
    setChangedField("desc", getPlainItemDesc(item))
  updateButtons()
}


let idxOfCard = @(cardId) orderActivationScreen.get().items.findindex(@(c) c.view?.tooltipId == cardId)
let actionIdx = @(p) p?.cardId == null ? p?.idx : idxOfCard(p.cardId)
function seenIdsOf(cardIds) {
  let idxs = cardIds.map(idxOfCard).filter(@(idx) idx != null)
  return idxs.map(@(idx) itemsList?[idx].getSeenId()).filter(@(id) id != null)
}

local activationSeenIds = []


function closeDargOrderActivation(seenIds) {
  clearTimer(onTick)
  getSeenList().markSeen(seenIds)
  activationSeenIds = []
  itemsList = []
  resetOrderActivationScreen()
  if (getIsInFlightMenu())
    inFlightMenu(false)
}

function activateOrder(idx) {
  let item = itemsList?[idx]
  if (item == null)
    return
  if (idx != orderActivationScreen.get().selectedIdx)
    select(idx)
  let wasActive = item.isActive()
  item.doMainAction(@(_) defer(function() {
    if (!isOpen())
      return
    if (item?.needUpdateListAfterAction || item.isActive() != wasActive)
      fillItems()
    else
      select(orderActivationScreen.get().selectedIdx)
  }), null)
}

function openDargOrderActivation() {
  if (isOpen())
    return
  fillItems()
  setInterval(1.0, onTick)
  setOrderActivationField("isOpen", true)
}

function openOrdersInventory() {
  if (!orderCanBeActivated())
    return showInfoMsgBox(getWarningText(), "orders_cant_be_activated")
  openDargOrderActivation()
}

let ifOpen = @(action) @(_) isOpen() ? action() : null
addListenersWithoutEnv({
  ActiveOrderChanged = ifOpen(fillItems)
  InventoryUpdate = ifOpen(fillItems)
  OrderUseResultMsgBoxClosed = ifOpen(@() closeDargOrderActivation(activationSeenIds))
})

let actions = {
  select = function(p) {
    let idx = actionIdx(p)
    if (idx != null)
      select(idx)
  }
  activate = function(p) {
    activationSeenIds = seenIdsOf(p?.shown ?? [])
    let idx = p?.idx == null && p?.cardId == null ? orderActivationScreen.get().selectedIdx : actionIdx(p)
    if (idx != null)
      activateOrder(idx)
  }
  close = @(p) closeDargOrderActivation(seenIdsOf(p?.shown ?? []))
}


eventbus_subscribe("orderActivation.action", function(p) {
  if (isOpen() && !(get_cur_gui_scene()?.hasModalObject() ?? false))
    actions?[p.action](p)
})

return freeze({ openOrdersInventory, openDargOrderActivation })
