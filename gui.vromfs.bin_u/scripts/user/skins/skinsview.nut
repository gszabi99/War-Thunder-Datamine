import "DataBlock" as DataBlock
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/customization/skinUtils.nut" import getPlaneBySkinId
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitCountry
from "%scripts/customization/decoratorGetters.nut" import getDecoratorById
from "%scripts/unlocks/unlocksState.nut" import getUnlockCondsDescByCfg, getLocForBitValues, getUnlockMultDescByCfg, getUnlockMainCondDescByCfg, buildConditionsConfig
from "%scripts/user/skins/skinsFilter.nut" import getSelectedFilters
from "%scripts/user/skins/skinsCache.nut" import getSkinsCache, isSkinVisible
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%sqstd/math.nut" import is_bit_set
from "%sqstd/string.nut" import utf8ToLower
from "%scripts/dagui_library.nut" import *
let { decoratorViewTypes } = require("%scripts/customization/decoratorViewType.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

local skinsLocalization = null
const SELECTED_SKIN_SAVE_ID = "wnd/selectedSkin"

function mkSkinFilter(nameFilter) {
  let search = utf8ToLower(nameFilter)
  let { bought = [], rank = [] } = getSelectedFilters()
  return @(skin) (search == "" || skin.searchSkinId.indexof(search) != null || skin.searchSkinName.indexof(search) != null)
    && (bought.len() == 0 || bought[0] == skin.isUnitBought)
    && (rank.len() == 0 || rank.contains(skin.rank))
}

function getSkinName(skinId) {
  if (skinsLocalization == null) {
    skinsLocalization = DataBlock()
    skinsLocalization.load("config/skins_localization.blk")
  }
  return loc(skinsLocalization?[skinId] ?? skinId)
}

function getUnitParamsFromSkinId(skinId) {
  let res = { unitCountry = "", unitType = "" }
  let unit = getAircraftByName(getPlaneBySkinId(skinId))
  if (unit == null)
    return res

  res.unitCountry = getUnitCountry(unit)
  res.unitType = unit.unitType.armyId
  return res
}

function getSkinsList() {
  let skins = []
  local totalReceived = 0
  foreach (skinId, skinData in getSkinsCache()) {
    let unitId = getPlaneBySkinId(skinId)
    let unitName = getUnitName(unitId)
    let skinName = getSkinName(skinId)
    if (!isSkinVisible(skinData))
      continue

    skins.append(skinData.__merge({
      unitName
      skinName
      searchSkinId = utf8ToLower(skinId)
      searchSkinName = utf8ToLower($"{unitName}{loc("ui/comma")}{skinName}")
    }))

    if (skinData.isUnlocked)
      totalReceived++
  }
  return { skins, totalReceived }
}

function getSkinsTreeData(skins) {
  let tree = {}

  foreach (skin in skins) {
    let country = skin.country
    let unitType = skin.unitType

    if (country not in tree)
      tree[country] <- {}
    if (unitType not in tree[country])
      tree[country][unitType] <- { unitType, sortOrder = skin.sortOrder }
  }

  let treeData = []
  foreach (country in shopCountriesList) {
    if (country not in tree)
      continue

    treeData.append({
      id = country
      itemText = $"#{country}"
      hidden = false
    })

    let unitTypes = tree[country].values().sortby("sortOrder")
    treeData.extend(unitTypes.map(@(unitType) {
      id = $"{country}/{unitType.unitType}"
      itemText = $"#mainmenu/{unitType.unitType}"
      hidden = false
    }))
  }

  return treeData
}

function getShownTreeIds(skins, nameFilter) {
  let matches = mkSkinFilter(nameFilter)
  let ids = []
  foreach (skin in skins) {
    if (!matches(skin))
      continue

    let { country, unitType } = skin
    if (!ids.contains(country))
      ids.append(country)

    let category = $"{country}/{unitType}"
    if (!ids.contains(category))
      ids.append(category)
  }
  return ids
}

function getCategorySkins(skins, category, nameFilter) {
  let matches = mkSkinFilter(nameFilter)
  return skins
    .filter(@(skin) (category == $"{skin.country}/{skin.unitType}") && matches(skin))
    .sortby("searchSkinName")
}

let getSkinShortDesc = @(skin) {
  id = skin.skinId
  skinName = $"{skin.unitName}{loc("ui/comma")}{skin.isRare ? colorize(skin.rarityColor, skin.skinName) : skin.skinName}"
  isUnlocked = skin.isUnlocked
}

let getSkinDescText = @(decor) "\n".join([
  decor.getDesc(),
  decor.getTypeDesc(),
  decor.getLocParamsDesc(),
  decor.getRestrictionsDesc(),
  decor.getLocationDesc(),
  decor.getTagsDesc()
], true)

function getSubUnlocksView(config) {
  if (!config)
    return null

  return getLocForBitValues(config.type, config.names)
    .map(function(name, i) {
      let isUnlocked = is_bit_set(config.curVal, i)
      let text = config?.compareOR && i > 0
        ? $"{loc("hints/shortcut_separator")}\n{name}"
        : name
      return {
        unlocked = isUnlocked ? "yes" : "no"
        text
      }
    })
}

function getSkinDescView(skin) {
  let name = skin.skinId
  let unlockBlk = getUnlockById(name)
  let config = unlockBlk ? buildConditionsConfig(unlockBlk) : null
  let progressData = config?.getProgressBarData()
  let decorator = getDecoratorById(name)

  return {
    skinName = decorator.getName()
    image = config?.image ?? decoratorViewTypes.SKINS.getImage(decorator)
    unlocked = skin.isUnlocked
    skinDesc = getSkinDescText(decorator)
    unlockProgress = progressData?.value
    hasProgress = progressData?.show
    skinPrice = decorator.getCostText()
    mainCond = getUnlockMainCondDescByCfg(config, { showSingleStreakCondText = true })
    multDesc = getUnlockMultDescByCfg(config)
    conds = getUnlockCondsDescByCfg(config)
    conditions = getSubUnlocksView(config)
    canAddFav = !!unlockBlk
  }
}

function getOpenSkinSelection(openParams) {
  if (openParams == null)
    return null

  local initCountry = openParams.initCountry
  local initUnitType = openParams.initUnitType
  let initSkinId = openParams.initSkinId

  if (initCountry == "" && initUnitType == "" && initSkinId != "") {
    let { unitCountry, unitType } = getUnitParamsFromSkinId(initSkinId)
    initCountry = unitCountry
    initUnitType = unitType
  }

  if (initCountry == "")
    return null

  return { category = initUnitType == "" ? initCountry : $"{initCountry}/{initUnitType}", skin = initSkinId }
}

let saveSkinSelection = @(category, skin) saveLocalAccountSettings(SELECTED_SKIN_SAVE_ID, { category, skin })

function loadSkinSelection() {
  let blk = loadLocalAccountSettings(SELECTED_SKIN_SAVE_ID)
  return blk == null ? null : { category = blk?.category, skin = blk?.skin }
}

return freeze({
  getSkinsList
  getSkinsTreeData
  getShownTreeIds
  getCategorySkins
  getSkinShortDesc
  getSkinDescView
  getOpenSkinSelection
  saveSkinSelection
  loadSkinSelection
})
