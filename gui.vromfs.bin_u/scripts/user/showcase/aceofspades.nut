from "%scripts/unit/unitsData.nut" import getAllUnits
import "DataBlock" as DataBlock
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagImg
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/dagui_library.nut" import *

let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")

let uTypes = [unitTypes.AIRCRAFT, unitTypes.TANK, unitTypes.SHIP, unitTypes.HELICOPTER, unitTypes.BOAT]
const whiteLineColor = "#05111111"
const disabledFlagColor = "#05222222"
const linePrefix = "ace_line_"
const showcaseContainerId = "ace_of_spades_container"
const eliteUnitsCountLabelId = "elite_units_count"
function getFlagAndEliteData(terseInfo, _playerStats) {
  let acedUnits = terseInfo.showcase?.aced_units

  let shortCountryNames = {}
  local eliteUnitsCount = 0
  let flags = {}

  foreach (country in shopCountriesList) {
    let countryShortName = country.split("_")[1]
    shortCountryNames[country] <- countryShortName
    local isCountryEnabled = false

    if (acedUnits != null)
      foreach (uType in uTypes) {
        let val = acedUnits?[uType.name][countryShortName] ?? 0
        if (val > 0) {
          isCountryEnabled = true
          eliteUnitsCount += acedUnits?[uType.name][countryShortName] ?? 0
        }
      }
    flags[countryShortName] <- isCountryEnabled ? "#FFFFFF" : disabledFlagColor
  }

  local totalSelectedCount = 0
  let isMyProfile = terseInfo?.uid
    ? terseInfo?.uid == userIdStr.get()
    : true
  if (isMyProfile) {
    let allUnits = getAllUnits()
    foreach (unit in allUnits) {
      let countryShortName = shortCountryNames?[unit.shopCountry]
      if (acedUnits?[unit.unitType.name][countryShortName] == null)
        continue
      if (unit.isBought() && unit.isInShop && unit.isVisibleInShop())
        totalSelectedCount = totalSelectedCount + 1
    }
  } else
    totalSelectedCount = terseInfo.showcase?.aced_units.filtered_total ?? 0

  return {flags, eliteCount = $"{eliteUnitsCount}/{totalSelectedCount}"}
}

function switchUnitSelection(isSelected, utypeName, country, terseInfo) {
  let valArray = isSelected ? terseInfo.showcase.aced_units_hidden : terseInfo.showcase.aced_units
  let targetArray = isSelected ? terseInfo.showcase.aced_units : terseInfo.showcase.aced_units_hidden

  let val = valArray?[utypeName][country]
  if (val == null)
    return
  if (targetArray?[utypeName] == null)
    targetArray[utypeName] <- {}
  targetArray[utypeName][country] <- val
  valArray[utypeName].$rawdelete(country)

}

let aceOfSpades = {
  hasGameMode = false
  terseName = "ace_of_spades"
  locName = "ace_of_spades/name"
  tplName = "%gui/profile/showcase/aceOfSpades.tpl"
  hasOnlySecondTitle = true
  getSecondTitle = @(_terseInfo) loc("ace_of_spades/name")
  editSlot = function(p, terseInfo, _stats, updated) {
    if (p.id == "all_checkbox") {
      foreach (country in shopCountriesList)
        foreach (unitType in uTypes)
          switchUnitSelection(p.value, unitType.name, country.split("_")[1], terseInfo)
    }
    else {
      let [country, unitType] = p.id.split("_")
      switchUnitSelection(p.value, unitType, country, terseInfo)
    }
    updated()
  }
  getSaveData = function(terseInfo) {
    let data = DataBlock()
    data.addParam("showcaseType", "ace_of_spades")
    data.acedUnitsFilter = DataBlock()
    foreach (unitType, countryes in terseInfo.showcase.aced_units) {
      foreach (country, _val in countryes)
        data.acedUnitsFilter.addParam($"country_{country}", unitType)
    }
    return data
  }
  canBeSaved = function(terseInfo) {
    if (terseInfo.showcase?.aced_units)
      foreach (unitType in terseInfo.showcase.aced_units)
        if (unitType.len() > 0)
          return true

    showInfoMsgBox(loc("ace_of_spades/warning_select_category"))
    return false
  }
  getView = function(_showcase, playerStats, terseInfo, viewParams = null) {
    let {scale = 1} = viewParams
    let statLines = {stats = []}
    local needBg = false
    let acedUnitsHidden = terseInfo.showcase?.aced_units_hidden ?? {}
    let acedUnits = terseInfo.showcase?.aced_units ?? {}

    foreach (idx, unitType in uTypes) {
      let typeName = unitType.name
      let statLine = {unitTypeIcon = unitType.testFlightIcon, lineBgColor = "@transparent",
        values = [], isLineEnabled = false, lineIdx = $"{linePrefix}{idx}"}

      let dash = loc("ui/mdash")
      foreach (country in shopCountriesList) {
        let countryShortName = country.split("_")[1]
        let isEnabled = acedUnits?[typeName][countryShortName] != null
        let isCheckboxEnabled = isEnabled || acedUnitsHidden?[typeName][countryShortName] != null
        let unitsCount = isEnabled ? acedUnits?[typeName][countryShortName] : (acedUnitsHidden?[typeName][countryShortName] ?? dash)
        if (isEnabled && !statLine.isLineEnabled) {
          needBg = !needBg
          statLine.isLineEnabled = true
          statLine.lineBgColor = needBg ? whiteLineColor : "@transparent"
        }

        statLine.values.append({value = isEnabled ? unitsCount : dash, valInEditMode = unitsCount,
          checkboxId = $"{countryShortName}_{typeName}", isValEnabled = isEnabled ? "yes" : "no", isCheckboxEnabled})
      }
      statLines.stats.append(statLine)
    }

    let flags = []
    let data = getFlagAndEliteData(terseInfo, playerStats)

    foreach (country in shopCountriesList) {
      let countryShortName = country.split("_")[1]
      flags.append({flag = getCountryFlagImg(country), flagId = $"flag_{countryShortName}", flagColor = data.flags[countryShortName]})
    }

    return {
      scale, containerId = showcaseContainerId, eliteUnitsCountLabelId,
      flags, stats = statLines.stats, elitUnitsCounts = data.eliteCount
    }
  }
}

return {
  aceOfSpades
}