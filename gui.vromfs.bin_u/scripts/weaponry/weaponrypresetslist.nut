


from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryPresetsParams.nut" import sortPresetsList, setFavoritePresets
from "%scripts/weaponry/weaponryVisual.nut" import getWeaponItemViewParams
from "%scripts/weaponry/weaponryPresets.nut" import CHAPTER_NEW_IDX, CHAPTER_FAVORITE_IDX, CHAPTER_ORDER, isCustomPreset
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "types" import String
import "DataBlock" as DataBlock

const MY_FILTERS = "weaponry_presets/filters"

let FILTER_OPTIONS = ["Favorite", "Available", 1, 2, 3, 4]

let loadPresetFilters = @(unitName)
  loadLocalAccountSettings($"{MY_FILTERS}/{unitName}", DataBlock()).getAllByName("array")
let savePresetFilters = @(unitName, filterStates) saveLocalAccountSettings($"{MY_FILTERS}/{unitName}", filterStates)
let hasAvailablePresets = @(presets) presets.findvalue(@(p) p.isEnabled) != null

function getPresetsByRanks(presets) {
  let res = {}
  foreach (p in presets)
    res[p.rank] <- (res?[p.rank] ?? []).append(p)
  return res
}

function getPresetFilterTypes(presetsByRanks, hasFavorites, presets) {
  let hasAvailables = hasAvailablePresets(presets)
  let res = {}
  foreach (idx, key in FILTER_OPTIONS) {
    let isRank = !(key instanceof String)
    if ((isRank && !presetsByRanks?[key]))
      continue

    let id = $"f_{key}"
    res[id] <- {
      id    = id
      idx   = idx
      isDisable = (key == FILTER_OPTIONS[0] && !hasFavorites)
        || (key == FILTER_OPTIONS[1] && !hasAvailables)
      text  = isRank ? $"{loc("conditions/rank")} {get_roman_numeral(key)}"
        : loc($"mainmenu/only{key}")
    }
  }
  return res
}

function getPresetFiltersView(filterTypes, filterStates) {
  let view = { checkbox = [] }
  foreach (key, inst in filterTypes)
    view.checkbox.append({
      id = inst.id
      idx = inst.idx
      text = inst.text
      isDisable = inst.isDisable
      value = !inst.isDisable && filterStates.findindex(@(v) v == key) != null
    })
  view.checkbox.sortby("idx")
  return [view]
}


function filterPresets(curPresets, allPresets, presetsByRanks, filterStates, hasFavorites) {
  local presets = curPresets
  local isFavorite = false
  local isAvailable = false
  local shown = []
  
  
  foreach (inst in filterStates) {
    if (inst != "f_Favorite" && inst != "f_Available") {
      let p = presetsByRanks?[inst.split("f_")[1].tointeger()]
      if (p != null)
       shown.extend(p)
    }
    else {
      isFavorite = inst == "f_Favorite" || isFavorite
      isAvailable = inst == "f_Available" || isAvailable
    }
  }

  if (shown.len() == 0 || !isFavorite || !isAvailable) {
    presets = allPresets
    
    shown = shown.len() == 0 ? (clone presets) : shown
  }
  if (isFavorite || isAvailable) {
    
    let hasAvailables = hasAvailablePresets(presets)
    let filterFunc = @(p)
      (!isFavorite || !hasFavorites || p.chapterOrd == CHAPTER_FAVORITE_IDX)
        && (!isAvailable || !hasAvailables || p.isEnabled)
    shown = shown.filter(filterFunc)
    presets = presets.filter(filterFunc)
  }
  shown.sort(sortPresetsList)
  return { presets, shown }
}

function toggleFavoritePreset(unitName, preset, favoriteArr) {
  let isFavorite = preset.chapterOrd == CHAPTER_FAVORITE_IDX
  let chapterOrd = !isFavorite ? CHAPTER_FAVORITE_IDX
    : isCustomPreset(preset) ? CHAPTER_NEW_IDX
    : CHAPTER_ORDER.findindex(@(p) p == preset.purposeType)
  if (isFavorite) {
    let idx = favoriteArr.findindex(@(id) id == preset.name)
    if (idx != null)
      favoriteArr.remove(idx)
  }
  else
    favoriteArr.append(preset.name)
  setFavoritePresets(unitName, favoriteArr)
  preset.chapterOrd = chapterOrd
}


function getPresetRows(unit, shown, presets, chosenIdx, itemParams, presetTextWidth, actionBtnText) {
  let presetIdxToChildIdx = {}
  let res = []
  local curChapterOrd = 0
  foreach (preset in shown) {
    if (curChapterOrd != preset.chapterOrd) {
      curChapterOrd = preset.chapterOrd
      res.append({
        isCollapsable = true
        chapterName = loc($"weapons/purposeType/{CHAPTER_ORDER[curChapterOrd]}")
      })
    }

    let params = itemParams ?
      itemParams.__merge({ visualDisabled = !preset.isEnabled }) : {}
    params.__update({
        collapsable = true
        showButtons = true
        actionBtnText
      })
    let idx = presets.findindex(@(p) p.name == preset.name) ?? 0
    presetIdxToChildIdx[idx] <- res.len()
    let wpParams = getWeaponItemViewParams($"item_{idx}", unit, preset.weaponPreset, params).__update({
      presetTextWidth
      isTypeNone = preset.purposeType == "NONE"
      tiersView = preset.tiersView.map(@(t) {
        tierId        = t.tierId
        img           = t?.img ?? ""
        tierTooltipId = !showConsoleButtons.get() ? t?.tierTooltipId : null
        isActive      = t?.isActive || "img" in t
      })
    })
    res.append({
      presetId  = idx
      chosen = idx == chosenIdx ? "yes" : "no"
      weaponryItem = wpParams
    })
  }

  local hasDifferentCost = false
  local prevCostText = ""
  foreach (resData in res) {
    if (resData?.weaponryItem.isBlockedByRestrictions ?? false)
      continue
    let currentCostText = resData?.weaponryItem.spawnScoreCost
    if (currentCostText == null)
      continue
    if (prevCostText != "" && prevCostText != currentCostText) {
      hasDifferentCost = true
      break
    }
    prevCostText = currentCostText
  }
  if (!hasDifferentCost)
    foreach (resData in res)
      if (resData?.weaponryItem && !resData.weaponryItem.isBlockedByRestrictions)
        resData.weaponryItem.nameTextWithPrice = resData.weaponryItem.nameText

  return { rows = res, presetIdxToChildIdx }
}

return freeze({
  loadPresetFilters
  savePresetFilters
  hasAvailablePresets
  getPresetsByRanks
  getPresetFilterTypes
  getPresetFiltersView
  filterPresets
  toggleFavoritePreset
  getPresetRows
})
