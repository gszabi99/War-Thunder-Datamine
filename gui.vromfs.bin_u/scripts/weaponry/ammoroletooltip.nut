from "%scripts/dagui_library.nut" import *
from "%sqstd/string.nut" import utf8Capitalize
from "%scripts/weaponry/bulletsInfo.nut" import getBulletsSetData, getModificationName
from "%scripts/weaponry/weaponryInfo.nut" import getWeaponNameByBlkPath
from "%scripts/weaponry/ammoRole.nut" import getShellRole, isSpecialShell, isBestShell, isFuseHeBullet
from "%scripts/weaponry/ammoUnseen.nut" import markShellSeen
from "%scripts/unit/unitStatus.nut" import isUnitUsable

let UnitBulletsManager = require("%scripts/weaponry/unitBulletsManager.nut")

let startsWithAny = @(str, prefixes) prefixes.findindex(@(prefix) str.startswith(prefix)) != null

const ROLE_LINE_MAX_CHARS = 64
const STAR_CHARS = 2

function splitDetail(detail, firstLineChars) {
  let head = []
  local headChars = 0
  let words = detail.split(" ")
  foreach (idx, word in words) {
    let wordChars = utf8(word).charCount() + (head.len() > 0 ? 1 : 0)
    if (headChars + wordChars > firstLineChars)
      return [" ".join(head), " ".join(words.slice(idx))]
    head.append(word)
    headChars += wordChars
  }
  return [detail, ""]
}

function getRoleView(badge, detail, isRecommended, isSpecial) {
  let firstLineChars = ROLE_LINE_MAX_CHARS - utf8(badge).charCount() - (isRecommended ? STAR_CHARS : 0)
  let [detailHead, detailTail] = splitDetail(detail, firstLineChars)
  return {
    ammoRoleBadge = badge
    ammoRoleDetail = detailHead
    ammoRoleDetailBelow = detailTail
    ammoRoleType = isRecommended ? "recommended" : isSpecial ? "special" : "plain"
    ammoRoleIsRecommended = isRecommended
  }
}

function getSpecialDetailKey(bulletType) {
  if (bulletType.startswith("heat"))
    return "specialHeat"
  if (bulletType.startswith("hesh"))
    return "specialHesh"
  if (startsWithAny(bulletType, ["sap", "ac_shell", "common", "special_common"]))
    return "specialSap"
  return "specialPen"
}

function getBestOwnedShellName(unit, weaponName, manager, gunInfo) {
  local bestName = null
  local bestRank = 0
  foreach (name in manager.getGunBoughtShells(gunInfo)) {
    let rank = getShellRole(unit.name, weaponName, name)
    if (rank != null && (bestName == null || rank < bestRank)) {
      bestRank = rank
      bestName = name
    }
  }
  return bestName
}

function getAntiTankView(unit, weaponName, modName, bulletType, bestName) {
  let isGuided = bulletType.startswith("atgm")
  let isUnitOwned = isUnitUsable(unit)
  let isRecommended = isUnitOwned && isBestShell(unit.name, weaponName, modName)
  let isSpecial = !isRecommended && isSpecialShell(unit.name, weaponName, modName)
  let badgeKey = isRecommended ? "recommended" : isSpecial ? "special" : isGuided ? "guided" : "antiTank"
  let detail = isRecommended ? loc("weaponry/ammoRole/detail/best")
    : isGuided ? loc("weaponry/ammoRole/detail/guided")
    : bulletType.startswith("rocket") ? loc("weaponry/ammoRole/detail/unguidedRocket")
    : isSpecial ? loc($"weaponry/ammoRole/detail/{getSpecialDetailKey(bulletType)}")
    : isUnitOwned && bestName != null && bestName != modName
        && (getShellRole(unit.name, weaponName, modName) ?? 0) > (getShellRole(unit.name, weaponName, bestName) ?? 0)
      ? loc("weaponry/ammoRole/state/inferior", { name = getModificationName(unit, bestName) })
    : ""
  return getRoleView(utf8Capitalize(loc($"weaponry/ammoRole/badge/{badgeKey}")), detail, isRecommended, isSpecial)
}

function getOtherRoleView(bulletType) {
  let role = bulletType.startswith("smoke") ? "smoke"
    : bulletType.startswith("heat_mp_vt") ? "multipurposeVt"
    : bulletType.startswith("he_or") ? "obstacle"
    : startsWithAny(bulletType, ["practice", "tp_", "tphv"]) ? "practice"
    : startsWithAny(bulletType, ["aam", "sam"]) ? "antiAirMissile"
    : isFuseHeBullet(bulletType) || startsWithAny(bulletType, ["ahead", "atgm_vt", "he_tf"]) ? "antiAirFuse"
    : startsWithAny(bulletType, ["he_", "rocket", "shrapnel"]) ? "antiInfantry"
    : null
  if (role == null)
    return null
  let isSpecial = ["smoke", "multipurposeVt", "obstacle"].contains(role)
  let badgeKey = role == "antiAirMissile" || role == "antiAirFuse" ? "antiAir"
    : isSpecial ? "special"
    : role
  return getRoleView(utf8Capitalize(loc($"weaponry/ammoRole/badge/{badgeKey}")),
    loc($"weaponry/ammoRole/detail/{role}"), false, isSpecial)
}

function getAmmoRoleTooltipView(unit, item) {
  if (!unit?.isTank())
    return null
  let bulletsSet = getBulletsSetData(unit, item.name)
  let bulletType = bulletsSet?.bullets[0] ?? ""
  let weaponBlkName = bulletsSet?.weaponBlkName ?? ""
  if (bulletType == "" || weaponBlkName == "" || (bulletsSet?.isBulletBelt ?? false))
    return null
  let weaponName = getWeaponNameByBlkPath(weaponBlkName)
  let manager = UnitBulletsManager(unit, { isReadOnly = true })
  let groups = manager.getBulletsGroups()
  let gunInfo = groups.findvalue(@(g) g.bullets.values.contains(item.name))?.gunInfo
  let view = getShellRole(unit.name, weaponName, item.name) == null ? getOtherRoleView(bulletType)
    : getAntiTankView(unit, weaponName, item.name, bulletType,
        gunInfo != null ? getBestOwnedShellName(unit, weaponName, manager, gunInfo) : null)
  let group = groups.findvalue(@(g) g.active && g.selectedName == item.name)
  let unseenMark = group != null ? manager.getUnseenShellMark(group) : null
  if (unseenMark != null)
    markShellSeen(unit.name, item.name, unseenMark.betterName)
  if (view == null)
    return null

  if (unseenMark != null) {
    let { betterName } = unseenMark
    view.ammoUnseenText <- betterName == null ? loc("weaponry/ammoRole/unseen/autoPlaced")
      : loc("weaponry/ammoRole/unseen/betterUnlocked", { name = getModificationName(unit, betterName) })
  }
  return view
}

return {
  getAmmoRoleTooltipView
}
