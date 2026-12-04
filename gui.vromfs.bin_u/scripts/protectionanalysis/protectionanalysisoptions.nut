import "%sqstd/math.nut" as stdMath
from "hangarEventCommand" import set_protection_checker_params
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/measureType.nut" import measureType
from "%scripts/weaponry/shellSelectOptions/shellSelectOptions.nut" import mkShellSelectOptions
from "%scripts/weaponry/weaponryInfo.nut" import WEAPON_TYPE


let unitTypes = require("%scripts/unit/unitTypesList.nut")

let targetTypeToThreatTypes = {
  [ES_UNIT_TYPE_AIRCRAFT]   = [ ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_HELICOPTER ],
  [ES_UNIT_TYPE_HELICOPTER] = [ ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_HELICOPTER ],
  [ES_UNIT_TYPE_TANK] = [ ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_HELICOPTER ],
  [ES_UNIT_TYPE_SHIP] = [ ES_UNIT_TYPE_SHIP, ES_UNIT_TYPE_BOAT, ES_UNIT_TYPE_AIRCRAFT ],
  [ES_UNIT_TYPE_BOAT] = [ ES_UNIT_TYPE_SHIP, ES_UNIT_TYPE_BOAT, ES_UNIT_TYPE_AIRCRAFT ],
}

function getThreatEsUnitTypes(targetUnit) {
  let targetUnitType = targetUnit.esUnitType
  let res = targetTypeToThreatTypes?[targetUnitType] ?? [ targetUnitType ]
  return res.filter(@(e) unitTypes.getByEsUnitType(e).isAvailable())
}

function getSecondaryShellTypes() {
  let res = [
    { shellType = "rocket", hasBulletParams = true }
    { shellType = "bullet", hasBulletParams = true }
  ]
  if (hasFeature("ProtectionAnalysisShowTorpedoes"))
    res.append({ shellType = "torpedo", hasBulletParams = true })
  if (hasFeature("ProtectionAnalysisShowBombs"))
    res.append({ shellType = "bomb", hasBulletParams = true })
  return res
}

function getArmorPiercingText(bullet, distance) {
  let armorPiercing = bullet?.bulletParams.armorPiercing ?? []
  if (armorPiercing.len() == 0)
    return loc("ui/mdash")
  let { armorPiercingDist } = bullet.bulletParams
  local pMin
  local pMax
  foreach (i, armor in armorPiercing) {
    let v = { armor = armor?[0] ?? 0, dist = armorPiercingDist[i] }
    if (!pMin)
      pMin = { armor = v.armor, dist = 0 }
    if (v.dist <= distance)
      pMin = v
    pMax = v
    if (v.dist >= distance)
      break
  }
  if (pMax.dist < distance)
    pMax.dist = distance
  let armor = stdMath.lerp(pMin.dist, pMax.dist, pMin.armor, pMax.armor, distance)
  return " ".concat(stdMath.round(armor).tointeger(), loc("measureUnits/mm"))
}

function setAnalysisParams(options) {
  let bullet   = options.BULLET.value
  let distance = options.DISTANCE.value
  let unit = options.UNIT.value
  let offset = options?.OFFSET.value ?? 0
  let depth = options?.DEPTH.value ?? 0
  set_protection_checker_params(bullet?.weaponBlkName ?? "", bullet?.bulletName ?? "", unit?.name ?? "", distance, offset, depth, "")
}

let options = mkShellSelectOptions({
  getThreatEsUnitTypes
  getSecondaryShellTypes
  isReinitNeeded = @(opts) !opts.isSaved
    || !targetTypeToThreatTypes[opts.targetUnit.esUnitType].contains(opts.UNITTYPE.value)
    || opts.UNIT.value == null
  onValuesChanged = setAnalysisParams
  isSaved = false
})

let isBulletAvailable = @() options?.BULLET.value != null
let isTorpedoSelected = @() options?.BULLET.value?.weaponType == WEAPON_TYPE.TORPEDOES

let sliderRowView = @(o, valueText, infoRows = []) { kind = "slider", id = o.id, label = o.getLabel(),
  value = o.value, minValue = o.minValue, maxValue = o.maxValue, step = o.step, valueText, infoRows }
let devSliderRowView = @(o, valueText) { ...sliderRowView(o, valueText), isDev = true }

local sortIdCount = options.types.len()
options.addTypes({
  DISTANCE = {
    sortId = sortIdCount++
    labelLocId = "distance"
    value = -1
    defValue = -1
    minValue = -1
    maxValue = -1
    step = 0
    isShown = isBulletAvailable

    getRowView = @() sliderRowView(this, $"{this.value}{loc("measureUnits/meters_alt")}", [
      measureType.DISTANCE.isMetricSystem() ? null : { label = "", text = measureType.DISTANCE.getMeasureUnitsText(this.value) }
      { label = $"{loc("bullet_properties/armorPiercing")}{loc("ui/colon")}",
        text = getArmorPiercingText(options.BULLET.value, this.value) }
    ].filter(@(r) r != null))

    function updateParams() {
      let minValue = options.BULLET.value?.bulletParams.armorPiercingDist[0].tointeger() ?? 0
      this.minValue = minValue > 10 ? minValue : 0
      this.maxValue = options.UNIT.value?.isShipOrBoat() ? 15000 : 2000
      this.step     = options.targetDistance != null ? 1 : 100
      let preferredDistance = this.value >= 0 ? this.value
        : options.targetDistance ?? (options.UNIT.value?.isShipOrBoat() ? 2000 : 500)
      this.value = clamp(preferredDistance, this.minValue, this.maxValue)
    }
  }
  






















































})

return options
