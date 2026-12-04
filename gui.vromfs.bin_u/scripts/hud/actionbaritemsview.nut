from "%scripts/dagui_library.nut" import *
from "%scripts/hud/hudActionBarInfo.nut" import shouldActionBarFontBeTiny, getActionItemAmountText, getActionItemModificationName
from "%scripts/weaponry/bulletsInfo.nut" import isFakeBullet, getBulletsSetData, generateFakeBulletsSets, getModificationName
from "%scripts/weaponry/bulletsVisual.nut" import getBulletsIconLayers
from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE
from "%globalScripts/inputDeviceConsts.nut" import STD_KEYBOARD_DEVICE_ID
from "hudActionBarConst" import EII_BULLET, EII_ARTILLERY_TARGET, EII_FORCED_GUN, EII_SLAVE_UNIT_STATUS
from "mission" import get_mission_time
from "%appGlobals/hud/actionBarViewState.nut" import DEFAULT_ITEM_VIEW, getActionItemStatus

let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")
let { g_hud_action_bar_type } = require("%scripts/hud/hudActionBarType.nut")
let { MODIFICATION } = require("%scripts/weaponry/weaponryTooltips.nut")

let getShellTooltipId = @(unit, modName) MODIFICATION.getTooltipId(unit.name, modName, { isInHudActionBar = true })


const FULL_COOLDOWN = { endTime = -1, time = 1, isReverse = false }

let mkCooldown = @(endTime, time, isReverse = false)
  endTime <= get_mission_time() ? null : { endTime, time = max(time, 1), isReverse }

const NO_SHORTCUT = { shortcutText = "", isXinput = false, shortcutId = "", showShortcut = false }

function getActionItemShortcutInfo(item, actionBarType, hudUnitType, isFootballMission) {
  if (!actionBarType.getShortcut(item, hudUnitType))
    return NO_SHORTCUT
  local shortcutId = actionBarType.getVisualShortcut(item, hudUnitType)
  if (isFootballMission)
    shortcutId = item?.modificationName == "152mm_football" ? "ID_TANK_FOOTBALL_SHOOT"
      : item?.modificationName == "152mm_football_jump" ? "ID_TANK_FOOTBALL_JUMP"
      : shortcutId
  let scInput = g_shortcut_type.getShortcutTypeByShortcutId(shortcutId).getFirstInput(shortcutId)
  let scInputText = scInput.getTextShort()
  let shortcutText = (scInput?.elements.len() ?? 0) > 1 ? scInputText.replace(" ", "") : scInputText
  let isXinput = scInput.hasImage() && scInput.getDeviceId() != STD_KEYBOARD_DEVICE_ID
  return { shortcutText, isXinput, shortcutId, showShortcut = isXinput || shortcutText != "" }
}

function getShortcutView(shortcutId) {
  let scInput = g_shortcut_type.getShortcutTypeByShortcutId(shortcutId).getFirstInput(shortcutId)
  return { id = shortcutId, text = scInput.getTextShort(),
    isXinput = scInput.hasImage() && scInput.getDeviceId() != STD_KEYBOARD_DEVICE_ID }
}

let getSecondActionShortcut = @(idx) getShortcutView($"ID_SHIP_ACTION_BAR_ITEM_{idx + 1}")
let getSecondActionShortName = @(second, unit) (second.modificationName ?? "") == "" ? "--"
  : loc($"{getBulletsSetData(unit, second.modificationName).bullets[0]}/name/short")

function mkSecondActionItemView(item, idx, unit) {
  let { cooldownEndTime = 0, cooldownTime = 0, inProgressTime = 1, inProgressEndTime = 0,
    blockedCooldownEndTime = 0, blockedCooldownTime = 1, active = true } = item
  let actionType = item?.type
  let view = DEFAULT_ITEM_VIEW.__merge({
    actionId = idx
    isSelected = item.selected
    isActive = item.selected
    isReady = item.count > 0
    amount = $"{item.count}"
    cooldown = mkCooldown(cooldownEndTime, cooldownTime)
    blockedCooldown = mkCooldown(blockedCooldownEndTime, blockedCooldownTime)
    progressCooldown = mkCooldown(inProgressEndTime, inProgressTime, !active)
  })
  if (actionType == EII_BULLET) {
    view.iconLayers = getBulletsIconLayers(getBulletsSetData(unit, item.modificationName))
    view.tooltipText = getModificationName(unit, item.modificationName)
    view.tooltipId = getShellTooltipId(unit, item.modificationName)
  }
  else if (actionType != null && actionType != EII_FORCED_GUN) {
    let actionBarType = g_hud_action_bar_type.getByActionItem(item)
    view.icon = actionBarType.getIcon(item, item?.killStreakUnitTag)
    view.cooldownIcon = actionBarType.getCooldownIcon(item, item?.killStreakUnitTag)
    view.tooltipText = actionBarType.getTooltipText(item)
  }
  return view
}


function mkActionBarItemView(item, ctx) {
  let { hudUnitType, unit, isFootballMission } = ctx
  let actionBarType = g_hud_action_bar_type.getByActionItem(item)
  let { isReady } = getActionItemStatus(item)
  let { cooldownEndTime = 0, cooldownTime = 1, inProgressTime = 1, inProgressEndTime = 0,
    blockedCooldownEndTime = 0, blockedCooldownTime = 1, active = true, available = true } = item
  let { shortcutText, isXinput, shortcutId, showShortcut } = getActionItemShortcutInfo(item, actionBarType, hudUnitType, isFootballMission)
  let amount = getActionItemAmountText(item)
  let isSlaveUnit = item.type == EII_SLAVE_UNIT_STATUS
  let view = DEFAULT_ITEM_VIEW.__merge({
    actionId = item.id
    actionType = item.type
    isSelected = item.selected
    isActive = active
    isReady
    amount
    isAmountTiny = shouldActionBarFontBeTiny(amount)
    isAutomatic = (hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX) && (item?.automatic ?? false)
    shortcut = !showShortcut ? null
      : { id = shortcutId, text = shortcutText, isXinput, isTiny = shouldActionBarFontBeTiny(shortcutText) }
    hasSecondActions = item?.additionalBulletInfo != null
    isSecondActionsOpen = item?.isWaitSelectSecondAction ?? false
    expandableMenuName = item?.expandableMenuName ?? ""
    cooldown = available ? mkCooldown(cooldownEndTime, cooldownTime) : FULL_COOLDOWN
    blockedCooldown = mkCooldown(blockedCooldownEndTime, blockedCooldownTime)
    progressCooldown = mkCooldown(inProgressEndTime, inProgressTime, !active)
    importantFire = item?.importantFire == null ? null : item.importantFire && isReady
    unitIndex = isSlaveUnit ? $"{item.innerIdx + 1}" : ""
    isLocked = isSlaveUnit && item.available && !item.active
    title = ""
  })

  let modifName = getActionItemModificationName(item, unit)
  if (modifName) {
    if (isFakeBullet(modifName) && !(modifName in unit.bulletsSets))
      generateFakeBulletsSets(unit)
    view.iconLayers = getBulletsIconLayers(getBulletsSetData(unit, modifName))
    view.tooltipText = getModificationName(unit, modifName)
    view.tooltipId = getShellTooltipId(unit, modifName)
  }
  else if (item.type == EII_ARTILLERY_TARGET)
    view.activatedShortcutId = "ID_SHOOT_ARTILLERY"

  if (!modifName && item.type != EII_BULLET && item.type != EII_FORCED_GUN) {
    let { killStreakTag = null, killStreakUnitTag = null } = item
    if ("getIconLayers" in actionBarType)
      view.iconLayers = actionBarType.getIconLayers(unit)
    else {
      view.icon = actionBarType.getIcon(item, killStreakUnitTag, unit, hudUnitType)
      view.cooldownIcon = actionBarType.getCooldownIcon(item, killStreakUnitTag)
    }
    view.title = actionBarType.getTitle(item, killStreakTag)
    view.tooltipText = actionBarType.getTooltipText(item)
  }
  else if (actionBarType.isForWheelMenu())
    view.title = actionBarType.getTitle(item)
  return view
}

return freeze({
  getShortcutView
  getSecondActionShortcut
  getSecondActionShortName
  mkActionBarItemView
  mkSecondActionItemView
})
