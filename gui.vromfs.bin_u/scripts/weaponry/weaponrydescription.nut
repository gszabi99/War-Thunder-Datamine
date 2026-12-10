import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/difficulty.nut" import get_difficulty_by_ediff
from "%scripts/time.nut" import secondsToString
from "%scripts/options/optionsMeasureUnits.nut" import countMeasure
from "%scripts/weaponry/weaponryInfo.nut" import WEAPON_TYPE, TRIGGER_TYPE, CONSUMABLE_TYPES, WEAPON_TEXT_PARAMS, getLastWeapon, getUnitWeaponry, isCaliberCannon
  , addWeaponsFromBlk, getCommonWeapons, getLastPrimaryWeapon, getWeaponExtendedInfo
from "%scripts/weaponry/bulletsInfo.nut" import getBulletsSetData, getModificationName
from "%scripts/weaponry/modificationInfo.nut" import getModificationBulletsGroup, isModificationFree
from "%scripts/unit/unitStatus.nut" import isUnitUsable
from "%scripts/weaponry/weaponsParams.nut" import reloadCooldownTimeByCaliber
from "%scripts/weaponry/weaponryPresets.nut" import getPresetWeapons
from "%scripts/unit/unitParams.nut" import getEsUnitType, getFullUnitBlk
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/weaponry/weaponryTypes.nut" import getUpgradeTypeByItem
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "string" import format
from "%sqstd/math.nut" import round_by_value
from "%sqstd/string.nut" import utf8Capitalize
from "chardResearch" import shopIsModificationPurchased
from "gameplayBinding" import isInFlight
from "%scripts/dagui_natives.nut" import shop_is_weapon_purchased
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import INFO_DETAIL
from "types" import String

let { g_difficulty } = require("%scripts/difficulty.nut")

function getReloadTimeByCaliber(caliber, ediff = null) {
  let diff = get_difficulty_by_ediff(ediff ?? getCurrentGameModeEdiff())
  if (diff != g_difficulty.ARCADE)
    return null
  return reloadCooldownTimeByCaliber.get()?[caliber]
}

let getTextNoWeapons = @(unit, isPrimary) isPrimary ? loc("weapon/noPrimaryWeapon")
  : (unit.isAir() || unit.isHelicopter()) ? loc("weapon/noSecondaryWeapon")
  : loc("weapon/noAdditionalWeapon")

let stackableWeapons = [WEAPON_TYPE.TURRETS]

let weaponsToCountAsOneWeapon = [ TRIGGER_TYPE.AAM, TRIGGER_TYPE.AGM, TRIGGER_TYPE.ATGM, TRIGGER_TYPE.ROCKETS,
  TRIGGER_TYPE.TORPEDOES, TRIGGER_TYPE.SMOKE, TRIGGER_TYPE.FLARES, TRIGGER_TYPE.CHAFFS, TRIGGER_TYPE.COUNTERMEASURES,
  "fuel tanks" ]

function stackWeaponsData(weaponType, triggers) {
  if (isInArray(weaponType, stackableWeapons)) {  
    for (local i = 0; i < triggers.len(); i++) {
      triggers[i][weaponType] <- 1
      local sameIdx = -1
      for (local j = 0; j < i; j++)
        if (triggers[i].weaponBlocks.len() == triggers[j].weaponBlocks.len()) {
          local same = true
          foreach (wName, w in triggers[j].weaponBlocks)
            if ((wName not in triggers[i].weaponBlocks) || triggers[i].weaponBlocks[wName].num != w.num) {
              same = false
              break
            }
          if (same) {
            sameIdx = j
            break
          }
        }
      if (sameIdx >= 0) {
        triggers[sameIdx][weaponType]++
        foreach (wName, w in triggers[i].weaponBlocks)
          triggers[sameIdx].weaponBlocks[wName].ammo += w.ammo
        triggers.remove(i)
        i--
      }
    }
  }
}

function updateWeaponBlocks(resultWeaponBlocks, turretsData, trigger, weaponType) {
  foreach (weaponName in trigger.weaponBlocks.keys().sort()) {
    let weapon = trigger.weaponBlocks[weaponName]
    weapon.weaponType <- weaponType
    weapon.weaponName <- weaponName

    let weaponTrigger = trigger.trigger
    
    if (TRIGGER_TYPE.TURRETS in trigger) {
      weapon[TRIGGER_TYPE.TURRETS] <- trigger[TRIGGER_TYPE.TURRETS]
      weapon.trigger <- weaponTrigger
      if (weaponTrigger in turretsData) {
        turretsData[weaponTrigger].guns.append(weapon)
        continue
      }
      turretsData[weaponTrigger] <- {
        caliber = weapon.caliber
        guns = [weapon]
      }
      continue
    }
    local hasWeapon = false
    foreach (newWeapon in resultWeaponBlocks) {
      let newWeaponName = newWeapon?.guns[0].weaponName
      let newWeaponBulletName = newWeapon?.guns[0].bulletName

      local needToStack = false
      if (weaponsToCountAsOneWeapon.contains(weaponTrigger) &&
        !!newWeaponBulletName && newWeaponBulletName == weapon?.bulletName)
          needToStack = true
      else if (!!newWeaponName && newWeaponName == weaponName)
        needToStack = true

      if (needToStack ) {
        newWeapon.guns[0].ammo += weapon.ammo
        newWeapon.guns[0].num += weapon.num
        hasWeapon = true
        break
      }
    }
    if (!hasWeapon) {
      resultWeaponBlocks[weaponName] <- {
        caliber = weapon.caliber
        guns = [weapon]
      }
      continue
    }
  }
}

function countGunNames(gunNames, weaponBlocks) {
  foreach (weaponName, weapon in weaponBlocks)
      gunNames[weaponName] <- (gunNames?[weaponName] ?? 0) + weapon.num
}

function makeWeaponInfoData(unit, p = WEAPON_TEXT_PARAMS) {
  let updatedParams = WEAPON_TEXT_PARAMS.__merge(p)
  let res = {
    p = updatedParams
  }
  unit = unit instanceof String ? getAircraftByName(unit) : unit
  if (!unit)
    return res

  let weapons = updatedParams?.weapons ?? getUnitWeaponry(unit, updatedParams)

  if (weapons == null)
    return res

  let isShortDesc = updatedParams.detail <= INFO_DETAIL.SHORT 
  res.isShortDesc <- isShortDesc
  res.weapons <- weapons

  let weaponsData = {} 
  let turretsData = {} 

  
  let weapTypeCount = {}
  let gunNames = {}

  let weaponsByTypes = weapons?.weaponsByTypes ?? {}
  foreach (weaponType in weaponsByTypes.keys().sort()) {
    let triggers = weaponsByTypes[weaponType]
    stackWeaponsData(weaponType, triggers)

    foreach (trigger in triggers) {
      updateWeaponBlocks(weaponsData, turretsData, trigger, weaponType)
      let isTurret = TRIGGER_TYPE.TURRETS in trigger
      let needToCountGuns =
        isShortDesc &&
        !isTurret &&
        !(isInArray(weaponType, CONSUMABLE_TYPES) || weaponType == WEAPON_TYPE.CONTAINER_ITEM)
      if (needToCountGuns)
        countGunNames(gunNames, trigger.weaponBlocks)

      if (isShortDesc) {
        weapTypeCount[weaponType] <- (weapTypeCount?[weaponType] ?? 0 ) + ( isTurret ? trigger[TRIGGER_TYPE.TURRETS] : 0 )
      }

    }
  }
  res.weapTypeCount <- weapTypeCount
  res.gunNames <- gunNames

  let byCaliberThenName = @(a, b) b[1].caliber <=> a[1].caliber || a[0] <=> b[0]
  let resultTurretBlocks = turretsData 
    .topairs()
    .sort(byCaliberThenName)
    .map(@(block) block[1].guns)

  let resultWeaponBlocks = weaponsData 
    .topairs()
    .sort(byCaliberThenName)
    .map(@(block) block[1].guns)
    .extend(resultTurretBlocks)

  res.resultWeaponBlocks <- resultWeaponBlocks

  return res
}

function getWeaponInfoText(unit, weaponInfoData) {
  local text = ""
  unit = unit instanceof String ? getAircraftByName(unit) : unit
  if (!unit)
    return text

  let { resultWeaponBlocks = null, weapons = null, weapTypeCount = {}, gunNames = {},
    isShortDesc = false, p } = weaponInfoData
  if (resultWeaponBlocks == null || weapons == null)
    return text

  let unitType = getEsUnitType(unit)
  if (u.isEmpty(weapons) && p.needTextWhenNoWeapons)
    text = $"{text}{getTextNoWeapons(unit, p.isPrimary)}"

  foreach(weaponBlockSet in (resultWeaponBlocks ?? [])) {
    foreach(weaponId, weapon in weaponBlockSet) {
      let weaponName = weapon.weaponName
      let weaponType = weapon.weaponType
      local tText = ""

      if (isInArray(weaponType, CONSUMABLE_TYPES) || weaponType == WEAPON_TYPE.CONTAINER_ITEM) {
        if (isShortDesc) {
          tText = "".concat(tText, loc($"weapons/{weaponName}/short"))
          if (!p.isSingle && weapon.ammo > 1)
            tText = "".concat(tText, " ", format(loc("weapons/counter/right/short"), weapon.ammo))
        }
        else {
          tText = "".concat(tText, loc($"weapons/{weaponName}"),
            p.isSingle ? "" : format(loc("weapons/counter"), weapon.ammo))
          if (weaponType == "torpedoes" && p.isPrimary != null &&
              isInArray(unitType, [ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER])) { 
            if (weapon.dropSpeedRange) {
              let speedKmph = countMeasure(0, [weapon.dropSpeedRange.x, weapon.dropSpeedRange.y])
              let speedMps  = countMeasure(3, [weapon.dropSpeedRange.x, weapon.dropSpeedRange.y])
              tText = "".concat(tText, "\n", format(loc("weapons/drop_speed_range"),
                "{0} {1}".subst(speedKmph, loc("ui/parentheses", { text = speedMps }))))
            }
            if (weapon.dropHeightRange)
              tText = "".concat(tText, "\n", format(loc("weapons/drop_height_range"),
                countMeasure(1, [weapon.dropHeightRange.x, weapon.dropHeightRange.y])))
          }
          if (p.detail >= INFO_DETAIL.EXTENDED && unitType != ES_UNIT_TYPE_TANK)
            tText = "".concat(tText, getWeaponExtendedInfo(weapon, unit, {
              weaponType,
              ediff = p.ediff,
              newLine = $"{p.newLine}{nbsp}{nbsp}{nbsp}{nbsp}"
            }))
        }
      }
      else {
        if (!isShortDesc) {
          tText = $"{tText}{loc($"weapons/{weaponName}")}"
          if (weapon.num > 1)
            tText = $"{tText}{format(loc("weapons/counter"), weapon.num)}"

          if (!p.isSingle && weapon.ammo > 0)
            tText = "".concat(tText, " (", loc("shop/ammo"), loc("ui/colon"), weapon.ammo, ")")

          if (!unit.unitType.canUseSeveralBulletsForGun) {
            local rTime = getReloadTimeByCaliber(weapon.caliber, p.ediff)
            if (rTime) {
              if (p.isLocalState) {
                let difficulty = get_difficulty_by_ediff(p.ediff ?? getCurrentGameModeEdiff())
                let key = isCaliberCannon(weapon.caliber) ? "cannonReloadSpeedK" : "gunReloadSpeedK"
                let speedK = unit.modificators?[difficulty.crewSkillName]?[key] ?? 1.0
                if (speedK)
                  rTime = round_by_value(rTime / speedK, 1.0).tointeger()
              }
              tText = " ".concat(tText, loc("bullet_properties/cooldown"), secondsToString(rTime, true, true))
            }
          }
        }
      }

      if (!isShortDesc) {
        
        
        if ((TRIGGER_TYPE.TURRETS in weapon) && weaponId == 0) {
          if (weapon[TRIGGER_TYPE.TURRETS] > 1)
            tText = "".concat(format(loc("weapons/turret_number"), weapon[TRIGGER_TYPE.TURRETS]), tText)
          else
            tText = "".concat(utf8Capitalize(loc("weapons_types/turrets")), loc("ui/colon"), tText)
        }
      }

      if (tText != "")
        text = $"{text}{(text != "") ? p.newLine : ""}{tText}"

      if ((weapTypeCount?[weaponType] ?? 0) == 0 && gunNames.len() == 0)
        continue

      if (isShortDesc) {
        if ((weapTypeCount?[weaponType] ?? 0) > 0) { 
          text = text != "" ? "".concat(text, p.newLine) : ""
          text = "".concat(text, loc($"weapons_types/{weaponType}"), nbsp,
            format(loc("weapons/counter/right/short"), weapTypeCount[weaponType]))
          weapTypeCount.$rawdelete(weaponType)
        }
      }
      else
        text = "".concat(text, loc($"weapons_types/{weaponType}"),
          format(loc("weapons/counter"), weapTypeCount[weaponType]))
    }
  }

  if (isShortDesc && gunNames.len() > 0) { 
    text = text != "" ? "".concat(text, p.newLine) : ""
    let gunsTxt = []
    foreach (name in gunNames.keys().sort()) {
      let count = gunNames[name]
      gunsTxt.append("".concat(loc($"weapons/{name}"), count > 1
        ? $"{nbsp}{format(loc("weapons/counter/right/short"), count)}" : ""))
    }
    text = $"{text}{(loc("ui/comma")).join(gunsTxt)}"
  }

  if (text == "" && p.needTextWhenNoWeapons)
    text = getTextNoWeapons(unit, p.isPrimary)

  return text
}

function getWeaponNameText(unit, isPrimary = null, weaponPreset = -1, newLine = ", ") {
  let weaponInfoParams = {
    isPrimary
    weaponPreset
    newLine
    detail = INFO_DETAIL.SHORT
  }
  return getWeaponInfoText(unit, makeWeaponInfoData(unit, weaponInfoParams))
}


function getWeaponXrayDescText(weaponBlk, unit, ediff) {
  let weaponsArr = []
  u.appendOnce((u.copy(weaponBlk)), weaponsArr)
  let weaponTypes = addWeaponsFromBlk({}, weaponsArr, unit)
  foreach (weaponType, weaponTypeList in (weaponTypes?.weaponsByTypes ?? {}))
    foreach (weapons in weaponTypeList)
      foreach (weapon in weapons.weaponBlocks)
        return getWeaponExtendedInfo(weapon, unit, { weaponType, ediff, newLine = "\n" }) 
  return ""
}


function getWeaponDescTextByTriggerGroup(triggerGroup, unit, ediff) {
  let unitName = unit.name
  let unitBlk = getFullUnitBlk(unitName)
  let primaryWeapon = getLastPrimaryWeapon(unit)
  let secondaryWeapon = getLastWeapon(unitName)

  local weaponTypes = {}
  weaponTypes = addWeaponsFromBlk(weaponTypes, getCommonWeapons(unitBlk, primaryWeapon, unitName), unit)
  let curWeapon = unit.getWeapons().findvalue(@(w) w.name == secondaryWeapon)
  weaponTypes = addWeaponsFromBlk(weaponTypes, getPresetWeapons(unitBlk, curWeapon, unitName), unit)

  foreach (weapons in (weaponTypes?.weaponsByTypes[triggerGroup] ?? []))
    foreach (weaponName, weapon in weapons.weaponBlocks)
      return "".concat( 
        loc($"weapons/{weaponName}"),
        format(loc("weapons/counter"), weapon.ammo),
        getWeaponExtendedInfo(weapon, unit, {
          weaponType = triggerGroup
          ediff
          newLine = "\n{0}{0}{0}{0}".subst(nbsp)
        })
      )
  return ""
}


function getWeaponShortType(_unit, weapon) {
  let textArr = []
  if (weapon.frontGun)
    textArr.append(loc("weapons_types/short/guns"))
  if (weapon.cannon)
    textArr.append(loc("weapons_types/short/cannons"))
  if (weapon.bomb)
    textArr.append(loc("weapons_types/short/bombs"))
  if (weapon.rocket)
    textArr.append(loc("weapons_types/short/rockets"))
  if (weapon.torpedo)
    textArr.append(loc("weapons_types/short/torpedoes"))

  return loc("weapons_types/short/separator").join(textArr)
}

function getWeaponShortTypeFromWpName(wpName, unit = null) {
  if (!wpName || !(wpName instanceof String))
    return ""

  if (unit instanceof String)
    unit = getAircraftByName(unit)

  if (!unit)
    return ""

  foreach (weapon in unit.getWeapons()) {
    if (wpName == weapon.name)
      return getWeaponShortType(unit, weapon)
  }

  return ""
}

function getDefaultBulletName(unit) {
  if (unit == null)
    return ""

  let ignoreGroups = [null, ""]
  let modifications = unit.getModifications()
  for (local modifNo = 0; modifNo < modifications.len(); modifNo++) {
    let modif = modifications[modifNo]
    let modifName = modif.name;

    let groupName = getModificationBulletsGroup(modifName);
    if (isInArray(groupName, ignoreGroups))
      continue

    let bData = getBulletsSetData(unit, modifName)
    if (!bData || bData?.useDefaultBullet)
      return $"{groupName}_default"

    ignoreGroups.append(groupName)
  }
  return ""
}

function getModItemName(unit, item, limitedName = true) {
  return getUpgradeTypeByItem(item).getLocName(unit, item, limitedName)
}

function getReqModElements(unit, item, alwaysShowReqMod = false) {
  let reqModsList = []
  foreach (rp in ["reqWeapon", "reqModification"])
    if (rp in item)
      foreach (req in item[rp]) {
        local reqTitle = ""
        local isOwn = false
        if (rp == "reqWeapon") {
          isOwn = !!shop_is_weapon_purchased(unit.name, req)
          reqTitle = (!isOwn || alwaysShowReqMod)
            ? "".concat(loc(rp), loc("ui/colon"), getWeaponNameText(unit.name, false, req, ", "))
            : ""
        }
        else if (rp == "reqModification") {
          if (!alwaysShowReqMod && !isUnitUsable(unit) && isModificationFree(unit.name, req))
            continue
          isOwn = !!shopIsModificationPurchased(unit.name, req)
          reqTitle = (!isOwn || alwaysShowReqMod)
            ? "".concat(loc(rp), loc("ui/colon"), getModificationName(unit, req)) : ""
        }
        if (reqTitle != "")
          reqModsList.append({ reqTitle, isOwn })
      }
  return reqModsList
}

function getBulletsListHeader(unit, bulletsList) {
  local locId = ""
  if (bulletsList.weaponType == WEAPON_TYPE.ROCKETS)
    locId = "modification/_rockets"
  else if (isInArray(bulletsList.weaponType, [ WEAPON_TYPE.AAM, WEAPON_TYPE.AGM ]))
    locId = "modification/_missiles"
  else if (bulletsList.weaponType == WEAPON_TYPE.FLARES)
    locId = "modification/_flares"
  else if (bulletsList.weaponType == WEAPON_TYPE.SMOKE)
    locId = "modification/_smoke_screen"
  else if (bulletsList.weaponType == WEAPON_TYPE.GUNS) {
    if (unit.unitType.canUseSeveralBulletsForGun)
      locId = isCaliberCannon(bulletsList.caliber) ? "modification/_tank_gun_pack" : "modification/_tank_minigun_pack"
    else
      locId = bulletsList.isTurretBelt ? "modification/_turret_belt_pack/short" : "modification/_belt_pack/short"
  }
  else if (bulletsList.weaponType == WEAPON_TYPE.COUNTERMEASURES)
    locId = "modification/_countermeasures"
  return format(loc(locId), bulletsList.caliber.tostring())
}


function getFullItemCostText(unit, item, params = null) {
  let {spawnScoreOnly = false, needTotalSpawnScoreCost = false} = params
  let res = []
  let wType = getUpgradeTypeByItem(item)
  let misRules = getCurMissionRules()

  if ((!isInFlight() || misRules.isWarpointsRespawnEnabled) && !spawnScoreOnly)
    res.append(wType.getCost(unit, item).tostring())

  if (isInFlight() && misRules.isScoreRespawnEnabled) {
    let scoreCostText = wType.getScoreCostText(unit, item, needTotalSpawnScoreCost)
    if (scoreCostText.len())
      res.append(scoreCostText)
  }
  return ", ".join(res, true)
}

function getWeaponInfoView(unit, weaponInfoData) {
  let data = []
  let res = { weapons = data, isTooltipByHold = showConsoleButtons.get() }

  if (!unit)
    return res

  let { resultWeaponBlocks = null, weapons = null, weapTypeCount = {}, p } = weaponInfoData
  if (resultWeaponBlocks == null || weapons == null)
    return res

  let unitType = getEsUnitType(unit)

  foreach(weaponBlockSet in (resultWeaponBlocks ?? [])) {
    foreach(weaponId, weapon in weaponBlockSet) {
      let weaponData = {
        weaponName = ""
        weaponNameLoc = ""
        additional = ""
        ammo = 0
        count = 1
        rTime = ""
        tooltipId = ""
        isNotLink = true
      }

      let weaponName = weapon.weaponName
      let weaponType = weapon.weaponType

      if (isInArray(weaponType, CONSUMABLE_TYPES) || weaponType == WEAPON_TYPE.CONTAINER_ITEM) {
        weaponData.weaponName = weaponName
        weaponData.weaponNameLoc = loc($"weapons/{weaponName}")

        if (weapon.ammo > 0)
          weaponData.ammo = $"{loc("shop/ammo")}{loc("ui/colon")} {weapon.ammo}"

        if (weaponType == "torpedoes" && p.isPrimary != null &&
            isInArray(unitType, [ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER])) {
          if (weapon.dropSpeedRange) {
            let speedKmph = countMeasure(0, [weapon.dropSpeedRange.x, weapon.dropSpeedRange.y])
            let speedMps  = countMeasure(3, [weapon.dropSpeedRange.x, weapon.dropSpeedRange.y])
            weaponData.additional = "".concat(weaponData.additional, "\n", format(loc("weapons/drop_speed_range"),
              "{0} {1}".subst(speedKmph, loc("ui/parentheses", { text = speedMps }))))
          }
          if (weapon.dropHeightRange)
            weaponData.additional = "".concat(weaponData.additional, "\n", format(loc("weapons/drop_height_range"),
              countMeasure(1, [weapon.dropHeightRange.x, weapon.dropHeightRange.y])))
        }
        if (p.detail >= INFO_DETAIL.EXTENDED && unitType != ES_UNIT_TYPE_TANK)
          weaponData.additional = "".concat(weaponData.additional, getWeaponExtendedInfo(weapon, unit, {
            weaponType,
            ediff = p.ediff,
            newLine = $"{p.newLine}{nbsp}{nbsp}{nbsp}{nbsp}"
          }))
      }
      else {
        weaponData.weaponName = weaponName
        weaponData.weaponNameLoc = loc($"weapons/{weaponName}")
        if (weapon.num > 1)
          weaponData.count *= weapon.num

        if (!p.isSingle && weapon.ammo > 0)
          weaponData.ammo = $"{loc("shop/ammo")}{loc("ui/colon")} {weapon.ammo}"

        if (!unit.unitType.canUseSeveralBulletsForGun) {
          local rTime = getReloadTimeByCaliber(weapon.caliber, p.ediff)
          if (rTime) {
            if (p.isLocalState) {
              let difficulty = get_difficulty_by_ediff(p.ediff ?? getCurrentGameModeEdiff())
              let key = isCaliberCannon(weapon.caliber) ? "cannonReloadSpeedK" : "gunReloadSpeedK"
              let speedK = unit.modificators?[difficulty.crewSkillName]?[key] ?? 1.0
              if (speedK)
                rTime = round_by_value(rTime / speedK, 1.0).tointeger()
            }
            weaponData.rTime = rTime
          }
        }
      }

      if ((TRIGGER_TYPE.TURRETS in weapon) && weaponId == 0)
        weaponData.count *= weapon[TRIGGER_TYPE.TURRETS]

      if ((weapTypeCount?[weaponType] ?? 0) != 0) {
        weaponData.weaponNameLoc = "".concat(weaponData.weaponNameLoc, loc($"weapons_types/{weaponType}"))
        weaponData.count *= weapTypeCount[weaponType]
      }

      let dmPart = weapon?.dmPart ?? ""
      if (dmPart != "") {
        weaponData.isNotLink = false
        weaponData.tooltipId = getTooltipType("UNIT_DM_TOOLTIP").getTooltipId(unit.name, { unitId = unit.name, dmPart })
      }
      weaponData.hiddenCount <- weaponData.count == 1
      data.append(weaponData)
    }
  }

  return res
}

function getAdditionalWeaponInfoView(unitAdditionWeaponsData) {
  let data = []

  foreach(weaponName, bulletsCount in unitAdditionWeaponsData) {
    let weaponData = {
      weaponName
      weaponNameLoc = loc($"weapons/{weaponName}")
      additional = ""
      ammo = $"{loc("shop/ammo")}{loc("ui/colon")} {bulletsCount}"
      count = 1
      rTime = ""
      tooltipId = ""
      isNotLink = true
      hiddenCount = true
    }
    data.append(weaponData)
  }

  return { weapons = data, isTooltipByHold = showConsoleButtons.get() }
}

return freeze({
  getWeaponInfoText
  getWeaponNameText
  getWeaponXrayDescText
  getWeaponDescTextByTriggerGroup
  getWeaponShortTypeFromWpName
  getDefaultBulletName
  getModItemName
  getReqModElements
  getBulletsListHeader
  getFullItemCostText
  makeWeaponInfoData
  getWeaponInfoView
  getAdditionalWeaponInfoView
})
