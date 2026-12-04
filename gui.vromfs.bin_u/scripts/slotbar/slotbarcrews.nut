from "unit" import get_player_unit_name, is_player_unit_alive
from "%scripts/dagui_natives.nut" import is_crew_slot_was_ready_at_host, get_crew_slot_cost
from "guiRespawn" import getAvailableRespawnBases, isRespawnScreen
from "%scripts/dagui_library.nut" import *
from "%scripts/money.nut" import Cost
from "%scripts/unit/unitStatus.nut" import isRequireUnlockForUnit
from "%scripts/unit/unitBitStatus.nut" import getBitStatus
from "%scripts/unit/unitInfo.nut" import bit_unit_status
from "%scripts/slotbar/slotbarState.nut" import isUnitUnlockedInSlotbar
from "%scripts/slotbar/slotbarStateData.nut" import isCountrySlotbarHasUnits, getSelectedCrews
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/shop/shopCountriesList.nut" import getShopVisibleCountries
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/slotbar/slotbarView.nut" import isUnitEnabledForSlotbar
from "%scripts/firstChoice/firstChoice.nut" import getUnlockedCountries, isCountryAvailable
from "%scripts/gameModes/gameModeManagerState.nut" import getGameModeById
from "%scripts/crew/crew.nut" import getCrewUnit, getCrew
from "%scripts/slotbar/crewsList.nut" import isCrewListOverrided, getCrewsList
from "%scripts/matchingRooms/sessionLobbyState.nut" import canChangeCountry
from "%scripts/slotbar/slotbarPresetsHelpers.nut" import getCurrentSlotbarPreset, getPresetsListFromSlotbar
from "%scripts/slotbar/slotbarPresets/slotbarPresetsUtils.nut" import getGameModeIdByUnits



function getForcedCountry(slotbarParams) { 
  if (slotbarParams.singleCountry)
    return slotbarParams.singleCountry
  if (!canChangeCountry())
    return profileCountrySq.get()
  if (!slotbarParams.isCountryChoiceAllowed)
    return slotbarParams.customCountry || profileCountrySq.get()
  return null
}

function addCrewData(slotbarParams, list, params) {
  let crew = params?.crew
  let data = {
    crew = crew,
    unit = null,
    isUnlocked = true,
    status = bit_unit_status.owned
    idInCountry = crew?.idInCountry ?? -1 
    idCountry = crew?.idCountry ?? -1         
  }.__update(params)

  data.crewIdVisible <- data?.crewIdVisible ?? list.len()

  let canSelectEmptyCrew = slotbarParams.shouldSelectCrewRecruit
    || !slotbarParams.needActionsWithEmptyCrews
    || (crew?.country != null && !isCountrySlotbarHasUnits(crew.country) && data.idInCountry == 0)
  data.isSelectable <- data?.isSelectable
    ?? ((data.isUnlocked || !slotbarParams.shouldSelectAvailableUnit) && (canSelectEmptyCrew || data.unit != null))
  let isControlledUnit = !isRespawnScreen()
    && is_player_unit_alive()
    && get_player_unit_name() == data.unit?.name
  if (slotbarParams.haveRespawnCost
      && data.isSelectable
      && data.unit
      && slotbarParams.totalSpawnScore >= 0
      && (slotbarParams.totalSpawnScore < data.unit.getSpawnScore()
        || slotbarParams.totalSpawnScore < data.unit.getMinimumSpawnScore())
      && !isControlledUnit)
    data.isSelectable = false

  if (data.isSelectable && data.unit && !(slotbarParams.missionRules?.canRespawnOnUnitByRageTokens(data.unit) ?? true))
    data.isSelectable = false

  list.append(data)
  return data
}

function getUnitStatus(slotbarParams, unit, crew, country, customGameMode = null) {
  let isUnlocked = (!slotbarParams.needCheckUnitUnlock || !isRequireUnlockForUnit(unit))
    && isUnitUnlockedInSlotbar(unit, crew, country, slotbarParams.missionRules, true)
  if (unit == null)
    return {
      status = bit_unit_status.empty
      isUnlocked
    }

  if (!isUnlocked)
    return {
      status = bit_unit_status.locked
      isUnlocked
    }
  if (!is_crew_slot_was_ready_at_host(crew.idInCountry, unit.name, false))
    return {
      status = bit_unit_status.broken
      isUnlocked
    }

  local disabled = !isUnitEnabledForSlotbar(unit, slotbarParams, customGameMode)
  if (slotbarParams.checkRespawnBases)
    disabled = disabled || !getAvailableRespawnBases(unit.tags).len()
  if (disabled)
    return {
      status = bit_unit_status.disabled
      isUnlocked
    }

  return {
    status = getBitStatus(unit)
    isUnlocked
  }
}

function getCrewUnitInPreset(crew, preset) {
  let crewIndex = preset.crews.indexof(crew.id)
  if (crewIndex == null)
    return null
  let unitName = preset.units[crewIndex]
  return getAircraftByName(unitName)
}

function gatherVisibleCrewsConfig(slotbarParams, onlyForCountryIdx = null, presetIdx = null) {
  let res = []
  let country = getForcedCountry(slotbarParams)
  let needNewSlot = !isCrewListOverrided.get() && slotbarParams.showNewSlot
  let needShowLockedSlots = slotbarParams.missionRules == null || slotbarParams.missionRules.needShowLockedSlots
  let needEmptySlot = !isCrewListOverrided.get() && needShowLockedSlots && slotbarParams.showEmptySlot

  let crewsListFull = getCrewsList()
  for (local c = 0; c < crewsListFull.len(); c++) {
    if (onlyForCountryIdx != null && onlyForCountryIdx != c)
      continue

    let visibleCountries = slotbarParams.countriesToShow ?? getShopVisibleCountries()
    let listCountry = crewsListFull[c].country
    if ((slotbarParams.singleCountry != null && slotbarParams.singleCountry != listCountry)
      || visibleCountries.indexof(listCountry) == null
      || (!needEmptySlot && !isCountrySlotbarHasUnits(listCountry)))
      continue

    let countryData = {
      country = listCountry
      id = c
      isEnabled = !country || country == listCountry
      crews = []
    }
    res.append(countryData)

    if (!countryData.isEnabled)
      continue

    let curPreset = presetIdx != null ? getPresetsListFromSlotbar(listCountry)?[presetIdx] : getCurrentSlotbarPreset(listCountry)

    local customGameMode = null
    if (presetIdx != null) {
      let curPresetGameModeId = curPreset?.gameModeId ?? ""
      let customGameModeId = curPresetGameModeId != "" ? curPresetGameModeId : getGameModeIdByUnits(curPreset?.units ?? [])
      customGameMode = getGameModeById(customGameModeId)
    }

    local crewInSlots = curPreset?.crewInSlots ?? []
    if (!needEmptySlot)
      crewInSlots = crewInSlots.filter(@(id) curPreset?.crews.contains(id) ?? false)

    let crewsList = crewsListFull[c].crews
    foreach (idx, crew in crewsList) {
      let unit = presetIdx != null ? getCrewUnitInPreset(crew, curPreset) : getCrewUnit(crew)

      if (!unit && !needEmptySlot)
        continue
      let unitName = unit?.name ?? ""
      let { isUnlocked, status } = getUnitStatus(slotbarParams, unit, crew, country, customGameMode)
      let isUnitForcedVisible = slotbarParams.missionRules && slotbarParams.missionRules.isUnitForcedVisible(unitName)
      let isUnitForcedHiden = slotbarParams.missionRules && slotbarParams.missionRules.isUnitForcedHiden(unitName)
      let isUnitEnabledByRandomGroups = !slotbarParams.missionRules || slotbarParams.missionRules.isUnitEnabledByRandomGroups(unitName)
      let isAllowedByLockedSlots = isUnitForcedVisible || needShowLockedSlots
        || status == bit_unit_status.owned || status == bit_unit_status.empty
      if (unit && (!isAllowedByLockedSlots || !isUnitEnabledByRandomGroups || isUnitForcedHiden))
        continue

      let crewIdVisible = needShowLockedSlots ? (crewInSlots.indexof(crew.id) ?? idx) : null
      let addCrewDataConfig = { crew = crew, unit = unit, isUnlocked = isUnlocked, status = status, crewIdVisible }
      let canSelectUnitOnMapScreen = !isRespawnScreen() && is_player_unit_alive() && get_player_unit_name() == unitName
      if (canSelectUnitOnMapScreen)
        addCrewDataConfig.__update({ isSelectable = true })
      addCrewData(slotbarParams, countryData.crews, addCrewDataConfig)
    }

    if (!needNewSlot)
      continue

    let slotCostTbl = get_crew_slot_cost(listCountry)
    if (!slotCostTbl || (slotCostTbl.costGold > 0 && !hasFeature("SpendGold")))
      continue

    addCrewData(slotbarParams, countryData.crews,
      { idInCountry = crewsList.len()
        idCountry = c
        cost = Cost(slotCostTbl.cost, slotCostTbl.costGold)
      })
  }
  return res
}


function calcSelectedCrewData(slotbarParams, crewsConfig) {
  let forcedCountry = getForcedCountry(slotbarParams)
  local unitShopCountry = forcedCountry || profileCountrySq.get()
  local curUnit = getPlayerCurUnit()
  local curCrewId = slotbarParams.crewId

  if (!forcedCountry && !curCrewId) {
    let unlockedCountries = getUnlockedCountries()
    if (!isCountryAvailable(unitShopCountry) && unlockedCountries.len() > 0)
      unitShopCountry = unlockedCountries[0]
    if (curUnit && curUnit.shopCountry != unitShopCountry)
      curUnit = null
  }
  else if (forcedCountry && slotbarParams.curSlotIdInCountry >= 0) {
    let curCrew = getCrew(slotbarParams.curSlotCountryId, slotbarParams.curSlotIdInCountry, slotbarParams.singleCountry)
    if (curCrew)
      curCrewId = curCrew.id
  }

  if (curCrewId || slotbarParams.shouldSelectCrewRecruit)
    curUnit = null

  local isFoundCurUnit = false
  local selCrewData = null
  foreach (countryData in crewsConfig) {
    if (!countryData.isEnabled)
      continue

    
    local firstAvailableCrewData = null
    let { country } = countryData
    let selCrewidInCountry = getSelectedCrews(country)
    foreach (crewData in countryData.crews) {
      let crew = crewData.crew
      let unit = crewData.unit
      let isSelectable = crewData.isSelectable
      if ((crew?.id != null && curCrewId == crew.id)
        || (unit && unit == curUnit)
        || (!crew && slotbarParams.shouldSelectCrewRecruit)) {
        selCrewData = crewData
        isFoundCurUnit = true
        if (isSelectable)
          break
      }

      if (isSelectable
        && (!firstAvailableCrewData || selCrewidInCountry == crew?.idInCountry))
        firstAvailableCrewData = crewData
    }

    if (isFoundCurUnit && selCrewData.isSelectable)
      break

    if (firstAvailableCrewData
        && (!selCrewData || !selCrewData.isSelectable || unitShopCountry == countryData.country))
      selCrewData = firstAvailableCrewData

    if (!selCrewData && countryData.crews.len())
      selCrewData = countryData.crews[0] 
  }

  return selCrewData
}

return freeze({
  getForcedCountry
  addCrewData
  getUnitStatus
  gatherVisibleCrewsConfig
  calcSelectedCrewData
})
