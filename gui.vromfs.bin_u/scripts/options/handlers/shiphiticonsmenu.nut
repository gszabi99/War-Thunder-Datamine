from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/wndLib/multiSelectMenu.nut" import MultiSelectMenu
from "%scripts/options/optionsExt.nut" import set_option, get_option, registerOption, def_set_gui_option, mkUseroptHardWatched
from "%scripts/options/optionsExtNames.nut" import USEROPT_SHOW_HIT_ICONS_SHIP
from "%scripts/options/optionsStorage.nut" import get_available_ship_hit_notifications
from "%globalScripts/shipHitIconsConsts.nut" import ShipHitIconId, SHIP_HIT_ICONS_VIS_ALL_FLAGS
from "%appGlobals/options/shipHitIconsState.nut" import setShipHitIconsField
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%sqstd/math.nut" import change_bit, is_bit_set
from "dagor.localize" import doesLocTextExist
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%scripts/dargScreenBridge.nut" import locText, subscribeScreenActions, whenNoModals
from "%scripts/dagui_library.nut" import *
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "guiOptions" import get_gui_option

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { ShipHitIconVisibilityMask, ShipHitIconCfgId } = require("%globalScripts/shipHitIconsConsts.nut")

const OPTION_ID = "shipHitIconsSettings"

let ShipHitIcons = {
  [ShipHitIconId.HIT]                = "ui/gameuiskin#dm_ship_armor_hit.svg",
  [ShipHitIconId.HIT_EFFECTIVE]      = "ui/gameuiskin#dm_ship_armor_breach.svg",
  [ShipHitIconId.HIT_INEFFECTIVE]    = "ui/gameuiskin#dm_ship_armor_unbroken.svg",
  [ShipHitIconId.HIT_PIERCE_THROUGH] = "ui/gameuiskin#dm_ship_armor_breach_through.svg",
  [ShipHitIconId.HIT_CREW]           = "ui/gameuiskin#dm_ship_crew.svg"
}

let optionsList = persist("shipHitIconsOptionsList", @() [])

function initOptionsList() {
  let hitIconsIds = [ ShipHitIconId.HIT, ShipHitIconId.HIT_EFFECTIVE, ShipHitIconId.HIT_CREW,
    ShipHitIconId.HIT_INEFFECTIVE, ShipHitIconId.HIT_PIERCE_THROUGH ]
  let availableIcons = get_available_ship_hit_notifications()

  let opts = hitIconsIds.map(function(iconId) {
    let cfgId = ShipHitIconCfgId[iconId]
    let tooltipLocKey = $"shipHitHint/{cfgId}/tooltip"
    let tooltip = doesLocTextExist(tooltipLocKey)
      ? $"#{tooltipLocKey}"
      : ""
    return {
      value = ShipHitIconVisibilityMask[iconId]
      isHiddenOpt = cfgId not in availableIcons
      text = $"#shipHitHint/{cfgId}"
      tooltip
      icon = ShipHitIcons[iconId]
    }
  })

  optionsList.replace(opts)
}


class ShipHitIconsMenu (MultiSelectMenu) {
  sceneTplName = null
  sceneBlkName = "%gui/empty.blk"

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "shipHitIcons" }]

  getStateFlags = @(vals) vals.reduce(@(sf, val) sf | val, 0)
  onFinalApplyCb = @(v) set_option(USEROPT_SHOW_HIT_ICONS_SHIP, this.getStateFlags(v))

  function initScreen() {
    if (!this.list)
      return this.goBack()
    let curValue = get_option(USEROPT_SHOW_HIT_ICONS_SHIP).value
    this.initialBitMask = curValue
    this.currentBitMask = curValue
    setShipHitIconsField("items", this.list.map(@(o) {
      text = locText(o.text), tooltip = locText(o.tooltip), icon = o.icon, isHidden = o.isHiddenOpt }))
    setShipHitIconsField("mask", curValue)
    setShipHitIconsField("anchorKey", OPTION_ID)
    setShipHitIconsField("needPadCursor", !is_mouse_last_time_used())
  }

  function toggle(idx) {
    this.currentBitMask = change_bit(this.currentBitMask, idx, !is_bit_set(this.currentBitMask, idx))
    setShipHitIconsField("mask", this.currentBitMask)
  }
}

register_gui_handler("ShipHitIconsMenu", ShipHitIconsMenu)

subscribeScreenActions("shipHitIcons.action", ShipHitIconsMenu, {
  toggle = @(h, p) h.toggle(p.idx)
  close = @(h, _) h.close()
}.map(whenNoModals))

function openShipHitIconsMenu() {
  handlersManager.loadHandler(ShipHitIconsMenu, { list = optionsList })
}

let iconsVisibilitySf = mkUseroptHardWatched("shipHitIconsVisibilityStateFlags", SHIP_HIT_ICONS_VIS_ALL_FLAGS)  
function setUseroptShiptHitIconsVisibility(value, descr, optionId) {
  value = value ?? SHIP_HIT_ICONS_VIS_ALL_FLAGS
  iconsVisibilitySf.set(value)
  def_set_gui_option(value, descr, optionId)
}

function filllUseroptShiptHitIconsVisibility(optionId, descr, _context) {
  descr.id = OPTION_ID
  descr.controlType = optionControlType.BUTTON
  descr.funcName <- "onShipHitIconsVisibilityClick"
  descr.text <- loc("mainmenu/btnShowShipHitIcons")
  descr.value = get_gui_option(optionId) ?? SHIP_HIT_ICONS_VIS_ALL_FLAGS
}

registerOption(USEROPT_SHOW_HIT_ICONS_SHIP, filllUseroptShiptHitIconsVisibility, setUseroptShiptHitIconsVisibility)

addListenersWithoutEnv({
  function InitConfigs(_) {
    iconsVisibilitySf.set(get_option(USEROPT_SHOW_HIT_ICONS_SHIP).value)
    initOptionsList()
  }
})

return freeze({ openShipHitIconsMenu })
