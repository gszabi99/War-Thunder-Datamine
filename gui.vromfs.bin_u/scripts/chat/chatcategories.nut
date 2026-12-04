import "%scripts/g_listener_priority.nut" as g_listener_priority
import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/wndLib/multiSelectMenu.nut" import openMultiSelectMenu
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler, broadcastEvent
from "%sqstd/datablock.nut" import convertBlk
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%scripts/dagui_library.nut" import *

let { GUI } = require("%scripts/utils/configs.nut")

const SEARCH_CATEGORIES_SAVE_ID = "chat/searchCategories"

local chatDefaultCategoryName = ""
let getChatDefaultCategoryName = @() chatDefaultCategoryName
function setChatDefaultCategoryName(v) { chatDefaultCategoryName = v }

let chatCategoriesList = {}
let chatCategoriesListSorted = []
let searchChatCategories = []

let g_chat_categories = {
  list = chatCategoriesList
  listSorted = chatCategoriesListSorted
  searchCategories = searchChatCategories
  getChatDefaultCategoryName
  setChatDefaultCategoryName
}

g_chat_categories.isEnabled <- function isEnabled() {
  return chatCategoriesList.len() > 0 && hasFeature("ChatThreadCategories")
}

g_chat_categories.onEventLoginComplete <- function onEventLoginComplete(_p) {
  this.initThreadCategories()
}

g_chat_categories.initThreadCategories <- function initThreadCategories() {
  chatCategoriesList.clear()
  chatCategoriesListSorted.clear()
  searchChatCategories.clear()
  setChatDefaultCategoryName("")

  let guiBlk = GUI.get()
  let listBlk = guiBlk?.chat_categories
  if (!u.isDataBlock(listBlk))
    return

  let total = listBlk.blockCount()
  for (local i = 0; i < total; i++) {
    let cBlk = listBlk.getBlock(i)
    let name = cBlk.getBlockName()
    let category = convertBlk(cBlk)
    category.id <- name
    chatCategoriesList[name] <- category
    chatCategoriesListSorted.append(category)

    if (cBlk?.isDefault == true || getChatDefaultCategoryName() == "")
      setChatDefaultCategoryName(name)
  }

  this.loadSearchCategories()
}

g_chat_categories.loadSearchCategories <- function loadSearchCategories() {
  let blk = loadLocalAccountSettings(SEARCH_CATEGORIES_SAVE_ID)
  if (u.isDataBlock(blk)) {
    foreach (cat in chatCategoriesListSorted)
      if (blk?[cat.id])
        searchChatCategories.append(cat.id)
  }
  if (!searchChatCategories.len())
    searchChatCategories.replace(chatCategoriesListSorted.map(function(c) { return c.id }))
}

g_chat_categories.saveSearchCategories <- function saveSearchCategories() {
  local blk = null
  if (!this.isSearchAnyCategory()) {
    blk = DataBlock()
    foreach (catName in searchChatCategories)
      blk.addParam(catName, true)
  }
  saveLocalAccountSettings(SEARCH_CATEGORIES_SAVE_ID, blk)
}

g_chat_categories.getSearchCategoriesLList <- function getSearchCategoriesLList() {
  return searchChatCategories
}

g_chat_categories.isSearchAnyCategory <- function isSearchAnyCategory() {
  return searchChatCategories.len() == 0 || searchChatCategories.len() >= chatCategoriesList.len()
}

g_chat_categories.getCategoryNameText <- function getCategoryNameText(categoryName) {
  return loc($"chat/category/{categoryName}")
}

g_chat_categories.getSearchCategoriesText <- function getSearchCategoriesText() {
  return this.isSearchAnyCategory() ? loc("chat/allCategories")
    : ", ".join(searchChatCategories.map(@(cName) g_chat_categories.getCategoryNameText(cName)), true)
}

g_chat_categories.fillCategoriesListObj <- function fillCategoriesListObj(listObj, selCategoryName, handler) {
  if (!checkObj(listObj))
    return

  let view = {
    optionTag = "option"
    options = []
  }
  local selIdx = -1
  foreach (idx, category in chatCategoriesListSorted) {
    let name = category.id
    if (name == selCategoryName)
      selIdx = idx

    view.options.append({
      text = this.getCategoryNameText(name)
      enabled = true
    })
  }

  let data = handyman.renderCached(("%gui/options/spinnerOptions.tpl"), view)
  listObj.getScene().replaceContentFromText(listObj, data, data.len(), handler)

  if (selIdx >= 0)
    listObj.setValue(selIdx)
}

g_chat_categories.getSelCategoryNameByListObj <- function getSelCategoryNameByListObj(listObj, defValue) {
  if (!checkObj(listObj))
    return defValue

  let category = chatCategoriesListSorted?[listObj.getValue()]
  if (category)
    return category.id
  return defValue
}

g_chat_categories.openChooseCategoriesMenu <- function openChooseCategoriesMenu(align = "top", alignObj = null) {
  if (!this.isEnabled())
    return

  let optionsList = []
  let curCategories = this.getSearchCategoriesLList()
  foreach (cat in chatCategoriesListSorted)
    optionsList.append({
      text = this.getCategoryNameText(cat.id)
      value = cat.id
      selected = isInArray(cat.id, curCategories)
    })

  openMultiSelectMenu({
    list = optionsList
    onFinalApplyCb = function(values) { g_chat_categories._setSearchCategories(values) }
    align = align
    alignObj = alignObj
  })
}

g_chat_categories._setSearchCategories <- function _setSearchCategories(newValues) {
  searchChatCategories.replace(newValues)
  this.saveSearchCategories()
  broadcastEvent("ChatSearchCategoriesChanged")
}

subscribe_handler(g_chat_categories, g_listener_priority.DEFAULT_HANDLER)
if (hasFullLoginState.get()) 
  g_chat_categories.initThreadCategories()
return { g_chat_categories }