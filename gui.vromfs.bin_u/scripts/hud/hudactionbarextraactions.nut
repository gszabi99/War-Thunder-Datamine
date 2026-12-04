from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE
from "%scripts/hud/hudActionBarInfo.nut" import shouldActionBarFontBeTiny
from "%scripts/hud/actionBarItemsView.nut" import getShortcutView
from "%appGlobals/hud/actionBarViewState.nut" import DEFAULT_ITEM_VIEW
from "hudState" import getHudUnitType
from "weaponSelector" import has_secondary_weapons
from "%scripts/dagui_library.nut" import *

const WEAPON_SELECTOR_SHORTCUT_ID = "ID_OPEN_VISUAL_WEAPON_SELECTOR"

function getExtraActionItemsView() {
  let hudUnitType = getHudUnitType()
  let isAir = hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
    || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
  let isHeli = hudUnitType == HUD_UNIT_TYPE.HELICOPTER
    || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
  let isSupportedUnit = isAir || isHeli
  if (!isSupportedUnit || !hasFeature("AirVisualWeaponSelector") || !has_secondary_weapons())
    return []

  let shortcut = getShortcutView(WEAPON_SELECTOR_SHORTCUT_ID)
  let { text, isXinput } = shortcut
  return [DEFAULT_ITEM_VIEW.__merge({
    shortcut = isXinput || text != "" ? shortcut.__update({ isTiny = shouldActionBarFontBeTiny(text) }) : null
    clickShortcutId = WEAPON_SELECTOR_SHORTCUT_ID
    icon = "#ui/gameuiskin#weapon_selector_icon"
    tooltipText = loc("tooltip/weaponSelector")
  })]
}

return freeze({
  getExtraActionItemsView
  WEAPON_SELECTOR_SHORTCUT_ID
})
