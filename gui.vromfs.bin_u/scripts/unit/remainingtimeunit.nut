import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/time.nut" import TIME_DAY_IN_SECONDS, buildDateStr
from "%scripts/shop/shopUnitsInfo.nut" import shopPromoteUnits
from "%scripts/unit/unitShopInfo.nut" import isUnitBought, canBuyUnitEvenNotInShop
from "%appGlobals/timeLoc.nut" import hoursToString
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv, CONFIG_VALIDATION
from "chard" import get_charserver_time_sec
from "%scripts/dagui_library.nut" import *
from "dagor.workcycle" import clearTimer, setTimeout, deferOnce

let promoteUnits = mkWatched(persist, "promoteUnits", {})
let clearPromUnitListCache = @() promoteUnits.set({})

function updatePromoteUnits() {
  let activPromUnits = {}

  clearTimer(updatePromoteUnits)
  activPromUnits.clear()

  if (shopPromoteUnits.get().len() == 0)
    return

  let currentTime = get_charserver_time_sec()
  local nextChangeTime = null

  foreach (promoteUnit in shopPromoteUnits.get()) {
    let { unit, timeStart, timeEnd } = promoteUnit
    if (currentTime > timeEnd || isUnitBought(unit) || !canBuyUnitEvenNotInShop(unit))
      continue

    let nextTime = timeStart > currentTime
      ? timeStart
      : timeEnd

    nextChangeTime = min(nextChangeTime ?? nextTime, nextTime)
    activPromUnits[unit.name] <- promoteUnit.__merge({
      isActive = timeStart <= currentTime && timeEnd > currentTime
    })
  }
  if (nextChangeTime != null && nextChangeTime > currentTime)
    setTimeout(nextChangeTime - currentTime, updatePromoteUnits)

  if (!u.isEqual(activPromUnits, promoteUnits.get()))
    promoteUnits.set(activPromUnits)
}

function isPromUnit(unitName) {
  return promoteUnits.get()?[unitName].isActive ?? false
}

function getPromUnitInfoText(unit, needShowExpiredMessage) {
  if (shopPromoteUnits.get()?[unit.name] == null || (!isPromUnit(unit.name) && !needShowExpiredMessage))
    return null

  let timeEnd = shopPromoteUnits.get()[unit.name].timeEnd
  let t = timeEnd - get_charserver_time_sec()

  let color = (t > 0) ? "goodTextColor" : "redMenuButtonColor"

  let tillDateLocKey = unit?.endResearchDate ? "mainmenu/vehicleResearchTillDate"
    : "mainmenu/dataRemaningTime"
  let expireTimeLocKey = unit?.endResearchDate ? "mainmenu/vehicleExpireTimeForResearch"
    : "mainmenu/timeForBuyVehicle"

  let locStr = (t <= 0)
    ? loc("mainmenu/dataExpiredTime", { time = buildDateStr(timeEnd) })
    : t < TIME_DAY_IN_SECONDS
      ? loc(expireTimeLocKey, { time = hoursToString(t / 3600.0, true, true) })
      : loc(tillDateLocKey, { time = buildDateStr(timeEnd) })

  return colorize(color, locStr)
}

shopPromoteUnits.subscribe(@(_) deferOnce(updatePromoteUnits))

promoteUnits.subscribe(function(_) {
  broadcastEvent("PromoteUnitsChanged")
})

addListenersWithoutEnv({
  ProfileUpdated = @(_p) updatePromoteUnits()
  SignOut = @(_) clearPromUnitListCache()
}, CONFIG_VALIDATION)

return freeze({
  getPromUnitInfoText
  promoteUnits
  isPromUnit
})