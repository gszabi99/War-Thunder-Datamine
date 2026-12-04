from "dagor.workcycle" import defer
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById, getUnlocksByTypeInBlkOrder
from "%scripts/unlocks/favoriteUnlocks.nut" import toggleUnlockFavButton, initUnlockFavInContainer
from "%scripts/unlocks/unlocksState.nut" import getUnlockCondsDescByCfg, getUnlockMultDescByCfg, getUnlockMainCondDescByCfg, buildConditionsConfig, getUnlockableMedalImage
from "%scripts/unlocks/unlocksViewModule.nut" import buildUnlockDesc
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/unlocks/unlocksModule.nut" import isUnlockVisible, isUnlockOpened, getUnlockRewardText
from "%scripts/unlocks/battleTasksState.nut" import isBattleTask
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/countries/countriesCustomization.nut" import getCountryOverride
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "string" import format
from "dagor.workcycle" import setTimeout, clearTimer
from "%sqstd/string.nut" import utf8ToLower
from "%sqstd/datablock.nut" import copyParamsToTable
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_library.nut" import *

let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const SELECTED_MEDAL_SAVE_ID = "wnd/selectedMedal"


function getMedalsByCountry(player, isOwnStats) {
  let isMedalUnlocked = isOwnStats ? @(name) isUnlockOpened(name, UNLOCKABLE_MEDAL)
    : @(name) player?.unlocks.medal[name] != null
  let medals = {}
  local totalReceived = 0
  foreach (cb in getUnlocksByTypeInBlkOrder("medal")) {
    let name = cb.getStr("id", "")
    if (!isUnlockVisible(cb) || isBattleTask(cb))
      continue

    let country = cb.getStr("country", "")
    if (country == "")
      continue
    let unlocked = isMedalUnlocked(name)
    if (cb?.hideUntilUnlocked && !unlocked)
      continue

    let item = {
      id = name
      unlocked
      image = getUnlockableMedalImage(name, true)
      searchName = utf8ToLower(loc($"{name}/name"))
      searchId = utf8ToLower(name)
    }
    if (item.unlocked)
      totalReceived++
    if (country not in medals)
      medals[country] <- []
    medals[country].append(item)
  }
  return { medals, totalText = loc("profile/medals/totalReceived", { count = totalReceived }) }
}


function getMedalDescView(name, withProgress) {
  let unlock = getUnlockById(name)
  if (!unlock)
    return null

  let config = buildUnlockDesc(buildConditionsConfig(unlock))
  let rewardText = getUnlockRewardText(name)
  let progressData = withProgress ? config.getProgressBarData() : null
  return {
    title = loc($"{name}/name")
    image = getUnlockableMedalImage(name, true)
    unlockProgress = progressData?.value ?? 0
    hasProgress = progressData?.show ?? false
    mainCond = getUnlockMainCondDescByCfg(config, { showSingleStreakCondText = true })
    multDesc = getUnlockMultDescByCfg(config)
    conds = getUnlockCondsDescByCfg(config)
    rewardText = rewardText != "" ? rewardText : null
  }
}


function loadMedalSelection() {
  let blk = loadLocalAccountSettings(SELECTED_MEDAL_SAVE_ID)
  let selected = blk == null ? {} : copyParamsToTable(blk)
  selected.country <- selected?.country ?? profileCountrySq.get()
  return selected
}

let saveMedalSelection = @(selected) saveLocalAccountSettings(SELECTED_MEDAL_SAVE_ID, selected)


function chooseMedal(country, medalId) {
  let selected = loadMedalSelection()
  selected.country <- country
  if (medalId != null)
    selected[country] <- medalId
  saveMedalSelection(selected)
}

function filterMedalsListFunc(medal, nameFilter) {
  if (nameFilter == "")
    return true

  let { searchId, searchName } = medal
  return searchId.indexof(nameFilter) != null || searchName.indexof(nameFilter) != null
}

let MedalsHandler = class (BaseGuiHandlerWT) {
  wndType          = handlerType.CUSTOM
  sceneBlkName     = "%gui/profile/medalsPage.blk"

  parent = null
  openParams = null
  applyFilterTimer = null
  medalNameFilter = ""
  player = null
  selectedMedal = null
  isOwnStats = false
  isPageFilling = false
  availableMedals = null

  function initScreen() {
    this.availableMedals = {}
    this.selectedMedal = loadMedalSelection()
    this.applyOpenParams()
    this.updateMedalsList()
  }

  function applyOpenParams() {
    if (this.openParams == null)
      return

    let { initCountry } = this.openParams
    if (initCountry == "")
      return

    this.selectedMedal.country = initCountry
    this.selectedMedal.$rawdelete(initCountry)
  }

  function updateMedalsList() {
    this.prepareMedalsCache()
    this.fillMedalsList()
  }

  function prepareMedalsCache() {
    this.availableMedals.clear()
    let { medals, totalText } = getMedalsByCountry(this.player, this.isOwnStats)
    let nameFilter = this.medalNameFilter
    foreach (country, items in medals) {
      let shownItems = items.filter(@(item) filterMedalsListFunc(item, nameFilter))
      shownItems.each(@(item) item.__update({ tag = "imgSelectable", imgClass = "profileMedals", focusBorder = true }))
      if (shownItems.len() > 0)
        this.availableMedals[country] <- shownItems
    }

    this.scene.findObject("total_received").setValue(totalText)
  }

  function getMedalCountries() {
    let countries = this.availableMedals
    return shopCountriesList.filter(@(c) countries?[c] != null)
  }

  function fillMedalsList() {
    this.showContent(this.availableMedals.len() > 0)

    if (this.availableMedals.len() == 0)
      return

    let view = { items = [] }
    let countries = this.getMedalCountries()

    local selectedIndex = 0

    foreach (country in countries) {
      let availableCountryMedals = this.availableMedals?[country] ?? []
      if (availableCountryMedals.len() == 0)
        continue
      let unlocked = availableCountryMedals.filter(@(v) v.unlocked).len()
      let total = availableCountryMedals.len()

      view.items.append({
        id = country,
        text = loc(getCountryOverride(country)),
        objects = format("text {text:t='%s'}", $"{unlocked}/{total}")
      })

      if (this.selectedMedal.country == country)
        selectedIndex = view.items.len() - 1
    }

    let data = handyman.renderCached("%gui/commonParts/shopFilter.tpl", view)
    let pageList = this.scene.findObject("medals_list")
    this.guiScene.replaceContentFromText(pageList, data, data.len(), this)
    pageList.setValue(selectedIndex)
  }

  function applyMedalFilter(obj) {
    clearTimer(this.applyFilterTimer)
    this.medalNameFilter = utf8ToLower(obj.getValue())
    if(this.medalNameFilter == "") {
      this.updateMedalsList()
      return
    }

    let applyCallback = Callback(@() this.updateMedalsList(), this)
    this.applyFilterTimer = setTimeout(0.8, @() applyCallback())
  }

  function onFilterCancel(filterObj) {
    if (filterObj.getValue() != "")
      filterObj.setValue("")
    else if (this.parent != null)
      defer(function() { this?.goBack() }.bindenv(this.parent))
  }

  function onMedalsCountrySelect(obj) {
    let index = obj.getValue()
    this.isPageFilling = true
    this.guiScene.setUpdatesEnabled(false, false)

    local view = { items = [] }
    let country = obj.getChild(index).id
    this.selectedMedal.country <- country
    if (country not in this.selectedMedal)
      this.selectedMedal[country] <- null

    view.items = this.availableMedals[country]
    local data = handyman.renderCached("%gui/commonParts/imgFrame.tpl", view)

    let medalsObj = this.scene.findObject("medals_zone")
    this.guiScene.replaceContentFromText(medalsObj, data, data.len(), this)
    this.guiScene.setUpdatesEnabled(true, true)

    local selectedIndex = 0
    let selectedMedalName = this.selectedMedal[country]
    if (selectedMedalName != null)
      selectedIndex = view.items.findindex(@(v)v.id == selectedMedalName) ?? 0

    if (medalsObj.getValue() != selectedIndex)
      medalsObj.setValue(selectedIndex)
    else
      this.onMedalSelect(medalsObj)
    this.isPageFilling = false
  }

  function onMedalSelect(obj) {
    let idx = obj.getValue()
    let itemObj = idx >= 0 && idx < obj.childrenCount() ? obj.getChild(idx) : null
    let name = checkObj(itemObj) && itemObj?.id
    let view = name ? getMedalDescView(name, this.isOwnStats) : null
    if (view == null)
      return

    let descObj = this.scene.findObject("medals_desc")
    if (!checkObj(descObj))
      return

    if (!this.isPageFilling)
      this.selectedMedal[this.selectedMedal.country] <- name

    let markup = handyman.renderCached("%gui/profile/profileMedal.tpl", view)
    this.guiScene.setUpdatesEnabled(false, false)
    this.guiScene.replaceContentFromText(descObj, markup, markup.len(), this)
    this.updateUnlockFav(name, descObj)
    this.guiScene.setUpdatesEnabled(true, true)

    saveMedalSelection(this.selectedMedal)
  }

  function updateUnlockFav(name, objDesc) {
    initUnlockFavInContainer(name, objDesc)
  }

  function unlockToFavorites(obj) {
    toggleUnlockFavButton(obj)
  }

  function showContent(visible) {
    showObjById("content", visible, this.scene)
    showObjById("empty_text", !visible, this.scene)
  }

  function onEventUnlocksCacheInvalidate(_p) {
    if (!isProfileReceived.get())
      return
    this.updateMedalsList()
  }

  function onEventRegionalUnlocksChanged(_p) {
    this.updateMedalsList()
  }

}

register_gui_handler("MedalsHandler", MedalsHandler)

return freeze({
  openMedalsPage = @(params = {}) handlersManager.loadHandler(MedalsHandler, params)
  getMedalsByCountry
  getMedalDescView
  loadMedalSelection
  chooseMedal
})
