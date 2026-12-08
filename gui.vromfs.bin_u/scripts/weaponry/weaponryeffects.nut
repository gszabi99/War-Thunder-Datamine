import "%sqStdLibs/helpers/u.nut" as u
import "%sqStdLibs/helpers/enums.nut" as enums
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentShopDifficulty
from "%scripts/difficulty.nut" import get_difficulty_by_ediff
from "%scripts/options/optionsMeasureUnits.nut" import countMeasure
from "%scripts/weaponry/weaponryInfo.nut" import KGF_TO_NEWTON, getScoutScoreMuliplierWithUavByDiff, isRcsShown
from "string" import format
from "%sqstd/string.nut" import floatToStringRounded
from "%sqstd/math.nut" import round_by_value, PI, fabs
from "%scripts/dagui_library.nut" import *

let { g_difficulty } = require("%scripts/difficulty.nut")

const GOOD_COLOR = "@goodTextColor"
const BAD_COLOR = "@badTextColor"
const NEUTRAL_COLOR = "@activeTextColor"

const MEASURE_UNIT_SPEED = 0
const MEASURE_UNIT_CLIMB_SPEED = 3



let UPGRADES_ORDER = ["withLevel", "withOverdrive"] 
let upgradesKeys = []
local needToShowDiff = false




let presetsList = {
  SPEED = {
    measureType = MEASURE_UNIT_SPEED
    validateValue = @(value) fabs(value) * 3.6 > 0.1 ? value : null
    presize = 0.1
  }
  CLIMB_SPEED = {
    measureType = MEASURE_UNIT_CLIMB_SPEED
    validateValue = @(value) fabs(value) > 0.1 ? value : null
  }
  PERCENT_FLOAT = {
    measureType = "percent"
    validateValue = @(v) 100.0 * v
  }
  TANK_RESPAWN_COST = {
    measureType = "percent"
    validateValue = @(v) 100.0 * v
    isInverted = true
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
    getText = function (unit, effects, modeId) {
      local res = ""
      if (!this.canShowForUnit(unit))
        return res
      let value = this.getValue(unit, effects, modeId)
      local value2 = effects?[modeId]?[$"{this.id}_base"]
      if (value2 != null)
        value2 = this.validateValue(value2)
      if (value != null && value2 != null) {
        res = loc(this.getLocId(unit, effects),
                  {
                    valueWithMod = this.valueToString(value),
                    valueWithoutMod = this.valueToString(value2)
                  })
        let ediff = g_difficulty.getDifficultyByCrewSkillName(modeId)?.diffCode ?? 0
        if (ediff <= 0)
          return res
        let scoutScoreMuliplier = getScoutScoreMuliplierWithUavByDiff(unit, ediff)
        if (scoutScoreMuliplier != 1)
          res = "".concat(res, loc("ui/dot_with_space"), loc("modification/score_multiprier_with_uav",
            { scoreMulWithUav = round_by_value(1 / scoutScoreMuliplier, 0.1 ) })
          )
        return res
      }
      return res
    }
  }
  COLORED_PLURAL_VALUE = {
    getText = function (unit, effects, modeId) {
      if (!this.canShowForUnit(unit))
        return ""
      let value = this.getValue(unit, effects, modeId)
      if (value != null)
        return loc(this.getLocId(unit, effects),
                  {
                    value = value,
                    valueColored = this.valueToString(value)
                  })
      return ""
    }
  }
}


let getMeasureText = @(mType, mSeparate)
  mType == "" ? "" : "".concat(mSeparate, loc($"measureUnits/{mType}"))

let getTextColor = @(shouldColorize, isInverted, val)
  !shouldColorize ? NEUTRAL_COLOR
    : (val < 0 == isInverted) ? GOOD_COLOR
    : BAD_COLOR




let effectTypeTemplate = {
  id = ""
  measureType = ""
  measureSeparate = " "
  presize = 1
  shouldColorByValue = true
  isInverted = false 
  preset = null 

  getLocId = @(_unit, _effects) $"modification/{this.id}_change"
  validateValue = @(value) value  
  canShowForUnit = @(_unit) true

  valueToString = function(value, needAdditionToZero = false) {
    local res = ""
    if (!u.isString(this.measureType))
      res = countMeasure(this.measureType, value)
    else
      res = "".concat(
        floatToStringRounded(round_by_value(value, this.presize), this.presize),
        getMeasureText(this.measureType, this.measureSeparate)
      )

    if (value > 0 || (needAdditionToZero && value == 0))
      res =$"+{res}"
    if (value != 0)
      res = colorize(getTextColor(this.shouldColorByValue, this.isInverted, value), res)
    return res
  }

  getValuePart = function(_unit, effects, modeId) {
    local value = effects?[modeId]?[this.id] ?? effects?[this.id]
    if (value == null)
      return value
    value = this.validateValue(value)
    return value
  }

  getValue = function(unit, effects, modeId) {
    local res = this.getValuePart(unit, effects, modeId)
    if (res == null)
      return res
    foreach (key in upgradesKeys) {
      let value = this.getValuePart(unit, effects?[key], modeId)
      if (value != null)
        res += value
    }
    return fabs(res / this.presize) > 0.5 ? res : null
  }

  getText = function(unit, effects, modeId) {
    if (!this.canShowForUnit(unit))
      return ""
    let value = this.getValue(unit, effects, modeId)
    if (value == null)
      return ""

    let res = format(loc(this.getLocId(unit, effects)), this.valueToString(value))
    if (!needToShowDiff)
      return res

    local hasAddValues = false
    local addValueText = ""
    foreach (key in upgradesKeys) {
      let addVal = this.getValuePart(unit, effects?[key], modeId) ?? 0.0
      hasAddValues = hasAddValues || addVal != 0
      addValueText = $"{addValueText} {this.valueToString(addVal, true)}"
    }
    if (!hasAddValues)
      return res

    addValueText = "".concat(this.valueToString(this.getValuePart(unit, effects, modeId) ?? 0.0), addValueText)

    return "".concat(res, loc("ui/parentheses/space", { text = addValueText }))
  }
}

function effectTypeConstructor() {
  if (this.preset in presetsList)
    foreach (key, value in presetsList[this.preset])
      this[key] <- value
}




let effectsType = {
  types = []
  template = effectTypeTemplate
}

enums.addTypes(effectsType, [
  { id = "armor",                  measureType = "percent" }
  { id = "cutProbability",         measureType = "percent" }
  { id = "overheadCooldown",       measureType = "percent", isInverted = true }
  { id = "mass",                   measureType = "kg", isInverted = true, presize = 0.1
    validateValue = @(value) fabs(value) > 0.5 ? value : null
  }
  { id = "oswalds",                measureType = "percent", presize = 0.001 }
  { id = "cdMinFusel",             measureType = "percent", presize = 0.01, isInverted = true }
  { id = "cdMinTail",              measureType = "percent", presize = 0.01, isInverted = true }
  { id = "cdMinWing",              measureType = "percent", presize = 0.01, isInverted = true }

  { id = "ailThrSpd",              preset = "SPEED" }
  { id = "ruddThrSpd",             preset = "SPEED" }
  { id = "elevThrSpd",             preset = "SPEED" }

  { id = "horsePowers",             measureType = "hp", presize = 0.1
    canShowForUnit = @(unit) !unit?.isTank() || hasFeature("TankModEffect")
    getLocId = function(_unit, effects) {
      let key = effects?.modifName == "new_tank_transmission" ? "horsePowersTransmission" : "horsePowers"
      return $"modification/{key}_change"
    }
  }
  { id = "thrust",                 measureType = "kgf", presize = 0.1
    validateValue = @(value) value / KGF_TO_NEWTON
  }
  { id = "cdParasite",             measureType = "kgf", isInverted = true, presize = 0.00001 }
  { id = "rcs",                    measureType = "m2", isInverted = true, presize = 0.01, canShowForUnit = isRcsShown }
  { id = "speed",                  preset = "SPEED" }
  { id = "climb",                  preset = "CLIMB_SPEED" }
  { id = "roll",                   measureType = "deg_per_sec", measureSeparate = "", presize = 0.1 }
  { id = "virage",                 measureType = "seconds", isInverted = true, presize = 0.1
    validateValue = @(value) fabs(value) < 20.0 ? value : null
  }
  { id = "blackoutG",              measureType = "", presize = 0.01 }
  { id = "redoutG",                measureType = "", presize = 0.01, isInverted = true }

  
  { id = "turnTurretSpeedK",       preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "gunPitchSpeedK",         preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "maxInclination",         measureType = "deg", measureSeparate = "",
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
    validateValue = @(value) value * 180.0 / PI
  }
  { id = "maxDeltaAngleK",         preset = "PERCENT_FLOAT", isInverted = true
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "maxDeltaAngleVerticalK", preset = "PERCENT_FLOAT", isInverted = true
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "maxBrakeForceK",         preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "suspensionDampeningForceK", preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "timeToBrake",            measureType = "seconds", isInverted = true, presize = 0.1
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "distToBrake",            measureType = "meters_alt", isInverted = true, presize = 0.1
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "trackFricFrontalK",      preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "accelTime",              measureType = "seconds", isInverted = true, presize = 0.1
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "partHpMult",             preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "viewDist",               preset = "PERCENT_FLOAT"
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "reloadTime",             measureType = "seconds", isInverted = true, presize = 0.1
    canShowForUnit = @(_unit) hasFeature("TankModEffect")
  }
  { id = "respawnCost_killScore_exp_fighter",  preset = "TANK_RESPAWN_COST" }
  { id = "respawnCost_killScore_exp_assault", preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_killScore_exp_bomber",  preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_hitScore_exp_fighter",  preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_hitScore_exp_assault",  preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_hitScore_exp_bomber",   preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_scoutScore_exp_fighter", preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_scoutScore_exp_assault", preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_scoutScore_exp_bomber",  preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_killScore_aircrafts",  preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_hitScore_aircrafts",  preset = "TANK_RESPAWN_COST"  }
  { id = "respawnCost_scoutScore_aircrafts", preset = "TANK_RESPAWN_COST"  }

  { id = "healingTimeMultiplier", preset = "PERCENT_FLOAT" }
  { id = "repairSpeedMultiplier", preset = "PERCENT_FLOAT" }
  { id = "extinguisherReductionTime", measureType = "seconds", presize = 0.1, isInverted = true }
  { id = "extinguisherActivationAdditionalCount", preset = "COLORED_PLURAL_VALUE" }
  { id = "medicalkitAdditionalCount", preset = "COLORED_PLURAL_VALUE" }

  
  { id = "waterMassVelTime",       measureType = "seconds", isInverted = true, presize = 0.1 }
  { id = "mainSpeedYawK",          preset = "PERCENT_FLOAT" }
  { id = "mainSpeedPitchK",        preset = "PERCENT_FLOAT" }
  { id = "auxSpeedYawK",           preset = "PERCENT_FLOAT" }
  { id = "auxSpeedPitchK",         preset = "PERCENT_FLOAT" }
  { id = "aaSpeedYawK",            preset = "PERCENT_FLOAT" }
  { id = "aaSpeedPitchK",          preset = "PERCENT_FLOAT" }
  { id = "shipDistancePrecision",  measureType = "percent", validateValue = @(value) - 100.0 * value }
  { id = "turnRadius",             preset = "PERCENT_FLOAT", isInverted = true }
  { id = "turnTime",               preset = "PERCENT_FLOAT", isInverted = true }
  { id = "distToLiveTorpedo",      measureType = "meters_alt" }
  { id = "maxSpeedInWaterTorpedo", measureType = "metersPerSecond_climbSpeed" }
  { id = "diveDepthTorpedo",       measureType = "meters_alt", shouldColorByValue = false }
  { id = "speedShip",              preset = "SPEED" }
  { id = "reverseSpeed",           preset = "SPEED" }
  { id = "timeToMaxSpeed",         measureType = "seconds", isInverted = true, presize = 0.1 }
  { id = "timeToMaxReverseSpeed",  measureType = "seconds", isInverted = true, presize = 0.1 }
],
effectTypeConstructor)




let weaponEffectsType = {
  types = []
  template = effectTypeTemplate
}

enums.addTypes(weaponEffectsType, [
  { id = "spread",                 measureType = "meters_alt", isInverted = true, presize = 0.1 }
  { id = "overheat",               preset = "PERCENT_FLOAT" }
],
effectTypeConstructor)




let startTab = "".join(array(4, nbsp))
function getEffectsStackFunc(unit, effectsConfig, modeId) {
  return function(res, eType) {
    let text = eType.getText(unit, effectsConfig, modeId)
    if (text.len())
      res.append($"\n{startTab}{text}")
    return res
  }
}

function getEffectsToArrayFunc(unit, effectsConfig, modeId) {
  return function(res, eType) {
    if (!eType.canShowForUnit(unit))
      return res
    let value = eType.getValue(unit, effectsConfig, modeId)
    if (value) {
      res.append({
        effectValue = eType.valueToString(value)
        text = loc(eType.getLocId(unit, effectsConfig)).replace("%s ", "")
      })
    }
    return res
  }
}

function hasNotZeroDiff(effects1, effects2) {
  if (!effects1 || !effects2)
    return false

  foreach (key, value in effects2)
    if (is_numeric(value) && value != 0 && is_numeric(effects1?[key])
        && fabs(effects1[key] / value) <= 100)
      return true
  return false
}

function hasNotZeroDiffSublist(list1, list2) {
  if (!list1 || !list2)
    return false
  foreach (key, effects in list1)
    if (hasNotZeroDiff(effects, list2?[key]))
      return true
  return false
}

function prepareCalculationParams(_unit, effects, modeId) {
  upgradesKeys.clear()
  foreach (key in UPGRADES_ORDER)
    if (hasNotZeroDiff(effects, effects?[key])
        || hasNotZeroDiff(effects?[modeId], effects?[key]?[modeId])
        || hasNotZeroDiffSublist(effects?.weaponMods, effects?[key]?.weaponMods))
      upgradesKeys.append(key)
  needToShowDiff = upgradesKeys.len() > 0 && hasFeature("ModUpgradeDifference")
}

let DESC_PARAMS = { needComment = true, curEdiff = null }

function getDesc(unit, effects, p = DESC_PARAMS) {
  p = DESC_PARAMS.__merge(p)

  let { curEdiff = null, needComment, needDescInArrayForm = false } = p

  let modeId = (curEdiff != null
    ? get_difficulty_by_ediff(curEdiff)
    : getCurrentShopDifficulty()).crewSkillName
  prepareCalculationParams(unit, effects, modeId)

  let res = []
  let reduceFunction = needDescInArrayForm ? getEffectsToArrayFunc : getEffectsStackFunc

  local desc = effectsType.types.reduce(reduceFunction(unit, effects, modeId), [])
  if (desc.len()) {
    if (!needDescInArrayForm)
      res.append($"\n{loc("modifications/specs_change")}{loc("ui/colon")}")
    res.extend(desc)
  }

  if ("weaponMods" in effects)
    foreach (idx, w in effects.weaponMods) {
      w.withLevel     <- effects?.withLevel.weaponMods?[idx] ?? {}
      w.withOverdrive <- effects?.withOverdrive.weaponMods?[idx] ?? {}

      desc = weaponEffectsType.types.reduce(reduceFunction(unit, w, modeId), [])
      if (desc.len()) {
        if (!needDescInArrayForm)
          res.append($"\n{loc(w.name)}{loc("ui/colon")}")
        res.extend(desc)
      }
    }

  if (needComment && res.len() && !needDescInArrayForm)
    res.append($"\n<color=@fadedTextColor>{loc("weaponry/modsEffectsNotification")}</color>")
  return needDescInArrayForm ? res : "".join(res)
}

let humanEffectsList = [
  { id = "item__weight",           measureType = "kg", presize = 0.01, isInverted = true }
  { id = "gun__adsSpeedMult",      measureType = "percent", validateValue = @(v) 100.0 * v}
  { id = "gun__recoilAmount",      measureType = "percent", validateValue = @(v) 100.0 * v,
                                   isInverted = true}
  { id = "gun__recoilDirAmount",   measureType = "percent", validateValue = @(v) -100.0 * v}
  { id = "gun__recoilControlMult", measureType = "percent", validateValue = @(v) -100.0 * v}
  { id = "weap__sprintLerpFactor", measureType = "percent", validateValue = @(v) -100.0 * v}
]


let humanEffectsStackFunc = @(effects) function(res, effCfg) {
  if (effCfg.id not in effects)
    return res

  let {
    id, measureType = "", measureSeparate = " ", presize = 1,
    shouldColorByValue = true, isInverted = false, validateValue = @(v) v
  } = effCfg

  let val = validateValue(effects[effCfg.id])
  let roundedVal = floatToStringRounded(round_by_value(val, presize), presize)
  let valTxt = "".concat(roundedVal, getMeasureText(measureType, measureSeparate))
  let effNameTxt = loc($"modification/{id}", {
    value = colorize(getTextColor(shouldColorByValue, isInverted, val), valTxt)
  })

  return res.append($"\n{startTab}{effNameTxt}")
}


function getDescForHuman(effects) {
  let effDescList = humanEffectsList.reduce(humanEffectsStackFunc(effects), [])
  let headerTxt = "{0}{1}".subst(loc("modifications/specs_change"), loc("ui/colon"))
  return effDescList.len() == 0 ? "" : "{0}{1}".subst(headerTxt, "".join(effDescList))
}


return {
  getDesc 
  getDescForHuman
}