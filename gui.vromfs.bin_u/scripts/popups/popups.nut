from "dagor.workcycle" import defer, setTimeout, clearTimer
import "%sqStdLibs/helpers/u.nut" as u
from "gameplayBinding" import isInFlight
from "eventbus" import eventbus_subscribe
from "%appGlobals/popups/battlePopupsState.nut" import battlePopupsState, hasDaguiPopup
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%scripts/g_listener_priority.nut" import DEFAULT_HANDLER
from "%scripts/contacts/contactsInfo.nut" import colorizeWhitePsnIcon, createPsnBlackIcon
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%scripts/gamercard/gamercardHelpers.nut" import getActiveGamercardPopupNestObj
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "dagor.time" import get_time_msec
from "%scripts/dagui_library.nut" import *
from "%scripts/utils/delayedActions.nut" import LOST_DELAYED_ACTION_MSEC

























const MAX_POPUPS_ON_SCREEN = 3
const DEFAULT_LIFETIME_MSEC = 10000

let psnBlackIcon = createPsnBlackIcon()
let popupsList = []
let suspendedPopupsList = []
let dargPopups = []
local lastDargUid = 0

let updateDaguiPopupState = @() hasDaguiPopup.set(popupsList.findvalue(@(p) !p.isDarg) != null)

battlePopupsState.set(null)
updateDaguiPopupState()
local lastPerformDelayedCallTime = 0

class DaguiPopupAnchor {
  nest = null

  constructor(nestObj) { this.nest = nestObj }

  isValid = @() checkObj(this.nest)
  isEqual = @(other) other instanceof this.getclass() && this.nest.isEqual(other.nest)
  getBox = @() { pos = this.nest.getPosRC(), size = this.nest.getSize() }
}

local registeredDargAnchor = null
let gamercardPosition = @() [to_pixels("1@bw + 0.5@rw - 0.4@sf - 0.55@titleLogoPlateWidth"), to_pixels("@topBarHeight")]

class DargBattleAnchor {
  getPosition = null

  constructor(getPos) { this.getPosition = getPos }

  isValid = @() registeredDargAnchor == this
  isEqual = @(other) other == this
  getBox = @() { pos = this.getPosition() ?? const [0, 0],
    size = [to_pixels("0.4@sf"), to_pixels("100@sf/@pf")] }
}

let isBattleAnchorOn = @() registeredDargAnchor != null && isInFlight()

function registerDargPopupAnchor(getPosition = gamercardPosition) {
  let anchor = DargBattleAnchor(getPosition)
  registeredDargAnchor = anchor
  return anchor
}

function unregisterDargPopupAnchor(anchor) {
  if (registeredDargAnchor == anchor)
    registeredDargAnchor = null
}

function updateDargPopups() {
  if (dargPopups.len() == 0)
    return
  dargPopups.replace_with(dargPopups.filter(@(p) p.isValidView()))
  let nests = []
  foreach (p in dargPopups) {
    let { dargAnchor } = p
    let nest = nests.findvalue(@(n) n.anchor.isEqual(dargAnchor))
      ?? nests.append({ anchor = dargAnchor, ...dargAnchor.getBox(), popups = [] }).top()
    nest.popups.append({ uid = p.uid, title = p.title ?? "", msg = p.message,
      buttons = p.buttons.map(@(b) { id = b.id, text = b.text }), hasClickAction = p.onClickPopupAction != null })
  }
  let state = nests.len() == 0 ? null : nests.map(@(n) { pos = n.pos, size = n.size, popups = n.popups })
  
  if (!u.isEqual(state, battlePopupsState.get()))
    battlePopupsState.set(state)
}

function refreshDargPopupAnchor(anchor) {
  if (anchor != null && registeredDargAnchor == anchor)
    updateDargPopups()
}

let getPopupCount = @() popupsList.len()

function getByGroup(sourcePopup) {
  if (!sourcePopup.groupName)
    return null

  return u.search(popupsList,
    @(popup) popup.groupName == sourcePopup.groupName)
}

function savePopup(newPopup) {
  local index = -1
  if (newPopup.groupName)
    index = suspendedPopupsList.findindex(
      @(popup) popup.groupName == newPopup.groupName) ?? -1

  if (index >= 0)
    suspendedPopupsList.remove(index)

  suspendedPopupsList.insert(max(index, 0), newPopup)
}

function canShowPopup() {
  if (isBattleAnchorOn())
    return !hasDaguiModalOverBattle.get()
  let popupNestObj = getActiveGamercardPopupNestObj()
  if (!checkObj(popupNestObj))
    return false

  return popupNestObj.getModalCounter() == 0
}

function removeInvalidPopups() {
  for (local i = popupsList.len() - 1; i >= 0; --i)
    if (!popupsList[i].isValidView())
      popupsList.remove(i)
  updateDargPopups()
}

function removePopup(popup) {
  for (local i = 0; i < popupsList.len(); i++) {
    let checkedPopup = popupsList[i]
    if (checkedPopup == popup) {
      popupsList.remove(i)
      break
    }
  }
  updateDaguiPopupState()
}

function performDelayedFlushPopupsIfCan() {
  let curTime = get_time_msec()
  if (curTime - lastPerformDelayedCallTime < LOST_DELAYED_ACTION_MSEC)
    return

  let self = callee()
  lastPerformDelayedCallTime = curTime
  defer(
    function() {
      lastPerformDelayedCallTime = 0

      removeInvalidPopups()
      for (local i = suspendedPopupsList.len() - 1; i >= 0; --i) {
        let popup = suspendedPopupsList[i]
        if (canShowPopup()) {
          u.removeFrom(suspendedPopupsList, popup)

          let popupByGroup = getByGroup(popup)
          if (popupByGroup) {
            popupByGroup.destroy(true)
            removePopup(popupByGroup)
            self()
          }

          let popupNestObj = isBattleAnchorOn() ? null : getActiveGamercardPopupNestObj()
          popup.show(popupNestObj)
          popupsList.append(popup)

          if (getPopupCount() > MAX_POPUPS_ON_SCREEN)
            popupsList.remove(0).destroy(true)
        }
      }
      updateDaguiPopupState()
    }
  )
}

class Popup {
  static POPUP_BLK = "%gui/popup/popup.blk"
  static POPUP_BUTTON_BLK = "%gui/popup/popupButton.blk"

  title = ""
  message = ""
  groupName = null
  lifetime = null
  handler = null
  buttons = []
  selfObj = null
  onClickPopupAction = null
  isDarg = false
  uid = 0
  dargAnchor = null
  onTimeout = null

  constructor(config) {
    this.onClickPopupAction = config.onClickPopupAction
    this.buttons = config.buttons ?? []
    this.handler = config.handler
    this.groupName = config.groupName
    this.title = config.title
    this.message = (config.msg ?? "").replace(psnBlackIcon, PSN_ICON)
    this.lifetime = config.lifetime
  }

  function isValidView() {
    return this.isDarg ? (this.dargAnchor?.isValid() ?? false) : checkObj(this.selfObj)
  }

  
  function showInDarg(anchor) {
    lastDargUid++
    this.uid = lastDargUid
    this.dargAnchor = anchor
    let self = this
    this.onTimeout = @() self.requestDestroy(false)
    setTimeout((this.lifetime > 0 ? this.lifetime : DEFAULT_LIFETIME_MSEC) / 1000.0, this.onTimeout)
    dargPopups.append(this)
    updateDargPopups()
  }

  function show(popupNestObj) {
    
    this.isDarg = isInFlight()
    if (this.isDarg)
      return this.showInDarg(registeredDargAnchor ?? DaguiPopupAnchor(popupNestObj))
    popupNestObj.setUserData(this)

    let popupGuiScene = get_cur_gui_scene()
    this.selfObj = popupGuiScene.createElementByObject(popupNestObj, this.POPUP_BLK, "popup", this)

    if (!u.isEmpty(this.title))
      this.selfObj.findObject("title").setValue(this.title)
    else
      this.selfObj.findObject("title").show(false)

    this.selfObj.findObject("msg").setValue(colorizeWhitePsnIcon(this.message))
    this.selfObj["skip-navigation"] = (this.onClickPopupAction == null) ? "yes" : "no"

    let obj = this.selfObj.findObject("popup_buttons_place")
    foreach (button in this.buttons) {
      let buttonObj = popupGuiScene.createElementByObject(obj, this.POPUP_BUTTON_BLK, "Button_text", this)
      buttonObj.id = button.id
      buttonObj.setValue(button.text)
    }

    this.selfObj.setUserData(this)

    if (this.lifetime > 0)
      this.selfObj.timer_interval_msec = this.lifetime.tostring()
  }

  function destroy(isForced = false) {
    if (this.isDarg) {
      this.dargAnchor = null
      clearTimer(this.onTimeout)
      updateDargPopups()
    }
    else if (checkObj(this.selfObj))
      this.selfObj.fade = isForced ? "forced" : "out"
  }

  function requestDestroy(isForced = true) {
    this.destroy(isForced)
    removePopup(this)
    performDelayedFlushPopupsIfCan()
  }

  function performPopupAction(func) {
    if (!func)
      return
    if (this.handler != null)
      func.call(this.handler)
    else
      func()
  }

  function onClickPopup(_obj) {
    if (this.onClickPopupAction)
      this.performPopupAction(this.onClickPopupAction)
    this.requestDestroy()
  }

  function onRClickPopup(_obj) {
    this.requestDestroy()
  }

  function onClosePopup(_obj) {
    this.requestDestroy()
  }

  function onPopupButtonClick(obj) {
    let id = obj?.id
    let button = this.buttons.findvalue(@(b) b.id == id)
    defer(function() {
      if (!this?.isValidView())
        return
      this.performPopupAction(button?.func)
      this.requestDestroy()
    }.bindenv(this))
  }

  function onTimerUpdate(_obj, _dt) {
    this.requestDestroy(false)
  }
}

eventbus_subscribe("battlePopups.action", function(p) {
  let popup = dargPopups.findvalue(@(d) d.uid == p.uid)
  if (p.action == "click")
    popup?.onClickPopup(null)
  else if (p.action == "button")
    popup?.onPopupButtonClick(p)
  else
    popup?.requestDestroy()
})

function addPopup(title, msg, onClickPopupAction = null, buttons = null, handler = null, groupName = null, lifetime = 0) {
  savePopup(Popup({ title, msg, onClickPopupAction, buttons, handler, groupName, lifetime }))
  performDelayedFlushPopupsIfCan()
}

function removePopupByHandler(handler) {
  if (handler == null)
    return

  foreach (_idx, popup in popupsList)
    if (popup.handler == handler) {
      popup.destroy(true)
      removePopup(popup)
      performDelayedFlushPopupsIfCan()
    }

  for (local i = suspendedPopupsList.len() - 1; i >= 0; i--)
    if (suspendedPopupsList[i].handler == handler)
      suspendedPopupsList.remove(i)
}

addListenersWithoutEnv({
  ActiveHandlersChanged = @(_p) performDelayedFlushPopupsIfCan()
}, DEFAULT_HANDLER)

return freeze({
  MAX_POPUPS_ON_SCREEN
  addPopup
  removePopupByHandler
  updateDargPopups
  registerDargPopupAnchor
  unregisterDargPopupAnchor
  refreshDargPopupAnchor
})
