import "%globalScripts/sharedWatched.nut" as sharedWatched
from "mission" import get_mission_time



let actionBarView = sharedWatched("actionBarView", @() null)


let actionBarBoxes = sharedWatched("actionBarBoxes", @() {})

let isActionBarViewMocked = sharedWatched("isActionBarViewMocked", @() false)



const DEFAULT_ITEM_VIEW = { actionId = -1, actionType = -1, isSelected = false, isActive = true, isReady = true,
  amount = "", isAmountTiny = false, isAutomatic = false, shortcut = null, activatedShortcutId = null,
  hasSecondActions = false, isSecondActionsOpen = false, expandableMenuName = "", cooldown = null,
  blockedCooldown = null, progressCooldown = null, importantFire = null, unitIndex = "", isLocked = false,
  icon = "", cooldownIcon = "", iconLayers = null, tooltipText = "", tooltipId = "", clickShortcutId = "" }

function getActionItemStatus(item) {
  let { count = 0, available = true, cooldownEndTime = 0 } = item
  let isAvailable = available && count != 0
  return {
    isAvailable
    isReady = isAvailable && cooldownEndTime <= get_mission_time()
  }
}

return freeze({
  actionBarView
  actionBarBoxes
  isActionBarViewMocked
  DEFAULT_ITEM_VIEW
  getActionItemStatus
})
