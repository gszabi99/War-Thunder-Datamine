from "%scripts/slotbar/slotbarOverride.nut" import getSlotbarOverrideData, isSlotbarOverrided
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/u.nut" import isEqual
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "%globalScripts/clientState/initialState.nut" import shouldDisableMenu
from "gameplayBinding" import isInFlight
from "chard" import getProfileCountry
from "%sqstd/globalState.nut" import hardPersistWatched
from "%scripts/dagui_natives.nut" import get_crew_info, get_local_player_country
from "%scripts/dagui_library.nut" import *

function getCrewInfo(isInBattle) {
  let crewInfo = get_crew_info()
  if (!isInBattle)
    return crewInfo
  
  
  
  if (crewInfo.len() <= 1)
    return crewInfo

  local curCountry = get_local_player_country()
  if (curCountry == "" || curCountry == "country_0")
    curCountry = getProfileCountry() ?? "country_0"
  if (curCountry == "country_0") {
    if (!shouldDisableMenu)
      logerr("[CREW_LIST] Country not selected")
    return crewInfo
  }

  let res = crewInfo.filter(@(v) v.country == curCountry)
  if (res.len() == 1)
    return res.map(
      @(countryInfo) countryInfo.__merge({
        crews = countryInfo.crews.map(@(crew) crew.__merge({idCountry = 0}))
      })
    )

  debugTableData(crewInfo)
  logerr("[CREW_LIST] Not found crews for selected country")
  return crewInfo
}

local crewsList = [] 
local version = 0

let isCrewListOverrided = hardPersistWatched("isCrewListOverrided", false)

function refresh() {
  version++
  if (isSlotbarOverrided() && !isInFlight()) {
    crewsList = getSlotbarOverrideData()
    isCrewListOverrided.set(true)
    return
  }
  
  
  
  crewsList = getCrewInfo(isInFlight())
  isCrewListOverrided.set(false)
}

function invalidateCrewsList(needForceInvalidate = false) {
  if (!needForceInvalidate && ((isSlotbarOverrided() && !isInFlight())
      || isEqual(crewsList, getCrewInfo(isInFlight()))))
    return false

  crewsList = [] 
  broadcastEvent("CrewsListInvalidate")
  return true
}

function getCrewsList() {
  if (!crewsList.len() && isProfileReceived.get())
    refresh()
  return crewsList
}

function getCrewById(id) {
  foreach (_cId, cList in getCrewsList())
    if ("crews" in cList)
      foreach (_idx, crew in cList.crews)
       if (crew.id == id)
         return crew
  return null
}


function getCrewsListByCountry(country) {
  foreach (countryData in getCrewsList())
    if (countryData.country == country)
      return countryData.crews
  return []
}

return freeze({
  clearCrewsList = @() crewsList = []
  isCrewListOverrided
  getCrewsListVersion = @() version
  invalidateCrewsList
  getCrewsList
  getCrewById
  getCrewsListByCountry
})