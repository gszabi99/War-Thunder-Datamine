from "%scripts/dagui_library.nut" import *
from "blkGetters" import get_game_params_blk
from "math" import ceil
from "chardResearch" import shopIsModificationPurchased
from "%scripts/weaponry/bulletsInfo.nut" import getModificationBulletsEffect
import "DataBlock" as DataBlock

const AMMO_ROLE_BLK_PATH = "config/ammo_role.blk"

const DEFAULT_MIN_COUNT = 5
const DEFAULT_RACK_SHARE_MAX = 0.65
const DEFAULT_RACK_LIMIT_MIN = 20
const DEFAULT_HE_COUNT = 3
const DEFAULT_SMOKE_COUNT = 2
const DEFAULT_NO_LIMIT_RELOAD_MAX = 1.0
const DEFAULT_OVERLOAD_MUL = 1.5
const DEFAULT_FIRE_FLOOR_SHARE = 0.5
const DEFAULT_RESERVE_SHARE_MAX = 0.5
const CEIL_EPSILON = 0.001
const FLAG_SPECIAL = 1

let defaultFireTimeCurve = [
  [3.0, 150.0], [5.0, 200.0], [7.0, 280.0], [10.0, 300.0], [15.0, 300.0], [25.0, 500.0], [30.0, 450.0]
]

let heExcludeTags = ["dist_fuse", "radio_fuse", "_vt", "@s_d"]
let fuseHeTags = ["dist_fuse", "radio_fuse", "_vt"]
let launcherBulletPrefixes = ["atgm", "rocket", "sam"]

let ceilCount = @(value) ceil(value - CEIL_EPSILON).tointeger()

local ammoRoleBlk = null

function getAmmoRoleBlk() {
  if (ammoRoleBlk == null) {
    ammoRoleBlk = DataBlock()
    ammoRoleBlk.tryLoad(AMMO_ROLE_BLK_PATH) 
  }
  return ammoRoleBlk
}

let getUnitAmmoRole = @(unitName) getAmmoRoleBlk()?[unitName]

function getStowageSummary(unitName, weaponName) {
  let gunBlk = getUnitAmmoRole(unitName)?[weaponName.tolower()]
  let total = gunBlk?.ammoTotal ?? 0
  if (total <= 0)
    return null
  let inGun = gunBlk?.ammoInGun ?? 1
  let withShellInGun = @(count) count > 0 ? min(count + inGun, total) : 0
  return {
    total
    fast = withShellInGun(gunBlk?.ammoFast ?? 0)
    easy = withShellInGun(gunBlk?.ammoEasy ?? 0)
    protect = withShellInGun(gunBlk?.ammoProtected ?? 0)
    autoloader = withShellInGun(gunBlk?.ammoAutoloader ?? 0)
  }
}

function getGunReload(unitName, weaponName) {
  return getUnitAmmoRole(unitName)?[weaponName.tolower()].reload ?? 0.0
}

function getDefaultShellValue(gunBlk) {
  for (local i = 0; i < gunBlk.paramCount(); i++)
    if (gunBlk.getParamName(i).endswith("_default"))
      return gunBlk.getParamValue(i)
  return null
}

function getShellRoleValue(unitName, weaponName, modName) {
  let gunBlk = getUnitAmmoRole(unitName)?[weaponName.tolower()]
  if (gunBlk == null)
    return null
  if (modName.endswith("_default"))
    return gunBlk?[modName] ?? getDefaultShellValue(gunBlk)
  let bulletsSetName = getModificationBulletsEffect(modName)
  return gunBlk?[bulletsSetName != "" ? bulletsSetName : modName] ?? gunBlk?[modName]
}

let getShellRole = @(unitName, weaponName, modName) getShellRoleValue(unitName, weaponName, modName)?.x

let isSpecialShell = @(unitName, weaponName, modName)
  ((getShellRoleValue(unitName, weaponName, modName)?.y ?? 0) & FLAG_SPECIAL) != 0

function getBestShellRank(unitName, weaponName) {
  let gunBlk = getUnitAmmoRole(unitName)?[weaponName.tolower()]
  if (gunBlk == null)
    return null
  local bestRank = getDefaultShellValue(gunBlk)?.x
  foreach (mod in getAircraftByName(unitName)?.getModifications() ?? []) {
    if (shopIsModificationPurchased(unitName, mod.name) == 0)
      continue
    let rank = getShellRoleValue(unitName, weaponName, mod.name)?.x
    if (rank != null && (bestRank == null || rank < bestRank))
      bestRank = rank
  }
  return bestRank
}

function isBestShell(unitName, weaponName, modName) {
  let rank = getShellRole(unitName, weaponName, modName)
  return rank != null && rank == getBestShellRank(unitName, weaponName)
}

function isPlainHeBullet(bulletType) {
  if (!bulletType.startswith("he_frag"))
    return false
  foreach (tag in heExcludeTags)
    if (bulletType.indexof(tag) != null)
      return false
  return true
}

let isFuseHeBullet = @(bulletType) bulletType.startswith("he_frag")
  && fuseHeTags.findindex(@(tag) bulletType.indexof(tag) != null) != null

let isAntiAirShellBullet = @(bulletType) isFuseHeBullet(bulletType) || bulletType.startswith("he_tf")
  || bulletType.startswith("heat_mp_vt") || bulletType.startswith("ahead")

let isSmokeBullet = @(bulletType) bulletType.startswith("smoke")

let isLauncherBullet = @(bulletType) launcherBulletPrefixes.findindex(@(prefix) bulletType.startswith(prefix)) != null

function getAdviceProfile(unit, isBulletBelt, reloadTime, noLimitReloadMax) {
  let tags = unit?.tags
  if (tags != null && isInArray("type_spaa", tags))
    return "aa"
  if (isBulletBelt || (reloadTime > 0 && reloadTime <= noLimitReloadMax))
    return "belt"
  if (tags != null && isInArray("type_light_tank", tags))
    return "fire"
  return "full"
}

function getFireTimeCurve(blk) {
  let curveBlk = blk?.fireTimeCurve
  if (curveBlk == null)
    return defaultFireTimeCurve
  let res = []
  foreach (node in curveBlk.getAllByName("node"))
    res.append([node.x, node.y])
  if (res.len() == 0)
    return defaultFireTimeCurve
  res.sort(@(a, b) a[0] <=> b[0])
  return res
}

function getRecommendParams() {
  let blk = get_game_params_blk()?.ammoRecommend
  return {
    fireTimeCurve = getFireTimeCurve(blk)
    minCount = blk?.minCount ?? DEFAULT_MIN_COUNT
    rackShareMax = blk?.rackShareMax ?? DEFAULT_RACK_SHARE_MAX
    rackLimitMin = blk?.rackLimitMin ?? DEFAULT_RACK_LIMIT_MIN
    heCount = blk?.heCount ?? DEFAULT_HE_COUNT
    smokeCount = blk?.smokeCount ?? DEFAULT_SMOKE_COUNT
    noLimitReloadMax = blk?.noLimitReloadMax ?? DEFAULT_NO_LIMIT_RELOAD_MAX
    overloadMul = blk?.overloadMul ?? DEFAULT_OVERLOAD_MUL
    fireFloorShare = blk?.fireFloorShare ?? DEFAULT_FIRE_FLOOR_SHARE
    reserveShareMax = blk?.reserveShareMax ?? DEFAULT_RESERVE_SHARE_MAX
  }
}

function interpolateCurve(curve, x) {
  let last = curve.len() - 1
  if (last == 0 || x <= curve[0][0])
    return curve[0][1]
  local i = 0
  while (i < last - 1 && x > curve[i + 1][0])
    i++
  let from = curve[i]
  let to = curve[i + 1]
  if (x >= to[0])
    return to[1]
  return from[1] + (to[1] - from[1]) * (x - from[0]) / (to[0] - from[0])
}

function getRecommendedCount(unit, gun) {
  let { fireTimeCurve, minCount, rackShareMax, rackLimitMin, heCount, smokeCount, noLimitReloadMax,
    fireFloorShare, reserveShareMax } = getRecommendParams()
  let { weapName, capacity = 0, isBulletBelt = false, step = 1 } = gun
  let reloadTime = getGunReload(unit.name, weapName)
  let profile = getAdviceProfile(unit, isBulletBelt, reloadTime, noLimitReloadMax)
  let res = { recommended = 0, heCount = 0, smokeCount = 0, reserveMax = 0 }
  if (profile == "belt" || profile == "aa" || capacity <= 0 || reloadTime <= 0)
    return res

  let fireTime = interpolateCurve(fireTimeCurve, reloadTime)
  let fireCount = ceilCount(fireTime / reloadTime)
  let stowage = getStowageSummary(unit.name, weapName)
  let hasEasy = stowage != null && stowage.easy > 0 && stowage.easy < stowage.total
  let hasProtected = stowage != null && stowage.protect > 0 && stowage.protect < stowage.total

  local recommended = fireCount
  if (hasEasy && profile != "fire")
    recommended = max(min(fireCount, stowage.easy), minCount, ceilCount(fireFloorShare * fireCount))
  if (hasProtected)
    recommended = min(recommended, stowage.protect)
  let rackLimit = max(rackLimitMin, ceilCount(rackShareMax * capacity))
  recommended = min(recommended, rackLimit)
  let autoloader = stowage?.autoloader ?? 0
  let carousel = autoloader > 0 && autoloader < (stowage?.total ?? 0) ? autoloader : 0
  if (carousel > 0)
    recommended = max(recommended, min(carousel, capacity))
  res.recommended = min(ceilCount(recommended.tofloat() / step) * step, capacity)
  res.heCount = heCount
  res.smokeCount = smokeCount
  res.reserveMax = (reserveShareMax * res.recommended + CEIL_EPSILON).tointeger()
  return res
}

function getLoadMarks(unit, gun) {
  let { recommended } = getRecommendedCount(unit, gun)
  if (recommended <= 0)
    return null
  let { overloadMul, noLimitReloadMax } = getRecommendParams()
  let { weapName, capacity = 0, isBulletBelt = false } = gun
  let reloadTime = getGunReload(unit.name, weapName)
  let profile = getAdviceProfile(unit, isBulletBelt, reloadTime, noLimitReloadMax)
  let stowage = getStowageSummary(unit.name, weapName)
  let total = stowage?.total ?? 0
  let protect = stowage?.protect ?? 0
  let fast = stowage?.fast ?? 0
  let countLimit = profile == "fire" ? 0
    : max(ceilCount(overloadMul * recommended), stowage?.autoloader ?? 0)
  let res = { slow = 0, red = 0, amber = recommended, isRedByProtect = false, recommended,
    autoloader = stowage?.autoloader ?? 0 }
  if (fast > 0 && fast < capacity)
    res.slow = fast
  if (protect > 0 && protect < total) {
    res.red = max(protect, recommended)
    res.isRedByProtect = true
  }
  else if (protect == 0)
    res.red = countLimit
  if (res.red >= capacity)
    res.red = 0
  if (res.amber >= capacity)
    res.amber = 0
  return res
}

return {
  getShellRole
  isSpecialShell
  isBestShell
  isPlainHeBullet
  isFuseHeBullet
  isAntiAirShellBullet
  isSmokeBullet
  isLauncherBullet
  getRecommendedCount
  getLoadMarks
}
