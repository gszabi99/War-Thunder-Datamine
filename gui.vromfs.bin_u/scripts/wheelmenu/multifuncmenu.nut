from "%scripts/wheelmenu/multifuncMenuTools.nut" import makeMfmSection, getMfmSectionTitle
from "%scripts/controls/controlsCompatibility.nut" import joystickGetCurSettings
from "%appGlobals/hud/wheelMenuState.nut" import mfmView, chooseVehicleView, setWheelMenuView, closeCurWheelmenu
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/clientState/clientStates.nut" import isInBattleState
from "unit" import get_player_unit_name
from "hudState" import getHudUnitType
from "controls" import isXInputDevice
from "eventbus" import eventbus_subscribe, eventbus_send
from "dagor.workcycle" import deferOnce
from "%scripts/dagui_library.nut" import *

let cfg = require("%scripts/wheelmenu/multifuncmenuCfg.nut")
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

let path = []
local menu = []

function isMouseEnabled() {
  let joyParams = joystickGetCurSettings()
  return joyParams.useMouseForVoiceMessage || joyParams.useJoystickMouseForVoiceMessage
}

function publish() {
  let sectionId = path.len() > 0 ? path.top() : null
  setWheelMenuView(mfmView, sectionId == null ? null : {
    sectionId
    title = getMfmSectionTitle(cfg[sectionId])
    items = menu.map(@(item) item?.view)
    isMouseEnabled = isMouseEnabled()
    isShaded = isXInputDevice()
  })
}

function openSection(sectionId, isForward = true) {
  let unitId = get_player_unit_name()
  if (cfg?[sectionId] == null || !(cfg[sectionId]?.enable(unitId) ?? true))
    return false
  menu = makeMfmSection(cfg, sectionId, unitId, getHudUnitType())
  path.append(sectionId)
  publish()
  if (isForward)
    cfg[sectionId]?.onEnter()
  return true
}

function quit() {
  if (path.len() == 0 && mfmView.get() == null)
    return
  foreach (sectionId in path)
    cfg[sectionId]?.onExit()
  path.clear()
  menu = []
  publish()
  eventbus_send("onMultifuncMenuClosed")
}

function back() {
  if (path.len() <= 1)
    return quit()
  cfg[path.pop()]?.onExit()
  openSection(path.pop(), false)
}

function refresh() {
  if (path.len() == 0)
    return
  menu = makeMfmSection(cfg, path.top(), get_player_unit_name(), getHudUnitType())
  publish()
}

function apply(index) {
  let item = menu?[index]
  if (item == null)
    return back()
  if (item.sectionId != null)
    return openSection(item.sectionId)
  if (item.shortcutId != null)
    eventbus_send("mfmToggleShortcut", { shortcutId = item.shortcutId })
  else
    item.action?()
  if (item.closeOnAction)
    quit()
}

let onRefreshEvent = @(_) deferOnce(refresh)
foreach (section in cfg)
  foreach (item in section?.items ?? [])
    if (type(item) == "table" && item?.eventName != null)
      eventbus_subscribe(item.eventName, onRefreshEvent)

eventbus_subscribe("on_multifunc_menu_request", function(evt) {
  
  if (!evt.show || chooseVehicleView.get() != null)
    return quit()
  if (path.len() == 0)
    closeCurWheelmenu()
  openSection(evt?.curSection ?? $"root_{getHudUnitType()}")
})
eventbus_subscribe("mfmApply", @(evt) apply(evt.index))
addListenersWithoutEnv({
  HudEventManagerReset = @(_) g_hud_event_manager.subscribe("LocalPlayerDead", @(_) quit())
  HudTypeSwitched = @(_) quit()
})
isInBattleState.subscribe(@(v) v ? null : quit())
