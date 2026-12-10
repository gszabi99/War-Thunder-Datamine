from "%scripts/weaponry/weaponryPresets.nut" import getWeaponParamsByWeaponBlkPath
from "%scripts/weaponry/bulletsInfo.nut" import getBulletSetNameByBulletName, getBulletsSetData, getBulletsSearchName, getModificationBulletsEffect
from "%scripts/modalInfo/modalInfo.nut" import openModalInfo, destroyModalInfo, getModalInfoByUnitId, isUseGamePad
from "%scripts/utils/delayedTooltip.nut" import delayedTooltipOnHover
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "eventbus" import eventbus_subscribe, eventbus_send
from "%sqstd/string.nut" import endsWith
from "dagor.workcycle" import resetTimeout, clearTimer
from "hangar" import hangar_get_current_unit_name
from "unitCalculcation" import calculate_tank_bullet_parameters
from "json" import parse_json
from "%scripts/dagui_library.nut" import *
from "app" import isAppActive

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { SINGLE_WEAPON, MODIFICATION, SINGLE_BULLET } = require("%scripts/weaponry/weaponryTooltips.nut")

let shellFocusedInHangar = Watched("")

const DELAYED_SHOW_HINT_SEC = 0.3

let defData = {
  isVisible = false
  needShow = false
  needUpdate = false
  obj = null
  viewData = null
}

const delayedTooltipButtonParamsText = @"
  on_pushed:t='gcb.delayedTooltipPush'
  on_hold_start:t='gcb.delayedTooltipHoldStart'
  on_hold_stop:t='gcb.delayedTooltipHoldStop'
  on_hover:t='gcb.delayedTooltipHover'
  on_unhover:t='gcb.delayedTooltipHover'
"
const shellClickButtonText = @"
tdiv {
  id:t='shell_click_btn'
  size:t='pw, ph'
  tooltipId:t=''
  behavior:t='button'
  on_click:t='onShellClick'
  {additionalParams}
  focusBtnName:t='A'
}"

function addShellClickButton(obj) {
  let handler = handlersManager.getActiveBaseHandler()
  if (handler == null)
    return

  let additionalParams = isUseGamePad() ? delayedTooltipButtonParamsText : ""
  let data = shellClickButtonText.subst({ additionalParams })
  handler.guiScene.replaceContentFromText(obj, data, data.len(), handler)
}

function isShellFocusedInHangar(shellName) {
  if (shellFocusedInHangar.get() == "")
    return false
  return shellFocusedInHangar.get() == shellName
}

function openPresetWndForShell(obj) {
  destroyModalInfo()
  let tooltipId = obj?.tooltipId ?? ""
  if (tooltipId == "")
    return
  let params = parse_json(tooltipId)
  let presetName = params?.presetName
  if (presetName == null)
    return
  eventbus_send("click_demonstrated_shell", { presetName })
}

function openDelayedOrModalTooltip(obj, tooltipProvider, unitName, params, isCursorInBoundsOptional, getTooltipIdFn) {
  obj.tooltipId = getTooltipIdFn()
  obj.getScene().applyPendingChanges(false)
  if (isUseGamePad()) {
    delayedTooltipOnHover(obj, isCursorInBoundsOptional)
    return
  }
  let handler = handlersManager.getActiveBaseHandler()
  openModalInfo(obj.getParent().getParent(), handler, tooltipProvider, unitName, params, null, isCursorInBoundsOptional)
}

function fillSecondaryWeaponHint(obj, unitName, weaponBlkName, presetName, bullets) {
  let weapon = getWeaponParamsByWeaponBlkPath(unitName, weaponBlkName)
  if (weapon == null) {
    obj.show(false)
    return
  }
  obj.show(true)
  if (presetName == "")
    presetName = weapon.presetId
  let params = { blkPath = weaponBlkName, tType = weapon.trigger, presetName = presetName,
    tooltipId = weaponBlkName }
  if (bullets > 0)
    params.shellCount <- bullets
  let isCursorInBoundsOptional = @() isShellFocusedInHangar(weaponBlkName)
  let tooltipObj = obj.findObject("shell_click_btn") ?? obj
  openDelayedOrModalTooltip(tooltipObj, SINGLE_WEAPON, unitName, params, isCursorInBoundsOptional,
    @() SINGLE_WEAPON.getTooltipId(unitName, params))
}

function fillBulletHint(obj, unitName, bulletName, bulletType) {
  let unit = getAircraftByName(unitName)
  if (unit == null) {
    obj.show(false)
    return
  }

  let ammoType = bulletName != "" ? bulletName : bulletType
  let bulletSetName = getBulletSetNameByBulletName(unit, bulletName)
  let modName = bulletSetName ?? ammoType
  let bulletsSet = getBulletsSetData(unit, modName)
  if (bulletsSet == null) {
    obj.show(false)
    return
  }
  obj.show(true)
  let isBulletBelt = (bulletsSet?.isBulletBelt ?? false)
    && ((bulletsSet?.bulletDataByType.len() ?? 0) > 1)
  let tooltipObj = obj.findObject("shell_click_btn") ?? obj
  let isCursorInBoundsOptional = @() isShellFocusedInHangar(bulletName)
  if (!isBulletBelt) {
    let params = { modName = bulletSetName, tooltipId = bulletSetName }
    params.__update({ forceHideActionText = true })
    openDelayedOrModalTooltip(tooltipObj, MODIFICATION, unitName, params, isCursorInBoundsOptional,
      @() MODIFICATION.getTooltipId(unitName, bulletSetName, params))
  }
  else {
    let bSet = bulletsSet.__merge({ bullets = [bulletType] },
      bulletsSet.bulletDataByType?[bulletType] ?? {})

    let searchName = getBulletsSearchName(unit, modName)
    let useDefaultBullet = searchName != modName
    let bulletParameters = calculate_tank_bullet_parameters(unit.name,
      useDefaultBullet ? bulletsSet.weaponBlkName : getModificationBulletsEffect(searchName),
      useDefaultBullet, false)

    let bulletParams = bulletParameters.findvalue(@(p) p.bulletType == bulletType)
    let params = {
      bulletName = bulletType
      modName = bulletName
      bSet
      bulletParams
      tooltipId = $"{bulletName}_{modName}"
    }
    params.__update({ forceHideActionText = true })
    openDelayedOrModalTooltip(tooltipObj, SINGLE_BULLET, unitName, params, isCursorInBoundsOptional,
      @() SINGLE_BULLET.getTooltipId(unitName, bulletType, params))
  }
}

function fillWeaponsHint(obj, viewData) {
  let { unitName, weaponName, presetName, bulletType, bullets } = viewData
  if (unitName == "") {
    obj.show(false)
    return
  }

  addShellClickButton(obj)
  if (endsWith(weaponName, ".blk"))
    fillSecondaryWeaponHint(obj, unitName, weaponName, presetName, bullets)
  else
    fillBulletHint(obj, unitName, weaponName, bulletType)
}

let hintsDataById = {
  clickToView = {
    objId = "click_to_view_hint"
  }.__update(defData)
  weaponsHint = {
    objId = "custom_hint"
    updateObjData = fillWeaponsHint
    isModalTooltip = true
    afterHide = @() shellFocusedInHangar.set("")
  }.__update(defData)
}

local screen = [ 0, 0 ]
local unsafe = [ 0, 0 ]
local offset = [ 0, 0 ]

function initBackgroundModelHint(handler) {
  let obj = handler.scene.findObject("hangar_hint")
  if (!obj?.isValid())
    return
  let cursorOffset = handler.guiScene.calcString("22@dp", null)
  screen = [ screen_width(), screen_height() ]
  unsafe = [ handler.guiScene.calcString("@bw", null), handler.guiScene.calcString("@bh", null) ]
  offset = [ cursorOffset, cursorOffset ]

  obj.setUserData(handler)
}

function getHintObj(hintData) {
  let { obj, objId } = hintData
  if (obj?.isValid())
    return obj
  let handler = handlersManager.getActiveBaseHandler()
  if (!handler)
    return null
  let res = handler.scene.findObject(objId)
  return res?.isValid() ? res : null
}

function placeBackgroundModelHint(obj) {
  let hintDataToShow = hintsDataById.findvalue(@(v) v.needShow)
  if (hintDataToShow == null)
    return

  let { isModalTooltip = false } = hintDataToShow

  let cursorPos = get_dagui_mouse_cursor_pos_RC()
  let size = isModalTooltip ? [2*offset[0], 2*offset[1]] : obj.getSize()
  let [posX, posY] = isModalTooltip
    ? [cursorPos[0] - offset[0], cursorPos[1] - offset[1]]
    : [cursorPos[0] + offset[0], cursorPos[1] + offset[1]]

  obj.left = clamp(posX, unsafe[0], max(unsafe[0], screen[0] - unsafe[0] - size[0])).tointeger()
  obj.top = clamp(posY, unsafe[1], max(unsafe[1], screen[1] - unsafe[1] - size[1])).tointeger()
  obj["size"] = isModalTooltip ? $"{size[0]},{size[1]}" : "w,h"
}

function showHint() {
  let hintDataToShow = hintsDataById.findvalue(@(v) v.isVisible)
    ?? hintsDataById.findvalue(@(v) v.needShow)
  if (hintDataToShow == null)
    return

  let hintObj = getHintObj(hintDataToShow)
  if (!hintObj?.isValid())
    return

  let { updateObjData = @(obj, _viewData) obj.show(true), viewData } = hintDataToShow
  hintDataToShow.obj = hintObj
  hintDataToShow.isVisible = true
  hintDataToShow.needUpdate = false
  placeBackgroundModelHint(hintObj.getParent())
  updateObjData(hintObj, viewData)
}

function startHintTimer() {
  if (hintsDataById.findvalue(@(v) v.isVisible && !v.needUpdate)) 
    return
  resetTimeout(DELAYED_SHOW_HINT_SEC, showHint)
}

function hideSingleHint(hintData) {
  if (!hintData.needShow)
    return
  hintData.isVisible = false
  hintData.needShow = false
  hintData.needUpdate = false
  getHintObj(hintData)?.show(false)
  hintData.obj = null
  hintData?.afterHide()
}

function hideAllHints() {
  clearTimer(showHint)
  hintsDataById.each(hideSingleHint)
}

function hideHintAndCheckShowAnother(hintData) {
  hideSingleHint(hintData)
  if (hintsDataById.findvalue(@(v) v.needShow))
    startHintTimer()
}

function showBackgroundModelHint(params) {
  let { isHovered = false } = params
  let { clickToView } = hintsDataById
  if (!isHovered) {
    hideHintAndCheckShowAnother(clickToView)
    return
  }

  if (!isUseGamePad()) 
    return

  clickToView.needShow = true
  startHintTimer()
}

function updateBackgroundModelHint(obj) {
  if (!isAppActive()) {
    hideAllHints()
    return
  }

  placeBackgroundModelHint(obj)
}

eventbus_subscribe("backgroundHangarVehicleHoverChanged", showBackgroundModelHint)

function showWeaponTooltip(params) {
  let unitName = hangar_get_current_unit_name()

  let shownModalInfo = getModalInfoByUnitId(unitName)
  if (shownModalInfo) {
    if (isUseGamePad())
      return
    destroyModalInfo()
  }

  let { weaponsHint } = hintsDataById
  weaponsHint.viewData = {
    unitName
    weaponName = params.name
    presetName = params.presetName
    bulletType = params.bulletType
    bullets = params.bullets
  }
  if (weaponsHint.isVisible) 
    weaponsHint.needUpdate = true

  weaponsHint.needShow = true
  shellFocusedInHangar.set(params.name)
  startHintTimer()
}

eventbus_subscribe("focus_demonstrated_shell", showWeaponTooltip)
eventbus_subscribe("unfocus_demonstrated_shell", @(_) hideHintAndCheckShowAnother(hintsDataById.weaponsHint))

addListenersWithoutEnv({
  ActiveHandlersChanged = @(_p) hideAllHints()
  HangarModelLoading = @(_p) hideAllHints()
})

return freeze({
  initBackgroundModelHint
  updateBackgroundModelHint
  openPresetWndForShell
})
