from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID
from "%scripts/ranks.nut" import maxCountryRank
from "%sqStdLibs/helpers/u.nut" import appendOnce
from "%scripts/dagui_library.nut" import *

let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

let filterTypes = {}

function fillUnitTypes() {
  let res = {}
  foreach (unitType in unitTypes.types) {
    if (!unitType.isAvailable())
      continue

    let typeIdx = unitType.esUnitType
    res[unitType.armyId] <- {
      id = $"unitType_{typeIdx}"
      idx = typeIdx
      image = unitType.testFlightIcon
      text = unitType.getArmyLocName()
      value = unitType.esUnitType
    }
  }
  return res
}

function fillCountries() {
  let res = {}
  foreach (idx, inst in shopCountriesList)
    res[inst] <- {
      id = inst
      idx = idx
      image = getCountryIcon(inst)
      imageAspectRatio = 0.66
      text = loc(inst)
      value = inst
    }
  return res
}

function fillRanks() {
  let res = {}
  let maxRank = maxCountryRank.get()
  for (local i = 1; i <= maxRank; i++) {
    res[i] <- {
      id = $"rank_{i}"
      idx = i
      text = $"{loc("shop/age")} {get_roman_numeral(i)}"
      value = i
    }
  }
  return res
}

let hardPersist = mkHardPersist("user.serviceRecords.serviceRecordsFilter")
let filterNames = [
  { name = "country", fillFunction = fillCountries, selectedArr = hardPersist("serviceRecordsFilterCountry", []) }
  { name = "unitType", fillFunction = fillUnitTypes, selectedArr = hardPersist("serviceRecordsFilterUnitType", []) }
  { name = "rank", fillFunction = fillRanks, selectedArr = hardPersist("serviceRecordsFilterRank", []) }
]

function getUnitsStatsFiltersView() {
  return filterNames
    .map(function(fName) {
      let { name, fillFunction, selectedArr } = fName
      let referenceArr = fillFunction()
      filterTypes[name] <- { referenceArr, selectedArr }

      let view = { typeName = name, checkbox = [] }
      foreach (key, inst in referenceArr)
        view.checkbox.append({
          id = inst.id
          idx = inst.idx
          image = inst?.image
          imageAspectRatio = inst?.imageAspectRatio
          text = inst.text
          value = selectedArr.indexof(key) != null
        })

      view.checkbox.sortby("idx")
      return view
    })
}

let getUnitsStatsSelectedFilters = @() filterTypes.map(@(value) value.selectedArr.map(@(v) value.referenceArr[v].value))

function removeItemFromList(value, list) {
  let idx = list.findindex(@(v) v == value)
  if (idx != null)
    list.remove(idx)
}

function applyUnitsStatsFilterChange(objId, tName, value) {
  let selectedArr = filterTypes[tName].selectedArr
  let referenceArr = filterTypes[tName].referenceArr

  if (objId == RESET_ID) {
      selectedArr.clear()
      return
    }

  if (objId == SELECT_ALL_ID) {
    referenceArr.each(@(_v, idx) appendOnce(idx, selectedArr))
    return
  }

  foreach (idx, inst in referenceArr) {
    if (inst.id != objId)
      continue

    if (value)
      appendOnce(idx, selectedArr)
    else
      removeItemFromList(idx, selectedArr)
    break
  }
}

return freeze({
  getUnitsStatsFiltersView
  applyUnitsStatsFilterChange
  getUnitsStatsSelectedFilters
})
