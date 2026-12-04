import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/hud/hudUnitType.nut" import unitTypeByHudUnitType
from "%scripts/controls/controlsUtils.nut" import getControlsList
from "%scripts/controls/controlsCompatibility.nut" import getShortcuts
from "%scripts/controls/controlsVisual.nut" import getShortcutText
from "%sqstd/platform.nut" import isPC
from "console" import register_command
from "%scripts/dagui_library.nut" import *

let getMfmSectionTitle = @(section) section?.getTitle() ?? loc(section?.title ?? "")

local isDebugMode = false
register_command(function() {
  isDebugMode = !isDebugMode
  console_print($"MFM DBG is: {isDebugMode ? "on" : "off"}")
}, "debug.switch_mfm_debug")

let getSectionItems = @(sect) sect?.mkItems() ?? sect.items

function isEnabledByUnit(config, c, unitId) {
  if (c == null)
    return false
  if (c?.enable)
    return c.enable(unitId)
  if (c?.section) {
    let sect = config[c.section]
    if (sect?.enable)
      return sect.enable(unitId)
    foreach (cc in sect.items)
      if (isEnabledByUnit(config, cc, unitId))
        return true
    return false
  }
  return true
}

function isShowedByUnit(config, c, unitId) {
  if (c == null)
    return false
  if (c?.needShow)
    return c.needShow(unitId)
  if (c?.section) {
    let sect = config[c.section]
    if (sect?.needShow)
      return sect.needShow(unitId)
    foreach (cc in sect.items)
      if (isShowedByUnit(config, cc, unitId))
        return true
    return false
  }
  return true
}

function makeMfmSection(cfg, id, unitId, hudUnitType) {
  let allowedShortcutIds = getControlsList(unitTypeByHudUnitType?[hudUnitType]).map(@(s) s.id)
  let sectionConfig = cfg[id]

  let menu = []
  foreach (idx, item in getSectionItems(sectionConfig)) {
    let c = u.isFunction(item) ? item() : item

    let isShortcut = "shortcut" in c
    let isSection  = "section"  in c
    let isAction   = "action"   in c

    local shortcutId = null
    local sectionId = null
    local action = null
    local label = ""
    local isEnabled = false
    local needShow = isShowedByUnit(cfg, c, unitId)

    if (isShortcut) {
      shortcutId = c.shortcut.findvalue(@(i) allowedShortcutIds.indexof(i) != null) ?? c.shortcut?[0]
      label = item?.getText ? item.getText() : (loc("hotkeys/{0}".subst(shortcutId ?? c.shortcut?[0] ?? "")))
      isEnabled = shortcutId != null && isEnabledByUnit(cfg, c, unitId)
    }
    else if (isSection) {
      sectionId = c.section
      let title = getMfmSectionTitle(cfg[sectionId])
      label = "".concat(title, loc("ui/ellipsis"))
      isEnabled = isEnabledByUnit(cfg, c, unitId)
    }
    else if (isAction) {
      action = c.action
      label = c.label
      isEnabled = isEnabledByUnit(cfg, c, unitId) && label != ""
    }

    local isFaded = false
    if (!isEnabled && isDebugMode) {
      if (isShortcut)
        shortcutId = c.shortcut?[0]
      isEnabled = isSection || (isShortcut && shortcutId != null)
      isFaded = isEnabled
    }

    let isEmpty = label == ""

    let shortcutText = isEmpty || !isPC ? ""
      : getShortcutText({
          shortcuts = getShortcuts([ $"ID_VOICE_MESSAGE_{idx+1}" ])
          shortcutId = 0
          cantBeEmpty = false
          strip_tags = true
          colored = false
        })

    let menuItem = isEmpty ? null : {
      sectionId
      shortcutId
      action
      closeOnAction = item?.closeOnAction
      view = { name = label, shortcutText, isEnabled, isShown = needShow, isFaded }
    }

    menu.append(menuItem)
  }

  return menu
}


return freeze({
  getMfmSectionTitle
  makeMfmSection
})
