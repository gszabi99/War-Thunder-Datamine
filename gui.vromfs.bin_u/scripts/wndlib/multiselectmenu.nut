import "%sqstd/math.nut" as stdMath
from "%scripts/utils_sa.nut" import get_array_by_bit_value
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child, setPopupMenuPosAndAlign
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dagui_library.nut" import *
from "gameplayBinding" import isInFlight
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "eventbus" import eventbus_subscribe
from "modules" import on_module_unload
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%appGlobals/wndLib/multiSelectMenuState.nut" import multiSelectMenuState























let MultiSelectMenu = class (BaseGuiHandlerWT) {
  wndType      = handlerType.MODAL
  sceneTplName = "%gui/multiSelectMenu.tpl"
  needVoiceChat = false

  list = null
  align = "top"
  alignObj = null

  onChangeValueCb = null
  onChangeValuesBitMaskCb = null
  onFinalApplyCb = null
  onFinalApplyBitMaskCb = null

  initialBitMask = 0
  currentBitMask = 0
  sndSwitchOn = null
  sndSwitchOff = null

  function getSceneTplView() {
    this.initListValues()

    return {
      list = this.list ?? []
      value = this.currentBitMask
      sndSwitchOn = this.sndSwitchOn
      sndSwitchOff = this.sndSwitchOff
    }
  }

  function initScreen() {
    if (!this.list)
      return this.goBack()

    this.align = setPopupMenuPosAndAlign(this.alignObj, this.align, this.scene.findObject("main_frame"))
    this.guiScene.applyPendingChanges(false)
    move_mouse_on_child(this.scene.findObject("multi_select"), 0)
  }

  function initListValues() {
    if (!this.list)
      return

    local mask = 0
    foreach (idx, option in this.list) {
      option.enable <- option?.enable ?? true
      mask = stdMath.change_bit(mask, idx, option?.selected)
    }

    this.initialBitMask = mask
    this.currentBitMask = mask
  }

  function getCurValuesArray() {
    let selOptions = get_array_by_bit_value(this.currentBitMask, this.list)
    return selOptions.map(@(o) o?.value)
  }

  function onChangeValue(obj) {
    this.currentBitMask = obj.getValue()
    if (this.onChangeValuesBitMaskCb)
      this.onChangeValuesBitMaskCb(this.currentBitMask)
    if (this.onChangeValueCb)
      this.onChangeValueCb(this.getCurValuesArray())
  }

  function close() {
    this.goBack()

    if (this.currentBitMask == this.initialBitMask)
      return

    if (this.onFinalApplyBitMaskCb)
      this.onFinalApplyBitMaskCb(this.currentBitMask)
    if (this.onFinalApplyCb)
      this.onFinalApplyCb(this.getCurValuesArray())
  }
}
register_gui_handler("MultiSelectMenu", MultiSelectMenu)

local dargMenu = null
on_module_unload(@(_) dargMenu = null)
let menuSequence = persist("multiSelectMenuSequence", @() { uid = 0 })
multiSelectMenuState.set(null)

function getSelectedValues(mask, list) {
  return get_array_by_bit_value(mask, list).map(@(o) o?.value)
}

function toggleDargItem(idx) {
  let { config, list } = dargMenu
  let mask = dargMenu.mask ^ (1 << idx)
  dargMenu.mask = mask
  multiSelectMenuState.modify(@(menu) { ...menu, mask })
  config?.onChangeValuesBitMaskCb?(mask)
  config?.onChangeValueCb?(getSelectedValues(mask, list))
}

function closeDargMultiSelectMenu(apply = true) {
  let menu = dargMenu
  if (menu == null)
    return
  dargMenu = null
  multiSelectMenuState.set(null)
  if (!apply || menu.mask == menu.initialMask)
    return
  menu.config?.onFinalApplyBitMaskCb?(menu.mask)
  menu.config?.onFinalApplyCb?(getSelectedValues(menu.mask, menu.list))
}

function openMultiSelectMenu(config) {
  if (!isInFlight() || config?.alignObj != null) {
    loadHandler(MultiSelectMenu, config)
    return null
  }
  let list = config?.list ?? []
  local mask = 0
  foreach (idx, option in list)
    mask = stdMath.change_bit(mask, idx, option?.selected)
  let uid = ++menuSequence.uid
  dargMenu = { config, list, mask, initialMask = mask, uid }
  multiSelectMenuState.set({ uid, mask, pos = get_dagui_mouse_cursor_pos_RC(),
    needPadCursor = !is_mouse_last_time_used(),
    items = list.map(@(o) { text = o?.text ?? "", icon = o?.icon ?? "",
      isEnabled = o?.enable ?? true, isHidden = o?.isHiddenOpt ?? false, tooltip = o?.tooltip ?? "" }) })
  return @() dargMenu?.uid == uid ? closeDargMultiSelectMenu(false) : null
}

eventbus_subscribe("multiSelectMenu.action", function(p) {
  if (dargMenu == null || p?.uid != dargMenu.uid)
    return
  if (p.action == "discard" || !isInFlight())
    closeDargMultiSelectMenu(false)
  else if (p.action == "close")
    closeDargMultiSelectMenu()
  else if (p.action == "toggle")
    toggleDargItem(p.idx)
})
addListenersWithoutEnv({ SwitchedBaseHandler = @(_) closeDargMultiSelectMenu(false) })

return freeze({ MultiSelectMenu, openMultiSelectMenu, closeDargMultiSelectMenu })
