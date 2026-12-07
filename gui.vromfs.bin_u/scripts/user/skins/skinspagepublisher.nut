import "%appGlobals/user/profileWndState.nut" as profile
from "eventbus" import eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "dagor.workcycle" import defer, resetTimeout, clearTimer
from "%scripts/user/skins/skinsView.nut" import getSkinsList, getSkinsTreeData, getShownTreeIds, getCategorySkins,
  getSkinShortDesc, getSkinDescView, getOpenSkinSelection, saveSkinSelection, loadSkinSelection
from "%scripts/user/skins/decoratorGroupsTree.nut" import getTreeSelection, getTreeRows
from "%scripts/user/skins/skinsFilter.nut" import getFiltersView, applyFilterChange
from "%scripts/unlocks/favoriteUnlocks.nut" import isUnlockFav, toggleUnlockFav
from "%scripts/customization/decoratorGetters.nut" import getDecoratorById
from "%scripts/customization/contentPreview.nut" import canStartPreviewScene
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%appGlobals/user/skinsPageState.nut" import skinsPageScreen, setSkinsPageField, resetSkinsPageScreen
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/dagui_library.nut" import *

const NAME_FILTER_DELAY_SEC = 0.8

local state = null
local isShown = false
local openParams = { openId = null, params = null }

let getFavHint = @(isFav) locByVendor(isFav ? "mainmenu/UnlockAchievementsRemoveFromFavorite/hint"
  : "mainmenu/UnlockAchievementsToFavorite/hint")

function mkDescView(skin) {
  let view = getSkinDescView(skin)
  let isFav = view.canAddFav && isUnlockFav(skin.skinId)
  return view.map(@(v) type(v) == "string" ? resolveColorTags(v) : v).__update({
    id = skin.skinId
    conditions = (view.conditions ?? []).map(@(c) resolveColorTags(c.text))
    isFav
    favHint = getFavHint(isFav)
    canPreview = isInMenu.get()
  })
}

function mkSkinRow(skin) {
  let { id, skinName, isUnlocked } = getSkinShortDesc(skin)
  return { id, text = resolveColorTags(skinName), isUnlocked }
}

function publishSkin(skin) {
  if (skin == null)
    return
  setSkinsPageField("skin", skin.skinId)
  setSkinsPageField("desc", mkDescView(skin))
}

function publishRows() {
  let { treeData, openedGroup } = state
  setSkinsPageField("rows", getTreeRows(treeData, openedGroup))
  setSkinsPageField("category", state.category)
}

function selectCategory(category) {
  let skins = getCategorySkins(state.skins, category, state.nameFilter)
  let idx = skins.findindex(@(s) s.skinId == state.skin) ?? 0
  if (idx in skins)
    state.skin = skins[idx].skinId
  setSkinsPageField("skins", skins.map(mkSkinRow))
  publishSkin(skins?[idx])
  saveSkinSelection(state.category, state.skin)
}

function selectTreeItem(id) {
  let { openedGroup, index } = getTreeSelection(state.treeData, id)
  state.openedGroup = openedGroup
  let category = index == null ? null : state.treeData[index].id
  if (category != null)
    state.category = category
  publishRows()
  if (category == null || category == state.invokedCategory)
    return
  state.invokedCategory = category
  selectCategory(category)
}

function updateTree() {
  let ids = getShownTreeIds(state.skins, state.nameFilter)
  setSkinsPageField("isEmpty", ids.len() == 0)
  if (ids.len() == 0)
    return
  foreach (item in state.treeData)
    item.hidden = !ids.contains(item.id)
  state.invokedCategory = ""
  selectTreeItem(state.category)
}

function publishFilters() {
  let columns = getFiltersView(state.totalReceived > 0)
    .filter(@(col) col.checkbox.len() > 0)
    .map(@(col) col.__merge({ typeName = col.checkbox.top().id.split("_")[0] }))
  setSkinsPageField("filterView", columns)
}

function showSkinsPageView(openId, skins, totalReceived) {
  clearTimer(updateTree)
  let opened = openParams.openId == openId ? getOpenSkinSelection(openParams.params) : null
  let selection = opened ?? loadSkinSelection()
  state = { openId, skins, totalReceived, treeData = getSkinsTreeData(skins), nameFilter = "",
    category = selection?.category ?? "", skin = selection?.skin ?? "", openedGroup = null, invokedCategory = null }
  resetSkinsPageScreen()
  setSkinsPageField("totalText", loc("profile/skins/totalReceived", { count = totalReceived }))
  publishFilters()
  updateTree()
  setSkinsPageField("openId", openId)
}

function setNameFilter(text) {
  clearTimer(updateTree)
  state.nameFilter = text
  if (text == "")
    updateTree()
  else
    resetTimeout(NAME_FILTER_DELAY_SEC, updateTree)
}

function selectSkin(id) {
  let skin = state.skins.findvalue(@(s) s.skinId == id)
  if (skin == null)
    return
  state.skin = id
  publishSkin(skin)
  saveSkinSelection(state.category, state.skin)
}

function previewSkin() {
  let decorator = getDecoratorById(state.skin)
  if (decorator && canStartPreviewScene(true, true))
    defer(@() decorator.doPreview())
}

function toggleFavorite() {
  let { desc } = skinsPageScreen.get()
  if (desc?.id != state.skin || !desc.canAddFav)
    return
  toggleUnlockFav(desc.id)
  let isFav = isUnlockFav(desc.id)
  setSkinsPageField("desc", desc.__merge({ isFav, favHint = getFavHint(isFav) }))
}

let actions = {
  function filter(p) {
    applyFilterChange(p.id, p.typeName, p.value)
    publishFilters()
    updateTree()
  }
  search = @(p) setNameFilter(p.text)
  category = @(p) selectTreeItem(p.id)
  skin = @(p) selectSkin(p.id)
  preview = @(_) previewSkin()
  favorite = @(_) toggleFavorite()
}

eventbus_subscribe("skinsPage.action", function(p) {
  let { openId = null, action } = p
  if (openId == null || openId != openParams.openId)
    return
  if (action == "hide") {
    isShown = false
    clearTimer(updateTree)
    return
  }
  if (action != "show") {
    if (isShown && state?.openId == openId && profile.get()?.inputBlocked == false)
      actions?[action](p)
    return
  }
  isShown = true
  if (state?.openId == openId && skinsPageScreen.get().openId == openId)
    return
  let { skins, totalReceived } = getSkinsList()
  showSkinsPageView(openId, skins, totalReceived)
})

add_event_listener("ItemsShopUpdate", function(_) {
  if (state == null)
    return
  let { skins, totalReceived } = getSkinsList()
  state.skins = skins
  state.totalReceived = totalReceived
  state.treeData = getSkinsTreeData(skins)
  setSkinsPageField("totalText", loc("profile/skins/totalReceived", { count = totalReceived }))
  publishFilters()
  updateTree()
})

function setSkinsOpenParams(openId, params) {
  clearTimer(updateTree)
  isShown = false
  state = null
  openParams = { openId, params }
}

return freeze({ setSkinsOpenParams })
