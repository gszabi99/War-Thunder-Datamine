import "DataBlock" as DataBlock
from "%scripts/selectionWindow.nut" import openSelectionWindow
from "%scripts/unlocks/unlocksCache.nut" import getUnlocksByTypeInBlkOrder, getUnlockById
from "%scripts/unlocks/unlocksModule.nut" import isUnlockOpened
from "%scripts/unlocks/unlocksState.nut" import getUnlockableMedalImage, getUnlockNameText
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID
from "%sqstd/underscore.nut" import isArray
from "%sqstd/string.nut" import utf8ToLower
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_library.nut" import *

let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

const MEDALS_SLOTS_COUNT = 10
const MEDALIST_EDIT_CONTAINER_ID = "medalist_container_edit"
const DEF_MEDAL_SIZE = "166@sf/@pf"

let medalSizeConfig = [
  {
    minCount = 8
    medalSize = "112@sf/@pf"
  },
  {
    minCount = 3
    medalSize = "146@sf/@pf"
  }
]

local filtersData = {}

let getMedalTooltip = @(medalData) getTooltipType("UNLOCK").getTooltipId(medalData.id, {needTitle = false, hideAward = true})

function createMedalViewItem(name) {
  let unlock = getUnlockById(name)
  return {
    id = name
    enabled = true
    lowerName = utf8ToLower(getUnlockNameText(UNLOCKABLE_MEDAL, name))
    country = unlock.country
    image = getUnlockableMedalImage(name)
  }
}

function searchMedal(medals, searchString) {
  let lowerSearchString = searchString.tolower()
  return medals.filter(@(medal) medal.lowerName.contains(lowerSearchString))
}

function onChangeFilterItem(objId, _typeName, value) {
  if ([RESET_ID, SELECT_ALL_ID].contains(objId))
    foreach (inst in filtersData.countries)
      inst.value = objId == SELECT_ALL_ID
  else
    filtersData.countries[objId].value = value
}

function filterMedal(medal) {
  foreach (country in filtersData.countries)
    if (country.value)
      return filtersData.countries[medal.country].value
  return true
}

function updateMedalsFilter(medals) {
  let filters = {countries = {}}

  foreach (medal in medals) {
    let country = medal.country
    if (country == null || filters.countries?[country] != null)
      continue

    filters.countries[country] <- {
      id = country, value = filtersData?.countries[country].value ?? false,
      text = loc(country), objId = country,
      image = getCountryIcon(country), imageAspectRatio = 0.66,
      idx = shopCountriesList.findindex(@(id) id == country) ?? -1
    }
  }
  filtersData = filters
}

function getFiltersView() {
  let res = []
  let view = { checkbox = [] }
  foreach (country in filtersData.countries)
    view.checkbox.append(country)

  view.checkbox.sortby("idx")
  if (view.checkbox.len() > 0)
    view.checkbox.top().isLastCheckBox <- true
  res.append(view)
  return res
}


function getMedalsStats(playerStats) {
  let unlockedMedals = playerStats?.unlocks.medal
  let allMedals = getUnlocksByTypeInBlkOrder("medal")

  local totalCount = 0
  if (unlockedMedals != null) {
    foreach (medal in allMedals) {
      if (medal?.hideUntilUnlocked && !isUnlockOpened(medal.id, UNLOCKABLE_MEDAL))
        continue
      totalCount++
    }
    return {totalCount, gained = unlockedMedals.len()}
  }

  local gained = 0
  foreach (medal in allMedals) {
    if (medal?.hideUntilUnlocked && !isUnlockOpened(medal.id, UNLOCKABLE_MEDAL))
      continue
    totalCount++
    if (medal?.country != null && isUnlockOpened(medal.id, UNLOCKABLE_MEDAL))
      gained++
  }

  return {totalCount, gained}
}

function getMedalsForSelect(playerStats, terseInfo) {
  local unlockedMedals = playerStats?.unlocks.medals
  let medalsData = []
  if (unlockedMedals != null) {
    foreach (medal in unlockedMedals)
      if (!terseInfo.showcase?.medals.contains(medal))
        medalsData.append(createMedalViewItem(medal))
    return medalsData
  }

  let allMedals = getUnlocksByTypeInBlkOrder("medal")
  foreach (medal in allMedals)
    if (medal?.country != null && !terseInfo.showcase?.medals.contains(medal.id) && isUnlockOpened(medal.id, UNLOCKABLE_MEDAL))
      medalsData.append(createMedalViewItem(medal.id))

  return medalsData
}

let medalist = {
  hasGameMode = false
  terseName = "medalist"
  locName = "medalist/name"
  tplName = "%gui/profile/showcase/medalist.tpl"
  hasOnlySecondTitle = true
  getSecondTitle = @(_terseInfo) loc("medalist/name")
  editSlot = function(p, terseInfo, playerStats, updated) {
    let slotIdx = p.idx
    let list = terseInfo.showcase.medals
    if (slotIdx < 0 || slotIdx >= MEDALS_SLOTS_COUNT)
      return
    let medals = getMedalsForSelect(playerStats, terseInfo)
    updateMedalsFilter(medals)
    function onApplyFunc(item) {
      if (list.len() <= slotIdx)
        list.resize(slotIdx + 1, "")
      list[slotIdx] = item?.id ?? ""
      updated()
    }
    openSelectionWindow({
      items = medals, itemsCountX = 8, itemsCountY = 6, title = loc("mainmenu/btnMedal")
      hasDeleteBtn = (list?[slotIdx] ?? "") != "", getTooltip = getMedalTooltip,
      getFiltersView = medals.len() > 0 ? getFiltersView : null, filterFn = filterMedal,
      sizeX = "100@sf/@pf", sizeY = "100@sf/@pf", spaceX = "10@sf/@pf", spaceY = "10@sf/@pf",
      onChangeFilterItem, searchFn = searchMedal
    }, onApplyFunc)
  }
  canBeSaved = function(terseInfo) {
    let hasSelectedMedal = (terseInfo.showcase?.medals.filter(@(m) m != "").len() ?? 0) > 0
    if (!hasSelectedMedal)
      showInfoMsgBox(loc("msg/warning_select_medal"))

    return hasSelectedMedal
  }
  getSaveData = function(terseInfo) {
    let data = DataBlock()
    data.addParam("showcaseType", "medalist")
    if (terseInfo.showcase?.medals != null)
      foreach (medal in terseInfo.showcase.medals)
        data.addParam("medals", medal)

    return data
  }
  getView = function(_showcase, playerStats, terseInfo, viewParams = null) {
    let { scale = 1 } = viewParams
    if (terseInfo.showcase?.medals && !isArray(terseInfo.showcase.medals))
      terseInfo.showcase.medals = [terseInfo.showcase.medals]
    if (terseInfo.showcase?.medals == null)
      terseInfo.showcase.medals <- []

    let medals = terseInfo.showcase.medals
    let editableSlots = []
    local medalsCount = 0

    let medalsView = []
    for (local i = 0; i < MEDALS_SLOTS_COUNT; i++) {
      let slot = {slotId = i}
      editableSlots.append(slot)
      let medal = medals?[i]
      if (medal == null || medal == "")
        continue
      let image = getUnlockableMedalImage(medal, true)
      let tooltipId = getMedalTooltip({id = medal})
      medalsView.append({image, tooltipId})
      medalsCount = medalsCount + 1
      slot.image <- getUnlockableMedalImage(medal)
      slot.medal <- medal
      slot.tooltipId <- tooltipId
    }

    let { medalSize = DEF_MEDAL_SIZE } = medalSizeConfig.findvalue(@(v) medalsCount > v.minCount)
    let medalsStats = getMedalsStats(playerStats)
    return { medalsView, medalSize,
      scale, editableSlots, width = "112@sf/@pf", height = "112@sf/@pf",
      medalsStats = $"{medalsStats.gained}/{medalsStats.totalCount}", containerId = MEDALIST_EDIT_CONTAINER_ID
    }
  }
}

return {
  medalist
}