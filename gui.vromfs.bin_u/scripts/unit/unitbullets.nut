from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/unit/unitBlkCache.nut" import blkOptFromPathCachedByUnit
from "%scripts/weaponry/bulletsInfo.nut" import getBulletSetNameByBulletName, getBulletsSearchName, getBulletsSetData, getModificationBulletsEffect
from "%scripts/weaponry/weaponryInfo.nut" import getUnitWeaponry
from "%scripts/unit/unitParams.nut" import getFullUnitBlk
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%sqStdLibs/helpers/u.nut" import appendOnce
from "string" import format
from "math" import floor
from "unitCalculcation" import calculate_tank_bullet_parameters
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *

let uintModificationsCache = {}
let unitBulletsCache = {}

function addOnceUnitBullet(unit, bullet, weaponBlkName, showAsSingleBullet, isShip = false) {
  if (unit.name not in unitBulletsCache)
    unitBulletsCache[unit.name] <- []

  let { bulletName = "", bulletType, caliber } = bullet

  if (unitBulletsCache[unit.name].findindex(@(v) v.bulletName == bulletName && v.bulletType == bulletType) != null)
    return

  let ammoType = bulletName != "" ? bulletName : bulletType
  let bulletSetName = getBulletSetNameByBulletName(unit, ammoType) ?? ammoType

  if (!showAsSingleBullet) {
    unitBulletsCache[unit.name].append({
      bulletName
      bulletType
      getLocName = @() isShip ? loc($"{bulletType}/name/short") : loc(bulletName)
      caliber
      tooltipId = getTooltipType("MODIFICATION").getTooltipId(unit.name, bulletSetName,
        { graphBullet = { weaponBlkName, bulletName = ammoType } })
    })
    return
  }

  let bulletsSet = getBulletsSetData(unit, bulletSetName)
  if (bulletsSet == null)
    return

  let { shellAnimation = null } = bullet

  let bSet = bulletsSet.__merge({
    bullets = [bulletName]
    bulletAnimations = [shellAnimation]
  })

  let searchName = getBulletsSearchName(unit, bulletName)
  let useDefaultBullet = searchName != bulletName
  let bulletParameters = calculate_tank_bullet_parameters(unit.name,
    (useDefaultBullet && bulletsSet?.weaponBlkName) || getModificationBulletsEffect(searchName),
    useDefaultBullet, false)

  let bulletParams = bulletParameters.findvalue(@(p) p.bulletType == bulletType)

  unitBulletsCache[unit.name].append({
    bulletName
    bulletType
    getLocName = @() isShip ? loc($"{bulletType}/name/short") : $"{format(loc("caliber/mm"), caliber * 1000)} {loc($"{bulletType}/name/short")}"
    caliber
    tooltipId = getTooltipType("SINGLE_BULLET").getTooltipId(unit.name, bulletType, {
      modName = bulletSetName
      bSet
      bulletParams
      graphBullet = { weaponBlkName, bulletName = ammoType }
    })
  })
}

function cacheUintModifications(unit) {
  if (unit.name in uintModificationsCache)
    return

  uintModificationsCache[unit.name] <- unit.getModifications().reduce(function(res, v) {
    let modName = v.name
    res[modName] <- true
    let eff = getModificationBulletsEffect(modName)
    if (eff != "")
      res[eff] <- true
    return res
  }, {})
}

function cacheTankBullets(unit) {
  if (unit.name in unitBulletsCache)
    return

  unitBulletsCache[unit.name] <- []
  let weapons = getUnitWeaponry(unit)
  let cannons = weapons?.weaponsByTypes.cannon ?? weapons?.weaponsByTypes.guns
  if (cannons == null)
    return

  for (local i = 0; i < cannons.len(); i++) {
    let weaponBlocks = cannons[i].weaponBlocks.values()
    for (local j = 0; j < weaponBlocks.len(); j++) {
      let weaponBlock = weaponBlocks[j]
      let weaponBlk = blkOptFromPathCachedByUnit(weaponBlock.blk, unit.name)
      let notUseDefaultBulletInGui = weaponBlk?.notUseDefaultBulletInGui ?? false
      if (!notUseDefaultBulletInGui) {
        let bullets = weaponBlk.getAllByName("bullet")
        bullets.each(@(v) addOnceUnitBullet(unit, v, weaponBlock.blk, bullets.len() > 1))
      }

      let bulletsBlockCount = weaponBlk.blockCount()
      for (local b = 0; b < bulletsBlockCount; b++) {
        let bulletBlk = weaponBlk.getBlock(b)
        let modName = bulletBlk.getBlockName()
        if (modName == "bullet" || (modName not in uintModificationsCache[unit.name]))
          continue
        let bullets = bulletBlk.getAllByName("bullet")
        bullets.each(@(v) addOnceUnitBullet(unit, v, weaponBlock.blk, bullets.len() > 1))
      }
    }
  }
}

function cacheShipBullets(unit) {
  if (unit.name in unitBulletsCache)
    return

  unitBulletsCache[unit.name] <- []

  let unitBlk = getFullUnitBlk(unit.name)
  let weapons = unitBlk.commonWeapons.getAllByName("Weapon")
  let neededWeaponsBlk = weapons
    .filter(@(v) ["primary", "secondary"].contains(v.triggerGroup))
    .reduce(function(res, v) {
      appendOnce(v.blk, res)
      return res
    }, [])

  for (local i = 0; i < neededWeaponsBlk.len(); i++) {
    let weaponBlk = blkOptFromPathCachedByUnit(neededWeaponsBlk[i], unit.name)
    let notUseDefaultBulletInGui = weaponBlk?.notUseDefaultBulletInGui ?? false
    if (!notUseDefaultBulletInGui) {
      let bullets = weaponBlk.getAllByName("bullet")
      bullets.each(@(v) addOnceUnitBullet(unit, v, neededWeaponsBlk[i], bullets.len() > 1, true))
    }

    let bulletsBlockCount = weaponBlk.blockCount()
    for (local b = 0; b < bulletsBlockCount; b++) {
      let bulletBlk = weaponBlk.getBlock(b)
      let modName = bulletBlk.getBlockName()
      if (modName == "bullet" || (modName not in uintModificationsCache[unit.name]))
        continue
      let bullets = bulletBlk.getAllByName("bullet")
      bullets.each(@(v) addOnceUnitBullet(unit, v, neededWeaponsBlk[i], bullets.len() > 1, true))
    }
  }
}

function cacheUnitBullets(unitName, unitType) {
  let unit = getAircraftByName(unitName)
  cacheUintModifications(unit)

  if (unitType == ES_UNIT_TYPE_TANK) {
    cacheTankBullets(unit)
    return
  }
  cacheShipBullets(unit)
}

function getUnitBulletsView(unitName, unitType) {
  cacheUnitBullets(unitName, unitType)

  let bullets = unitBulletsCache[unitName]
  let items = bullets.reduce(function(acc, bullet) {
    let caliber = floor(bullet.caliber * 1000)
    local bulletsByCaliber = acc.findvalue(@(v) v.caliber == caliber)
    if (bulletsByCaliber == null) {
      bulletsByCaliber = { caliber, bullets = [], caliberText = format(loc("caliber/mm"), caliber) }
      acc.append(bulletsByCaliber)
    }
    bulletsByCaliber.bullets.append({ locName = bullet.getLocName(), tooltipId = bullet.tooltipId })
    return acc
  }, [])

  foreach (bulletByCaliber in items) {
    let lastIdx = bulletByCaliber.bullets.len() - 1
    foreach (i, bullet in bulletByCaliber.bullets)
      bullet.isLastItem <- i == lastIdx
  }
  return { items, isTooltipByHold = showConsoleButtons.get() }
}

return freeze({
  getUnitBulletsView
})
