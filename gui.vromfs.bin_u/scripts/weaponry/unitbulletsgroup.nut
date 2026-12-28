from "%scripts/weaponry/weaponryDescription.nut" import getBulletsListHeader
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName
from "%scripts/weaponry/bulletsInfo.nut" import setUnitLastBullets, isPairBulletsGroup, getOptionsBulletsList, getBulletsOptForRandomUnit, setBulletsOptForRandomUnit, calcBulletLimits, getBulletsPerStep
from "%scripts/weaponry/ammoInfo.nut" import AMMO, getAmmoAmount, isAmmoFree
from "%scripts/weaponry/savedWeaponry.nut" import getSavedBullets
from "%scripts/options/optionsExtNames.nut" import USEROPT_BULLETS0, USEROPT_BULLET_COUNT0
from "%scripts/weaponry/unitForWeapons.nut" import unitNameForWeapons
from "%scripts/options/optionsExt.nut" import get_option
from "string" import format
from "guiOptions" import get_unit_option, set_unit_option, clearUnitOption
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "types" import String

class BulletGroup {
  unit = null
  groupIndex = -1
  selectedName = ""   
  bullets = null  
  bulletsCount = -1
  maxBulletsCount = -1
  gunInfo = null
  guns = 1
  cartridgesPerStep = 1
  bulletsPerStep = 1
  active = false
  canChangeActivity = false
  isForcedAvailable = false
  maxToRespawn = 0
  constrainedTotalCount = 0
  isBulletForRandomUnit = false
  isReadOnly = false
  maxCntPerPilon = 1

  option = null 
  selectedBullet = null 

  constructor(v_unit, v_groupIndex, v_gunInfo, params) {
    this.unit = v_unit
    this.groupIndex = v_groupIndex
    this.gunInfo = v_gunInfo
    this.guns = max(this.gunInfo?.guns ?? 1, 1)
    this.cartridgesPerStep = max(this.gunInfo?.cartridgesPerStep ?? 1, 1)
    this.active = params?.isActive ?? this.active
    this.canChangeActivity = params?.canChangeActivity ?? this.canChangeActivity
    this.isForcedAvailable = params?.isForcedAvailable ?? this.isForcedAvailable
    this.maxToRespawn = params?.maxToRespawn ?? this.maxToRespawn
    this.constrainedTotalCount = params?.constrainedTotalCount ?? this.constrainedTotalCount
    this.isBulletForRandomUnit = params?.isBulletForRandomUnit
    this.isReadOnly = params?.isReadOnly ?? this.isReadOnly
    this.bullets = getOptionsBulletsList(this.unit, this.groupIndex, false, this.isForcedAvailable)
    local bulletIdx = null
    if (this.isBulletForRandomUnit) {
      let lastUsedBullets = getBulletsOptForRandomUnit("USEROPT_BULLETS", this.unit.name, this.groupIndex)
      bulletIdx = lastUsedBullets && this.bullets.values.findindex(@(v) v == lastUsedBullets)
    }
    if (bulletIdx == null)
      bulletIdx = this.bullets.value
    this.selectedName = this.bullets.values?[bulletIdx] ?? ""
    this.bulletsPerStep = getBulletsPerStep(this.gunInfo, this.selectedName)
    this.maxCntPerPilon = this.bullets?.maxCntPerPilon[this.selectedName] ?? 1
    let saveValue = this.bullets.saveValues?[this.bullets.value] ?? ""

    if (!this.isBulletForRandomUnit && !this.isReadOnly
        && getSavedBullets(this.unit.name, this.groupIndex) != saveValue)
      setUnitLastBullets(this.unit, this.groupIndex, this.selectedName)

    let bulletOptionId = USEROPT_BULLET_COUNT0 + this.groupIndex
    local count = null
    if (this.isBulletForRandomUnit)
      count = getBulletsOptForRandomUnit("USEROPT_BULLET_COUNT", this.unit.name, this.groupIndex)
    if (count == null)
      count = get_unit_option(this.unit.name, bulletOptionId)

    if (count instanceof String) 
      clearUnitOption(this.unit.name, bulletOptionId)
    else if (count != null)
      this.bulletsCount = (count / this.cartridgesPerStep).tointeger()
    this.updateCounts()
  }

  function canChangeBulletsCount() {
    return this.gunInfo != null
  }

  hasEnableSecondValue =@() this.bullets.items?[1].enabled ?? false
  canChangePairBulletsCount = @() this.hasEnableSecondValue()

  function getGunIdx() {
    return (this.gunInfo?.gunIdx ?? 0)
  }


  function canSetBullet(bulletName) {
    let bulletIdx = this.bullets.values.indexof(bulletName)
    return bulletIdx != null && this.bullets.items[bulletIdx].enabled
  }

  function setBullet(bulletName) {
    if (this.selectedName == bulletName || !this.canSetBullet(bulletName))
      return false

    let bulletIdx = this.bullets.values.indexof(bulletName)

    this.selectedName = bulletName
    this.selectedBullet = null
    this.bulletsPerStep = getBulletsPerStep(this.gunInfo, this.selectedName)
    if (this.isBulletForRandomUnit)
      setBulletsOptForRandomUnit("USEROPT_BULLETS", this.unit.name, this.groupIndex, this.selectedName)
    else
      setUnitLastBullets(this.unit, this.groupIndex, this.selectedName)
    if (this.option)
      this.option.value = bulletIdx

    this.updateCounts()

    return true
  }

  
  function setBulletNotFromList(bList) {
    if (!isInArray(this.selectedName, bList))
      return true

    foreach (idx, value in this.bullets.values) {
      if (!this.bullets.items[idx].enabled)
        continue
      if (isInArray(value, bList))
        continue
      if (this.setBullet(value))
        return true
    }
    return false
  }

  function getBulletNameByIdx(idx) {
    return this.bullets.values?[idx]
  }

  function setBulletsCount(count) {
    if (this.bulletsCount == count)
      return

    this.bulletsCount = count
    if (this.isReadOnly)
      return
    let countToSet = (count * this.cartridgesPerStep).tointeger()
    if (this.isBulletForRandomUnit)
      setBulletsOptForRandomUnit("USEROPT_BULLET_COUNT", this.unit.name, this.groupIndex, countToSet)
    else
      set_unit_option(this.unit.name, USEROPT_BULLET_COUNT0 + this.groupIndex, countToSet)
  }

  
  function updateCounts() {
    if (!this.gunInfo)
      return false

    local totalBulletsInGun = this.gunInfo.total
    if (this.constrainedTotalCount > 0)
      totalBulletsInGun = min(totalBulletsInGun, (this.constrainedTotalCount / this.cartridgesPerStep).tointeger())

    this.maxBulletsCount = totalBulletsInGun
    if (!isAmmoFree(this.unit, this.selectedName, AMMO.PRIMARY)) {
      let boughtCount = (getAmmoAmount(this.unit, this.selectedName, AMMO.PRIMARY) / this.cartridgesPerStep).tointeger()
      this.maxBulletsCount = this.isForcedAvailable ? totalBulletsInGun : min(boughtCount, totalBulletsInGun)
    }

    if (this.maxToRespawn > 0)
      this.maxBulletsCount = min(this.maxBulletsCount, this.maxToRespawn)

    if (this.bulletsCount < 0 || this.bulletsCount <= this.maxBulletsCount || this.gunInfo.total == 0)
      return false

    this.setBulletsCount(this.maxBulletsCount)
    return true
  }

  function updateBulletLimits(bulletName = null) {
    let { maxToRespawn, constrainedTotalCount } = calcBulletLimits(this.unit,
      bulletName ?? this.selectedName)
    this.maxToRespawn = maxToRespawn
    this.constrainedTotalCount = constrainedTotalCount
  }

  function getOption() {
    if (!this.option) {
      unitNameForWeapons.set(this.unit.name)
      this.option = get_option(USEROPT_BULLETS0 + this.groupIndex)
    }
    return this.option
  }

  function _tostring() {
    return format("BulletGroup( unit = %s, idx = %d, active = %s, selected = %s )",
                    this.unit.name, this.groupIndex, this.active.tostring(), this.selectedName)
  }

  function getHeader() {
    if (!this.bullets || !this.unit)
      return ""
    return getBulletsListHeader(this.unit, this.bullets)
  }

  function getBulletNameForCode(bulName) {
    let mod = this.getModByBulletName(bulName)
    return "isDefaultForGroup" in mod ? "" : mod.name
  }

  function getModByBulletName(bulName) {
    local mod = getModificationByName(this.unit, bulName)
    if (!mod) 
      mod = { name = bulName, isDefaultForGroup = this.groupIndex, type = weaponsItem.modification }
    return mod
  }

  _bulletsModsList = null
  function getBulletsModsList() {
    if (!this._bulletsModsList) {
      this._bulletsModsList = []
      foreach (bulName in this.bullets.values)
        this._bulletsModsList.append(this.getModByBulletName(bulName))
    }
    return this._bulletsModsList
  }

  function getSelBullet() {
    if (!this.selectedBullet)
      this.selectedBullet = this.getModByBulletName(this.selectedName)
    return this.selectedBullet
  }

  function shouldHideBullet() {
    return this.gunInfo?.forcedMaxBulletsInRespawn ?? false
  }

  getEnabledItemsCount = @() this.bullets.items.reduce(
    @(count, item) count + (item?.enabled ? 1 : 0), 0)

  canChangeBullet = @() this.bullets.values.len() > 1 && this.getEnabledItemsCount() > 1
    && !this.isPairBulletsGroup()

  isPairBulletsGroup = @() isPairBulletsGroup(this.bullets)

  function getWeaponName() {
    let needSetWeaponName = this.unit.isAir() || this.unit.isHelicopter()
    return needSetWeaponName ? this.gunInfo?.weapName ?? "" : ""
  }
}

return BulletGroup
