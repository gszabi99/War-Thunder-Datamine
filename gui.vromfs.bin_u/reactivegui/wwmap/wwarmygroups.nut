import "DataBlock" as DataBlock
from "worldwar" import wwGetArmyGroupsInfo
from "%rGui/globals/ui_library.nut" import *

local armyGroupsInfo = null

function getArmyGroupsInfo() {
  if (armyGroupsInfo != null)
    return armyGroupsInfo

  let blk = DataBlock()
  wwGetArmyGroupsInfo(blk)
  let items = blk.armyGroups.getAllByName("item")
  armyGroupsInfo = items.reduce(function(res, v) {
    let key = v.owner.armyGroupIdx
    res[key] <- {}
    res[key].side <- v.owner.side
    return res
  }, {})

  return armyGroupsInfo
}

return freeze({
  getArmyGroupsInfo
  clearArmyGroupsInfo = @() armyGroupsInfo = null
})