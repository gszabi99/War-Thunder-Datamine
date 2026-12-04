import "%scripts/weaponry/guiStartWeaponryPresets.nut" as guiStartWeaponryPresets
import "%scripts/weaponry/guiStartWeaponrySelectModal.nut" as guiStartWeaponrySelectModal
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/sqDagui/daguiUtil.nut" import setPopupMenuPosAndAlign, move_mouse_on_child_by_value, move_mouse_on_obj
from "%scripts/weaponry/weaponryVisual.nut" import updateModItem, createModItemLayout
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, setLastWeapon, isWeaponEnabled, isDefaultTorpedoes, needSecondaryWeaponsWnd, isWeaponUnavailableInMission, isWeaponAllowedByGameModeRestrictions
from "%scripts/weaponry/bulletsInfo.nut" import getUnitLastBullets, getBulletGroupIndex, getWeaponBlkNameByGroupIdx
from "%scripts/weaponry/weaponryPresets.nut" import INF_VIEW_SIZE_MULTIPLIER
from "%scripts/unit/unitStatus.nut" import isUnitRandomUnit
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "math" import ceil, sqrt
from "%scripts/dagui_library.nut" import *
from "%scripts/dagui_natives.nut" import shop_get_spawn_score
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem

const ROWS_TO_COLUMNS = 3

local CHOOSE_WEAPON_PARAMS = {
  itemParams = null
  alignObj = null
  align = "bottom"
  isForcedAvailable = false
  setLastWeapon = @(unitName, weaponName) setLastWeapon(unitName, weaponName, isUnitRandomUnit(unitName))
  getLastWeapon = @(unitName) getLastWeapon(unitName)
  openSelect = guiStartWeaponrySelectModal
  openPresets = guiStartWeaponryPresets
}

function getWeaponryChoiceGrid(unit, list) {
  let columns = ceil(sqrt(list.len().tofloat() / ROWS_TO_COLUMNS)).tointeger()
  let rows = columns ? ceil(list.len().tofloat() / columns).tointeger() : 0
  let hasWeapon = list.reduce(@(res, el) res || el?.weaponryItem.type == weaponsItem.weapon ? true : false, false)
  return { columns, rows, sizeMultiplier = unit.isHuman() && hasWeapon ? INF_VIEW_SIZE_MULTIPLIER : 1 }
}

function hasSameSpawnScore(unit, list) {
  let uniqueSpawnScores = {}
  foreach (config in list) {
    let groupIndex = getBulletGroupIndex(unit.name, config.weaponryItem)
    let weaponName = getWeaponBlkNameByGroupIdx(unit, groupIndex)
    let spawnScore = shop_get_spawn_score(unit.name, getLastWeapon(unit.name),
      [{name = config.weaponryItem.name, weapon = weaponName}])
    uniqueSpawnScores[spawnScore] <- true
  }
  return uniqueSpawnScores.len() == 1
}
function guiStartChooseUnitWeapon(unit, cb, params = CHOOSE_WEAPON_PARAMS) {
  params = CHOOSE_WEAPON_PARAMS.__merge(params)

  let curWeaponName = params.getLastWeapon(unit.name)
  let isForcedAvailable = params.isForcedAvailable
  let forceShowDefaultTorpedoes = params?.forceShowDefaultTorpedoes ?? false
  let onChangeValueCb = function(weapon) {
    params.setLastWeapon(unit.name, weapon.name)
    cb?(unit.name, weapon.name)
  }

  let list = []
  let lastBullets = getUnitLastBullets(unit)
  let uniqueSpawnScores = {}
  foreach (weapon in unit.getWeapons()) {
    if (isWeaponUnavailableInMission(unit, weapon, isForcedAvailable, forceShowDefaultTorpedoes))
      continue

    let needShowDefTorpedoes = forceShowDefaultTorpedoes && isDefaultTorpedoes(weapon)
    let spawnScore = shop_get_spawn_score(unit.name, weapon.name, lastBullets)
    uniqueSpawnScores[spawnScore] <- true
    list.append({
      weaponryItem = weapon
      selected = curWeaponName == weapon.name
      enabled = (isForcedAvailable || needShowDefTorpedoes || isWeaponEnabled(unit, weapon))
        && isWeaponAllowedByGameModeRestrictions(unit, weapon)
    })
  }

  let isSamePriceForAll = uniqueSpawnScores.len() == 1
  let itemParams = params.itemParams ?? {}
  itemParams.hideSpawnScoreCost <- isSamePriceForAll

  if (needSecondaryWeaponsWnd(unit))
    params.openPresets({ 
        unit = unit
        chooseMenuList   = list
        initLastWeapon   = curWeaponName
        weaponItemParams = itemParams
        onChangeValueCb  = onChangeValueCb
      })
  else
    params.openSelect({
      unit = unit
      list = list
      weaponItemParams = itemParams
      alignObj = params.alignObj
      align = params.align
      onChangeValueCb = onChangeValueCb
    })
}

register_gui_handler("WeaponrySelectModal", class (BaseGuiHandlerWT) {
  wndType      = handlerType.MODAL
  sceneTplName = "%gui/weaponry/weaponrySelectModal.tpl"
  needVoiceChat = false

  unit = null
  list = null
  currentValue = null
  weaponItemParams = null
  onChangeValueCb = null

  align = "bottom"
  alignObj = null

  wasSelIdx = 0
  selIdx = 0

  function getSceneTplView() {
    if (!this.unit || !this.list)
      return null

    let { columns, rows, sizeMultiplier } = getWeaponryChoiceGrid(this.unit, this.list)
    this.wasSelIdx = -1
    let params = { posX = 0, posY = 0, sizeMultiplier }
    let weaponryListMarkup = []
    foreach (idx, config in this.list) {
      let weaponryItem = config?.weaponryItem
      if (!weaponryItem) {
        script_net_assert_once("cant load weaponry",
          $"Error: empty weaponryItem for WeaponrySelectModal. unit = {this.unit?.name}")
        this.list = null 
        return null
      }

      if (config?.selected)
        this.wasSelIdx = idx

      params.posX = rows ? (idx / rows) : 0
      params.posY = rows ? (idx % rows) : 0
      weaponryListMarkup.append(createModItemLayout(idx, this.unit, weaponryItem, weaponryItem.type, params))
    }
    this.weaponItemParams.hideSpawnScoreCost <- hasSameSpawnScore(this.unit, this.list)

    this.selIdx = max(this.wasSelIdx, 0)
    let res = {
      weaponryList = "".join(weaponryListMarkup)
      columns
      rows = rows
      value = this.selIdx
      sizeMultiplier
    }
    return res
  }

  function initScreen() {
    if (!this.list || !this.unit)
      return this.goBack()

    this.align = setPopupMenuPosAndAlign(this.alignObj, this.align, this.scene.findObject("main_frame"))
    this.updateItems()
    this.updateOpenAnimParams()
    move_mouse_on_child_by_value(this.scene.findObject("weapons_list"))
  }

  function updateItems() {
    let listObj = this.scene.findObject("weapons_list")
    let total = min(this.list.len(), listObj.childrenCount())
    for (local i = 0; i < total; i++) {
      let config = this.list[i]
      let itemObj = listObj.getChild(i)
      let enabled = (config?.enabled ?? true)
      itemObj.enable(enabled)

      this.weaponItemParams.visualDisabled <- !enabled || (config?.visualDisabled ?? false)
      updateModItem(this.unit, config.weaponryItem, itemObj, false, this, this.weaponItemParams)
    }
    this.weaponItemParams.visualDisabled <- false
  }

  function updateOpenAnimParams() {
    let animObj = this.scene.findObject("anim_block")
    if (!animObj)
      return
    let size = animObj.getSize()
    if (!size[0] || !size[1])
      return

    local scaleId = "height"
    local scaleAxis = 1
    if (this.align == "left" || this.align == "right") {
      scaleId = "width"
      scaleAxis = 0
    }

    animObj[scaleId] = "1"
    animObj[$"{scaleId}-base"] = "1"
    animObj[$"{scaleId}-end"] = size[scaleAxis].tostring()
  }

  function onChangeValue(obj) {
    this.selIdx = obj.getValue()
    this.goBack()
  }

  function onModItemClick(obj) {
    let idx = to_integer_safe(obj?.holderId, -1)
    if (idx < 0)
      return
    this.selIdx = idx
    this.goBack()
  }

  function afterModalDestroy() {
    if (this.alignObj?.isValid())
      move_mouse_on_obj(this.alignObj)

    if (this.selIdx == this.wasSelIdx
        || !(this.selIdx in this.list)
        || !this.onChangeValueCb)
      return
    this.onChangeValueCb(this.list[this.selIdx]?.weaponryItem)
  }
})

return freeze({
  guiStartChooseUnitWeapon
  getWeaponryChoiceGrid
  hasSameSpawnScore
})