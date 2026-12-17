import "%scripts/g_listener_priority.nut" as g_listener_priority
import "%scripts/weaponry/guiStartWeaponrySelectModal.nut" as guiStartWeaponrySelectModal
import "%sqstd/math.nut" as stdMath
from "%scripts/weaponry/ammoInfo.nut" import AMMO, bulletsAmountState, getAmmoWarningMinimum
from "%scripts/weaponry/bulletsInfo.nut" import getBulletsSetData, getLinkedGunIdx, getOptionsBulletsList, getBulletsGroupCount, getActiveBulletsGroupInt, getBulletsInfoForPrimaryGuns, calcBulletLimits, getDefaultBulletsValueIdx, setUnitLastBullets, getGunRoundsCapacity, getGunLoadedRounds
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_TRAINING, USEROPT_MODIFICATIONS, USEROPT_BULLET_COUNT0
from "%scripts/unit/unitStatus.nut" import isUnitRandomUnit
from "%scripts/weaponry/infantryBelts.nut" import getUnitAmmoBelts, InfantryBeltGroup
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName
from "%scripts/weaponry/ammoRole.nut" import getShellRole, isSpecialShell, getRecommendedCount, getLoadMarks, isPlainHeBullet, isAntiAirShellBullet, isSmokeBullet, isLauncherBullet
from "%appGlobals/clientState/localProfile.nut" import loadLocalUnitSettings, saveLocalUnitSettings
from "%scripts/weaponry/ammoUnseen.nut" import isShellUnseenAfterAutoLoad, isBetterShellSeen, addUnseenShells, clearUnseenMarks
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler, broadcastEvent
from "string" import format
from "guiOptions" import get_gui_option, getGuiOptionsMode, clearUnitOption
from "console" import register_command
from "blkGetters" import get_local_unit_settings_blk
from "%scripts/clientState/saveProfile.nut" import saveProfile
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "chardResearch" import shopIsModificationPurchased
from "%scripts/dagui_library.nut" import *
from "types" import String
from "hash" import crc32
from "math" import ceil

const AUTO_LOAD_BLOCK = "ammoAuto"

let getBulletType = @(unit, name) getBulletsSetData(unit, name)?.bullets[0] ?? ""

function removeAutoLoadMarker(unitName) {
  let unitBlk = get_local_unit_settings_blk()?[unitName]
  if (unitBlk?[AUTO_LOAD_BLOCK] == null)
    return
  unitBlk.removeBlock(AUTO_LOAD_BLOCK)
  saveProfile()
}

let BulletGroup = require("%scripts/weaponry/unitBulletsGroup.nut")

let UnitBulletsManager = class {
  unit = null  
  bulGroups = null 
  gunsInfo = null 
  groupsActiveMask = 0

  checkPurchased = true
  isForcedAvailable = false
  isReadOnly = false
  isBulletDataLoading = false
  autoMainByGun = null
  needSaveAutoLoad = false
  isPlayerLayout = false

  constructor(v_unit, params = {}) {
    this.gunsInfo = []
    this.isForcedAvailable = params?.isForcedAvailable ?? false
    this.isReadOnly = params?.isReadOnly ?? false
    this.checkPurchased = getGuiOptionsMode() != OPTIONS_MODE_TRAINING
      || get_gui_option(USEROPT_MODIFICATIONS)
    this.setUnit(v_unit)
    subscribe_handler(this, g_listener_priority.CONFIG_VALIDATION)
  }

  function getUnit() {
    return this.unit
  }

  function setUnit(v_unit, forceUpdate = false) {
    if (v_unit instanceof String)
      v_unit = getAircraftByName(v_unit)
    if (this.unit == v_unit && !forceUpdate)
      return

    this.unit = v_unit
    this.bulGroups = null
    this.checkPurchased = getGuiOptionsMode() != OPTIONS_MODE_TRAINING
      || get_gui_option(USEROPT_MODIFICATIONS)
  }

  function getBulletsGroups() {
    this.checkInitBullets()
    return this.bulGroups
  }

  function getBulletGroupByIndex(groupIdx) {
    return this.getBulletsGroups()?[groupIdx]
  }

  function getBulletGroupBySelectedMod(mod) {
    foreach (group in this.getBulletsGroups())
      if (mod.name == group.selectedName)
        return group
    return null
  }

  getGunTypesCount = @() this.gunsInfo.len()

  getActiveGunTypesCount = @() this.gunsInfo.filter(@(g) g.total > 0).len()

  getGroupGunInfo = @(linkedIdx, isUniformNoBelts, maxToRespawn) isUniformNoBelts
    ? this.gunsInfo?[linkedIdx].__update({ total = maxToRespawn }) : this.gunsInfo?[linkedIdx]

  function getUnallocatedBulletCount(bulGroup) {
    return (bulGroup.gunInfo?.unallocated ?? 0)
  }

  
  function changeBulletsCount(bulGroup, newCount) {
    let count = bulGroup.bulletsCount
    if (count == newCount)
      return false

    let isPairBulletsGroup = bulGroup.isPairBulletsGroup()
    local unallocated = this.getUnallocatedBulletCount(bulGroup)
    let maxCount = isPairBulletsGroup ? bulGroup.maxBulletsCount
      : min(unallocated + count, bulGroup.maxBulletsCount)
    newCount = isPairBulletsGroup && !bulGroup.canChangePairBulletsCount()
      ? maxCount
      : clamp(newCount, 0, maxCount)

    if (count == newCount)
      return false

    bulGroup.setBulletsCount(newCount)
    let { gunInfo } = bulGroup
    if (gunInfo) {
      unallocated = unallocated + count - newCount
      if (isPairBulletsGroup && unallocated != 0) {
        let linkedBulGroup = this.getLinkedBulletsGroup(bulGroup)
        if (linkedBulGroup != null && linkedBulGroup) {
          let linkedCount = linkedBulGroup.bulletsCount
          let newLinkedCount = clamp(linkedCount + unallocated, 0, maxCount)
          unallocated = unallocated + linkedCount - newLinkedCount
          linkedBulGroup.setBulletsCount(newLinkedCount)
        }
      }
      bulGroup.gunInfo.unallocated <- unallocated
    }
    broadcastEvent("BulletsCountChanged", { unit = this.unit })
    return true
  }

  
  function changeBulletsValueByIdx(bulGroup, valueIdx) {
    return this.changeBulletsValue(bulGroup, bulGroup.getBulletNameByIdx(valueIdx))
  }

  _bulletsSetValueRecursion = false
  function changeBulletsValue(bulGroup, bulletName) {
    if (!bulletName || bulletName == bulGroup.selectedName || !bulGroup.canSetBullet(bulletName))
      return

    if (this._bulletsSetValueRecursion) {
      script_net_assert_once("bullets set value recursion",
                                format("Bullets Manager: set bullet recursion detected!! (unit = %s)\nbullet groups =\n%s",
                                  this.unit.name, toString(this.bulGroups)
                                )
                              )
      return
    }
    this._bulletsSetValueRecursion = true

    let changedGroups = [bulGroup]
    let gunIdx = bulGroup.getGunIdx()
    foreach (_gIdx, group in this.bulGroups) {
      if (!group.active
          || group.groupIndex == bulGroup.groupIndex
          || group.getGunIdx() != gunIdx
          || group.selectedName != bulletName)
        continue

      let prevBullet = bulGroup.selectedName
      group.updateBulletLimits(prevBullet)
      group.setBullet(prevBullet)
      changedGroups.append(group)
      break
    }

    bulGroup.updateBulletLimits(bulletName)
    bulGroup.setBullet(bulletName)
    this.validateBulletsCount()
    broadcastEvent("BulletsGroupsChanged", { unit = this.unit, changedGroups = changedGroups })

    this._bulletsSetValueRecursion = false
  }

  function checkBulletsCountReady() {
    let res = {
      status = bulletsAmountState.READY
      lowAmountWeapons = [] 
    }
    if (!this.gunsInfo.len())
      return res

    foreach (gInfo in this.gunsInfo) {
      let unallocated = gInfo.unallocated
      if (unallocated <= 0)
        continue
      if (gInfo?.forcedMaxBulletsInRespawn ?? false) 
        continue
      if (gInfo?.isBulletBelt ?? true)
        continue

      local status = bulletsAmountState.READY
      let totalBullets = gInfo.total
      let minBullets = clamp((0.2 * totalBullets).tointeger(), 1, getAmmoWarningMinimum(AMMO.MODIFICATION, this.unit, totalBullets))
      if (totalBullets - unallocated >= minBullets)
        status = bulletsAmountState.HAS_UNALLOCATED
      else
        status = bulletsAmountState.LOW_AMOUNT

      if (status > res.status)
        res.status = status

      if (status == bulletsAmountState.LOW_AMOUNT) {
        let allocated = totalBullets - unallocated
        let missing = (min(minBullets, totalBullets) - allocated) * this.getGunBulletsPerStep(gInfo)
        res.lowAmountWeapons.append({ weapName = gInfo.weapName, missing = missing })
      }
    }
    return res
  }

  function canChangeBulletsCount() {
    return this.getActiveGunTypesCount() > 0
  }

  function canChangeBulletsActivity() {
    return !this.unit.unitType.canUseSeveralBulletsForGun
  }

  function getActiveBulGroupsAmount() {
    
    return stdMath.number_of_set_bits(this.groupsActiveMask & ((1 << this.unit.unitType.bulletSetsQuantity) - 1))
  }

  function openChooseBulletsWnd(groupIdx, itemParams = null, alignObj = null, openSelect = guiStartWeaponrySelectModal) {
    let bulGroup = this.getBulletsGroups()?[groupIdx]
    if (!this.unit || !bulGroup)
      return

    let list = []
    let modsList = bulGroup.getBulletsModsList()
    let curName = bulGroup.selectedName

    let otherSelList = []
    foreach (gIdx, group in this.getBulletsGroups())
      if (group.active && gIdx != groupIdx && group.gunInfo == bulGroup.gunInfo)
        otherSelList.append(group.selectedName)

    foreach (_idx, mod in modsList) {
      if (this.checkPurchased
          && !("isDefaultForGroup" in mod)
          && !shopIsModificationPurchased(this.unit.name, mod.name))
        continue

      list.append({
        weaponryItem = mod
        selected = curName == mod.name
        visualDisabled = isInArray(mod.name, otherSelList)
      })
    }

    openSelect({
      unit = this.unit
      list = list
      weaponItemParams = itemParams
      alignObj = alignObj
      onChangeValueCb = Callback(@(mod) this.changeBulletsValue(bulGroup, mod.name), this)
    })
  }





  function checkInitBullets() {
    if (this.bulGroups)
      return

    this.loadBulletsData()
    if (this.isReadOnly)
      return
    this.forcedBulletsCount()
    this.validateBullets()
    this.applyAutoLoad()
    this.validateBulletsCount()
    if (this.needSaveAutoLoad)
      this.saveAutoLoadMarker()
  }

  function loadBulletsData() {
    if (this.isBulletDataLoading)
      return

    this.isBulletDataLoading = true
    this.loadGunInfo()
    this.loadBulGroups()
    this.isBulletDataLoading = false
  }

  function loadGunInfo() {
    this.gunsInfo = !this.unit ? []
      : getBulletsInfoForPrimaryGuns(this.unit).map(@(gInfo, idx) gInfo.__merge({
          gunIdx = idx
          unallocated = gInfo.total
          notInitedCount = 0
        }))
  }

  function loadBulGroups() {
    this.bulGroups = []
    this.groupsActiveMask = this.unit ? getActiveBulletsGroupInt(this.unit, {
      checkPurchased = this.checkPurchased,
      isForcedAvailable = this.isForcedAvailable
    }) : 0 
    if (!this.unit)
      return

    if (this.unit.isHuman()) {
      let belts = getUnitAmmoBelts(this.unit.name)
      if (belts.len() > 1)
        this.bulGroups.append(InfantryBeltGroup(this.unit, this.bulGroups.len(), belts,
          { isForcedAvailable = this.isForcedAvailable }))
      return
    }

    
    let bulletDataByGroup = {}
    let bullGroupsCountersByGun = {}
    let bulletsTotal = this.unit.unitType.canUseSeveralBulletsForGun
      ? this.unit.unitType.bulletSetsQuantity : getBulletsGroupCount(this.unit)

    for (local bulletSetIdx = 0; bulletSetIdx < bulletsTotal; bulletSetIdx++) {
      let linkedIdx = getLinkedGunIdx(bulletSetIdx, this.getGunTypesCount(),
        this.unit.unitType.bulletSetsQuantity, this.unit)

      let bullets = getOptionsBulletsList(this.unit, bulletSetIdx, false, this.isForcedAvailable)
      let selectedName = bullets.values?[bullets.value] ?? ""
      let bulletsSet = getBulletsSetData(this.unit, selectedName)
      let { maxToRespawn,  constrainedTotalCount } = calcBulletLimits(this.unit, selectedName)

      
      let currBulletType = bulletsSet?.isBulletBelt ? "belt" : bulletsSet?.bullets[0].split("_")[0]
      bulletDataByGroup[bulletSetIdx] <- {
        linkedIdx
        selectedName
        maxToRespawn
        constrainedTotalCount
      }

      if (!bullGroupsCountersByGun?[linkedIdx])
        bullGroupsCountersByGun[linkedIdx] <- {
          limitedGroupCount = 0
          groupCount = 0
          beltsCount = 0
          isUniform = true
          bulletType = currBulletType 
        }

      let currCounters = bullGroupsCountersByGun[linkedIdx]
      currCounters.limitedGroupCount += maxToRespawn > 0 ? 1 : 0
      currCounters.beltsCount += bulletsSet?.isBulletBelt ? 1 : 0
      currCounters.groupCount++
      currCounters.isUniform = currBulletType == currCounters.bulletType
    }

    
    
    
    
    
    
    local groupIndex = 0;
    while (bulletDataByGroup?[groupIndex] != null) {
      let data = bulletDataByGroup[groupIndex]
      let currCounters = bullGroupsCountersByGun[data.linkedIdx]
      let isUniformNoBelts = (currCounters.isUniform && currCounters.beltsCount == 0
        && currCounters.limitedGroupCount == currCounters.groupCount)
      let bulGroup = BulletGroup(this.unit, groupIndex,
        this.getGroupGunInfo(data.linkedIdx, isUniformNoBelts, data.maxToRespawn),
        {
          isActive = stdMath.is_bit_set(this.groupsActiveMask, groupIndex)
          canChangeActivity = this.canChangeBulletsActivity()
          isForcedAvailable = this.isForcedAvailable
          maxToRespawn = data.maxToRespawn
          constrainedTotalCount = data.constrainedTotalCount
          isBulletForRandomUnit = isUnitRandomUnit(this.unit.name)
          isReadOnly = this.isReadOnly
        })
      
      if (bulGroup.selectedName != data.selectedName) {
        bulGroup.updateBulletLimits()
        bulGroup.updateCounts()
      }
      this.bulGroups.append(bulGroup)
      groupIndex++
    }
  }

  function forcedBulletsCount() {
    if (!this.gunsInfo.len())
      return

    let forceBulletGroupByGun = {}
    foreach (bulGroup in this.bulGroups)
      if (bulGroup.active && bulGroup.gunInfo.forcedMaxBulletsInRespawn) {
        let gIdx = bulGroup.getGunIdx()
        if (!forceBulletGroupByGun?[gIdx])
          forceBulletGroupByGun[gIdx] <- []

        forceBulletGroupByGun[gIdx].append(bulGroup)
      }

    foreach (_idx, gunBullets in forceBulletGroupByGun) {
      let countBullet = gunBullets.len()

      foreach (bulGroup in gunBullets)
        bulGroup.setBulletsCount(bulGroup.gunInfo.total / countBullet)
    }
  }

  function validateBullets() {
    if (!this.gunsInfo.len())
      return

    let selectedList = this.gunsInfo.map(@(_v) [])

    foreach (gIdx, bulGroup in this.bulGroups) {
      if (!bulGroup.active)
        continue
      let list = selectedList?[bulGroup.getGunIdx()]
      if (!list)
        continue

      
      if (!bulGroup.setBulletNotFromList(list)) {
        bulGroup.active = false
        this.groupsActiveMask = stdMath.change_bit(this.groupsActiveMask, gIdx, 0)
        continue
      }

      let curBulletName = bulGroup.selectedName
      list.append(curBulletName)
    }
  }

  function validateBulletsCount() {
    if (!this.gunsInfo.len())
      return

    foreach (gInfo in this.gunsInfo) {
      gInfo.unallocated = gInfo.total
      gInfo.notInitedCount = 0
    }

    
    let unallocatedPairBulGroup = {}
    local haveNotInited = false
    foreach (_gIdx, bulGroup in this.bulGroups) {
      let gInfo = bulGroup.gunInfo
      if (!bulGroup.active || !gInfo)
        continue

      if (bulGroup.bulletsCount < 0) {
        gInfo.notInitedCount++
        haveNotInited = true
        continue
      }

      let isBulletBelt = gInfo?.isBulletBelt ?? true
      let isPairBulletsGroup = bulGroup.isPairBulletsGroup()
      if (isBulletBelt || (isPairBulletsGroup && !bulGroup.canChangePairBulletsCount())) {
        let setCount = min(gInfo.unallocated, bulGroup.maxBulletsCount)
        bulGroup.setBulletsCount(setCount)
        gInfo.unallocated = gInfo.unallocated - setCount
        continue
      }

      let isSecondPairBulletsGroup = (gInfo.gunIdx in unallocatedPairBulGroup)
      if (gInfo.unallocated < bulGroup.bulletsCount || isSecondPairBulletsGroup) { 
        bulGroup.setBulletsCount(gInfo.unallocated)
        gInfo.unallocated = 0
      }
      else
        gInfo.unallocated -= bulGroup.bulletsCount

      if (isSecondPairBulletsGroup)
        continue

      if (isPairBulletsGroup)
        unallocatedPairBulGroup[gInfo.gunIdx] <- true
    }

    if (!haveNotInited)
      return

    
    let defaultLoadByGun = {}
    foreach (_gIdx, bulGroup in this.bulGroups) {
      if (!bulGroup.active || bulGroup.bulletsCount >= 0)
        continue
      let gInfo = bulGroup.gunInfo
      if (!gInfo || !gInfo.notInitedCount) {
        assert(false,$"UnitBulletsManager Error: Incorrect not inited bullets count or gun not exist for unit {this.unit.name}")
        continue
      }

      let gunIdx = bulGroup.getGunIdx()
      if (gunIdx not in defaultLoadByGun)
        defaultLoadByGun[gunIdx] <- this.getGunDefaultLoad(gInfo)
      let defaultLoad = defaultLoadByGun[gunIdx]

      local newCount = min(gInfo.unallocated / gInfo.notInitedCount, bulGroup.maxBulletsCount)
      if (this.isPlayerLayout && !(gInfo?.isBulletBelt ?? true)
          && !(bulGroup.isPairBulletsGroup() && !bulGroup.canChangePairBulletsCount()))
        newCount = 0
      else if (defaultLoad != null) {
        local loadCount = 0
        if (defaultLoad.name == bulGroup.selectedName)
          loadCount = defaultLoad.count
        else if (defaultLoad.heName == bulGroup.selectedName)
          loadCount = defaultLoad.heCount
        else if (defaultLoad.smokeName == bulGroup.selectedName)
          loadCount = defaultLoad.smokeCount
        newCount = min(loadCount, gInfo.unallocated, bulGroup.maxBulletsCount)
      }
      bulGroup.setBulletsCount(newCount)
      gInfo.unallocated -= newCount
      gInfo.notInitedCount--
    }
  }

  function getGunGroups(gunInfo) {
    return this.bulGroups.filter(@(g) g.active && g.gunInfo == gunInfo)
  }

  function getGunBoughtShells(gunInfo) {
    let res = []
    let group = this.bulGroups.findvalue(@(g) g.gunInfo == gunInfo)
    if (group == null)
      return res
    let unitName = this.unit.name
    foreach (idx, name in group.bullets.values)
      if ((group.bullets.items?[idx].enabled ?? false)
          && (getModificationByName(this.unit, name) == null || shopIsModificationPurchased(unitName, name) != 0))
        res.append(name)
    return res
  }

  function getGunDefaultLoad(gunInfo) {
    let weapName = gunInfo?.weapName
    if (weapName == null)
      return null

    let groups = this.getGunGroups(gunInfo)
    local mainName = this.autoMainByGun?[gunInfo.gunIdx]
    if (mainName == null) {
      local bestRank = 0
      foreach (bulGroup in groups) {
        let rank = getShellRole(this.unit.name, weapName, bulGroup.selectedName)
        if (rank != null && (mainName == null || rank < bestRank)) {
          bestRank = rank
          mainName = bulGroup.selectedName
        }
      }
    }
    if (mainName == null)
      return null

    let reserveNames = groups
      .filter(@(g) g.bulletsCount < 0 && g.selectedName != mainName)
      .map(@(g) g.selectedName)
    return this.getShellsLoadPlan(gunInfo, mainName, reserveNames)
  }

  function getGunBulletsPerStep(gunInfo) {
    return this.bulGroups.findvalue(@(g) g.active && g.gunInfo == gunInfo)?.bulletsPerStep
      ?? gunInfo?.bulletsPerStep ?? 1
  }

  function getGunLoadMarks(gunInfo) {
    if (gunInfo == null || this.getGunDefaultLoad(gunInfo) == null)
      return null
    let perStep = this.getGunBulletsPerStep(gunInfo)
    return getLoadMarks(this.unit, {
      weapName = gunInfo.weapName
      capacity = getGunRoundsCapacity(gunInfo, perStep)
      step = perStep
      isBulletBelt = gunInfo?.isBulletBelt ?? false
    })
  }

  function getShellsLoadPlan(gunInfo, mainName, reserveNames) {
    let weapName = gunInfo?.weapName
    if (weapName == null || (gunInfo?.isBulletBelt ?? true) || (gunInfo?.total ?? 0) <= 0)
      return null

    let unit = this.unit
    let mainType = getBulletType(unit, mainName)
    if (isLauncherBullet(mainType))
      return null

    let perStep = this.getGunBulletsPerStep(gunInfo)
    let recommend = getRecommendedCount(unit, {
      weapName
      capacity = getGunRoundsCapacity(gunInfo, perStep)
      step = perStep
      isBulletBelt = gunInfo?.isBulletBelt ?? false
    })
    if (recommend.recommended <= 0)
      return null

    let aaReserveName = reserveNames.findvalue(@(name) isAntiAirShellBullet(getBulletType(unit, name)))
    let heName = isAntiAirShellBullet(mainType) ? null
      : isPlainHeBullet(mainType) ? aaReserveName
      : (aaReserveName ?? reserveNames.findvalue(@(name) isPlainHeBullet(getBulletType(unit, name))))
    let smokeName = reserveNames.findvalue(@(name) name != heName && isSmokeBullet(getBulletType(unit, name)))
    let toSteps = @(count) ceil(count.tofloat() / perStep).tointeger()
    let reserveMax = recommend.reserveMax / perStep
    let heCount = heName != null ? min(toSteps(recommend.heCount), reserveMax) : 0
    let smokeCount = smokeName != null ? min(toSteps(recommend.smokeCount), reserveMax - heCount) : 0
    return {
      name = mainName
      count = max(toSteps(recommend.recommended) - heCount - smokeCount, 0)
      heName
      heCount
      smokeName
      smokeCount
    }
  }

  function canUseAutoLoad() {
    return this.unit != null
      && this.unit.isTank()
      && !this.isForcedAvailable
      && !isUnitRandomUnit(this.unit.name)
      && this.gunsInfo.findvalue(@(g) g?.forcedMaxBulletsInRespawn ?? false) == null
  }

  function getLayoutHash(activeMask = null) {
    let parts = this.bulGroups
      .filter(@(g) g.active && g.bulletsCount > 0
        && (activeMask == null || stdMath.is_bit_set(activeMask, g.groupIndex)))
      .map(@(g) $"{g.groupIndex}:{g.selectedName}:{g.bulletsCount}")
    return crc32(";".join(parts))
  }

  function getShellSetHash() {
    let parts = []
    foreach (gunInfo in this.gunsInfo)
      parts.append(",".join(this.getGunBoughtShells(gunInfo)))
    return crc32(";".join(parts))
  }

  function isFreshLayout() {
    let active = this.bulGroups.filter(@(g) g.active)
    return active.len() > 0 && active.findvalue(@(g) g.bulletsCount >= 0) == null
  }

  function applyAutoLoad() {
    this.autoMainByGun = {}
    this.needSaveAutoLoad = false
    this.isPlayerLayout = false
    if (!this.canUseAutoLoad())
      return

    let marker = loadLocalUnitSettings($"{this.unit.name}/{AUTO_LOAD_BLOCK}")
    if (marker != null) {
      if (marker?.layoutHash != this.getLayoutHash(marker?.activeMask)) {
        removeAutoLoadMarker(this.unit.name)
        this.isPlayerLayout = true
        return
      }
      foreach (gunInfo in this.gunsInfo) {
        let mainName = marker?[$"main{gunInfo.gunIdx}"]
        if (mainName != null)
          this.autoMainByGun[gunInfo.gunIdx] <- mainName
      }
      if (marker?.shellsHash == this.getShellSetHash())
        return
    }
    else if (!this.isFreshLayout()) {
      this.isPlayerLayout = true
      return
    }

    let prevMask = marker?.activeMask
    let prevNames = marker == null ? null
      : this.bulGroups
          .filter(@(g) g.active && (prevMask == null || stdMath.is_bit_set(prevMask, g.groupIndex)))
          .map(@(g) g.selectedName)
    this.isBulletDataLoading = true
    foreach (gunInfo in this.gunsInfo)
      this.arrangeGunSlots(gunInfo, marker)
    this.isBulletDataLoading = false
    this.validateBullets()
    if (prevNames != null)
      addUnseenShells(this.unit.name, this.bulGroups
        .filter(@(g) g.active && !prevNames.contains(g.selectedName))
        .map(@(g) g.selectedName))
    foreach (bulGroup in this.bulGroups)
      if (bulGroup.active)
        bulGroup.bulletsCount = -1
    this.needSaveAutoLoad = true
  }

  function getPlayerMainShell(gunInfo, groups, bought, marker) {
    if (marker != null) {
      let savedMain = marker?[$"main{gunInfo.gunIdx}"]
      return bought.contains(savedMain) ? savedMain : null
    }
    let first = groups[0]
    let defaultName = first.bullets.values?[getDefaultBulletsValueIdx(this.unit, first.bullets.items, first.groupIndex)]
    return first.selectedName != defaultName ? first.selectedName : null
  }

  function getSlotPriority(weapName, bought, mainName) {
    let unit = this.unit
    let shells = []
    local best = null
    local plainHeName = null
    local aaName = null
    local smokeName = null
    foreach (idx, name in bought) {
      let bulletType = getBulletType(unit, name)
      let shell = { name, idx, bulletType, rank = getShellRole(unit.name, weapName, name), tier = 0 }
      shells.append(shell)
      if (shell.rank != null && (best == null || shell.rank < best.rank))
        best = shell
      if (plainHeName == null && isPlainHeBullet(bulletType))
        plainHeName = name
      if (aaName == null && isAntiAirShellBullet(bulletType))
        aaName = name
      if (smokeName == null && isSmokeBullet(bulletType))
        smokeName = name
    }
    if (best == null)
      return null

    let main = mainName ?? best.name
    let mainType = getBulletType(unit, main)
    let heName = isAntiAirShellBullet(mainType) ? null
      : isPlainHeBullet(mainType) ? aaName
      : (aaName ?? plainHeName)
    let families = {}
    foreach (shell in shells) {
      let { name, rank } = shell
      local tier = name == main ? 0
        : name == best.name ? 1
        : name == heName ? 2
        : name == smokeName ? 3
        : rank != null ? (isSpecialShell(unit.name, weapName, name) ? 4 : 6)
        : 7
      if (tier == 7) {
        let family = shell.bulletType.split("_")[0]
        if (family not in families) {
          families[family] <- true
          tier = 5
        }
      }
      shell.tier = tier
    }
    shells.sort(@(a, b) a.tier <=> b.tier || (a.rank ?? 0) <=> (b.rank ?? 0) || a.idx <=> b.idx)
    let res = shells.map(@(shell) shell.name)
    if (res[0] != main)
      res.insert(0, main)
    return res
  }

  function getGunRecommendedLayout(gunInfo, mainName) {
    let weapName = gunInfo?.weapName
    if (weapName == null || (gunInfo?.isBulletBelt ?? true))
      return null
    let groups = this.getGunGroups(gunInfo)
    if (groups.len() == 0)
      return null

    let bought = this.getGunBoughtShells(gunInfo)
    let priority = this.getSlotPriority(weapName, bought, mainName)
    if (priority == null)
      return null
    let picked = priority.slice(0, min(groups.len(), priority.len()))
    let plan = this.getShellsLoadPlan(gunInfo, picked[0], picked.slice(1))
    if (plan == null)
      return null

    let order = [plan.name]
    if (plan.heCount > 0)
      order.append(plan.heName)
    if (plan.smokeCount > 0)
      order.append(plan.smokeName)
    foreach (name in picked)
      if (!order.contains(name))
        order.append(name)
    return { groups, order, plan }
  }

  function arrangeGunSlots(gunInfo, marker, isReset = false) {
    let groups = this.getGunGroups(gunInfo)
    if (groups.len() == 0)
      return
    let mainName = isReset ? null
      : this.getPlayerMainShell(gunInfo, groups, this.getGunBoughtShells(gunInfo), marker)
    let layout = this.getGunRecommendedLayout(gunInfo, mainName)
    if (layout == null)
      return

    foreach (idx, bulGroup in layout.groups) {
      let name = layout.order?[idx]
      if (name == null || bulGroup.selectedName == name)
        continue
      bulGroup.updateBulletLimits(name)
      bulGroup.setBullet(name)
    }
    if (mainName != null)
      this.autoMainByGun[gunInfo.gunIdx] <- mainName
  }

  function isGunLayoutRecommended(gunInfo) {
    let layout = this.getGunRecommendedLayout(gunInfo, this.autoMainByGun?[gunInfo.gunIdx])
    if (layout == null)
      return true
    let { plan } = layout
    foreach (idx, bulGroup in layout.groups) {
      let name = layout.order?[idx] ?? bulGroup.selectedName
      if (bulGroup.selectedName != name)
        return false
      let planned = name == plan.name ? plan.count
        : name == plan.heName ? plan.heCount
        : name == plan.smokeName ? plan.smokeCount
        : 0
      if (bulGroup.bulletsCount != min(planned, bulGroup.maxBulletsCount))
        return false
    }
    return true
  }

  function resetToRecommended(gunIdx = null) {
    if (!this.canUseAutoLoad())
      return
    if (gunIdx == null)
      this.autoMainByGun = {}
    else if (gunIdx in this.autoMainByGun)
      this.autoMainByGun.$rawdelete(gunIdx)
    this.isPlayerLayout = false
    this.isBulletDataLoading = true
    foreach (gunInfo in this.gunsInfo)
      if (gunIdx == null || gunInfo.gunIdx == gunIdx)
        this.arrangeGunSlots(gunInfo, null, true)
    this.isBulletDataLoading = false
    this.validateBullets()
    foreach (bulGroup in this.bulGroups)
      if (bulGroup.active && !(bulGroup.gunInfo?.isBulletBelt ?? true)
          && (gunIdx == null || bulGroup.gunInfo?.gunIdx == gunIdx))
        bulGroup.bulletsCount = -1
    this.validateBulletsCount()
    local isWholeLayoutRecommended = true
    foreach (gunInfo in this.gunsInfo)
      if (!this.isGunLayoutRecommended(gunInfo))
        isWholeLayoutRecommended = false
    if (gunIdx == null || isWholeLayoutRecommended)
      this.saveAutoLoadMarker()
    broadcastEvent("BulletsGroupsChanged", { unit = this.unit, changedGroups = this.bulGroups.filter(@(g) g.active) })
  }

  function getBestOwnedShellName(gunInfo) {
    let weapName = gunInfo?.weapName
    if (weapName == null || (gunInfo?.isBulletBelt ?? true))
      return null
    local bestName = null
    local bestRank = 0
    foreach (name in this.getGunBoughtShells(gunInfo)) {
      let rank = getShellRole(this.unit.name, weapName, name)
      if (rank != null && (bestName == null || rank < bestRank)) {
        bestRank = rank
        bestName = name
      }
    }
    return bestName
  }

  function getUnseenShellMark(bulGroup) {
    if (!bulGroup.active || !this.canUseAutoLoad())
      return null
    let unitName = this.unit.name
    let marker = loadLocalUnitSettings($"{unitName}/{AUTO_LOAD_BLOCK}")
    if (this.isFreshLayout()
        || (marker != null && marker?.layoutHash == this.getLayoutHash(marker?.activeMask)))
      return isShellUnseenAfterAutoLoad(unitName, bulGroup.selectedName) ? { betterName = null } : null

    let { gunInfo } = bulGroup
    let bestName = this.getBestOwnedShellName(gunInfo)
    let groups = this.getGunGroups(gunInfo)
    if (bestName == null || isBetterShellSeen(unitName, bestName)
        || groups.findvalue(@(g) g.selectedName == bestName) != null)
      return null

    return groups?[0] == bulGroup ? { betterName = bestName } : null
  }

  function getGunAmmoState(gunInfo) {
    let marks = this.getGunLoadMarks(gunInfo)
    if (marks == null)
      return null
    let perStep = this.getGunBulletsPerStep(gunInfo)
    let total = getGunRoundsCapacity(gunInfo, perStep)
    let loaded = getGunLoadedRounds(gunInfo, perStep)
    let isRed = marks.red > 0 && loaded > marks.red
    return {
      loaded
      total
      isRed
      isAmber = !isRed && marks.amber > 0 && loaded > marks.amber
      isRedByProtect = marks.isRedByProtect
      recommended = marks.recommended
      slow = marks.slow
      autoloader = marks.autoloader
      shellsInSlots = this.getGunGroups(gunInfo).len()
      shellsOwned = this.getGunBoughtShells(gunInfo).len()
      canReset = this.canUseAutoLoad() && !this.isGunLayoutRecommended(gunInfo)
    }
  }

  function saveAutoLoadMarker() {
    this.needSaveAutoLoad = false
    let marker = {
      layoutHash = this.getLayoutHash()
      shellsHash = this.getShellSetHash()
      activeMask = this.groupsActiveMask & ((1 << this.unit.unitType.bulletSetsQuantity) - 1)
    }
    foreach (gunIdx, name in this.autoMainByGun)
      marker[$"main{gunIdx}"] <- name
    saveLocalUnitSettings($"{this.unit.name}/{AUTO_LOAD_BLOCK}", marker)
  }

  function updateGroupsActiveMask() {
    if (!this.canChangeBulletsActivity())
      return

    this.groupsActiveMask = getActiveBulletsGroupInt(this.unit)
    foreach (gIdx, bulGroup in this.bulGroups)
      bulGroup.active = stdMath.is_bit_set(this.groupsActiveMask, gIdx)
  }

  function onEventUnitWeaponChanged(p) {
    if (this.unit && this.unit.name == p?.unitName)
      this.updateGroupsActiveMask()
  }

  function onEventUnitBulletsChanged(p) {
    if (this.isReadOnly || !this.unit || this.unit.name != p.unit?.name)
      return

    this.loadBulletsData() 
    if (p.groupIdx in this.bulGroups)
      this.changeBulletsValue(this.bulGroups[p.groupIdx], p.bulletName)
  }

  function getLinkedBulletsGroup(bulGroup) {
    let { gunInfo, groupIndex } = bulGroup
    if (gunInfo == null)
      return null

    let { gunIdx } = gunInfo
    foreach (linkedBulGroup in this.bulGroups)
      if (linkedBulGroup.groupIndex != groupIndex
          && linkedBulGroup.gunInfo?.gunIdx == gunIdx)
        return linkedBulGroup
    return null
  }
}

function debugResetAmmoLoad(unit) {
  if (unit == null) {
    console_print("debug.reset_ammo_load: unit not found")
    return
  }
  let randomUnitBlk = get_local_unit_settings_blk()?[unit.name]?.paramsForRandomUnit
  for (local i = 0; i < unit.unitType.bulletSetsQuantity; i++) {
    clearUnitOption(unit.name, USEROPT_BULLET_COUNT0 + i)
    randomUnitBlk?.removeParam($"USEROPT_BULLET_COUNT{i}")
    let bullets = getOptionsBulletsList(unit, i)
    let defaultName = bullets.values?[getDefaultBulletsValueIdx(unit, bullets.items, i)]
    if (defaultName != null)
      setUnitLastBullets(unit, i, defaultName)
  }
  removeAutoLoadMarker(unit.name)
  clearUnseenMarks(unit.name)
  saveProfile()
  console_print($"debug.reset_ammo_load: {unit.name} bullet counts, slots and auto load marker cleared")
}

register_command(@() debugResetAmmoLoad(getPlayerCurUnit()), "debug.reset_ammo_load")
register_command(@(unitName) debugResetAmmoLoad(getAircraftByName(unitName)), "debug.reset_ammo_load_unit")

return UnitBulletsManager