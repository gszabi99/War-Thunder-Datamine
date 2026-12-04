from "%scripts/unit/unitsData.nut" import getAllUnits, hasUnitsPackedFields, setUnitsPackedFields
from "%scripts/slotbar/playerCurUnit.nut" import showedUnit, restoreShowedUnit
from "%scripts/shop/shopCountriesList.nut" import updateShopCountriesList
from "%scripts/shop/shopUnitsInfo.nut" import generateUnitShopInfo
from "%scripts/ranks.nut" import calculateMaxRank
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "math" import floor
from "blkGetters" import get_shop_blk
from "console" import register_command
from "%scripts/dagui_natives.nut" import get_global_stats_blk, gather_and_build_aircrafts_list, debug_unlock_all, add_warpoints
from "%scripts/dagui_library.nut" import *

let Unit = require("%scripts/unit/unit.nut")
let { isDebugModeEnabled } = require("%scripts/debugTools/dbgChecks.nut")

let usageRatingAmount = [0.0003, 0.0005, 0.001, 0.002]
let allUnits = getAllUnits()
if (!hasUnitsPackedFields())
  setUnitsPackedFields(allUnits.values()) 

foreach (name, unit in allUnits)
  allUnits[name] = Unit({}).setFromUnit(unit)
if (showedUnit.get() != null)
  showedUnit.set(allUnits?[showedUnit.get().name])
calculateMaxRank()

function initAllUnits() { 
  allUnits.clear()
  let all_units_array = gather_and_build_aircrafts_list()
  let sharedValues = {}
  foreach (unitTbl in all_units_array) {
    let unit = Unit(unitTbl, sharedValues)
    allUnits[unit.name] <- unit
  }
  setUnitsPackedFields(all_units_array)
  restoreShowedUnit()
}

local usageAmountCounted = false
function countUsageAmountOnce() {
  if (usageAmountCounted)
    return

  let statsblk = get_global_stats_blk()
  if (!statsblk?.aircrafts)
    return

  let shopStatsAirs = []
  let shopBlk = get_shop_blk()

  for (local tree = 0; tree < shopBlk.blockCount(); tree++) {
    let tblk = shopBlk.getBlock(tree)
    for (local page = 0; page < tblk.blockCount(); page++) {
      let pblk = tblk.getBlock(page)
      for (local range = 0; range < pblk.blockCount(); range++) {
        let rblk = pblk.getBlock(range)
        for (local a = 0; a < rblk.blockCount(); a++) {
          let airBlk = rblk.getBlock(a)
          let stats = statsblk.aircrafts?[airBlk.getBlockName()]
          if (stats?.flyouts_factor)
            shopStatsAirs.append(stats.flyouts_factor)
        }
      }
    }
  }

  let usageRatingAmountLen = usageRatingAmount.len()
  if (shopStatsAirs.len() <= usageRatingAmountLen)
    return

  shopStatsAirs.sort()

  for (local i = 0; i < usageRatingAmountLen; i++) {
    let idx = floor((i + 1).tofloat() * shopStatsAirs.len() / (usageRatingAmountLen + 1) + 0.5)
    usageRatingAmount[i] = (idx == shopStatsAirs.len() - 1) ? shopStatsAirs[idx] : 0.5 * (shopStatsAirs[idx] + shopStatsAirs[idx + 1])
  }
  usageAmountCounted = true
}

function updateAllUnits() {
  updateShopCountriesList()
  countUsageAmountOnce()
  generateUnitShopInfo()

  log("updateAllUnits called, got", allUnits.len(), "items");
}

function gui_do_debug_unlock() {
  debug_unlock_all?()
  isDebugModeEnabled.status = true
  updateAllUnits()
  add_warpoints(500000, false)
  broadcastEvent("DebugUnlockEnabled")
}

register_command(gui_do_debug_unlock, "debug.gui_do_debug_unlock")

return freeze({
  initAllUnits
  updateAllUnits
  gui_do_debug_unlock
  usageRatingAmount
})