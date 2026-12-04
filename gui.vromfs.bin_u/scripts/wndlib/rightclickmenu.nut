import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/sqDagui/daguiUtil.nut" import removeTextareaTags, move_mouse_on_child
from "dagor.time" import get_time_msec
from "%scripts/dagui_library.nut" import *
from "%scripts/wndLib/wndConsts.nut" import RCLICK_MENU_ORIENT
from "%scripts/utils_sa.nut" import call_for_handler
from "types" import Function, Array
from "gameplayBinding" import isInFlight
from "dagor.workcycle" import setInterval, clearTimer
from "eventbus" import eventbus_subscribe
from "%appGlobals/wndLib/rightClickMenuState.nut" import rightClickMenuState
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used

let SecondsUpdater = require("%scripts/sqDagui/timer/secondsUpdater.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
















function getShownItems(config, owner) {
  let res = []
  foreach (idx, item in config?.actions ?? []) {
    if ("show" in item && !((item.show instanceof Function) ? item.show.call(owner) : item.show))
      continue
    let { enabled = true, text = null } = item
    res.append({
      idx
      text
      textUncolored = text != null ? removeTextareaTags(text) : ""
      tooltip = item?.tooltip ?? ""
      enabled = enabled instanceof Function ? enabled.call(owner) : enabled
      isVisualDisabled = item?.isVisualDisabled ?? false
      needTimer = u.isFunction(item?.onUpdateButton)
      hasSeparator = item?.hasSeparator ?? false
    })
  }
  return res
}

let RightClickMenu = class (BaseGuiHandler) {
  wndType      = handlerType.MODAL
  sceneTplName = "%gui/rightClickMenu.tpl"
  needVoiceChat = false

  owner        = null
  config       = null
  position     = null
  orientation  = RCLICK_MENU_ORIENT.LEFT
  onClose      = null

  choosenValue = -1

  timeOpen     = 0
  isListEmpty  = true

  idPrefix     = "btn_"

  function getSceneTplView() {
    let prefix = this.idPrefix
    let actions = getShownItems(this.config, this.owner).map(@(item) { ...item, id = $"{prefix}{item.idx}" })
    this.isListEmpty = actions.len() == 0
    return { actions }
  }

  function initScreen() {
    if (this.isListEmpty)
      return this.goBack()

    this.timeOpen = get_time_msec()
    let listObj = this.scene.findObject("rclick_menu_div")

    this.guiScene.setUpdatesEnabled(false, false)
    this.initTimers(listObj, this.config.actions)
    this.guiScene.setUpdatesEnabled(true, true)

    let rootSize = this.guiScene.getRoot().getSize()
    let cursorPos = this.position ? this.position : get_dagui_mouse_cursor_pos_RC()
    let menuSize = listObj.getSize()
    let menuPos =  [cursorPos[0], cursorPos[1]]
    for (local i = 0; i < 2; i++)
      if (menuPos[i] + menuSize[i] > rootSize[i])
        if (menuPos[i] > menuSize[i])
          menuPos[i] -= menuSize[i]
        else
          menuPos[i] = ((rootSize[i] - menuSize[i]) / 2).tointeger()

    let shift = this.orientation == RCLICK_MENU_ORIENT.RIGHT ? menuSize[0] : 0
    listObj.pos = ", ".concat(menuPos[0] - shift, menuPos[1])
    listObj.width = listObj.getSize()[0]
    this.guiScene.applyPendingChanges(false)
    move_mouse_on_child(listObj, 0)
  }

  function initTimers(listObj, actions) {
    foreach (idx, item in actions) {
      let onUpdateButton = item?.onUpdateButton
      if (!u.isFunction(onUpdateButton))
        continue

      let btnObj = listObj.findObject($"{this.idPrefix}{idx.tostring()}")
      if (!checkObj(btnObj))
        continue

      SecondsUpdater(btnObj, function(obj, params) {
        let data = onUpdateButton(params)
        this.updateBtnByTable(obj, data)
        return data?.stopUpdate ?? false
      }.bindenv(this))
    }
  }

  function updateBtnByTable(btnObj, data) {
    let text = data?.text
    if (!u.isEmpty(text)) {
      btnObj.setValue(removeTextareaTags(text))
      btnObj.findObject("text").setValue(text)
    }

    let enable = data?.enable
    if (u.isBool(enable))
      btnObj.enable(enable)
  }

  function onMenuButton(obj) {
    if (!obj || obj.id.len() < 5)
      return

    this.choosenValue = obj.id.slice(4).tointeger()
    this.goBack()
  }

  function goBack() {
    if (this.scene && (get_time_msec() - this.timeOpen) < 100 && !this.isListEmpty)
      return

    BaseGuiHandler.goBack.call(this)
  }

  function afterModalDestroy() {
    local isActionActivate = false
    if (this.choosenValue in this.config.actions) {
      let applyFunc = this.config.actions[this.choosenValue]?.action
      call_for_handler(this.owner, applyFunc)
      isActionActivate = true
    }
    this.onClose?(isActionActivate)
  }
}
register_gui_handler("RightClickMenu", RightClickMenu)


local dargMenu = null
rightClickMenuState.set(null)

function updateDargMenu() {
  let { config, items } = dargMenu
  local isChanged = false
  foreach (item in items) {
    if (!item.needTimer)
      continue
    let data = config.actions[item.idx].onUpdateButton({})
    if (!u.isEmpty(data?.text)) {
      item.text = data.text
      item.textUncolored = removeTextareaTags(data.text)
      isChanged = true
    }
    if (u.isBool(data?.enable)) {
      item.enabled = data.enable
      isChanged = true
    }
    item.needTimer = !(data?.stopUpdate ?? false)
  }
  if (isChanged)
    rightClickMenuState.set({ ...rightClickMenuState.get(), items = items.map(@(i) clone i) })
}

function closeDargMenu(shownIdx = null) {
  if (dargMenu == null)
    return
  let { config, owner, onClose, items } = dargMenu
  dargMenu = null
  clearTimer(updateDargMenu)
  rightClickMenuState.set(null)
  let applyFunc = shownIdx == null ? null : config.actions?[items[shownIdx].idx]?.action
  if (applyFunc != null)
    call_for_handler(owner, applyFunc)
  onClose?(applyFunc != null)
}


local lastMenuUid = 0

function openDargMenu(config, owner, position, orientation, onClose) {
  closeDargMenu()
  let items = getShownItems(config, owner)
  if (items.len() == 0) {
    onClose?(false)
    return null
  }
  let uid = ++lastMenuUid
  dargMenu = { config, owner, onClose, items, uid }
  rightClickMenuState.set({ items = items.map(@(i) clone i), pos = position ?? get_dagui_mouse_cursor_pos_RC(),
    isRightOriented = orientation == RCLICK_MENU_ORIENT.RIGHT, uid,
    needPadCursor = !is_mouse_last_time_used() })
  if (items.findvalue(@(i) i.needTimer) != null) {
    
    updateDargMenu()
    setInterval(1.0, updateDargMenu)
  }
  return @() dargMenu?.uid == uid ? closeDargMenu() : null
}

eventbus_subscribe("rightClickMenu.action", function(p) {
  if (p.uid == dargMenu?.uid)
    closeDargMenu(p.action == "pick" ? p.shownIdx : null)
})

addListenersWithoutEnv({ SwitchedBaseHandler = @(_) closeDargMenu() })

function openRightClickMenu(config, owner, position = null, orientation = null, onClose = null) {
  if (config instanceof Array)
    config = { actions = config }
  if (isInFlight())
    return openDargMenu(config, owner, position, orientation, onClose)
  handlersManager.loadHandler(RightClickMenu, {
    config
    owner
    position
    orientation
    onClose
  })
}

return freeze({ openRightClickMenu })
