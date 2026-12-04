import "%sqStdLibs/helpers/subscriptions.nut" as subscriptions
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/crossModuleEvents.nut" import GAME_LOCALIZATION_CHANGED
from "%scripts/langUtils/language.nut" import getLanguageName
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unlocks/unlocksModule.nut" import canDoUnlock, isUnlockOpened
from "%appGlobals/login/loginState.nut" import hasFullLoginState, isProfileReceived
from "%sqstd/platform.nut" import platformId
from "%sqstd/datablock.nut" import convertBlk
from "%scripts/dagui_library.nut" import *
















































let { GUI } = require("%scripts/utils/configs.nut")

let createBgData = @() {
  list = {}
  reserveBg = ""
}

let bgDataBeforeLogin = createBgData()
let bgDataAfterLogin = createBgData()

local inited = false
local bgUnlocks = null

const RESERVE_BG_KEY = "reserveBg"
const DEFAULT_VALUE_KEY = "default_chance"
const BLOCK_BEFORE_LOGIN_KEY = "beforeLogin"
local LOADING_BG_PATH = "loading_bg"

function applyBlkToBgData(bgData, blk) {
  let list = bgData.list
  let defValue = blk?[DEFAULT_VALUE_KEY]
  if (defValue != null)
    foreach (key, _value in list)
      list[key] = defValue

  let reserveBg = blk?[RESERVE_BG_KEY]
  if (u.isString(reserveBg))
    bgData.reserveBg = reserveBg

  for (local i = 0; i < blk.paramCount(); i++) {
    let value = blk.getParamValue(i)
    if (is_numeric(value))
      list[blk.getParamName(i)] <- value
  }

  
  if (DEFAULT_VALUE_KEY in list)
    list.$rawdelete(DEFAULT_VALUE_KEY)
}

function applyBlkToAllBgData(blk) {
  applyBlkToBgData(bgDataAfterLogin, blk)
  applyBlkToBgData(bgDataBeforeLogin, blk)
  let beforeLoginBlk = blk?[BLOCK_BEFORE_LOGIN_KEY]
  if (u.isDataBlock(beforeLoginBlk))
    applyBlkToBgData(bgDataBeforeLogin, beforeLoginBlk)
}

function applyBlkByLang(langBlk, curLang) {
  let langsInclude = langBlk?.langsInclude
  let langsExclude = langBlk?.langsExclude
  if (u.isDataBlock(langsInclude)
      && !isInArray(curLang, langsInclude.getAllByName("lang")))
    return
  if (u.isDataBlock(langsExclude)
      && isInArray(curLang, langsExclude.getAllByName("lang")))
    return

  let platformInclude = langBlk?.platformInclude
  let platformExclude = langBlk?.platformExclude
  if (u.isDataBlock(platformInclude)
      && !isInArray(platformId, platformInclude.getAllByName("platform")))
    return
  if (u.isDataBlock(platformExclude)
      && isInArray(platformId, platformExclude.getAllByName("platform")))
    return

  assert(!!(langsExclude || langsInclude || platformInclude || platformExclude),
    "AnimBG: Found block without language or platform permissions. it always override defaults.")

  applyBlkToAllBgData(langBlk)
}

function validateBgData(bgData) {
  let list = bgData.list
  let keys = u.keys(list)
  foreach (key in keys) {
    let validValue = to_float_safe(list[key], 0)
    if (validValue > 0.0001)
      list[key] = validValue
    else
      list.$rawdelete(key)
  }
}

function initOnce() {
  if (inited)
    return
  inited = true

  bgDataAfterLogin.list.clear()
  bgDataBeforeLogin.list.clear()

  let blk = GUI.get()
  let bgBlk = blk?[LOADING_BG_PATH]
  if (!bgBlk)
    return

  applyBlkToAllBgData(bgBlk)

  let curLang = getLanguageName()
  foreach (langBlk in bgBlk.getAllByName("language"))
    if (u.isDataBlock(langBlk))
      applyBlkByLang(langBlk, curLang)

  let presetBlk = bgBlk?["default"]
  if (u.isDataBlock(presetBlk))
    applyBlkToAllBgData(presetBlk)

  validateBgData(bgDataAfterLogin)
  validateBgData(bgDataBeforeLogin)

  if (!bgUnlocks)
    bgUnlocks = u.isDataBlock(bgBlk?.unlocks) ? convertBlk(bgBlk.unlocks) : {}
}

function removeLoadingBgFromLists(name) {
  foreach (data in [bgDataAfterLogin, bgDataBeforeLogin]) {
    data.list?.$rawdelete(name)
    if (data.reserveBg == name)
      data.reserveBg = ""
  }
}

let isBgUnlockable = @(id) id in bgUnlocks
let isBgUnlocked = @(id) (id not in bgUnlocks) || isUnlockOpened(bgUnlocks[id])
let isBgUnlockableByUser = @(id) isBgUnlockable(id) && canDoUnlock(getUnlockById(bgUnlocks[id]))

function filterLoadingBgData(bgData) {
  bgData = clone bgData
  bgData.list = bgData.list.filter(isProfileReceived.get()
    ? @(_v, id) isBgUnlocked(id)
    : @(_v, id) !isBgUnlockable(id))
  return bgData
}

function getFilterBgList() {
  initOnce()
  let curBgData = hasFullLoginState.get() ? bgDataAfterLogin : bgDataBeforeLogin
  return isProfileReceived.get()
    ? curBgData.list.keys().filter(@(id) isBgUnlocked(id) || isBgUnlockableByUser(id))
    : curBgData.list.keys().filter(@(id) !isBgUnlockable(id))
}

function getCurLoadingBgData() {
  initOnce()
  return filterLoadingBgData(hasFullLoginState.get() ? bgDataAfterLogin : bgDataBeforeLogin)
}

function getLoadingBgIdByUnlockId(unlockId) {
  initOnce()
  return bgUnlocks.findindex(@(v) unlockId == v)
}

function getUnlockIdByLoadingBg(bgId) {
  initOnce()
  return bgUnlocks?[bgId]
}

let isLoadingBgUnlock = @(unlockId) getLoadingBgIdByUnlockId(unlockId) != null
let getLoadingBgName = @(id) loc($"loading_bg/{id}")
let getLoadingBgTooltip = @(id) loc($"loading_bg/{id}/desc", "")

let reset = @() inited = false
let setLoadingBgPath = @(path) LOADING_BG_PATH = path

subscriptions.addListenersWithoutEnv({
  [GAME_LOCALIZATION_CHANGED] = @(_p) reset()
})

return freeze({
  getCurLoadingBgData
  getLoadingBgIdByUnlockId
  getLoadingBgName
  getLoadingBgTooltip
  setLoadingBgPath
  removeLoadingBgFromLists
  isLoadingBgUnlock
  createBgData
  getFilterBgList
  isBgUnlocked
  getUnlockIdByLoadingBg
})