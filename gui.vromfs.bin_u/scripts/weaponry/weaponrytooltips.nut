from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/utils/genericTooltipTypes.nut" import addTooltipTypes
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName
from "%scripts/weaponry/bulletsInfo.nut" import getFakeBulletsModByName, getModificationName, getModBulletSet, isModificationIsShell
from "%scripts/weaponry/bulletsVisual.nut" import getSingleBulletParamToDesc
from "%scripts/weaponry/weaponryTooltipPkg.nut" import updateModType, getTierDescTbl, getSingleWeaponDescTbl, updateSpareType, updateWeaponTooltip, validateWeaponryTooltipParams, setWidthForWeaponsPresetTooltip
  , getInfantryWeaponParamToDesc, getInfantryArmorParamToDesc, getWeaponTooltipView
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/weaponry/penetrationGraphWidgetState.nut" import getPenetrationGraphPanelId, setPendingPenetrationGraph, clearPenetrationGraphWidget
from "%scripts/weaponry/penetrationGraphDataRequest.nut" import requestPenetrationGraphData, requestTooltipPenetrationGraphData
from "string" import format
from "gameplayBinding" import isInFlight
from "unitCalculcation" import calculate_tank_bullet_parameters_for_weapon
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "%scripts/weaponry/weaponryInfo.nut" import WEAPON_TYPE

const INFO_DELAY = 2.0
local infoUnit = null
local infoMod = null
local infoHandler = null
local infoParams = null
let infoShownTiers = {}
local shownTiersUnit = null

function updateTierRevealState(unit, mod, revealTier = false) {
  if (shownTiersUnit != unit) {
    shownTiersUnit = unit
    infoShownTiers.clear()
  }
  let tier = mod?.tier ?? 1
  if (revealTier)
    infoShownTiers[tier] <- true
  return tier <= 1 || (infoShownTiers?[tier] ?? false)
}

local infoTooltipTime = 0.0

let lockedTimerHandler = {
  function onUpdateWeaponTooltip(obj, dt) {
    if (infoTooltipTime <= 0 || infoMod == null)
      return
    infoTooltipTime -= dt
    if (infoTooltipTime > 0)
      return

    let tooltipObj = obj.getParent()
    updateTierRevealState(infoUnit, infoMod, true)
    updateWeaponTooltip(tooltipObj, infoUnit, infoMod, infoHandler, infoParams)
    infoMod = null
    infoHandler = null
  }
}


function getWeaponTooltipArgs(unitName, params) {
  let unit = getAircraftByName(unitName)
  let weapon = unit?.getWeapons().findvalue(@(w) w.name == (params?.weaponName ?? ""))
  if (weapon == null)
    return null
  let { hasPlayerInfo = true, curEdiff = null } = params
  return {
    unit
    weapon
    effect = hasPlayerInfo ? null : {}
    fillParams = {
      hasPlayerInfo
      curEdiff
      mrankDelta = params?.mrankDelta
      weaponsFilterFunc = params?.weaponBlkPath ? (@(path, _blk) path == params.weaponBlkPath) : null
      needDescInArrayForm = true 
      markupFileName = "%gui/weaponry/weaponsPresetTooltip.tpl"
      needAdditionalMarkupInShellDesc = !isInFlight()
    }
  }
}

function getModTooltipArgs(unitName, params) {
  let unit = getAircraftByName(unitName)
  let { modName = "" } = params
  let mod = unit == null ? null : (getModificationByName(unit, modName) ?? getFakeBulletsModByName(unit, modName))
  if (mod == null)
    return null
  let bulletsSet = getModBulletSet(unit, mod)
  let isCountermeasure = bulletsSet?.weaponType == WEAPON_TYPE.COUNTERMEASURES
  let isShell = bulletsSet != null && !isCountermeasure
  updateModType(unit, mod)
  let fillParams = !isShell ? params : params.__merge({ isBulletCard = true,
    markupFileName = "%gui/weaponry/shellTooltip.tpl", needAdditionalMarkupInShellDesc = !isInFlight() })
  return { unit, mod, isShell, fillParams }
}


let hasNoDaguiFallback = @(params) (params?.isInHudActionBar ?? false) || (params?.noDaguiFallback ?? false)
let hasPenetrationGraph = @(view) view?.bulletPenetrationData?.kineticPenetration?.tooltipId != null
let penetrationGraphTitle = @(bulletNameTxt) " ".concat(loc("mainmenu/shellPenetration"), bulletNameTxt)
let modificationDetails = @(view) { view = { ...view, showModificationDetails = true } }

addTooltipCardView("MODIFICATION", function(unitName, params, onUpdate) {
  let args = getModTooltipArgs(unitName, params)
  let noFallback = hasNoDaguiFallback(params)
  let respawnGraph = params?.respawnGraph ?? false
  let respawnUnitHold = params?.respawnUnitHold ?? false
  if (args == null)
    return null
  let { unit, mod, fillParams } = args
  let directRespawn = respawnGraph && isInFlight()
  if ((respawnUnitHold && isInFlight()) || (directRespawn && !args.isShell)) {
    return modificationDetails(getWeaponTooltipView(unit, mod, { ...fillParams, useDargBulletActions = true }, null,
      @(view) onUpdate(modificationDetails(view))))
  }
  if (!args.isShell && (params?.noDaguiFallback ?? false)) {
    return modificationDetails(getWeaponTooltipView(unit, mod, fillParams, null, @(v) onUpdate(modificationDetails(v))))
  }
  if (!args.isShell)
    return null
  let needsGraphOwner = unit.isTank() && !noFallback
  if (needsGraphOwner && !respawnGraph)
    return null
  function mkRes(view) {
    if (directRespawn) {
      let { kineticPenetration = null, highEnergyPenetration = null, cumulativePenetration = null } =
        view?.bulletPenetrationData ?? {}
      let respawnNonKineticShell = needsGraphOwner && !(view?.delayed ?? false) && kineticPenetration == null
        && (highEnergyPenetration != null || cumulativePenetration != null)
      return { ...modificationDetails(view), respawnNonKineticShell }
    }
    return !noFallback && (needsGraphOwner || view?.warningText != null)
      && !(respawnGraph && hasPenetrationGraph(view)) ? null : { view }
  }
  let viewParams = directRespawn ? { ...fillParams, useDargBulletActions = true } : fillParams
  return mkRes(getWeaponTooltipView(unit, mod, viewParams, null, @(view) onUpdate(mkRes(view))))
})

addTooltipCardView("MODIFICATION_DELAYED_TIER", function(unitName, params, onUpdate) {
  if (!(params?.respawnUnitHold ?? false) || !isInFlight())
    return null
  let args = getModTooltipArgs(unitName, params)
  if (args == null || args.isShell)
    return null
  let { unit, mod, fillParams } = args
  let canDisplayInfo = updateTierRevealState(unit, mod, params.revealTier)
  let view = getWeaponTooltipView(unit, mod, { ...fillParams, canDisplayInfo, useDargBulletActions = true },
    null, @(updated) onUpdate(modificationDetails(updated)))
  return { ...modificationDetails(view), tierRevealDelay = !canDisplayInfo && view.delayed ? INFO_DELAY : null }
})

addTooltipCardView("SPARE", function(unitName, params, onUpdate) {
  let unit = getAircraftByName(unitName)
  if (unit?.spare == null)
    return null
  updateSpareType(unit.spare)
  return modificationDetails(getWeaponTooltipView(unit, unit.spare, params, null, @(v) onUpdate(modificationDetails(v))))
})

addTooltipCardView("WEAPON_PRESET_TIER", function(unitName, params, _onUpdate) {
  let unit = getAircraftByName(unitName)
  return unit == null ? null : { view = getTierDescTbl(unit, params.__merge({ canAddNestedTooltips = false })) }
})

addTooltipCardView("INFANTRY_WEAPON", @(_unitName, params, _onUpdate)
  { view = getInfantryWeaponParamToDesc(params?.weaponName ?? "") })

addTooltipCardView("INFANTRY_ARMOR", @(unitName, params, _onUpdate)
  { view = getInfantryArmorParamToDesc(unitName, params?.armorName ?? "bulletproof_vest_empty") })

addTooltipCardView("WEAPON", function(unitName, params, onUpdate) {
  let args = getWeaponTooltipArgs(unitName, params)
  if (args == null)
    return null
  let { unit, weapon, fillParams, effect } = args
  
  fillParams.canAddNestedTooltips <- false
  return { view = getWeaponTooltipView(unit, weapon, fillParams, effect, @(view) onUpdate({ view })) }
})

function getSingleBulletView(unit, params) {
  let { modName = "", bulletName = "", bulletParams = {}, bSet = {}, graphBullet = null } = params
  let useMountedRound = (params?.respawnUnitHold ?? false) && isInFlight()
    && graphBullet?.weaponBlkName != null && graphBullet?.bulletName != null
  let mountedRound = useMountedRound
    ? calculate_tank_bullet_parameters_for_weapon(unit.name, graphBullet.weaponBlkName, graphBullet.bulletName)?[0]
    : null
  let locName = " ".concat(format(loc("caliber/mm"), bSet.caliber),
    getModificationName(unit, modName), loc($"{bulletName}/name/short"))
  let roundForGraph = useMountedRound && mountedRound == null ? null : graphBullet
  return getSingleBulletParamToDesc(unit, locName, bulletName, bSet, mountedRound ?? bulletParams, modName, roundForGraph)
}

let getSingleWeaponView = @(unit, params) getSingleWeaponDescTbl(unit,
  isInFlight() ? params : params.__merge({ needAdditionalMarkupInShellDesc = true }))

foreach (ttype, buildView in { SINGLE_BULLET = getSingleBulletView, SINGLE_WEAPON = getSingleWeaponView })
  addTooltipCardView(ttype, function(unitName, params, _onUpdate) {
    let unit = getAircraftByName(unitName)
    if (unit == null)
      return null
    let heldBullet = ttype == "SINGLE_BULLET" && (params?.respawnUnitHold ?? false) && isInFlight()
    if (heldBullet && params?.bSet?.caliber == null)
      return null
    let view = buildView(unit, params.__merge({ canAddNestedTooltips = false }))
    return !hasPenetrationGraph(view) || hasNoDaguiFallback(params) || heldBullet ? { view } : null
  })

addTooltipCardView("PENETRATION_GRAPH", function(_id, params, onUpdate) {
  let { weaponBlkName = "", bulletName = "", bulletNameTxt = "", esUnitType = null } = params
  if (weaponBlkName == "" || bulletName == "")
    return null
  let title = penetrationGraphTitle(bulletNameTxt)
  local initial = { view = { title, graphParams = [] } }
  requestPenetrationGraphData({ weaponBlkName, bulletName, esUnitType }, function(graphParams) {
    let response = { view = { title, graphParams } }
    if (initial != null)
      initial = response
    else
      onUpdate(response)
  })
  let response = initial
  initial = null
  return response
})

let tooltipTypes = {
  SINGLE_BULLET = {
    isModalTooltip = true
    getTooltipId = function(unitName, bulletName = "", params = null, _p3 = null) {
      let p = params ? clone params : {}
      p.bulletName <- bulletName
      return this._buildId(unitName, p)
    }
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, params) {
      let unit = getAircraftByName(unitName)
      if (!unit)
        return false
      obj["noPadding"] = "yes"
      obj["transparent"] = "yes"
      let data = handyman.renderCached("%gui/weaponry/shellTooltip.tpl", getSingleBulletView(unit, params))
      obj.getScene().replaceContentFromText(obj, data, data.len(), handler)
      return true
    }
  }

  MODIFICATION = { 
    isModalTooltip = true
    getTooltipId = function(unitName, modName = "", params = null, _p3 = null) {
      let p = validateWeaponryTooltipParams(params)
      p.modName <- modName
      return this._buildId(unitName, p)
    }
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, params) {
      let args = getModTooltipArgs(unitName, params)
      if (args == null)
        return false

      obj["transparent"] = "yes"
      obj["noPadding"] = "yes"
      updateWeaponTooltip(obj, args.unit, args.mod, handler, args.fillParams)
      return true
    }
  }

  INFANTRY_WEAPON = {
    getTooltipId = function(unitName, weaponName) {
      let p = { weaponName }
      return this._buildId(unitName, p)
    }
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, _unitName, params) {
      let view = getInfantryWeaponParamToDesc(params.weaponName)
      if (view == null)
        return false

      obj["transparent"] = "yes"
      obj["noPadding"] = "yes"

      let data = handyman.renderCached("%gui/weaponry/weaponTooltip.tpl", view)
      obj.getScene().replaceContentFromText(obj, data, data.len(), handler)

      return true
    }
  }

  INFANTRY_ARMOR = {
    getTooltipId = @(unitName, armorName) this._buildId(unitName, { armorName })
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, params) {
      let view = getInfantryArmorParamToDesc(unitName, params.armorName)
      if (view == null)
        return false

      obj["transparent"] = "yes"
      obj["noPadding"] = "yes"

      let data = handyman.renderCached("%gui/weaponry/infantryArmorTooltip.tpl", view)
      obj.getScene().replaceContentFromText(obj, data, data.len(), handler)

      return true
    }
  }

  PRIMARY_WEAPON = {
    getTooltipId = @(unitName, modName = "", params = null, _p3 = null)
      this._buildId(unitName,
        (validateWeaponryTooltipParams(params)).__merge({ modName }))
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, params) {
      let unit = getAircraftByName(unitName)
      if (!unit)
        return false
      let { modName = "" } = params
      let mod = modName == "" ? null : getModificationByName(unit, modName)
      let weaponMod = {
        name = modName,
        type = weaponsItem.primaryWeapon,
        weaponUpgrades = mod == null ? unit.weaponUpgrades : mod?.weaponUpgrades
      }
      obj["noPadding"] = "yes"
      obj["transparent"] = "yes"
      params.markupFileName <- "%gui/weaponry/mainWeaponTooltip.tpl"

      updateWeaponTooltip(obj, unit, weaponMod, handler, params)
      return true
    }
  }

  SINGLE_WEAPON = {
    isCustomTooltipFill = true
    isModalTooltip = true
    fillTooltip = function(obj, handler, unitName, params) {
      if (!obj?.isValid())
        return false

      let unit = getAircraftByName(unitName)
      if (!unit)
        return false

      obj["noPadding"] = "yes"
      obj["transparent"] = "yes"

      let descTbl = getSingleWeaponView(unit, params)
      setWidthForWeaponsPresetTooltip(obj, descTbl)

      let data = handyman.renderCached(("%gui/weaponry/weaponsPresetTooltip.tpl"), descTbl)
      obj.getScene().replaceContentFromText(obj, data, data.len(), handler)
      return true
    }
  }

  WEAPON = { 
    isModalTooltip = true
    getTooltipId = function(unitName, weaponName = "", params = null, _p3 = null) {
      let p = validateWeaponryTooltipParams(params)
      p.weaponName <- weaponName
      return this._buildId(unitName, p)
    }
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, params) {
      let args = obj?.isValid() ? getWeaponTooltipArgs(unitName, params) : null
      if (args == null)
        return false

      obj["noPadding"] = "yes"
      obj["transparent"] = "yes"
      updateWeaponTooltip(obj, args.unit, args.weapon, handler, args.fillParams, args.effect)
      return true
    }
  }

  SPARE = { 
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, ...) {
      if (!checkObj(obj))
        return false

      let unit = getAircraftByName(unitName)
      let spare = unit?.spare
      if (!spare)
        return false

      updateSpareType(spare)
      updateWeaponTooltip(obj, unit, spare, handler)
      return true
    }
  }

  WEAPON_PRESET_TIER = {
    getTooltipId = @(unitName, params)
      this._buildId(unitName, params)

    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unitName, params) {
      if (!checkObj(obj))
        return false

      let unit = getAircraftByName(unitName)
      if (!unit)
        return false

      obj["noPadding"] = "yes"
      obj["transparent"] = "yes"

      let descTbl = getTierDescTbl(unit, params)
      setWidthForWeaponsPresetTooltip(obj, descTbl)

      let data = handyman.renderCached(("%gui/weaponry/weaponsPresetTooltip.tpl"), descTbl)
      obj.getScene().replaceContentFromText(obj, data, data.len(), handler)

      return true
    }
  }

  PENETRATION_GRAPH = {
    getTooltipId = @(bullet) this._buildId(bullet.bulletName, bullet)
    isModalTooltip = true
    isCustomTooltipFill = true
    modalPreferredSide = "center"
    fillTooltip = function(obj, handler, _id, params) {
      let { infoWnd = null, weaponBlkName = "", bulletName = "", bulletNameTxt = "",
        esUnitType = null } = params ?? {}
      if (bulletName == "")
        return false

      let data = handyman.renderCached("%gui/weaponry/penetrationGraphTooltip.tpl", {
        bulletNameTxt = penetrationGraphTitle(bulletNameTxt)
        graphPanelId = getPenetrationGraphPanelId()
      })
      let guiScene = obj.getScene()
      guiScene.replaceContentFromText(obj, data, data.len(), handler)

      
      
      setPendingPenetrationGraph(infoWnd ?? obj, handler)
      
      requestTooltipPenetrationGraphData({ weaponBlkName, bulletName, esUnitType })
      return true
    }

    onClose = @(_obj) clearPenetrationGraphWidget()
  }

  MODIFICATION_DELAYED_TIER = { 
    getTooltipId = @(unitName, modName = "", params = null, _p3 = null)
      this._buildId(unitName, (params ?? {}).__merge({ modName }))
    isCustomTooltipFill = true

    function fillTooltip(obj, handler, unitName, params) {
      let unit = getAircraftByName(unitName)
      if (!unit)
        return false
      let { modName = "" } = params
      let mod = getModificationByName(unit, modName)
      if (!mod)
        return false

      infoUnit = unit
      let canDisplayInfo = updateTierRevealState(unit, mod)

      obj["noPadding"] = "yes"
      obj["transparent"] = "yes"

      if (isModificationIsShell(unit, mod)) {
        params.isBulletCard <- true
        params.markupFileName <- "%gui/weaponry/shellTooltip.tpl"
      }

      updateModType(unit, mod)
      updateWeaponTooltip(obj, unit, mod, handler, (params ?? {}).__merge({ canDisplayInfo }))

      infoMod = mod
      infoHandler = handler
      infoParams = params
      infoTooltipTime = INFO_DELAY
      obj.findObject("weapons_timer").setUserData(canDisplayInfo ? null : lockedTimerHandler)
      return true
    }

    function onClose(_obj) {
      infoHandler = null
      infoMod = null
    }
  }
}

return addTooltipTypes(tooltipTypes)
