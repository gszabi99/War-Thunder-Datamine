import "%scripts/time.nut" as time
import "%sqStdLibs/helpers/u.nut" as u
import "%sqStdLibs/helpers/enums.nut" as enums
import "DataBlock" as DataBlock
from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE
from "%scripts/user/remapNick.nut" import getPlayerName
from "%appGlobals/clientState/localProfile.nut" import loadLocalAccountSettings, saveLocalAccountSettings
from "%scripts/statistics/mpStatisticsUtil.nut" import getLocalTeamForMpStats
from "%scripts/controls/controlsState.nut" import getCurControlsPreset, getPreviewControlsPreset
from "%scripts/statistics/mplayersList.nut" import buildMplayerName
from "controls" import isXInputDevice
from "dagor.time" import get_time_msec
from "chard" import get_charserver_time_sec
from "string" import format
from "%sqstd/datablock.nut" import blk2SquirrelObjNoArrays
from "vr" import is_stereo_mode
from "hudState" import getHudUnitType
from "%sqstd/string.nut" import startsWith
from "dagor.localize" import doesLocTextExist
from "mission" import get_mplayer_by_id, get_mplayer_by_userid
from "guiMission" import get_mission_difficulty, get_current_mission_desc, OBJECTIVE_TYPE_PRIMARY, OBJECTIVE_TYPE_SECONDARY
from "console" import register_command
from "%sqstd/underscore.nut" import isEqual
from "%scripts/dagui_natives.nut" import is_hint_enabled, get_hint_seen_count
from "%scripts/dagui_library.nut" import *
from "%scripts/hud/hudConsts.nut" import HINT_INTERVAL
from "%scripts/viewUtils/hints.nut" import g_hints, g_hint_tag
from "%scripts/utils_sa.nut" import get_team_color, get_mplayer_color
from "%scripts/controls/activeInputDevice.nut" import isGamepadInputActive

let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")
let { g_hud_action_bar_type } = require("%scripts/hud/hudActionBarType.nut")
let { g_difficulty } = require("%scripts/difficulty.nut")
let { g_hud_hint_types } = require("%scripts/hud/hudHintTypes.nut")
let { objectiveStatus } = require("%scripts/misObjectives/objectiveStatus.nut")

const DEFAULT_MISSION_HINT_PRIORITY = 100
const CATASTROPHIC_HINT_PRIORITY = 0
const HINT_UID_LIMIT = 16384
const DEFAULT_HINT_TOP_IMAGE_SIZE = "0.06@shHud"

local cachedHintsSeenData = null

enum MISSION_HINT_TYPE {
  STANDARD   = "standard"
  TUTORIAL   = "tutorialHint"
  BOTTOM     = "bottom"
}

local g_hud_hints

g_hud_hints = {
  types = []
  cache = {
    byName = {}
    byUid = {}
    byShowEvent = {}
  }
}

let getHinToptImagesView = @(imagesCfg) imagesCfg?.map(@(cfg) {
  image = cfg.src
  caption = cfg?.caption != null ? loc(cfg.caption) : null
  size = to_pixels(cfg?.size ?? DEFAULT_HINT_TOP_IMAGE_SIZE)
})

g_hud_hints._getHintMarkupParams <- function _getHintMarkupParams(eventData) {
  return {
    style = this.getHintStyle()
    time = this.getTimerTotalTimeSec(eventData)
    animation = this.shouldBlink ? "wink" : this.shouldFadeOut ? "show" : null
    showKeyBoardShortcutsForMouseAim = eventData?.showKeyBoardShortcutsForMouseAim ?? false
    isVerticalAlignText = this.isVerticalAlignText
    topImages = getHinToptImagesView(this.hintTopImages)
    hasBackdrop = this.hintType == g_hud_hint_types.NAVAL_TOP
  }
}

let getRawShortcutsArray = function(shortcuts) {
  if (!shortcuts)
    return []
  local rawShortcutsArray = u.isArray(shortcuts) ? clone shortcuts : [shortcuts]
  let shouldPickOne = g_hud_hints.shouldPickFirstValid(rawShortcutsArray)
  if (shouldPickOne) {
    let rawShortcut = g_hud_hints.pickFirstValidShortcut(rawShortcutsArray)
    rawShortcutsArray = rawShortcut != null ? [rawShortcut] : []
  }
  else
    rawShortcutsArray = g_hud_hints.removeUnmappedShortcuts(rawShortcutsArray)
  return rawShortcutsArray
}

function getUniqueShortcuts(shortcuts) {
  let preset = getCurControlsPreset()
  let uniqHotkeys = [preset.getHotkey(shortcuts[0])]
  let uniqShortcuts = [shortcuts[0]]

  for (local i = 1; i < shortcuts.len(); ++i) {
    let shName = shortcuts[i]
    let hotkey = preset.getHotkey(shName)

    foreach (hk in uniqHotkeys)
      if (!isEqual(hotkey, hk))
        uniqShortcuts.append(shName)
  }

  return uniqShortcuts
}

function getAxisShortCutLoc(shcId) {
  let shortcutId = $"{shcId}_rangeMax"
  local shortcutType = g_shortcut_type.getShortcutTypeByShortcutId(shortcutId)
  let hasShortcut = shortcutType.getFirstInput(shortcutId, getPreviewControlsPreset())?.getMarkup() != null
  if (hasShortcut)
    return "".concat("{{", shcId, "_rangeMin}} - {{", shcId,"_rangeMax}}")

  shortcutType = g_shortcut_type.getShortcutTypeByShortcutId(shcId)
  let isAxisAssigned = shortcutType.isAssigned(shcId)
  if (isAxisAssigned)
    return "".concat("{{", shcId, "}}")
  return "".concat("\"", loc($"controls/{shcId}"), "\"")
}

function getSubmarineDepthShortcutsText() {
  let diveText = loc("hints/sm_how_to_change_depth_dive")
  let surfaceText = loc("hints/sm_how_to_change_depth_surface")
  let diveSurfaceText = loc("ui/slash").concat(diveText, surfaceText)
  if (g_shortcut_type.AXIS.isAssignedToDeviceAxis("submarine_depth"))
    return " ".concat(diveSurfaceText, "{{submarine_depth}}")

  let isDiveAssigned = g_shortcut_type.COMMON_SHORTCUT.isAssigned("submarine_depth_rangeMin")
  let isSurfaceAssigned = g_shortcut_type.COMMON_SHORTCUT.isAssigned("submarine_depth_rangeMax")
  let notAssignedText = loc("hotkeys/shortcut_not_assigned")
  if (isDiveAssigned || isSurfaceAssigned)
    return "\n".join([
      " ".concat(diveText, isDiveAssigned ? "{{submarine_depth_rangeMin}}" : notAssignedText)
      " ".concat(surfaceText, isSurfaceAssigned ? "{{submarine_depth_rangeMax}}" : notAssignedText)
    ])

  return " ".concat(diveSurfaceText, notAssignedText)
}

let getShipFireLocParams = @(_hintData) {
  shortcut = isXInputDevice() ? "{{ID_SHIP_WEAPON_ALL}}"
    : g_hint_tag.IMAGE.makeFullTag({ image = "#ui/gameuiskin#mouse_left" })
}

g_hud_hints._buildText <- function _buildText(data) {
  local shortcuts = this.getShortcuts(data)

  if (shortcuts == null) {
    local res = this.getText(data, this.getLocParams(data))
    if (this.image)
      res = "".concat(g_hint_tag.IMAGE.makeFullTag({ image = this.image }), res)
    return res
  }

  if (!u.isArray(shortcuts))
    shortcuts = [shortcuts]
  else if (shortcuts.len() > 1)
    shortcuts = getUniqueShortcuts(shortcuts)

  let rawShortcutsArray = getRawShortcutsArray(shortcuts)
  let assigned = rawShortcutsArray.len() > 0
  if (!assigned) {
    let noKeyLocId = this.getNoKeyLocId()
    if (noKeyLocId != "")
      return loc(noKeyLocId, this.getLocParams(data))
  }

  let expandedShortcutArray = g_shortcut_type.expandShortcuts(rawShortcutsArray)
  local shortcutTag = g_hud_hints._wrapShortsCutIdWithTags(expandedShortcutArray)

  let shortcut = shortcuts[0]
  let shortcutType = g_shortcut_type.getShortcutTypeByShortcutId(shortcut)
  if (shortcut != "" && shortcutTag == "" && shortcutType != null
    && !shortcutType.isAssigned(shortcut)
  ) {
    let shortcut_for_loc = shortcutType.typeName == "HALF_AXIS"
      ? shortcutType.transformHalfAxisToShortcuts(shortcut)
      : shortcut
    shortcutTag = loc("ui/quotes", { text = "".concat(
      loc($"hotkeys/{shortcut_for_loc}"),
      loc("ui/parentheses/space", { text = loc("hotkeys/shortcut_not_assigned") })) })
  }

  let locParams = this.getLocParams(data).__update({ shortcut = shortcutTag })
  local result = this.getText(data, locParams)

  
  
  if (shortcutTag != "" && result.indexof(shortcutTag) == null)
    result = $"{shortcutTag} {result}"

  return result
}




g_hud_hints.shouldPickFirstValid <- function shouldPickFirstValid(shortcutArray) {
  foreach (shortcutId in shortcutArray)
    if (startsWith(shortcutId, "@"))
      return true
  return false
}

g_hud_hints.pickFirstValidShortcut <- function pickFirstValidShortcut(shortcutArray) {
  foreach (shortcutId in shortcutArray) {
    local localShortcutId = shortcutId 
    if (startsWith(localShortcutId, "@"))
      localShortcutId = localShortcutId.slice(1)
    let shortcutType = g_shortcut_type.getShortcutTypeByShortcutId(localShortcutId)
    if (shortcutType.isAssigned(localShortcutId))
      return localShortcutId
  }

  return null
}

g_hud_hints.removeUnmappedShortcuts <- function removeUnmappedShortcuts(shortcutArray) {
  for (local i = shortcutArray.len() - 1; i >= 0; --i) {
    let shortcutType = g_shortcut_type.getShortcutTypeByShortcutId(shortcutArray[i])
    if (!shortcutType.isAssigned(shortcutArray[i]))
      shortcutArray.remove(i)
  }

  return shortcutArray
}

g_hud_hints._getLocId <- function _getLocId(_data) {
  return this.locId
}

g_hud_hints._getNoKeyLocId <- function _getNoKeyLocId() {
  return this.noKeyLocId
}

g_hud_hints._getLifeTime <- function _getLifeTime(data) {
  return this.lifeTime || (data?.lifeTime ?? 0)
}

g_hud_hints._getShortcuts <- function _getShortcuts(_data) {
  return this.shortcuts
}

g_hud_hints._wrapShortsCutIdWithTags <- function _wrapShortsCutIdWithTags(shortNamesArray) {
  local result = ""
  let separator = loc("hints/shortcut_separator")
  foreach (shortcutName in shortNamesArray) {
    if (result.len())
      result = "".concat(result, separator)

    result = "".concat(result, g_hints.hintTags[0], shortcutName, g_hints.hintTags[1])
  }
  return result
}

g_hud_hints._getHintNestId <- function _getHintNestId() {
  return this.hintType.nestId
}

g_hud_hints._getHintStyle <- function _getHintStyle() {
  return this.hintType.hintStyle
}


let isStandardMissionHint = @(hintTypeName)
  hintTypeName != MISSION_HINT_TYPE.TUTORIAL && hintTypeName != MISSION_HINT_TYPE.BOTTOM

let genMissionHint = @(hintType, checkHintTypeNameFunc) {
  hintType = hintType
  showEvent = "hint:missionHint:set"
  hideEvent = "hint:missionHint:remove"
  selfRemove = true
  isVerticalAlignText = true
  _missionTimerTotalMsec = 0
  _missionTimerStartMsec = 0

  updateCbs = {
    ["mission:timer:start"] = function(_hintData, eventData) {
      let totalSec = eventData?.totalTime
      if (!totalSec)
        return false

      this._missionTimerTotalMsec = 1000 * totalSec
      this._missionTimerStartMsec = get_time_msec()
      return true
    },
    ["mission:timer:stop"] = function(_hintData, _eventData) {
      this._missionTimerTotalMsec = 0
      return true
    }
  }

  isCurrent = function(eventData, isHideEvent) {
    if (isHideEvent && !("hintType" in eventData))
      return true
    return checkHintTypeNameFunc((eventData?.hintType ?? MISSION_HINT_TYPE.STANDARD))
  }

  getLocId = function (hintData) {
    return (hintData?.locId ?? "")
  }

  getShortcuts = function (hintData) {
    return hintData?.shortcuts
  }

  function getLocParams(hintData) {
    let varValue = hintData?.variable_value
    if (varValue == null)
      return {}
    if (hintData?.variable_style == "playerId")
      return { var = buildMplayerName(get_mplayer_by_id(varValue)) }
    return { var = varValue }
  }

  buildText = function (hintData) {
    let res = g_hud_hints._buildText.call(this, hintData)
    if (!this.getShortcuts(hintData))
      return res
    return "".concat(g_hint_tag.TIMER.makeFullTag(), " ", res)
  }

  getHintMarkupParams = function(eventData) {
    let res = g_hud_hints._getHintMarkupParams.call(this, eventData)
    res.hasLeftTimer <- true
    res.isVerticalAlignText = this.isVerticalAlignText && this.getTimerTotalTimeSec(eventData) != 0

    res.animation <- (eventData?.shouldBlink ?? false) ? "wink"
      : (eventData?.shouldFadeout ?? false) ? "show"
      : null
    return res
  }

  getTimerTotalTimeSec = function(_eventData) {
    if (this._missionTimerTotalMsec <= 0
        || (get_time_msec() > this._missionTimerTotalMsec + this._missionTimerStartMsec))
      return 0
    return time.millisecondsToSeconds(this._missionTimerTotalMsec)
  }
  getTimerCurrentTimeSec = function(_eventData, _hintAddTime) {
    return time.millisecondsToSeconds(get_time_msec() - this._missionTimerStartMsec)
  }

  getLifeTime = @(eventData) (eventData?.time ?? 0)

  isInstantHide = @(eventData) !(eventData?.shouldFadeout ?? true)
  hasHideAnim = true
  isHideOnWatchedHeroChanged = false
  isHideOnMissionEnd = false
  isShowedInVR = true
}

function saveHintSeenData(hintData, uid){
  saveLocalAccountSettings($"hintsSeenData/{uid}", hintData)
  if (cachedHintsSeenData)
    cachedHintsSeenData[uid] <- hintData
}


function getHintSeenData(uid) {
  if (uid < 0)
    return null
  if (cachedHintsSeenData == null) {
    let hintsSeenDataBlock = loadLocalAccountSettings("hintsSeenData")
    if (hintsSeenDataBlock == null) {
      cachedHintsSeenData = {}
    } else {
      cachedHintsSeenData = blk2SquirrelObjNoArrays(hintsSeenDataBlock)
    }
  }

  let hintIdString = uid.tostring()
  local hintSeenData = cachedHintsSeenData?[hintIdString]

  if (hintSeenData == null) {
    
    let hint = g_hud_hints.getByUid(uid)
    let showedCount = hint ? get_hint_seen_count(hint.maskId) : 0
    hintSeenData = {
      seenTime = get_charserver_time_sec()
      seenCount = showedCount
    }
    cachedHintsSeenData[hintIdString] <- hintSeenData
    if (showedCount > 0)
      saveHintSeenData(hintSeenData, hintIdString)
  }

  return hintSeenData
}


function getHintSeenTime(uid) {
  return getHintSeenData(uid)?.seenTime ?? 0
}


function getHintSeenCount(uid){
  return getHintSeenData(uid)?.seenCount ?? 0
}


function resetHintShowCount(uid) {
  let hintSeenData = getHintSeenData(uid)
  if (hintSeenData == null)
    return
  hintSeenData.seenCount = 0
  saveHintSeenData(hintSeenData, uid)
}


function increaseHintShowCount(uid) {
  let hintSeenData = getHintSeenData(uid)
  if (hintSeenData == null)
    return
  hintSeenData.seenCount = hintSeenData.seenCount + 1
  hintSeenData.seenTime = get_charserver_time_sec()
  saveHintSeenData(hintSeenData, uid.tostring())
}


function logHintSeenState(hintData) {
  if (!hintData) {
    log("hint not found")
    return
  }
  let seenData = getHintSeenData(hintData.uid)
  if (!seenData) {
    log($"seenData for hint {hintData.name} is not found")
    return
  }
  log( $"Hint: {hintData.name}, uid = {hintData.uid}, totalCount = {hintData.totalCount}, showedCount = {seenData.seenCount}, seenTime = {seenData.seenTime}")
}


function logHintInformashionById(uid) {
  logHintSeenState(g_hud_hints.getByUid(uid))
}


function logHintInformashionByName(name) {
  logHintSeenState(g_hud_hints.getByName(name))
}


function getHintByShowEvent(showEvent) {
  return enums.getCachedType("showEvent", showEvent, g_hud_hints.cache.byShowEvent, g_hud_hints, null)
}


g_hud_hints.template <- {
  name = "" 
  typeName = "" 
  locId = ""
  noKeyLocId = ""
  image = null 
  hintTopImages = null
  hintType = g_hud_hint_types.COMMON
  uid = -1
  priority = 0
  getHintNestId = g_hud_hints._getHintNestId
  getHintStyle = g_hud_hints._getHintStyle

  getLocId = g_hud_hints._getLocId
  getNoKeyLocId = g_hud_hints._getNoKeyLocId

  getLocParams = @(_hintData) {}
  
  function getText(data, locParams) {
    return loc(this.getLocId(data), locParams)
  }

  getPriority = function(eventData) { return (eventData?.priority ?? this.priority) }
  isCurrent = @(_eventData, _isHideEvent) true

  
  
  
  
  
  
  
  shortcuts = null
  getShortcuts          = g_hud_hints._getShortcuts
  buildText             = g_hud_hints._buildText
  getHintMarkupParams   = g_hud_hints._getHintMarkupParams
  getLifeTime           = g_hud_hints._getLifeTime
  isEnabledByDifficulty = @() !this.isAllowedByDiff || (this.isAllowedByDiff?[get_mission_difficulty()] ?? true)

  selfRemove = false 
  lifeTime = 0.0
  secondsOfForgetting = 0 
  getTimerTotalTimeSec    = function(eventData) { return this.getLifeTime(eventData) }
  getTimerCurrentTimeSec  = function(_eventData, hintAddTime) {
    return time.millisecondsToSeconds(get_time_msec() - hintAddTime)
  }

  isInstantHide = @(_eventData) true
  hasHideAnim = false
  isHideOnDeath = @(eventData) eventData?.isHideOnDeath ?? true
  isHideOnWatchedHeroChanged = true
  isHideOnMissionEnd = false

  showEvent = ""
  hideEvent = null
  toggleHint = null
  updateCbs = null 

  countIntervals = null 
  delayTime = 0.0
  isAllowedByDiff  = null
  totalCount = -1
  totalCountByCondition = -1
  missionCount = -1
  mask = 0
  maskId = -1
  disabledByUnitTags = null

  isShowedInVR = false
  needKeyboard = false

  shouldBlink = false
  shouldFadeOut = false
  isSingleInNest = false
  isVerticalAlignText = false
  isEnabled = @() (this.isShowedInVR || !is_stereo_mode())
    && (!this.needKeyboard || !isGamepadInputActive.get())
    && is_hint_enabled(this.mask)
    && this.isEnabledByDifficulty()

  getTimeInterval = function() {
    if (!this.countIntervals)
      return HINT_INTERVAL.ALWAYS_VISIBLE

    local interval = HINT_INTERVAL.HIDDEN
    let count = getHintSeenCount(this.uid)
    foreach (countInterval in this.countIntervals)
      if (!countInterval?.count || count < countInterval.count) {
        interval = countInterval.timeInterval
        break
      }
    return interval
  }

  updateHintOptionsBlk = function(_blk) {} 
}

enums.enumsAddTypesAsInstances(g_hud_hints, {
  UNKNOWN = {}

  OFFER_BAILOUT = {
    getLocId = function(_hintData) {
      return getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER
        ? "hints/ready_to_bailout_helicopter"
        : "hints/ready_to_bailout"
    }
    getNoKeyLocId = function() {
      return getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER
        ? "hints/ready_to_bailout_helicopter_nokey"
        : "hints/ready_to_bailout_nokey"
    }
    shortcuts = "ID_BAILOUT"

    showEvent = "hint:bailout:offerBailout"
    hideEvent = ["hint:bailout:startBailout", "hint:bailout:notBailouts"]
  }

  START_BAILOUT = {
    nearestOffenderLocId = "HUD_AWARD_NEAREST"
    awardGiveForLocId = "HUD_AWARD_GIVEN_FOR"

    getLocId = function (_hintData) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.HELICOPTER ? "hints/bailout_helicopter_in_progress"
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
        ? "hints/bailout_in_progress"
        : "hints/leaving_the_tank_in_progress" 
    }

    showEvent = "hint:bailout:startBailout"
    hideEvent = ["hint:bailout:offerBailout", "hint:bailout:notBailouts"]

    selfRemove = true
    isVerticalAlignText = true
    isShowedInVR = true

    function buildText(data) {
      local res = $"{g_hud_hints._buildText.call(this, data)} {g_hint_tag.TIMER.makeFullTag()}"
      let leaveKill = data?.leaveKill ?? false
      if (leaveKill)
        res = $"{res}\n{loc(this.nearestOffenderLocId)}"
      let offenderName = data?.offenderName ?? ""
      if (offenderName != "")
        res = $"{res}\n{loc(this.awardGiveForLocId)}{getPlayerName(offenderName)}"
      return res
    }
  }

  BAILOUT_CANT_REPAIR = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/bailout_cant_repair"
    showEvent = "hint:bailout:cantRepair"
    selfRemove = true
    lifeTime = 10.0
  }

  SKIP_XRAY_SHOT = {
    hintType = g_hud_hint_types.MINOR
    locId = "hints/skip"
    shortcuts = [
      "@ID_CONTINUE_SETUP"
      "@ID_CONTINUE"
    ]
    showEvent = "hint:xrayCamera:showSkipHint"
    hideEvent = "hint:xrayCamera:hideSkipHint"
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
  }

  BLOCK_X_RAY_CAMERA = {
    hintType = g_hud_hint_types.WARNING_HINTS
    locId = "hints/x_ray_unavailable"
    showEvent = "hint:xrayCamera:showBlockHint"
    lifeTime = 1.0
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
  }


  CREW_BUSY_EXTINGUISHING_HINT = {
    locId      = "hints/crew_busy_extinguishing"
    noKeyLocId = "hints/crew_busy_extinguishing_no_key"
    showEvent = "hint:crew_busy_extinguishing:begin"
    hideEvent = "hint:crew_busy_extinguishing:end"
  }


  EXTINGUISHER_IS_INEFFECTIVE_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/extinguisher_is_ineffective"
    showEvent = "hint:extinguisher_ineffective:begin"
    hideEvent = "hint:extinguisher_ineffective:end"
  }


  TRACK_REPAIR_HINT = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/track_repair"
    showEvent = "hint:track_repair"
    lifeTime = 5.0
  }

  ACTION_NOT_AVAILABLE_HINT = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:action_not_available"
    lifeTime = 5.0
    priority = CATASTROPHIC_HINT_PRIORITY
    getLocId = @(data) $"hints/{data?.hintId ?? ""}"
  }

  INEFFECTIVE_HIT_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/ineffective_hit"
    showEvent = "hint:ineffective_hit:show"
    lifeTime = 5.0
    priority = CATASTROPHIC_HINT_PRIORITY
    countIntervals = [
      {
        count = 5
        timeInterval = 60.0
      }
      {
        count = 10
        timeInterval = 100000.0 
      }
    ]
    maskId = 11
    uid = 11
  }

  GUN_JAMMED_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/gun_jammed"
    showEvent = "hint:gun_jammed:show"
    lifeTime = 2.0
    priority = CATASTROPHIC_HINT_PRIORITY
  }

  AUTOTHROTTLE_HINT = {
    locId = "hints/autothrottle"
    showEvent = "hint:autothrottle:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
  }

  PILOT_LOSE_CONTROL_HINT = {
    locId = "hints/pilot_lose_control"
    showEvent = "hint:pilot_lose_control:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 20
    maskId = 26
    uid = 26
  }

  ATGM_AIM_HINT = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hints/atgm_aim"
    showEvent = "hint:atgm_aim:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 5
    maskId = 28
    uid = 28
  }

  ATGM_MANUAL_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/atgm_manual"
    showEvent = "hint:atgm_manual:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 5
    maskId = 29
    uid = 29
  }

  ATGM_AIM_HINT_TORPEDO = {
    hintType = g_hud_hint_types.REPAIR
    locId = "hints/atgm_aim_torpedo"
    showEvent = "hint:atgm_aim_torpedo:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 5
    maskId = 30
    uid = 30
  }

  BOMB_AIM_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/bomb_aim"
    showEvent = "hint:bomb_aim:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 5
    maskId = 30
    uid = 30
  }

  BOMB_MANUAL_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/bomb_manual"
    showEvent = "hint:bomb_manual:show"
    lifeTime = 10.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 5
    maskId = 30
    uid = 30
  }

  DEAD_PILOT_HINT = {
    hintType = g_hud_hint_types.COMMON
    getHintNestId = @() "warning_hints"
    locId = "hints/dead_pilot"
    showEvent = "hint:dead_pilot:show"
    lifeTime = 5.0
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 20
    maskId = 12
    uid = 12
  }

  HAVE_ART_SUPPORT_HINT = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hints/have_art_support"
    noKeyLocId = "hints/have_art_support_no_key"
    getShortcuts = @(_data) g_hud_action_bar_type.ARTILLERY_TARGET.getVisualShortcut()
    showEvent = "hint:have_art_support:show"
    hideEvent = "hint:have_art_support:hide"
    lifeTime = 5.0
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 5
    maskId = 27
    uid = 27
  }

  AUTO_REARM_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/auto_rearm"
    showEvent = "hint:auto_rearm:show"
    hideEvent = "hint:auto_rearm:hide"
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 1
    isAllowedByDiff  = {
      [g_difficulty.REALISTIC.name] = false,
      [g_difficulty.SIMULATOR.name] = false
    }
    maskId = 9
    uid = 9
  }

  WINCH_REQUEST_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/winch_request"
    noKeyLocId = "hints/winch_request_no_key"
    showEvent = "hint:winch_request:show"
    hideEvent = "hint:winch_request:hide"
    priority = DEFAULT_MISSION_HINT_PRIORITY
    getShortcuts = @(_data) g_hud_action_bar_type.WINCH.getVisualShortcut()
    lifeTime = 10.0
    delayTime = 4.0
  }

  FOOTBALL_JUMP_REQUEST = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_FOOTBALL_JUMP_REQUEST"
    showEvent = "hint:football_jump_request:show"
    hideEvent = "hint:football_jump_request:hide"
    priority = DEFAULT_MISSION_HINT_PRIORITY
    shortcuts = "ID_FIRE_GM"
    lifeTime = 3.0
    delayTime = 2.0
  }

  WINCH_USE_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/winch_use"
    noKeyLocId = "hints/winch_use_no_key"
    showEvent = "hint:winch_use:show"
    hideEvent = "hint:winch_use:hide"
    priority = DEFAULT_MISSION_HINT_PRIORITY
    getShortcuts = @(_data) g_hud_action_bar_type.WINCH.getVisualShortcut()
    lifeTime = 10.0
    delayTime = 2.0
  }

  WINCH_USE_SHIP_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/winch_use_ship"
    noKeyLocId = "hints/winch_use_ship_no_key"
    showEvent = "hint:winch_use_ship:show"
    hideEvent = "hint:winch_use_ship:hide"
    priority = DEFAULT_MISSION_HINT_PRIORITY
    getShortcuts = @(_) isXInputDevice()
      ? "ID_SHOW_MULTIFUNC_WHEEL_MENU"
      : "ID_SHOW_VOICE_MESSAGE_LIST"
    lifeTime = 10.0
    delayTime = 1.0
  }

  WINCH_DETACH_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/winch_detach"
    noKeyLocId = "hints/winch_detach_no_key"
    showEvent = "hint:winch_detach:show"
    hideEvent = "hint:winch_detach:hide"
    priority = DEFAULT_MISSION_HINT_PRIORITY
    getShortcuts = @(_data) g_hud_action_bar_type.WINCH.getVisualShortcut()
    lifeTime = 10.0
    delayTime = 4.0
  }

  WINCH_DETACH_SHIP_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/winch_detach"
    noKeyLocId = "hints/winch_detach_no_key"
    showEvent = "hint:winch_detach_ship:show"
    hideEvent = "hint:winch_detach_ship:hide"
    priority = DEFAULT_MISSION_HINT_PRIORITY
    getShortcuts = @(_) isXInputDevice()
      ? "ID_SHOW_MULTIFUNC_WHEEL_MENU"
      : "ID_SHOW_VOICE_MESSAGE_LIST"
    delayTime = 2.0
  }

  F1_CONTROLS_HINT = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hints/f1_controls"
    needKeyboard = true
    showEvent = "hint:f1_controls:show"
    hideEvent = "helpOpened"
    priority = CATASTROPHIC_HINT_PRIORITY
    totalCount = 3
    lifeTime = 5.0
    delayTime = 10.0
    maskId = 0
    uid = 0
    disabledByUnitTags = ["type_robot"]
  }

  F1_CONTROLS_HINT_SCRIPTED = {
    uid = 1
    hintType = g_hud_hint_types.COMMON
    locId = "hints/help_controls"
    noKeyLocId = "hints/help_controls/nokey"
    shortcuts = "ID_HELP"
    showEvent = "hint:f1_controls_scripted:show"
    hideEvent = "helpOpened"
    lifeTime = 30.0
    totalCountByCondition = 3
    disabledByUnitTags = ["type_robot"]
  }

  FULL_THROTTLE_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/full_throttle"
    showEvent = "hint:full_throttle:show"
    hideEvent = "hint:full_throttle:hide"
    priority = CATASTROPHIC_HINT_PRIORITY
    lifeTime = 5.0
    delayTime = 10.0
    countIntervals = [{
      timeInterval = 30.0
    }]
    maskId = 7
    uid = 7
  }

  DISCONNECT_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/disconnect"
    showEvent = "hint:disconnect:show"
    hideEvent = "hint:disconnect:hide"
    priority = CATASTROPHIC_HINT_PRIORITY
    lifeTime = 5.0
    delayTime = 3600.0
    countIntervals = [{
      timeInterval = 20.0
    }]
    maskId = 8
    uid = 8
  }

  SHOT_TOO_FAR_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/shot_too_far"
    showEvent = "hint:shot_too_far:show"
    hideEvent = "hint:shot_too_far:hide"
    priority = CATASTROPHIC_HINT_PRIORITY
    countIntervals = [
      {
        count = 5
        timeInterval = 60.0
      }
      {
        count = 10
        timeInterval = 100000.0 
      }
    ]
    lifeTime = 5.0
    delayTime = 5.0
    maskId = 10
    uid = 10

    updateHintOptionsBlk = function(blk) {
       
       blk.shotTooFarMaxAngle = 5.0
       blk.shotTooFarDistanceFactor = 21.5
    }
  }

  SHOT_FORESTALL_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/shot_forestall"
    showEvent = "hint:shot_forestall:show"
    hideEvent = "hint:shot_forestall:hide"
    priority = CATASTROPHIC_HINT_PRIORITY
    countIntervals = [
      {
        count = 5
        timeInterval = 60.0
      }
      {
        count = 10
        timeInterval = 100000.0 
      }
    ]
    isAllowedByDiff  = {
      [g_difficulty.SIMULATOR.name] = false
    }
    lifeTime = 5.0
    delayTime = 5.0
    maskId = 10
    uid = 10

    updateHintOptionsBlk = function(blk) {
      
      blk.forestallMaxTargetAngle = 2.0
      blk.forestallMaxAngle = 4.0
    }
  }

  PARTIAL_DOWNLOAD = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/partial_download"
    showEvent = "hint:partial_download:show"
    priority = CATASTROPHIC_HINT_PRIORITY
    lifeTime = 5.0
  }

  EXTINGUISH_FIRE_HINT = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/extinguish_fire"
    noKeyLocId = "hints/extinguish_fire_nokey"
    getShortcuts = @(_data)
        getHudUnitType() == HUD_UNIT_TYPE.AIRCRAFT ? "ID_TOGGLE_EXTINGUISHER"
      : getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER ? "ID_TOGGLE_EXTINGUISHER_HELICOPTER"
      : g_hud_action_bar_type.EXTINGUISHER.getVisualShortcut()
    showEvent = "hint:extinguish_fire:show"
    hideEvent = "hint:extinguish_fire:hide"
    shouldBlink = true
    selfRemove = true
    getLifeTime = @(_data) getHudUnitType() == HUD_UNIT_TYPE.SHIP ? 5.0 : 0
  }

  CRITICAL_BUOYANCY_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/critical_buoyancy"
    noKeyLocId = "hints/critical_buoyancy_nokey"
    showEvent = "hint:critical_buoyancy:show"
    hideEvent = "hint:critical_buoyancy:hide"
    shouldBlink = true
    getShortcuts = function(eventData) {
      if (eventData?.showRepairButton) {
        return "ID_REPAIR_BREACHES"
      }
      return null
    }
  }

  SHIP_BROKEN_GUNS_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/ship_broken_gun"
    showEvent = "hint:ship_broken_gun:show"
    hideEvent = "hint:ship_broken_gun:hide"
  }

  CRITICAL_HEALING_HINT = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/critical_heeling"
    noKeyLocId = "hints/critical_heeling_nokey"
    shortcuts = "ID_REPAIR_BREACHES"
    showEvent = "hint:critical_heeling:show"
    hideEvent = "hint:critical_heeling:hide"
    shouldBlink = true
  }

  CRITICAL_TRIMMING_HINT = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/critical_trimming"
    noKeyLocId = "hints/critical_trimming_nokey"
    shortcuts = "ID_REPAIR_BREACHES"
    showEvent = "hint:critical_trimming:show"
    hideEvent = "hint:critical_trimming:hide"
    shouldBlink = true
  }

  MOVE_SUSPENSION_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/move_suspension"
    noKeyLocId = "hints/move_suspension_nokey"
    shortcuts = "ID_SUSPENSION_RESET"
    showEvent = "hint:move_suspension:show"
    hideEvent = "hint:move_suspension:hide"
    shouldBlink = true
  }

  MOVE_SUSPENSION_ZERO_VEL_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/move_suspension_zero_vel"
    noKeyLocId = "hints/move_suspension_zero_vel_nokey"
    shortcuts = "ID_SUSPENSION_RESET"
    showEvent = "hint:move_suspension_zero_vel:show"
    hideEvent = "hint:move_suspension_zero_vel:hide"
    shouldBlink = true
  }

  MOVE_SUSPENSION_BLOCKED_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/move_suspension_blocked"
    showEvent = "hint:move_suspension_blocked"
    lifeTime = 5.0
  }

  YOU_CAN_EXIT_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/you_can_exit"
    noKeyLocId = "hints/you_can_exit_nokey"
    shortcuts = "ID_BAILOUT"
    showEvent = "hint:you_can_exit:show"
    hideEvent = "hint:you_can_exit:hide"
    shouldBlink = true
  }

  SAFELY_LEAVE_POSSIBLE_GM_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/safely_leave_possible_ground_model"
    noKeyLocId = "hints/safely_leave_possible_ground_model_nokey"
    shortcuts = "ID_BAILOUT"
    showEvent = "hint:safely_leave_possible_ground_model:show"
    hideEvent = "hint:safely_leave_possible_ground_model:hide"
    shouldBlink = true
  }

  ARTILLERY_MAP_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_ARTILLERY_MAP"
    noKeyLocId = "HUD/TXT_ARTILLERY_MAP_NOKEY"
    shortcuts = "ID_CHANGE_ARTILLERY_TARGETING_MODE"
    showEvent = "hint:artillery_map:show"
    hideEvent = "hint:artillery_map:hide"
    shouldBlink = true
    delayTime = 1.0
  }

  USE_ARTILLERY_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/use_artillery"
    noKeyLocId = "hints/use_artillery_no_key"
    shortcuts = "ID_SHOOT_ARTILLERY"
    showEvent = "hint:artillery_map:show"
    hideEvent = "hint:artillery_map:hide"
    lifeTime = 5.0
    totalCount = 5
    maskId = 15
    uid = 15
  }

  PRESS_A_TO_CONTINUE_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD_PRESS_A_CNT"
    noKeyLocId = "HUD_PRESS_A_CNT"
    shortcuts = [
      "@ID_CONTINUE_SETUP"
      "@ID_CONTINUE"
      "@ID_FIRE"
    ]
    showEvent = "hint:press_a_continue:show"
    hideEvent = "hint:press_a_continue:hide"
    buildText = function(eventData) {
      local res = g_hud_hints._buildText.call(this, eventData)
      let timer = eventData?.timer
      if (timer)
        res = $"{res} ({timer})"
      return res
    }
    isHideOnDeath = @(_eventData) false
    isShowedInVR = true
  }

  RELOAD_ON_AIRFIELD_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/reload_on_airfield"
    noKeyLocId = "hints/reload_on_airfield_nokey"
    shortcuts = "ID_RELOAD_GUNS"
    showEvent = "hint:reload_on_airfield:show"
    hideEvent = "hint:reload_on_airfield:hide"
    shouldBlink = true
  }

  EVENT_START_HINT = {
    hintType = g_hud_hint_types.ACTIONBAR
    showEvent = "hint:event_start_time:show"
    hideEvent = "hint:event_start_time:hide"
    getShortcuts = @(eventData) eventData?.shortcut
    isShowedInVR = true

    makeSmallImageStr = @(image, color = null, sizeStyle = null) g_hint_tag.IMAGE.makeFullTag({
      image = image
      color = color
      sizeStyle = sizeStyle
    })

    buildText = function(eventData) {
      local res = g_hud_hints._buildText.call(this, eventData)
      let rawShortcutsArray = getRawShortcutsArray(this.getShortcuts(eventData))

      let player = "player" in eventData
          ? eventData.player
        : "playerId" in eventData
          ? get_mplayer_by_id(eventData.playerId)
        : null

      local locId = eventData?.locId ?? ""
      if (!rawShortcutsArray.len())
        locId = eventData?.noKeyLocId ?? locId

      res = "".concat(res,
        loc(locId, {
          player = player ? buildMplayerName(player) : ""
          time = time.secondsToString(eventData?.timeSeconds ?? 0, true, true)
        })
      )

      local participantsAStr = ""
      local participantsBStr = ""
      local reservedSlotsCountA = 0
      local reservedSlotsCountB = 0
      let totalSlotsPerCommand = eventData?.slotsCount ?? 0
      const spaceStr = "          "

      local participantList = []
      if (eventData?.participant)
        participantList = u.isArray(eventData.participant) ? eventData.participant : [eventData.participant]

      let playerTeam = getLocalTeamForMpStats()
      foreach (participant in participantList) {
        let participantPlayer = "player" in participant
            ? participant.player
          : (participant?.participantId ?? -1) >= 0
            ? get_mplayer_by_id(participant.participantId)
          : null
        if (!(participant?.image && participantPlayer))
          continue

        
        let icon = $"#ui/gameuiskin#{participant.image}.avif"
        let color = $"@{get_mplayer_color(participantPlayer)}"
        let pStr = this.makeSmallImageStr(icon, color)
        if (playerTeam == participantPlayer.team) {
          participantsAStr = "".concat(participantsAStr, pStr, " ")
          ++reservedSlotsCountA
        }
        else {
          participantsBStr = $" {pStr}{participantsBStr}"
          ++reservedSlotsCountB
        }
      }

      const freeSlotIconName = "#ui/gameuiskin#btn_help.svg"
      const freeSlotIconColor = "@minorTextColor"
      let freeSlotIconStr = this.makeSmallImageStr(freeSlotIconName, freeSlotIconColor, "small")
      if (participantsAStr.len() > 0)
        for (local i = 0; i < totalSlotsPerCommand - reservedSlotsCountA; ++i)
          participantsAStr = "".concat(participantsAStr, freeSlotIconStr, " ")

      if (participantsBStr.len() > 0)
        for (local i = 0; i < totalSlotsPerCommand - reservedSlotsCountB; ++i)
          participantsBStr = $" {freeSlotIconStr}{participantsBStr}"

      if (participantsAStr.len() > 0 && participantsBStr.len() > 0)
        res = "".concat(participantsAStr, spaceStr,
          loc("country/VS").tolower(), spaceStr, participantsBStr, "\n", res)
      else if (participantsAStr.len() > 0 || participantsBStr.len() > 0)
        res = "".concat("".concat(participantsAStr, participantsBStr).strip(), "\n", res)

      return res
    }
  }

  UI_MESSAGE_HINT = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:ui_message:show"
    lifeTime = 3.0
    buildText = function(eventData) {
      local res = eventData?.locId
      if (!res)
        return ""
      res = loc(res)
      if (eventData?.param) {
        local param = eventData.param
        if (eventData?.paramTeamId)
          param = colorize(get_team_color(eventData.paramTeamId), param)
        res = format(res, param)
      }
      if (eventData?.teamId && eventData.teamId > 0)
        res = colorize(get_team_color(eventData.teamId), res)
      return res
    }
  }

  RESTORING_IN_HINT = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:restoring_in:show"
    hideEvent = "hint:restoring_in:hide"
    buildText = @(eventData) eventData?.text ?? ""
  }

  AVAILABLE_GUNNER_HINT = {
    locId = "hints/manual_change_crew_available_gunner"
    showEvent = "hint:available_gunner:show"
    hideEvent = "hint:available_gunner:hide"
  }

  AVAILABLE_DRIVER_HINT = {
    locId = "hints/manual_change_crew_available_driver"
    showEvent = "hint:available_driver:show"
    hideEvent = "hint:available_driver:hide"
  }

  NECESSARY_GUNNER_HINT = {
    locId = "hints/manual_change_crew_necessary_gunner"
    showEvent = "hint:necessary_gunner:show"
    hideEvent = "hint:necessary_gunner:hide"
  }

  NECESSARY_DRIVER_HINT = {
    locId = "hints/manual_change_crew_necessary_driver"
    showEvent = "hint:necessary_driver:show"
    hideEvent = "hint:necessary_driver:hide"
  }

  DIED_FROM_AMMO_EXPLOSION_HINT = {
    locId = "HUD/TXT_DIED_FROM_AMMO_EXPLOSION"
    showEvent = "hint:died_from_ammo_explosion:show"
    hideEvent = "hint:died_from_ammo_explosion:hide"
    lifeTime = 5.0
  }

  TORPEDO_DEADZONE_HINT = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/torpedo_deadzone"
    showEvent = "hint:torpedo_deadzone:show"
    hideEvent = "hint:torpedo_deadzone:hide"
  }

  TORPEDO_BROKEN_HINT = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/torpedo_broken"
    showEvent = "hint:torpedo_broken:show"
    hideEvent = "hint:torpedo_broken:hide"
  }

  TORPEDO_TORPEDO_SIGHT_SOLUTION_STATUS = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:torpedo_sight_solution_status"
    buildText = @(eventData) format(loc("hints/torpedo_sight_solution_status"), eventData.enabled ? loc("on") : loc("off"))
    lifeTime = 3.0
  }

  SHIP_BOMB_DEPTH_SET = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:ship_bomb_depth_set"
    buildText = @(eventData) format(loc("hints/ship_bomb_depth_set"), eventData.depth)
    lifeTime = 3.0
  }

  EXCEED_MAX_DEPTH_TO_LAUNCH = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:exceed_max_depth_to_launch"
    buildText = @(eventData) format(loc("hints/exceed_max_depth_to_launch"), eventData.maxDepth)
    totalCount = 2
    lifeTime = 5.0
  }

  SUBMARINE_TORPEDO_WRONG_DEPTH = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:submarine_torpedo_wrong_depth"
    buildText = @(eventData) format(loc("hints/submarine_torpedo_wrong_depth"), eventData.depth)
    lifeTime = 3.0
  }

  SUBMARINE_MINE_WRONG_DEPTH = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:submarine_torpedo_mine_depth"
    buildText = @(eventData) format(loc("hints/submarine_mine_wrong_depth"), eventData.depth)
    lifeTime = 3.0
  }

  CRITICAL_LEVEL = {
    locId = "hints/critical_level"
    showEvent = "hint:critical_level:show"
    hideEvent = "hint:critical_level:hide"
  }

  USE_BINOCULAR_SCOUTING = {
    locId = "HUD/TXT_USE_BINOCULAR_SCOUTING"
    getLocId = function(_data) {
      return getHudUnitType() == HUD_UNIT_TYPE.TANK ? "HUD/TXT_USE_BINOCULAR_SCOUTING" : "HUD/TXT_AIM_OPTIC_FOR_SCOUTING"
    }
    showEvent = "hint:use_binocular_scouting"
    lifeTime = 3.0
    getShortcuts = function(_data) { 
      return getHudUnitType() == HUD_UNIT_TYPE.TANK
        ? ["ID_CAMERA_BINOCULARS", "ID_TOGGLE_VIEW_GM"]
        : "ID_CAMERA_OPTICS"
    }
  }

  FOOTBALL_LOCK_TARGET = {
    locId = "HUD/TXT_FOOTBALL_LOCK_TARGET"
    showEvent = "hint:football_lock_target"
    shortcuts = "ID_TARGETING_HOLD_GM"
    lifeTime = 3.0
  }

  TARGET_BINOCULAR_FOR_SCOUTING = {
    locId = "HUD/TXT_TARGET_BINOCULAR_FOR_SCOUTING"
    showEvent = "hint:target_binocular_for_scouting"
    lifeTime = 3.0
  }

  CHOOSE_TARGET_FOR_SCOUTING = {
    locId = "HUD/TXT_CHOOSE_TARGET_FOR_SCOUTING"
    showEvent = "hint:choose_target_for_scouting"
    lifeTime = 3.0
    shortcuts = "ID_LOCK_TARGET"
    maskId = 14
    uid = 14
    totalCount = 10
  }

  CHOOSE_GROUND_TARGET_FOR_SCOUTING = {
    locId = "HUD/TXT_CHOOSE_GROUND_TARGET_FOR_SCOUTING"
    showEvent = "hint:choose_ground_target_for_scouting"
    lifeTime = 3.0
  }

  CHOOSE_ALIVE_TARGET_FOR_SCOUTING = {
    locId = "HUD/TXT_CHOOSE_ALIVE_TARGET_FOR_SCOUTING"
    showEvent = "hint:choose_alive_target_for_scouting"
    lifeTime = 3.0
  }

  TARGET_ALREADY_SCOUTED = {
    locId = "HUD/TXT_TARGET_ALREADY_SCOUTED"
    showEvent = "hint:target_already_scouted"
    lifeTime = 3.0
  }

  MUST_SEE_SCOUTING_TARGET = {
    locId = "HUD/TXT_MUST_SEE_SCOUTING_TARGET"
    showEvent = "hint:must_see_scouting_target"
    lifeTime = 3.0
  }

  REPLENISHMENT_IN_PROGRESS = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hints/replenishment_of_ammo_stowage"
    showEvent = "hint:replenishment_in_progress:show"
    hideEvent = "hint:replenishment_in_progress:hide"
    maskId = 13
    uid = 13
    totalCount = 5
    isSingleInNest = true
  }

  DROWNING_HINT = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:drowning:show"
    hideEvent = "hint:drowning:hide"
    buildText = function(eventData) {
      let res = " ".concat(loc("hints/drowning_in"), time.secondsToString(eventData?.timeTo ?? 0, false))
      return res
    }
  }

  MISSION_COMPLETE_HINT = {
    locId = "HUD_MISSION_COMPLETE_HDR"
    showEvent = "hint:mission_complete:show"
    hideEvent = "hint:mission_complete:hide"
    shortcuts = [
      "@ID_CONTINUE_SETUP"
      "@ID_CONTINUE"
    ]
    buildText = function(eventData) {
      local res = g_hud_hints._buildText.call(this, eventData)
      if (eventData?.count)
        res = $"{res} {eventData.count}"
      return res
    }
  }

  MISFIRE_HINT = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hud_gun_breech_malfunction_misfire"
    showEvent = "hint:misfire:show"
    lifeTime = 5.0
  }

  MISSION_HINT            = genMissionHint(g_hud_hint_types.MISSION_STANDARD, isStandardMissionHint)
  MISSION_TUTORIAL_HINT   = genMissionHint(g_hud_hint_types.MISSION_TUTORIAL,
    @(hintTypeName) hintTypeName == MISSION_HINT_TYPE.TUTORIAL)
  MISSION_BOTTOM_HINT     = genMissionHint(g_hud_hint_types.MISSION_BOTTOM,
    @(hintTypeName) hintTypeName == MISSION_HINT_TYPE.BOTTOM)

  MISSION_BY_ID = {
    hintType = g_hud_hint_types.MISSION_STANDARD
    showEvent = "hint:missionHint:setById"
    hideEvent = "hint:missionHint:remove"
    lifeTime = 5.0
    priority = DEFAULT_MISSION_HINT_PRIORITY
    delayTime = 1.0

    isCurrent = @(eventData, _isHideEvent) !("hintType" in eventData) || isStandardMissionHint(eventData.hintType)
    getLocId = function(eventData) {
      return (eventData?.hintId ?? "hints/unknown")
    }
  }

  OBJECTIVE_ADDED = {
    hintType = g_hud_hint_types.MISSION_STANDARD
    showEvent = "hint:missionHint:objectiveAdded"
    hideEvent = "hint:missionHint:remove"
    locId = "hints/secondary_added"
    image = objectiveStatus.RUNNING.missionObjImg
    lifeTime = 5.0
    priority = DEFAULT_MISSION_HINT_PRIORITY

    isCurrent = @(eventData, _isHideEvent) !("hintType" in eventData) || isStandardMissionHint(eventData.hintType)
  }

  OBJECTIVE_SUCCESS = {
    hintType = g_hud_hint_types.MISSION_STANDARD
    showEvent = "hint:missionHint:objectiveSuccess"
    hideEvent = "hint:missionHint:remove"
    image = objectiveStatus.SUCCEED.missionObjImg
    lifeTime = 5.0
    priority = DEFAULT_MISSION_HINT_PRIORITY
    isShowedInVR = true

    isCurrent = @(eventData, _isHideEvent) !("hintType" in eventData) || isStandardMissionHint(eventData.hintType)

    getLocId = function(hintData) {
      let objType = (hintData?.objectiveType ?? OBJECTIVE_TYPE_SECONDARY)
      local result = ""
      if (objType == OBJECTIVE_TYPE_PRIMARY)
        result = "hints/objective_success"
      if (objType == OBJECTIVE_TYPE_SECONDARY)
        result = "hints/secondary_success"
      if (hintData.objectiveText != "")
        result = $"{result}_extended"
      return result
    }

    getLocParams = @(hintData) { missionObj = hintData.objectiveText }
  }

  OBJECTIVE_FAIL = {
    hintType = g_hud_hint_types.MISSION_STANDARD
    showEvent = "hint:missionHint:objectiveFail"
    hideEvent = "hint:missionHint:remove"
    image = objectiveStatus.FAILED.missionObjImg
    lifeTime = 5.0
    priority = DEFAULT_MISSION_HINT_PRIORITY
    isShowedInVR = true

    isCurrent = @(eventData, _isHideEvent) !("hintType" in eventData) || isStandardMissionHint(eventData.hintType)

    getLocId = function(hintData) {
      let objType = (hintData?.objectiveType ?? OBJECTIVE_TYPE_PRIMARY)
      local result = ""
      if (objType == OBJECTIVE_TYPE_PRIMARY)
        result = "hints/objective_fail"
      if (objType == OBJECTIVE_TYPE_SECONDARY)
        result = "hints/secondary_fail"
      if (hintData.objectiveText != "")
        result = $"{result}_extended"
      return result
    }

    getLocParams = @(hintData) { missionObj = hintData.objectiveText }
  }

  STOP_FOR_REPAIR = {
    hintType  = g_hud_hint_types.REPAIR
    locId     = "hints/stop_for_repair"
    showEvent = "hint:stop_for_repair"
    hideEvent = "hint:stop_for_repair_hide"
    lifeTime  = 5.0
  }

  REPAIR_BREACHES_OFFER = {
    hintType  = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "hints/repair_breaches_offer"
    showEvent = "hint:repair_breaches_offer::show"
    hideEvent = "hint:repair_breaches_offer::hide"
    lifeTime  = 5.0
    shouldBlink = true
    getShortcuts = function(_data) {
      return g_hud_action_bar_type.REPAIR_BREACHES.getVisualShortcut()
    }
  }

  UNREPARIRABLE_BREACHES_WARNING = {
    hintType  = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "hints/ship_unrepairable_breaches"
    showEvent = "hint:ship_unrepairable_breaches:show"
    hideEvent = "hint:ship_unrepairable_breaches:hide"
    lifeTime  = 15.0
    shouldBlink = true
    buildText = @(_data) colorize("@criticalTextColor", loc(this.locId))
  }

  UNDERWATERING_OFFER = {
    hintType  = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "hints/underwatering_offer"
    showEvent = "hint:underwatering_offer::show"
    hideEvent = "hint:underwatering_offer::hide"
    lifeTime  = 5.0
    shouldBlink = true
    getShortcuts = function(_data) {
      return g_hud_action_bar_type.REPAIR_BREACHES.getVisualShortcut()
    }
  }

  SHIP_OFFER_REPAIR = {
    hintType  = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "hints/ship_offer_repair"
    showEvent = "hint:ship_offer_repair::show"
    hideEvent = "hint:ship_offer_repair::hide"
    lifeTime  = 5.0
    shouldBlink = true
    getShortcuts = function(_data) {
      return g_hud_action_bar_type.TOOLKIT.getVisualShortcut()
    }
  }

  SHIP_OFFER_SHOW_HERO_MODULES = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/ship_offer_show_hero_modules"
    showEvent = "hint:ship_offer_show_hero_modules::show"
    hideEvent = "hint:ship_offer_show_hero_modules::hide"
    lifeTime  = 5.0
    totalCount = 3
  }

  SHIP_OFFER_SMOKE_SCREEN = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/ship_offer_smoke_screen"
    showEvent = "hint:ship_offer_smoke_screen::show"
    hideEvent = "hint:ship_offer_smoke_screen::hide"
    lifeTime  = 5.0
    totalCount = 3
  }

  SHIP_BRIDGE_DESTROYED = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/ship_bridge_destroyed"
    showEvent = "hint:ship_bridge_destroyed"
    lifeTime  = 5.0
    totalCount = 3
  }

  SHIP_TRIGGER_GROUP_IN_DEAD_ZONE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/ship_trigger_group_in_dead_zone"
    showEvent = "hint:ship_trigger_group_in_dead_zone::show"
    hideEvent = "hint:ship_trigger_group_in_dead_zone::hide"
    lifeTime  = 5.0
    totalCount = 3
  }

  SHIP_SOME_WEAPONS_IN_DEAD_ZONE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/ship_some_weapons_in_dead_zone"
    showEvent = "hint:ship_some_weapons_in_dead_zone::show"
    hideEvent = "hint:ship_some_weapons_in_dead_zone::hide"
    lifeTime  = 5.0
    totalCount = 3
  }

  BUILDING_EXIT_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_BUILDING_EXIT"
    noKeyLocId = "HUD/TXT_BUILDING_EXIT_NOKEY"
    getShortcuts = @(_data) g_hud_action_bar_type.BUILDING.getVisualShortcut()
    showEvent = "hint:building_exit:show"
    hideEvent = "hint:building_exit:hide"
    shouldBlink = true
    delayTime = 1.0
  }

  BUILDING_APPLY_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_BUILDING_APPLY"
    shortcuts = "ID_FIRE_GM"
    showEvent = "hint:building_exit:show"
    hideEvent = "hint:building_exit:hide"
    shouldBlink = true
    delayTime = 1.0
  }

  BUILDING_FORBIDDEN_OBSTACLES = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_BUILDING_FORBIDDEN_OBSTACLES"
    showEvent = "hint:building_forbidden_obstacles:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  BUILDING_FORBIDDEN_SLOPE = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_BUILDING_FORBIDDEN_SLOPE"
    showEvent = "hint:building_forbidden_slope:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  BUILDING_FORBIDDEN_RANGE = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_BUILDING_FORBIDDEN_RANGE"
    showEvent = "hint:building_forbidden_range:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  BLOCK_SPAWN_SLAVE = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_SLAVE_FORBIDDEN_OBSTACLES"
    showEvent = "hint:slave_forbidden_obstacles:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  SPAWN_FORBIDDEN_RANGE = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_SPAWN_FORBIDDEN_RANGE"
    showEvent = "hint:slave_forbidden_range:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  BLOCK_SLAVE_FIRE = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/TXT_SLAVE_FORBIDDEN_FIRE"
    showEvent = "hint:slave_forbidden_fire:show"
    hideEvent = "hint:blocked_fire_by_guidance:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  BLOCKED_FIRE_BY_GUIDANCE = {
    hintType = g_hud_hint_types.COMMON
    locId = "HUD/BLOCKED_FIRE_BY_GUIDANCE"
    showEvent = "hint:blocked_fire_by_guidance:show"
    shouldBlink = false
    lifeTime = 5.0
  }

  OFFER_REPAIR = {
    hintType = g_hud_hint_types.REPAIR
    getLocId = function (data) {
      let hudUnitType = getHudUnitType()
      if ((data?.assist ?? false)) {
        if (hudUnitType == HUD_UNIT_TYPE.TANK)
          return "hints/repair_assist_tank_hold"
        if (hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX)
          return "hints/repair_assist_ship_hold"
        return "hints/repair_assist_plane_hold"
      }
      if ((data?.request ?? false)) {
        return "hints/repair_request_assist_hold"
      }
      else if ((data?.cancelRequest ?? false)) {
        return "hints/repair_cancel_request_assist_hold"
      }
      if (data?.infantryRepair ?? false)
        return "hints/repair_vehicle_hold"
      if (hudUnitType == HUD_UNIT_TYPE.HUMAN)
        return "hints/repair_human_hold"
      return (hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX)
        ? "hints/repair_ship" : "hints/repair_tank_hold"
    }

    noKeyLocId = "hints/repair_request_assist_hold_no_key"
    getShortcuts =  function(data) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX
        ? g_hud_action_bar_type.TOOLKIT.getVisualShortcut()
        : (hudUnitType == HUD_UNIT_TYPE.HUMAN || (data?.infantryRepair ?? false)) ? "ID_REPAIR_HUMAN"
        


        : "ID_REPAIR_TANK"
    }
    showEvent = "tankRepair:offerRepair"
    hideEvent = "tankRepair:cantRepair"
  }

  AMMO_DESTROYED = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/ammo_destroyed"
    showEvent = "hint:ammoDestroyed:show"
    priority = CATASTROPHIC_HINT_PRIORITY
    lifeTime = 5.0
  }

  AMMO_SHARING = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/ammo_sharing"
    showEvent = "hint:ammoSharing:show"
    priority = CATASTROPHIC_HINT_PRIORITY
    lifeTime = 5.0
  }

  WEAPON_TYPE_UNAVAILABLE = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/weapon_type_unavailable"
    showEvent = "hint:weaponTypeUnavailable:show"
    lifeTime = 3.0
  }

  NO_BULLETS = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/have_not_bullets"
    showEvent = "hint:no_bullets"
    lifeTime = 5.0
    priority = CATASTROPHIC_HINT_PRIORITY
  }

  SHIP_NO_ROCKETS = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/ship_has_no_rockets"
    showEvent = "hint:ship_no_rockets"
    lifeTime = 5.0
    priority = CATASTROPHIC_HINT_PRIORITY
  }

  REQUEST_REPAIR_HELP_HINT = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/request_repair_help"
    showEvent = "hint:request_repair_help"
    lifeTime = 5.0
  }

  NO_POTENTIAL_ASSISTANT = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/no_potential_assistant"
    showEvent = "hint:no_potential_assistant"
    lifeTime = 5.0
  }

  HAVE_POTENTIAL_ASSISTEE = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/have_potential_assistee"
    showEvent = "hint:have_potential_assistee"
    hideEvent = "hint:hide_potential_assistee_hint"
    lifeTime = 3.0
  }

  FRIENDLY_FIRE_WARNING = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/friendly_fire_warning"
    showEvent = "hint:friendly_fire_warning"
    lifeTime = 5.0
  }

  NEED_STOP_FOR_FIRE = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/need_stop_for_fire"
    showEvent = "hint:need_stop_for_fire"
    lifeTime = 5.0
  }

  NEED_STOP_FOR_HULL_AIMING = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/need_stop_for_hull_aiming"
    showEvent = "hint:need_stop_for_hull_aiming:show"
    hideEvent = "hint:need_stop_for_hull_aiming:hide"
    lifeTime = 5.0
  }

  HULL_AIMING_WITH_CAMERA = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/hull_aiming_with_camera"
    showEvent = "hint:hull_aiming_with_camera:show"
    hideEvent = "hint:hull_aiming_with_camera:hide"
    lifeTime = 5.0
  }

  STOP_TERRAFORM_FOR_HULL_AIMING = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/stop_terraform_for_hull_aiming"
    showEvent = "hint:stop_terraform_for_hull_aiming"
    lifeTime = 5.0
  }

  NEED_STOP_FOR_TERRAFORM = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/need_stop_for_terraform"
    showEvent = "hint:need_stop_for_terraform"
    lifeTime = 5.0
  }

  NEED_STOP_FOR_RADAR = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/need_stop_for_radar"
    showEvent = "hint:need_stop_for_radar"
    lifeTime = 5.0
  }

  WAIT_LAUNCHER = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/wait_launcher_ready"
    showEvent = "hint:wait_launcher_ready"
    hideEvent = "hint:wait_launcher_ready_hide"
    lifeTime = 5.0
  }

  FPS_TO_VIRTUAL_FPS_HINT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/fps_to_virtual_fps"
    showEvent = "hint:fps_to_virtual_fps:show"
    hideEvent = "hint:fps_to_virtual_fps:hide"
    lifeTime = -1.0
  }

  ATGM_NO_LINE_OF_SIGHT = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hints/atgm_no_line_of_sight"
    showEvent = "hint:atgm_no_line_of_sight:show"
    hideEvent = "hint:atgm_no_line_of_sight:hide"
    shouldBlink = true
  }

  COMMANDER_VIEW_WITH_NV_ON = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId     = "hints/commander_view_with_nv_on"
    showEvent = "hint:commander_view_with_nv_on:show"
    lifeTime = 5.0
  }

  COMMANDER_IS_UNCONSCIOUS = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/commander_is_unconscious"
    showEvent = "hint:commander_is_unconscious:show"
    lifeTime = 5.0
  }

  VERY_FEW_CREW = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/is_very_few_crew"
    showEvent = "hint:very_few_crew:show"
    lifeTime = 5.0
  }

  SUPPORT_PLANE_OFFER = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/support_plane_offer"
    showEvent = "hint:support_plane_offer:show"
    hideEvent = "hint:support_plane_offer:hide"
    lifeTime = 5.0
    totalCount = 3
  }

  SUPPORT_PLANE_HIT = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData?.isOwner ? "hints/support_owner_hit" : "hints/support_plane_hit"
    showEvent = "hint:support_plane_hit"
    lifeTime = 5.0
    isHideOnDeath = @(_eventData) true
    isHideOnWatchedHeroChanged = true
  }
  SUPPORT_PLANE_DROWN = {
    hintType = g_hud_hint_types.COMMON
    lifeTime = 10.0
    getLocId = @(hintData) hintData?.isOwner? "hints/support_owner_drown": "hints/support_plane_drown"
    showEvent = "hint:support_plane_drown:show"
    hideEvent = "hint:support_plane_drown:hide"
  }
  SUPPORT_PLANE_BURN = {
    hintType = g_hud_hint_types.COMMON
    lifeTime = 10.0
    getLocId = @(hintData) hintData?.isOwner? "hints/support_owner_burn": "hints/support_plane_burn"
    showEvent = "hint:support_plane_burn:show"
    hideEvent = "hint:support_plane_burn:hide"
  }
  SUPPORT_PLANE_OUT_OF_MAP = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData?.isOwner? "hints/support_owner_out_of_map": "hints/support_plane_out_of_map"
    showEvent = "hint:support_plane_out_of_map:show"
    hideEvent = "hint:support_plane_out_of_map:hide"
  }
  SUPPORT_PLANE_REPAIR_NEEDED = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData?.isOwner? "hints/support_owner_repair_needed": "hints/support_plane_repair_needed"
    lifeTime = 10.0
    showEvent = "hint:support_plane_repair_needed:show"
    hideEvent = "hint:support_plane_repair_needed:hide"
  }

  SHOT_FREQUENCY_CHANGED = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/shot_frequency_changed"
    showEvent = "hint:shot_frequency_changed:show"
    lifeTime = 5.0
    getLocParams = @(hintData) { shotFreq = loc($"hints/shotFreq/{hintData.shotFreq}") }
  }

  CHANGE_BULLET_TYPE_FOR_SET = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId = "hints/change_bullet_type_for_set"
    showEvent = "hint:change_bullet_type_for_set"
    totalCount = 8
    lifeTime = 4.0
  }

  IRCM_FAIL_GUIDANCE = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/ircm_fail_guidance"
    showEvent = "hint:ircm_fail_guidance:show"
    lifeTime = 3.0
  }

  NUCLEAR_KILLSTREAK_REACH_AREA = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/reach_battlearea_to_activate_the_bomb"
    showEvent = "hint:nuclear_killstreak_reach_area:show"
    hideEvent = "hint:nuclear_killstreak_reach_area:hide"
    isHideOnWatchedHeroChanged = true
    isHideOnMissionEnd = true
  }

  NUCLEAR_KILLSTREAK_DROP_BOMB = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/drop_the_bomb"
    showEvent = "hint:nuclear_killstreak_drop_the_bomb:show"
    hideEvent = "hint:nuclear_killstreak_drop_the_bomb:hide"
    isHideOnWatchedHeroChanged = true
    isHideOnMissionEnd = true
  }

  WAIT_FOR_AIMING = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/wait_for_aiming"
    showEvent = "hint:wait_for_aiming"
    lifeTime = 3.0
    isHideOnWatchedHeroChanged = true
  }

  EXTINGUISH_ASSIST = {
    hintType = g_hud_hint_types.REPAIR
    locId = "hints/extinguish_assist"
    showEvent = "hint:have_potential_fire_assistee"
    hideEvent = "hint:hide_potential_fire_assistee_hint"
    getShortcuts =  function(_data) {
      return g_hud_action_bar_type.EXTINGUISHER.getVisualShortcut()
    }
  }

  NO_POTENTIAL_FIRE_ASSISTANT = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/no_potential_fire_assistant"
    showEvent = "hint:no_potential_fire_assistant"
    lifeTime = 5.0
  }

  REQUEST_EXTINGUISH_HELP_DONT_MOVE = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/request_extinguish_dont_move"
    showEvent = "hint:request_extinguish_dont_move"
    lifeTime = 5.0
  }

  REQUEST_EXTINGUISH_HELP_HINT = {
    hintType = g_hud_hint_types.REPAIR
    getLocId = function (data) {
      if ((data?.request ?? false)) {
        return "hints/request_extinguish_help"
      }
      else if ((data?.cancelRequest ?? false)) {
        return "hints/request_extinguish_help_cancel"
      }
      return ""
    }
    noKeyLocId = "hints/request_extinguish_help_no_key"
    showEvent = "hint:request_extinguish_help"
    hideEvent = "hint:request_extinguish_help_hide"
    isHideOnWatchedHeroChanged = true
    getShortcuts =  function(_data) {
      return g_hud_action_bar_type.EXTINGUISHER.getVisualShortcut()
    }
  }

  SUPPORT_PLANE_IN_DEAD_ZONE = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "hints/support_plane_in_dead_zone"
    showEvent = "hint:support_plane_in_dead_zone"
    lifeTime = 3.0
  }

  OWNED_UNIT_DEAD = {

    locId = "hints/return_after_owned_unit_dead"
    showEvent = "hint:owned_unit_dead:show"

    selfRemove = true
    isVerticalAlignText = true
    buildText = function (data) {
      return " ".concat(g_hud_hints._buildText.call(this, data), g_hint_tag.TIMER.makeFullTag())
    }
  }

  OWNER_IN_FIRE = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData)
      hintData?.isTank ? "hints/owner_tank_in_fire" : "hints/owner_ship_in_fire"
    showEvent = "hint:owner_in_fire:show"
    lifeTime = 5.0
  }

  OWNER_CRIT_BUOYANCY = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/owner_critical_buoyancy"
    showEvent = "hint:owner_crit_buoyancy:show"
    lifeTime = 5.0
  }

  OWNER_TORPEDO_ALERT = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/owner_torpedo_alert"
    showEvent = "hint:owner_torpedo_alert:show"
    hideEvent = "hint:owner_torpedo_alert:hide"
    isHideOnWatchedHeroChanged = true
  }

  CATAPULT_BROKEN = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "my_dmg_msg/catapult"
    showEvent = "hint:catapult_is_broken:show"
    lifeTime = 5.0
  }

  SUPPORT_PLANE_BROKEN = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId     = "my_dmg_msg/aircraft"
    showEvent = "hint:support_plane_is_broken:show"
    lifeTime = 5.0
  }

  UAV_LAUNCH_BLOCKED = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/uav_launch_blocked"
    showEvent = "hint:uav_launch_blocked"
    lifeTime = 5.0
  }

  RADAR_UNFOLD_AREA_BLOCKED = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/radar_unfold_area_blocked"
    showEvent = "hint:radar_unfold_area_blocked"
    lifeTime = 5.0
  }

  ALLOW_SMOKE_SCREEN = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/allow_smoke_screen"
    noKeyLocId = "hints/allow_smoke_screen_nokey"
    showEvent = "hint:allow_smoke_screen:show"
    shortcuts = "ID_PLANE_SMOKE_SCREEN_GENERATOR"
    lifeTime = 10.0
    shouldBlink = true
    isHideOnWatchedHeroChanged = false
    getLocParams = @(hintData) {
      minAlt = hintData.minAlt
      maxAlt = hintData.maxAlt
    }
  }

  SAY_THANKS_OFFER = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/say_thanks_offer"
    getNoKeyLocId = @() isXInputDevice()
      ? "hints/say_thanks_offer_nokey/xinput"
      : "hints/say_thanks_offer_nokey"
    showEvent = "hint:say_thanks_offer:show"
    hideEvent = "hint:say_thanks_offer:hide"
    getShortcuts = @(_) isXInputDevice()
      ? "ID_SHOW_MULTIFUNC_WHEEL_MENU"
      : "ID_SHOW_VOICE_MESSAGE_LIST"
    lifeTime = 5.0
  }

  SAY_SORRY_OFFER = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/say_sorry_offer"
    getNoKeyLocId = @() isXInputDevice()
      ? "hints/say_sorry_offer_nokey/xinput"
      : "hints/say_sorry_offer_nokey"
    showEvent = "hint:say_sorry_offer:show"
    hideEvent = "hint:say_sorry_offer:hide"
    getShortcuts = @(_) isXInputDevice()
      ? "ID_SHOW_MULTIFUNC_WHEEL_MENU"
      : "ID_SHOW_VOICE_MESSAGE_LIST"
    lifeTime = 5.0
  }

  ACCEPT_SORRY_OFFER = {
    hintType = g_hud_hint_types.REPAIR 
    getHintNestId = @() "warning_hints"
    locId = "hints/accept_sorry"
    getNoKeyLocId = @() isXInputDevice()
      ? "hints/accept_sorry_nokey/xinput"
      : "hints/accept_sorry_nokey"
    showEvent = "hint:accept_sorry:show"
    hideEvent = "hint:accept_sorry:hide"
    getShortcuts = @(_) isXInputDevice()
      ? "ID_SHOW_MULTIFUNC_WHEEL_MENU"
      : "ID_SHOW_VOICE_MESSAGE_LIST"
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
    lifeTime = 5.0
    getLocParams = @(hintData) {
      killer = hintData.killerNick
    }
  }

  AWAIT_SORRY = {
    hintType = g_hud_hint_types.REPAIR 
    getHintNestId = @() "warning_hints"
    locId     = "hints/await_sorry"
    showEvent = "hint:await_sorry:show"
    hideEvent = "hint:await_sorry:hide"
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
    lifeTime = 5.0
  }

  SHOT_FAILED_APS_WORKING = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/shot_failed_aps_working"
    showEvent = "hint:shot_failed_aps_working:show"
    lifeTime = 3.0
  }

  ALLOW_COMMANDER_AIM_MODE = {
    hintType = g_hud_hint_types.ACTIONBAR
    locId     = "hints/allow_commander_aim_mode"
    noKeyLocId = "hints/allow_commander_aim_mode_nokey"
    showEvent = "hint:allow_commander_aim_mode:show"
    shouldBlink = true
    lifeTime = 10.0
    isHideOnWatchedHeroChanged = true
    shortcuts = "ID_COMMANDER_AIM_MODE"
  }

  CANT_SPAWN_UGV = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/cant_spawn_ugv"
    showEvent = "hint:cant_spawn_ugv:show"
    lifeTime = 3.0
  }

  CANT_SPAWN_UNLIM_CTRL = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/cant_spawn_unlim_ctrl"
    showEvent = "hint:cant_spawn_unlim_ctrl:show"
    lifeTime = 3.0
  }

  KILL_STREAK_FIGHTER_REVERTED = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/kill_streak_fighter_reverted"
    showEvent = "hint:kill_streak_fighter_reverted"
    lifeTime = 5.0
  }

  NOT_IN_BURAV_CTRL_RADIUS = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/not_in_burav_ctrl_radius"
    showEvent = "hint:not_in_burav_ctrl_radius"
    lifeTime = 5.0
  }

  BURAV_CTRL_BY_OTHER = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_ctrl_by_other_player"
    showEvent = "hint:burav_ctrl_by_other_player"
    lifeTime = 5.0
  }

  BURAV_TARGET_NOT_IN_BATTLE_AREA = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_target_not_in_battle_area"
    showEvent = "hint:burav_target_not_in_battle_area"
    lifeTime = 5.0
  }

  BURAV_TARGET_NOT_IN_CTRL_RADIUS = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_target_not_ctrl_radius"
    showEvent = "hint:burav_target_not_ctrl_radius"
    lifeTime = 5.0
  }

  ROCKET_LAUNCHER_IN_WATER = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/rocket_launcher_in_water"
    showEvent = "hint:rocket_launcher_in_water"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }

  BURAV_IN_DELAY = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_in_delay"
    showEvent = "hint:burav_in_delay:show"
    hideEvent = "hint:burav_in_delay:hide"
    isHideOnWatchedHeroChanged = true
  }

  BURAV_ENEMY_CTRL = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_ctrl_by_enemy"
    showEvent = "hint:burav_ctrl_by_enemy:show"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }

  BURAV_ALLY_CTRL = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_ctrl_by_ally"
    showEvent = "hint:burav_ctrl_by_ally:show"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }

  BURAV_CONTROLING = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_controlling"
    showEvent = "hint:burav_controlling:show"
    hideEvent = "hint:burav_controlling:hide"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }

  BURAV_IN_DELAY_CLICK = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/burav_in_delay_click"
    showEvent = "hint:burav_in_delay_click"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }

  PLANE_CAN_REPAIR_ASSIST = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/plane_can_repair_assist"
    showEvent = "hint:plane_can_repair_assist"
    lifeTime = 10.0
    totalCount = 5
    isHideOnWatchedHeroChanged = true
  }

  PLANE_HAVE_POTENTIAL_ASSISTEE = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/plane_have_potential_assistee"
    showEvent = "hint:plane_have_potential_assistee"
    lifeTime = 3.0
    isHideOnWatchedHeroChanged = true
  }

  TARGET_LOCK_SENSOR_DISABLED = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    showEvent = "hint:target_lock_sensor_disabled"
    locId = "hints/target_lock_sensor_disabled"
    
    getShortcuts = @(_data)
        getHudUnitType() == HUD_UNIT_TYPE.AIRCRAFT ? "ID_SENSOR_SWITCH"
        : getHudUnitType() == HUD_UNIT_TYPE.TANK ? "ID_SENSOR_SWITCH_TANK"
        : getHudUnitType() == HUD_UNIT_TYPE.SHIP ? "ID_SENSOR_SWITCH_SHIP"
        : getHudUnitType() == HUD_UNIT_TYPE.HUMAN_DRONE ? "ID_SENSOR_SWITCH"
        : getHudUnitType() == HUD_UNIT_TYPE.HUMAN_DRONE_HELI ? "ID_SENSOR_SWITCH_HELICOPTER"
        : getHudUnitType() == HUD_UNIT_TYPE.HUMAN ? "ID_SENSOR_SWITCH_HUMAN"
        : getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER ? "ID_SENSOR_SWITCH_HELICOPTER"
        : ""
    lifeTime = 5.0
  }

  TARGET_LOCK_SENSOR_DAMAGED = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/target_lock_sensor_damaged"
    showEvent = "hint:target_lock_sensor_damaged"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }

  DISABLE_NIGHT_VISION_ON_DAYLIGHT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/disable_night_vision_on_daylight"
    showEvent = "hint:disable_night_vision_on_daylight:show"
    hideEvent = "hint:disable_night_vision_on_daylight:hide"
    getShortcuts = @(_data)
      getHudUnitType() == HUD_UNIT_TYPE.TANK ? "ID_TANK_NIGHT_VISION"
      : getHudUnitType() == HUD_UNIT_TYPE.HUMAN ? "ID_HUMAN_NIGHT_VISION"
      : getHudUnitType() == HUD_UNIT_TYPE.HUMAN_DRONE_HELI ? "ID_HELI_GUNNER_NIGHT_VISION"
      : getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER ? "ID_HELI_GUNNER_NIGHT_VISION"
      : "ID_PLANE_NIGHT_VISION"
    isHideOnWatchedHeroChanged = true
  }

  HOW_TO_USE_BINOCULAR = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_binocular"
    hideEvent = "hint:how_to_use_binocular_2"
    locId = "hints/how_to_use_binocular"
    lifeTime = 8.0
    shortcuts = "ID_CAMERA_BINOCULARS"
    uid = 11229
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }

  HOW_TO_USE_BINOCULAR_2 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_binocular_2"
    locId = "hints/how_to_use_binocular_2"
    shortcuts = [
      "ID_FIRE_GM_MACHINE_GUN"
      "ID_FIRE_MGUNS"
    ]
    lifeTime = 8.0
    delayTime = 0
  }
  HOW_TO_USE_RANGE_FINDER = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_range_finder"
    hideEvent = "hint:how_to_use_range_finder_2"
    locId = "hints/how_to_use_range_finder"
    lifeTime = 8.0
    shortcuts = "ID_RANGEFINDER"
    uid = 11231
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_USE_RANGE_FINDER_2 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_range_finder_2"
    locId = "hints/how_to_use_range_finder_2"
    lifeTime = 8.0
    shortcuts = ""
  }
  HOW_TO_USE_LASER_RANGE_FINDER = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_laser_range_finder"
    hideEvent = "hint:how_to_use_laser_range_finder_2"
    locId = "hints/how_to_use_laser_range_finder"
    lifeTime = 8.0
    shortcuts = "ID_RANGEFINDER"
    uid = 11233
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_USE_LASER_RANGE_FINDER_2 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_laser_range_finder_2"
    locId = "hints/how_to_use_laser_range_finder_2"
    lifeTime = 8.0
  }
  HOW_TO_TRACK_RADAR_TARGET_IN_TPS = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_track_radar_target_in_tps"
    hideEvent = "hint:how_to_track_radar_target_in_optic"
    locId = "hints/how_to_track_radar_target_in_tps"
    lifeTime = 5.0
    shortcuts = "ID_TOGGLE_VIEW_GM"
    uid = 11235
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_TRACK_RADAR_TARGET_IN_OPTIC = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_track_radar_target_in_optic"
    locId = "hints/how_to_track_radar_target_in_optic"
    lifeTime = 5.0
    shortcuts = ""
    uid = 11236
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_ENGINE_SMOKE_SCREEN_SYSTEM = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_engine_smoke_screen_system"
    hideEvent = "hint:how_to_engine_smoke_screen_system_2"
    locId = "hints/how_to_engine_smoke_screen_system"
    lifeTime = 7.0
    shortcuts = "ID_SMOKE_SCREEN_GENERATOR"
    uid = 11237
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_ENGINE_SMOKE_SCREEN_SYSTEM_2 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_engine_smoke_screen_system_2"
    locId = "hints/how_to_engine_smoke_screen_system_2"
    lifeTime = 7.0
    shortcuts = ""
  }
  HOW_TO_SMOKE_SCREEN_GRENADE = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_smoke_screen_grenade"
    hideEvent = "hint:how_to_smoke_screen_grenade_2"
    locId = "hints/how_to_smoke_screen_grenade"
    lifeTime = 7.0
    shortcuts = "ID_SMOKE_SCREEN"
    uid = 11239
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_SMOKE_SCREEN_GRENADE_2 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_smoke_screen_grenade_2"
    locId = "hints/how_to_smoke_screen_grenade_2"
    lifeTime = 7.0
    shortcuts = ""
  }
  HOW_TO_USE_TV_OPTICAL_GUIDED_AGM_1 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_tv_optical_guided_agm_1"
    hideEvent = ["hint:how_to_use_tv_optical_guided_agm_2", "hint:how_to_use_tv_optical_guided_agm_3"]
    getLocId = @(hintData) hintData?.is_agm ? "hints/how_to_use_tv_optical_guided_agm_1" : "hints/how_to_use_tv_optical_guided_bomb_1"
    getLocParams = @(hintData) {
      fire_shortcut = hintData.fire_shortcut
      lock_shortcut = hintData.lock_shortcut
    }
    lifeTime = 8.0
    shortcuts = ""
    uid = 11244
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_USE_TV_OPTICAL_GUIDED_AGM_2 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_tv_optical_guided_agm_2"
    hideEvent = "hint:how_to_use_tv_optical_guided_agm_3"
    getLocId = @(hintData) hintData?.is_agm ? "hints/how_to_use_tv_optical_guided_agm_2" : "hints/how_to_use_tv_optical_guided_bomb_2"
    getLocParams = @(hintData) {
      fire_shortcut = hintData.fire_shortcut
      lock_shortcut = hintData.lock_shortcut
    }
    lifeTime = 8.0
    shortcuts = ""
    uid = 11245
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  HOW_TO_USE_TV_OPTICAL_GUIDED_AGM_3 = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:how_to_use_tv_optical_guided_agm_3"
    hideEvent = "hint:how_to_use_tv_optical_guided_agm_2"
    getLocId = @(hintData) hintData?.is_agm ? "hints/how_to_use_tv_optical_guided_agm_3" : "hints/how_to_use_tv_optical_guided_bomb_3"
    getLocParams = @(hintData) {
      fire_shortcut = hintData.fire_shortcut
      lock_shortcut = hintData.lock_shortcut
    }
    lifeTime = 8.0
    shortcuts = ""
    uid = 11246
    totalCount=3
    secondsOfForgetting=90*(3600*24)
  }
  SM_HOW_TO_CHANGE_DEPTH = {
    hintType = g_hud_hint_types.COMMON
    isHideOnWatchedHeroChanged = true
    locId = "hints/submarine_depth_change"
    showEvent = "hint:sm_how_to_change_depth"
    hideEvent = "hint:sm_how_to_change_depth:hide"
    getLocParams = @(_hintData) { shortcut = getSubmarineDepthShortcutsText() }
    isVerticalAlignText = true
    uid = 11248
    totalCount=1
    secondsOfForgetting=7*(3600*24)
  }
  SM_NOISE_ON_MINIMAP = {
    hintType = g_hud_hint_types.NAVAL_TOP
    isHideOnWatchedHeroChanged = true
    locId     = "hints/sm_noise_on_minimap"
    showEvent = "hint:sm_noise_on_minimap"
    hideEvent = "hint:sm_noise_on_minimap:hide"
    selfRemove = true
    uid = 11253
    totalCount = 1
    hintTopImages = [
      {
        src = "!#ui/gameuiskin#small_forward_icon.svg"
        caption = "hints/sm_slow_ahead"
        size = "0.03@shHud"
      }
      {
        src = "!#ui/gameuiskin#full_forward_icon.svg"
        caption = "missions/tutorial_ship_action/full_forward"
        size = "0.06@shHud"
      }
    ]
    isVerticalAlignText = true
  }
  SM_HOW_TO_USE_PERISCOPE = {
    hintType = g_hud_hint_types.COMMON
    isHideOnWatchedHeroChanged = true
    locId = "hints/submarine_periscope_use"
    showEvent = "hint:sm_how_to_use_periscope"
    hideEvent = "hint:sm_how_to_use_periscope:hide"
    hintTopImages = [
      { src = "!#ui/gameuiskin#periscope_icon.svg", size = "0.086@shHud" }
    ]
    isVerticalAlignText = true
    uid = 11254
    totalCount = 1
    secondsOfForgetting = 7 * (3600 * 24)
  }
  SM_PERISCOPE_WRONG_DEPTH = {
    hintType = g_hud_hint_types.COMMON
    isHideOnWatchedHeroChanged = true
    locId = "hints/sm_periscope_wrong_depth"
    showEvent = "hint:sm_periscope_wrong_depth"
    getLocParams = @(hintData) { depth = format("%g", hintData.depth) }
    selfRemove = true
    uid = 11257
    totalCount = 1
    secondsOfForgetting = 7 * (3600 * 24)
  }
  SM_VIEW_NEEDS_PERISCOPE = {
    hintType = g_hud_hint_types.COMMON
    isHideOnWatchedHeroChanged = true
    locId = "hints/sm_view_needs_periscope"
    showEvent = "hint:sm_view_needs_periscope"
    shortcuts = "ID_SUBMARINE_TOGGLE_PERISCOPE"
    isVerticalAlignText = true
    selfRemove = true
    uid = 11256
    totalCount = 1
    secondsOfForgetting = 7 * (3600 * 24)
  }
  SM_LOOK_INTO_PERISCOPE = {
    hintType = g_hud_hint_types.COMMON
    isHideOnWatchedHeroChanged = true
    locId = "hints/sm_look_into_periscope"
    showEvent = "hint:sm_look_into_periscope"
    hideEvent = "hint:sm_look_into_periscope:hide"
    shortcuts = "ID_TOGGLE_VIEW_SUBMARINE"
    isVerticalAlignText = true
    uid = 11255
    totalCount = 1
    secondsOfForgetting = 7 * (3600 * 24)
  }
  SM_HOW_TO_CHANGE_TORPEDO_SIGHT = {
    hintType = g_hud_hint_types.NAVAL_TOP
    isHideOnWatchedHeroChanged = true
    shortcuts = "ID_SUBMARINE_TORPEDO_COURSE_TOGGLE"
    showEvent = "hint:sm_how_to_change_torpedo_sight"
    locId = "hints/sm_how_to_change_torpedo_sight"
    lifeTime = 7.0
    uid = 11249
    totalCount=2
    secondsOfForgetting=7*(3600*24)
    hintTopImages = [
      { src = "!#ui/gameuiskin#torpedo_sight_solution.avif", caption = "hints/sm_automatic" }
      { src = "!#ui/gameuiskin#torpedo_sight.avif", caption = "hints/sm_manual" }
    ]
    isVerticalAlignText = true
  }

  SM_SEARCH_FOR_NOISE_SOURCE = {
    showEvent = "hint:sm_search_for_noise_source"
    hideEvent = "hint:sm_search_for_noise_source:hide"
    locId = "hints/sm_search_for_noise_source"
    uid = 11250
    totalCount=1
    secondsOfForgetting=7*(3600*24)
    hintTopImages = [
      { src = "!#ui/gameuiskin#look_for_noise_markers.avif", size = "0.2@shHud" }
    ]
    isVerticalAlignText = true
  }
  SM_USE_HYDROPHONE = {
    showEvent = "hint:sm_use_hydrophone"
    hideEvent = "hint:sm_use_hydrophone:hide"
    locId = "hints/sm_use_hydrophone"
    shortcuts = "ID_SHIP_TOGGLE_HYDROPHONE_MODE"
    hintTopImages = [
      { src = "!#ui/gameuiskin#sub_hydrophone.avif", size = "1@hudActionBarItemSize" }
    ]
    isVerticalAlignText = true
  }
  SM_INSPECT_NOISE_SOURCE = {
    showEvent = "hint:sm_inspect_noise_source"
    hideEvent = "hint:sm_inspect_noise_source:hide"
    locId = "hints/sm_inspect_noise_source"
    hintTopImages = [
      { src = "!#ui/gameuiskin#inspect_the_noise_source.avif", size = "0.15@shHud" }
    ]
    isVerticalAlignText = true
  }
  SM_HYDROPHONE_HOLD = {
    locId = "hints/sm_hydrophone_hold"
    showEvent = "hint:sm_hydrophone_hold"
    hideEvent = "hint:sm_hydrophone_hold:hide"
    getLocParams = getShipFireLocParams
    isVerticalAlignText = true
  }
  SM_HYDROPHONE_TUNE = {
    locId = "hints/sm_hydrophone_tune"
    showEvent = "hint:sm_hydrophone_tune"
    hideEvent = "hint:sm_hydrophone_tune:hide"
    getLocParams = getShipFireLocParams
    isVerticalAlignText = true
  }
  SM_HYDROPHONE_RELEASE = {
    locId = "hints/sm_hydrophone_release"
    showEvent = "hint:sm_hydrophone_release"
    hideEvent = "hint:sm_hydrophone_release:hide"
    getLocParams = getShipFireLocParams
    isVerticalAlignText = true
  }
  SM_HYDROPHONE_WAIT = {
    locId = "hints/sm_hydrophone_wait"
    showEvent = "hint:sm_hydrophone_wait"
    hideEvent = "hint:sm_hydrophone_wait:hide"
    isVerticalAlignText = true
  }
  SM_HYDROPHONE_LAUNCH = {
    locId = "hints/sm_hydrophone_launch"
    showEvent = "hint:sm_hydrophone_launch"
    hideEvent = "hint:sm_hydrophone_launch:hide"
    shortcuts = "ID_SUBMARINE_WEAPON_TORPEDOES"
    isVerticalAlignText = true
  }

  SHIP_SONAR_USE_PASSIVE = {
    hintType = g_hud_hint_types.NAVAL_TOP
    isHideOnWatchedHeroChanged = true
    showEvent = "hint:ship_sonar_use_passive"
    locId = "hints/ship_sonar_use_passive"
    lifeTime = 5.0
    uid = 11251
    totalCount=2
    secondsOfForgetting=7*(3600*24)
    hintTopImages = [
      { src = "!#ui/gameuiskin#sonar_indicator.avif", size = "0.08@shHud" }
    ]
    isVerticalAlignText = true
  }
  SHIP_SONAR_USE_ACTIVE = {
    hintType = g_hud_hint_types.NAVAL_TOP
    locId = "hints/ship_sonar_use_active"
    showEvent = "hint:ship_sonar_use_active"
    hideEvent = "hint:ship_sonar_use_active:hide"
    shortcuts = "ID_SHIP_SWITCH_ACTIVE_SONAR"
    uid = 11258
    totalCount = 1
    secondsOfForgetting = 7 * (3600 * 24)
    hintTopImages = [
      { src = "!#ui/gameuiskin#sonar_indicator.avif", size = "0.08@shHud" }
    ]
    isVerticalAlignText = true
  }
  SHIP_SONAR_SEARCH_ECHO = {
    hintType = g_hud_hint_types.NAVAL_TOP
    locId = "hints/ship_sonar_search_echo"
    showEvent = "hint:ship_sonar_search_echo"
    hideEvent = "hint:ship_sonar_search_echo:hide"
    isVerticalAlignText = true
  }
  SHIP_SONAR_SEND_PING = {
    hintType = g_hud_hint_types.NAVAL_TOP
    locId = "hints/ship_sonar_send_ping"
    showEvent = "hint:ship_sonar_send_ping"
    hideEvent = "hint:ship_sonar_send_ping:hide"
    getLocParams = getShipFireLocParams
    isVerticalAlignText = true
  }
  SHIP_SONAR_LOCK_TARGET = {
    hintType = g_hud_hint_types.NAVAL_TOP
    locId = "hints/ship_sonar_lock_target"
    showEvent = "hint:ship_sonar_lock_target"
    hideEvent = "hint:ship_sonar_lock_target:hide"
    shortcuts = "ID_LOCK_TARGET"
    isVerticalAlignText = true
  }
  SHIP_SONAR_CHANGE_VIEW = {
    hintType = g_hud_hint_types.NAVAL_TOP
    locId = "hints/ship_sonar_change_view"
    showEvent = "hint:ship_sonar_change_view"
    hideEvent = "hint:ship_sonar_change_view:hide"
    isVerticalAlignText = true
  }

  SHIP_DEPTH_CHARGE_SALVO = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:ship_depth_charge_salvo"
    locId = "hints/ship_depth_charge_salvo"
    lifeTime = 5.0
    totalCount=2
    isHideOnWatchedHeroChanged = true
  }


  SACLOS_GUIDANCE_MODE_AUTO = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:saclos_guidance_mode_auto"
    locId = "hints/saclos_guidance_mode_auto"
    hideEvent = "hint:saclos_guidance_mode_direct"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }
  SACLOS_GUIDANCE_MODE_DIRECT = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:saclos_guidance_mode_direct"
    locId = "hints/saclos_guidance_mode_direct"
    hideEvent = "hint:saclos_guidance_mode_lead"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }
  SACLOS_GUIDANCE_MODE_LEAD = {
    hintType = g_hud_hint_types.COMMON
    showEvent = "hint:saclos_guidance_mode_lead"
    locId = "hints/saclos_guidance_mode_lead"
    hideEvent = "hint:saclos_guidance_mode_auto"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
  }


  SUBMARINE_CANT_DIVE = {
    hintType = g_hud_hint_types.REPAIR
    locId     = "hints/submarine_cant_dive"
    showEvent = "hint:submarine_cant_dive"
    lifeTime = 5.0
    isHideOnWatchedHeroChanged = true
    shouldBlink = true
  }

  SUBMARINE_CANT_SUBMERGE_TANKS_DESTROYED = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/submarine_cant_submerge_tanks_destroyed"
    showEvent = "hint:submarine_cant_submerge_tanks_destroyed"
    lifeTime = 5.0
    totalCount = 2
  }

  SUBMARINE_CANT_SURFACE_ONLY_EMERGENCY = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/submarine_cant_surface_only_emergecy"
    showEvent = "hint:submarine_cant_surface_only_emergecy"
    lifeTime = 5.0
    totalCount = 2
  }

  SUBMARINE_FULL_REPAIR_ONLY_ON_SURFACE = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/submarine_full_repair_only_on_surface"
    showEvent = "hint:submarine_full_repair_only_on_surface"
    lifeTime = 5.0
    totalCount = 2
  }

  RAGE_SCANNER_ACTIVE = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/rage_scanner_active"
    showEvent = "hint:rage_scanner_active"
    lifeTime = 5.0
    totalCount=2
    isHideOnWatchedHeroChanged = true
  }

  RANGEFINDER_DAMAGED = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/rangefinder_damaged"
    showEvent = "hint:rangefinder_damaged"
    lifeTime = 5.0
  }

  NIGHT_VISION_DAMAGED = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/night_vision_damaged"
    showEvent = "hint:night_vision_damaged"
    lifeTime = 5.0
  }

  AUTOLOADER_DAMAGED = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/autoloader_damaged"
    showEvent = "hint:autoloader_damaged"
    lifeTime = 5.0
  }

  BACKUP_MANUAL_LOADING = {
    hintType = g_hud_hint_types.COMMON
    locId     = "hints/backup_manual_loading"
    showEvent = "hint:backup_manual_loading"
    lifeTime = 5.0
  }

  KILL_STREAK_SAFE_EXIT = {
    hintType = g_hud_hint_types.COMMON
    getLocId = function(_hintData) {
      return getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER
        || getHudUnitType() == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
          ? "hints/kill_streak_safe_exit_helicopter"
          : "hints/kill_streak_safe_exit"
    }
    showEvent = "hint:kill_streak_safe_exit"
  }

  KILL_STREAK_REWARD = {
    getHintNestId = @() "reward_hints"
    getLocId = @(hintData) $"hints/kill_streak_reward_{hintData.streakType}"
    getLocParams = @(hintData) { points = hintData.points }
    showEvent = "hint:kill_streak_reward"
    lifeTime = 5.0
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
  }

  AIRCRAFT_HAS_BOOSTERS = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData.isOnGround ? "hints/aircraft_has_boosters_ground" : "hints/aircraft_has_boosters_air"
    showEvent = "hint:aircraft_has_boosters"
    shortcuts = "ID_IGNITE_BOOSTERS"
    lifeTime = 15.0
    isHideOnDeath = @(_eventData) false
  }

  SHIP_COVER_DESTROYED = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    locId = "hints/cover_destroyed"
    showEvent = "hint:cover_destroyed:show"
    lifeTime = 5.0
  }

  AMMO_USED_EXIT_ZONE = {
    hintType = g_hud_hint_types.MISSION_ACTION_HINTS
    showEvent = "hint:ammo_used_exit_zone:show"
    function getText(_hintData, _locParams) {
      let misBlk = DataBlock()
      get_current_mission_desc(misBlk)
      local text = loc("hints/ammo_used_exit_zone")
      if (misBlk?.shouldReturnSpawnCostInExitZone)
        text = $"{text}\n{loc("hints/return_spawn_cost_exit_zone")}"
      if ((misBlk?.returnSpawnScorePartInExitZone ?? 0) == 1)
        text = $"{text}\n{loc("hints/return_spawn_score_full_exit_zone")}"
      else if ((misBlk?.returnSpawnScorePartInExitZone ?? 0) > 0)
        text = $"{text}\n{loc("hints/return_spawn_score_partial_exit_zone")}"

      return text
    }
    lifeTime = 15.0
    isHideOnWatchedHeroChanged = true
  }

  NET_WARNING_HINT = {
    hintType = g_hud_hint_types.WARNING_HINTS
    getText = @(eventData, _) eventData.text
    toggleHint = [
      "warn:net_slow",
      "warn:net_unresponsive"
    ]
    isHideOnDeath = @(_eventData) false
    shouldBlink = true
  }

  GENERAL_WARNING_HIT = {
    hintType = g_hud_hint_types.WARNING_HINTS
    getText = @(eventData, _) eventData.text
    toggleHint = [
      "warn:crit_airbrake",
      "warn:crit_flutter",
      "warn:high_engine_rpm",
      "warn:low_main_rotor_rpm",
      "warn:main_rotor_vortex_ring",
      "warn:tail_rotor_vortex_ring",
      "warn:art_warning",
      "warn:missile_warning",
      "warn:gun_breech_malfunction",
      "warn:gun_barrel_malfunction",
      "warn:rocket_launcher_malfunction",
      "warn:too_heavy_for_vtol",
      "warn:laser_warning",
      "warn:owned_unit_dead",
      "warn:visible_by_zone",
      "warn:crit_speed",
      "warn:stamina_loose_control",
      "warn:follow_the_path"
    ]
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_RETURN_TO_ZONE = {
    hintType = g_hud_hint_types.WARNING_HINTS
    getText = @(eventData, _) eventData.text
    toggleHint = ["warn:return_to_zone"]
    shouldBlink = true
  }

  WARNING_CUSTOM = {
    hintType = g_hud_hint_types.WARNING_HINTS
    getText = @(eventData, _) eventData.text
    toggleHint = ["warn:custom"]
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_FLAPS = {
    hintType = g_hud_hint_types.WARNING_HINTS
    locId = "HUD_CRIT_FLAPS"
    toggleHint = ["warn:crit_flaps"]
    shortcuts = "ID_FLAPS"
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_GEAR = {
    hintType = g_hud_hint_types.WARNING_HINTS
    locId = "HUD_CRIT_GEARS"
    toggleHint = ["warn:crit_gears"]
    shortcuts = "ID_GEAR"
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_FLAPS_TAKEOFF = {
    hintType = g_hud_hint_types.WARNING_HINTS
    locId = "HUD_SET_TAKEOFF_FLAPS_FOR_TAKEOFF"
    toggleHint = ["warn:set_takeoff_flaps_for_takeoff"]
    shortcuts = "ID_FLAPS"
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_COCKPIT_DOOR = {
    hintType = g_hud_hint_types.WARNING_HINTS
    locId = "HUD_CRIT_COCKPIT_DOOR"
    toggleHint = ["warn:crit_cockpit_door"]
    shortcuts = "ID_TOGGLE_COCKPIT_DOOR"
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_OVERLOAD = {
    hintType = g_hud_hint_types.WARNING_HINTS
    getText = @(eventData, _) "".concat(loc("HUD_DANGEROUS_OVERLOAD")," ", eventData?.val ?? "", loc("HUD_CRIT_OVERLOAD_G"))
    toggleHint = ["warn:danger_overload"]
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_OVERLOAD_CRIT = {
    hintType = g_hud_hint_types.WARNING_HINTS
    getText = @(eventData, _) "".concat(loc("HUD_CRIT_OVERLOAD")," ", eventData?.val ?? "", loc("HUD_CRIT_OVERLOAD_G"))
    toggleHint = ["warn:crit_overload"]
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  WARNING_ROYAL_AREA = {
    hintType = g_hud_hint_types.WARNING_HINTS
    toggleHint = ["warn:royal_area"]
    buildText = @(data) data.text
    
    getHintMarkupParams = @(data) g_hud_hints._getHintMarkupParams.call(this, data)
      .__update(data.isShrinkZone ? {} : { style = "hudHintCommon" })
    shouldBlink = true
    isAllowedByDiff = { [g_difficulty.SIMULATOR.name] = false }
  }

  MANUAL_SENSOR_TILT_CONTROL = {
    hintType  = g_hud_hint_types.REPAIR
    locId     = "hints/manual_sensor_tilt_control"
    showEvent = "hint:manual_sensor_tilt_control"
    lifeTime  = 5.0
  }

  MINE_THE_WALL = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/miningWall"
    showEvent = "hint:human_mine_the_wall_show"
    hideEvent = "hint:human_mine_the_wall_hide"
    shortcuts = "ID_HUMAN_USE"
  }

  PLANT_SITE_PLANT = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/plantSitePlant"
    showEvent = "hint:plant_site_plant:show"
    hideEvent = "hint:plant_site_plant:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  PLANT_SITE_DEFUSE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/plantSiteDefuse"
    showEvent = "hint:plant_site_defuse:show"
    hideEvent = "hint:plant_site_defuse:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  REANIMATION_AVAILABLE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/reanimationAvailable"
    showEvent = "hint:reanimation_available_show"
    hideEvent = "hint:reanimation_available_hide"
    shortcuts = "ID_HUMAN_USE"
  }

  DECLINE_REANIMATION = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/declineReanimation"
    showEvent = "hint:decline_reanimation_tip_show"
    hideEvent = "hint:decline_reanimation_tip_hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ASK_FOR_REANIMATION = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/askForReanimation"
    showEvent = "hint:ask_for_reanimation_show"
    hideEvent = "hint:ask_for_reanimation_hide"
    shortcuts = "ID_HUMAN_ASK_FOR_REANIMAION"
  }

  HUMAN_HOLD_BREATH = {
    hintType = g_hud_hint_types.INFANTRY_CROSSHAIR
    locId    = "hint/hold_breath_to_aim"
    showEvent = "hint:human_hold_breath_show"
    hideEvent = "hint:human_hold_breath_hide"
    shortcuts = "ID_HUMAN_HOLD_BREATH"
    isVerticalAlignText = true
  }

  HUMAN_CHANGE_SCOPE = {
    hintType = g_hud_hint_types.INFANTRY_CROSSHAIR
    locId    = "hint/next_variable_zoom_tip"
    showEvent = "hint:human_change_scope_show"
    hideEvent = "hint:human_change_scope_hide"
    shortcuts = "ID_HUMAN_NEXT_ZOOM"
    isVerticalAlignText = true
  }

  BIPOD_FOCUS = {
    hintType = g_hud_hint_types.INFANTRY_CROSSHAIR
    locId    = "hint/bipod_focus"
    showEvent = "hint:bipod_focus:show"
    hideEvent = "hint:bipod_focus:hide"
    shortcuts = "ID_HUMAN_AIM"
    isVerticalAlignText = true
  }

  BOLT_ACTION_OBSERVE = {
    hintType = g_hud_hint_types.INFANTRY_CROSSHAIR
    locId    = "hint/bolt_action_observe"
    showEvent = "hint:bolt_action_observe_show"
    hideEvent = "hint:bolt_action_observe_hide"
    shortcuts = "ID_HUMAN_SHOOT"
    isVerticalAlignText = true
  }

  HUMAN_CHANGE_GRENADE_SIGHT = {
    hintType = g_hud_hint_types.INFANTRY_CROSSHAIR
    locId    = "hint/change_grenade_launcher_sight"
    showEvent = "hint:human_change_grenade_sight_show"
    hideEvent = "hint:human_change_grenade_sight_hide"
    shortcuts = ["ID_HUMAN_SIGHT_NEXT", "ID_HUMAN_SIGHT_PREV"]
    isVerticalAlignText = true
  }

  SOLDIER_SWITCH_ALREADY_UNDER_CONTROL = {
    hintType  = g_hud_hint_types.COMMON
    locId     =  "hint/soldier_switch_already_under_control"
    showEvent = "hint:soldier_switch_already_under_control"
    lifeTime  = 1.0
  }

  SOLDIER_SWITCH_NOT_ACTIVE = {
    hintType  = g_hud_hint_types.COMMON
    locId     =  "hint/soldier_switch_not_active"
    showEvent = "hint:soldier_switch_not_active"
    lifeTime  = 1.0
  }

  SOLDIER_SWITCH_WRONG_INDEX = {
    hintType  = g_hud_hint_types.COMMON
    locId     =  "hint/soldier_switch_wrong_index"
    showEvent = "hint:soldier_switch_wrong_index"
    lifeTime  = 1.0
    getLocParams = @(hintData) {
      numSoldiers = hintData.numSoldiers
    }
  }

  GUNS_NEEDS_BIPOD = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/gun_needs_bipod"
    showEvent = "hint:gun_needs_bipod"
    lifeTime  = 2.0
  }

  PLACE_BIPOD = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hints/place_bipod"
    showEvent = "hint:human_place_bipod:show"
    hideEvent = "hint:human_place_bipod:hide"
    shortcuts = "ID_HUMAN_BIPODTOGGLE"
  }

  CHANGE_BIPOD_MOUNT_POINT = {
    hintType = g_hud_hint_types.INFANTRY_CROSSHAIR
    isVerticalAlignText = true
    locId    = "hints/change_bipod_mount_point"
    showEvent = "hint:human_change_bipod_mount_point:show"
    hideEvent = "hint:human_change_bipod_mount_point:hide"
    shortcuts = "ID_HUMAN_CHANGE_BIPOD_MOUNT_POINT"
  }

  DRONE_COOLDOWN_FOR_LAUNCH = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/cooldown_for_launch"
    showEvent = "hint:drone/cooldown_for_launch"
    lifeTime  = 3.0
    getLocParams = @(hintData) {
      seconds = hintData.seconds
    }
  }

  DRONE_SWITCH_CONTROL_MODE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone_switch_control_mode"
    showEvent = "hint:drone_switch_control_mode"
    shortcuts = "ID_CONTROL_MODE_HUMAN_UAV"
    lifeTime  = 5.0
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
  }

  DRONE_SWITCH_CAMERA_TYPE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone_switch_camera_type"
    showEvent = "hint:drone_switch_camera_type"
    shortcuts = "ID_TOGGLE_VIEW_HUMAN_UAV"
    lifeTime  = 5.0
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
  }

  DRONE_CONTROL_YAW = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "controls/human_uav_yaw"
    showEvent = "hint:drone_switch_camera_type"
    shortcuts = "human_uav_yaw"
    lifeTime  = 5.0
    isHideOnDeath = @(_eventData) true
    isHideOnWatchedHeroChanged = false
  }

  DRONE_RESPAWN_IS_MISSING = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/respawn_is_missing"
    showEvent = "hint:drone/respawn_is_missing"
    lifeTime  = 3.0
  }

  DRONE_BLEEDING_WARNING = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/bleeding_warning"
    showEvent = "hint:drone/bleeding_warning"
    lifeTime  = 3.0
  }

  DRONE_NO_LAUNCHES_AVAILABLE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/no_launches_remaining"
    showEvent = "hint:drone/no_launches_remaining"
    lifeTime  = 3.0
  }

  DRONE_NOT_AVAILABLE_IN_MISSION = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/not_availble_in_mission"
    showEvent = "hint:drone/not_availble_in_mission"
    lifeTime  = 3.0
  }

  DRONE_LOST_SIGNAL = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/lost_signal"
    showEvent = "hint:drone/lost_signal"
    lifeTime  = 3.0
  }

  DRONE_OUT_OF_AREA = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/out_of_area"
    showEvent = "hint:drone/out_of_area"
    lifeTime  = 3.0
  }

  DRONE_NEAR_AREA_BORDER = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/near_area_border"
    showEvent = "hint:drone/near_area_border"
    lifeTime  = 3.0
  }

  DRONE_WEAK_SIGNAL = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/drone/weak_signal"
    showEvent = "hint:drone/weak_signal:show"
    hideEvent = "hint:drone/weak_signal:hide"
  }

  DRONE_EW_INTERFERENCE = {
    hintType  = g_hud_hint_types.WARNING_HINTS
    locId     = "hints/drone/ew_interference"
    showEvent = "hint:drone/ew_interference:show"
    hideEvent = "hint:drone/ew_interference:hide"
  }

  HANDS_FULL = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/humanHandsFull"
    showEvent = "hint:human_hands_full:show"
    lifeTime  = 3.0
  }

  USEFUL_BOX_COOLDOWN_FOR_USE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/resupply/cooldown_for_use"
    showEvent = "hint:resupply/cooldown_for_use"
    lifeTime  = 3.0
    getLocParams = @(hintData) {
      seconds = hintData.seconds
    }
  }

  USEFUL_BOX_EMPTY = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/resupply/useful_box_empty"
    showEvent = "hint:resupply/useful_box_empty:show"
    hideEvent = "hint:resupply/useful_box:hide"
  }

  USEFUL_BOX_ENEMY = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/resupply/enemy_crate"
    showEvent = "hint:resupply/enemy_crate"
    lifeTime  = 3.0
  }

  MEDIC_BOX_USE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hints/resupply/medkit_box_refill"
    showEvent = "hint:resupply/medkit_box_refill:show"
    hideEvent = "hint:resupply/useful_box:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  EXPLOSIVE_BOX_USE = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData?.price != null ? "hints/resupply/paid_explosive_box_refill" : "hints/resupply/explosive_box_refill"
    getLocParams = @(hintData) { price = hintData?.price }
    showEvent = "hint:resupply/explosive_box_refill:show"
    hideEvent = "hint:resupply/useful_box:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  AMMO_BOX_USE = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData?.price != null ? "hints/resupply/paid_ammo_box_refill" : "hints/resupply/ammo_box_refill"
    getLocParams = @(hintData) { price = hintData?.price }
    showEvent = "hint:resupply/ammo_box_refill:show"
    hideEvent = "hint:resupply/useful_box:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ARMOR_BOX_USE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hints/resupply/armor_box_refill"
    showEvent = "hint:resupply/armor_box_refill:show"
    hideEvent = "hint:resupply/useful_box:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ITEM_IS_FULL = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/resupply/medkit_box_item_is_full"
    showEvent = "hint:resupply/medkit_box_item_is_full"
    lifeTime  = 3.0
  }

  AMMO_FULL = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/resupply/ammo_full"
    showEvent = "hint:resupply/ammo_full"
    lifeTime  = 3.0
  }

  BUILD_THE_WALL = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/reassemblingWall"
    showEvent = "hint:human_build_the_wall_show"
    hideEvent = "hint:human_build_the_wall_hide"
    shortcuts = "ID_HUMAN_USE_ALT"
  }

  ACTION_USE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanUse"
    showEvent = "hint:human_use_action:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_THROW_BACK = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanThrowBack"
    showEvent = "hint:human_throw_back:show"
    hideEvent = "hint:human_throw_back:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_PICK_UP = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanPickUp"
    showEvent = "hint:human_use_pick_up:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_PICK_UP_WEAPON_AMMO = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanPickUpWeaponAmmo"
    showEvent = "hint:human_use_pick_up_weapon_ammo:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_SWITCH_WEAPONS = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanSwitchWeapons"
    showEvent = "hint:human_use_switch_weapons:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_OPEN_DOOR = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanOpenDoor"
    showEvent = "hint:human_use_open_door:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_CLOSE_DOOR = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanCloseDoor"
    showEvent = "hint:human_use_close_door:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_OPEN_WINDOW = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanOpenWindow"
    showEvent = "hint:human_use_open_window:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ACTION_CLOSE_WINDOW = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanCloseWindow"
    showEvent = "hint:human_use_close_window:show"
    hideEvent = "hint:human_use_action:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  NEXT_SOLDIER_AFTER_DEATH = {
    hintType  = g_hud_hint_types.COMMON
    shouldBlink = true
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = false
    locId     = "hint/squad/next_soldier_after_death"
    showEvent = "hint:squad:next_soldier_after_death_show"
    hideEvent = "hint:squad:next_soldier_after_death_hide"
    shortcuts = "ID_HUMAN_NEXT_AFTER_DEATH"
  }

  MEDKIT_USAGE = {
    hintType  = g_hud_hint_types.ACTIONBAR
    shouldBlink = true
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = true
    locId     = "hint/medkitUsage"
    showEvent = "hint:human_medkit_hint_show"
    hideEvent = "hint:human_medkit_hint_hide"
    shortcuts = "ID_HUMAN_USE_MEDKIT"
    lifeTime  = 25.0
  }

  STOP_BLEEDING = {
    hintType  = g_hud_hint_types.ACTIONBAR
    shouldBlink = true
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = true
    locId     = "hint/bleeding_tip"
    showEvent = "hint:bleeding_tip_show"
    hideEvent = "hint:bleeding_tip_hide"
    shortcuts = "ID_HUMAN_USE_MEDKIT"
    lifeTime  = 25.0
  }

  STOP_BLEEDING_TOURNIQUET = {
    hintType  = g_hud_hint_types.ACTIONBAR
    shouldBlink = true
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = true
    locId     = "hint/tourniquetUsage"
    showEvent = "hint:bleeding_tourniquet_tip_show"
    hideEvent = "hint:bleeding_tourniquet_tip_hide"
    shortcuts = "ID_HUMAN_USE_MEDKIT"
    lifeTime  = 25.0
  }

  STOP_BURNING = {
    hintType  = g_hud_hint_types.ACTIONBAR
    shouldBlink = true
    isHideOnDeath = @(_eventData) false
    isHideOnWatchedHeroChanged = true
    locId     = "hint/burning_tip"
    showEvent = "hint:burning_tip:show"
    hideEvent = "hint:burning_tip:hide"
    shortcuts = "ID_HUMAN_USE_MEDKIT"
    lifeTime  = 25.0
  }

  NO_ALIVE_SQUADMATES = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/context_command/no_alive_squadmates"
    showEvent = "hint:context_command/no_alive_squadmates"
    lifeTime  = 5.0
  }

  SOLDIER_REPORTS_FAILED_TO_THROW_GRENADE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/squad_orders/soldier_reports_failed_to_throw_grenade"
    showEvent = "hint:squad_orders/soldier_reports_failed_to_throw_grenade"
    lifeTime  = 5.0
  }

  ALL_ORDERS_CANCELED = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/context_command/all_orders_canceled"
    showEvent = "hint:context_command/all_orders_canceled"
    lifeTime  = 5.0
  }

  PERSONAL_CONTEXT_COMMAND_CANCELED_TOO_FAR = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/personal_context_command_canceled/too_far"
    showEvent = "hint:personal_context_command_canceled/too_far"
    lifeTime  = 5.0
  }

  SQUAD_ORDERS_NO_WAY_TO_THROW_GRENADE_NOBODY_CAN_REACH = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/squad_orders/no_way_to_throw_grenade_nobody_can_reach"
    showEvent = "hint:squad_orders/no_way_to_throw_grenade_nobody_can_reach"
    lifeTime  = 5.0
  }

  PERSONAL_ORDER_CANCELED = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hint/context_command/personal_order_canceled"
    showEvent = "hint:context_command/personal_order_canceled"
    lifeTime  = 5.0
  }

  TAKE_DRIVER_SEAT = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanTakeDriverSeat"
    showEvent = "hint:human_take_driver_seat:show"
    hideEvent = "hint:human_take_driver_seat:hide"
    shortcuts = "ID_HUMAN_DRIVER_SEAT"
  }

  LEAVE_VEHICLE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanLeaveVehicle"
    showEvent = "hint:human_leave_vehicle:show"
    hideEvent = "hint:human_leave_vehicle:hide"
    lifeTime = 5.0
    shortcuts = "ID_HUMAN_USE"
  }

  SUPPLY_BUY_TRANSPORT = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplyBuyTransport"
    showEvent = "hint:supply_buy_transport:show"
    hideEvent = "hint:supply_buy_transport:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  SUPPLY_BUY_TRANSPORT_ON_SPAWN = {
    hintType = g_hud_hint_types.COMMON
    locId = "hint/supplyBuyTransportOnSpawn"
    showEvent = "hint:supply_buy_transport_on_spawn"
    delayTime = 0.5
    lifeTime = 5.0
    totalCount = 3
    uid = 11252
    getLocParams = @(_hintData) {
      terminalIcon = g_hint_tag.IMAGE.makeFullTag({ image = "#ui/gameuiskin#supply_laptop_icon_bw.svg", sizeStyle = "small" })
    }
  }

  SUPPLY_NOT_ENOUGH_SCORE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplyNotEnoughScore"
    showEvent = "hint:supply/not_enough_score"
    lifeTime = 3.0
  }

  VEHICLE_LOCKED = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/vehicle/lockUse"
    showEvent = "hint:vehicle/lockUse"
    lifeTime = 3.0
    function getText(data, _locParams) {
      let ownerUserId = data?.ownerUserId
      let locIdWithOwner = "hint/vehicle/lockUseWithOwner"
      if (ownerUserId != null && doesLocTextExist(locIdWithOwner)) {
        let ownerName = buildMplayerName(get_mplayer_by_userid(ownerUserId), false, false)
        if (ownerName != "")
          return loc(locIdWithOwner, { ownerName })
      }
      return loc(this.locId)
    }
  }

  SUPPLY_SPAWN_BLOCKED = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplySpawnBlocked"
    showEvent = "hint:supply/spawn_blocked"
    lifeTime = 3.0
  }

  SUPPLY_LOADED = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplyLoaded"
    showEvent = "hint:supply/loaded"
    lifeTime = 3.0
  }

  SUPPLY_UNLOADED = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplyUnloaded"
    showEvent = "hint:supply/unloaded"
    lifeTime = 3.0
  }

  GARRISON_HOLDS_ZONE = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/garrison/clear_garrison"
    showEvent = "hint:garrison/clear_garrison:show"
    hideEvent = "hint:garrison/clear_garrison:hide"
  }

  GARRISON_CLEARED = {
    hintType  = g_hud_hint_types.COMMON
    locId     = "hints/garrison/garrison_cleared"
    showEvent = "hint:garrison/garrison_cleared:show"
    hideEvent = "hint:garrison/garrison_cleared:hide"
    lifeTime  = 10.0
  }

  SUPPLY_UNDER_FIGHT = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplyUnderFight"
    showEvent = "hint:supply/under_fight"
    lifeTime = 3.0
  }

  SUPPLY_NODE_FULL = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/supplyNodeFull"
    showEvent = "hint:supply/node_full"
    lifeTime = 3.0
    getLocParams = @(hintData) { points = hintData.points }
  }

  HQ_STRIKE_LAUNCHED_ALLY = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/hqStrikeLaunchedAlly"
    showEvent = "hint:hq_strike/launched_ally"
    lifeTime = 5.0
  }

  HQ_STRIKE_LAUNCHED_ENEMY = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/hqStrikeLaunchedEnemy"
    showEvent = "hint:hq_strike/launched_enemy"
    lifeTime = 5.0
    getLocParams = @(hintData) { zone = hintData.zone }
  }

  HQ_STRIKE_CANCELLED = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/hqStrikeCancelled"
    showEvent = "hint:hq_strike/cancelled"
    lifeTime = 5.0
  }

  HQ_STRIKE_UNDER_ATTACK = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/hqStrikeUnderAttack"
    showEvent = "hint:hq_strike/under_attack"
    lifeTime = 3.0
  }

  SECTOR_CANNOT_CAPTURE = {
    hintType = g_hud_hint_types.COMMON
    getLocId = @(hintData) hintData?.strongpoint ? "hint/sectorCannotCaptureStrongpoint" : "hint/sectorCannotCapture"
    showEvent = "hint:sector/cannot_capture"
    lifeTime = 5.0
  }

  STRONGPOINT_CANNOT_CAPTURE = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/strongpointCannotCapture"
    showEvent = "hint:strongpoint/cannot_capture:show"
    hideEvent = "hint:strongpoint/cannot_capture:hide"
  }

  ENTER_DRIVER_SEAT = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanEnterDriverSeat"
    showEvent = "hint:human_enter_driver_seat:show"
    hideEvent = "hint:human_enter_driver_seat:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  ENTER_PASSENGER_SEAT = {
    hintType = g_hud_hint_types.COMMON
    locId    = "hint/humanEnterPassengerSeat"
    showEvent = "hint:human_enter_passenger_seat:show"
    hideEvent = "hint:human_enter_passenger_seat:hide"
    shortcuts = "ID_HUMAN_USE"
  }

  DRONE_ENTER_ORBITING_MODE = {
    hintType = g_hud_hint_types.COMMON
    getLocParams = @(_eventData) {roll = getAxisShortCutLoc("ailerons"), pitch = getAxisShortCutLoc("elevator")}
    locId     = "hints/drone_orbit_mode_controls"
    showEvent = "hint:drone_enter_orbiting_mode"
    hideEvent = "hint:drone_leave_orbiting_mode"
    lifeTime  = 8.0
    isHideOnWatchedHeroChanged = true
  }

  DRONE_ORBITING_CTRL_HINTS_COUNTER = {
    showEvent = "hint:drone_orbiting_ctrl_hints_counter"
    totalCount = 3
    secondsOfForgetting = 90*(3600*24)
    uid = 11247
  }

  ALL_LAUNCHERS_DEAD = {
    locId = "hints/all_launcher_units_dead"
    showEvent = "hint:all_launchers_destroyed:show"

    selfRemove = true
    isVerticalAlignText = true
    buildText = function (data) {
      return " ".concat(g_hud_hints._buildText.call(this, data), g_hint_tag.TIMER.makeFullTag())
    }
  }

  SENSOR_UNIT_DEAD = {
    locId = "hints/sensor_units_dead"
    showEvent = "hint:sensor_unit_destroyed:show"

    selfRemove = true
    isVerticalAlignText = true
    buildText = function (data) {
      return " ".concat(g_hud_hints._buildText.call(this, data), g_hint_tag.TIMER.makeFullTag())
    }
  }

  DEPLOY_LAUNCHER_TO_SHOOT = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/deploy_launcher_to_shoot"
    showEvent = "hint:deploy_launcher_to_shoot"
    selfRemove = true
    lifeTime = 5.0
  }

  ABSENT_SNIPER_VIEW = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/absent_sniper_view"
    showEvent = "hint:absent_sniper_view"
    selfRemove = true
    lifeTime = 5.0
  }

  SCOUT_OUT_OF_RANGE = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/scouting_out_of_range"
    showEvent = "hint:scouting_out_of_range:show"
    selfRemove = true
    lifeTime = 5.0
    getLocParams = @(hintData) {
      dist = hintData.dist
    }
  }

  GROUP_SENSORS_MODE = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/group_sensors_mode"
    showEvent = "hint:group_sensor_mode"
    selfRemove = true
    lifeTime = 2.0
    hideEvent = "hint:autonomous_sensor_mode"
    isHideOnWatchedHeroChanged = true
  }

  AUTONOMOUS_SENSORS_MODE = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/autonomous_sensor_mode"
    showEvent = "hint:autonomous_sensor_mode"
    selfRemove = true
    lifeTime = 2.0
    hideEvent = "hint:group_sensor_mode"
    isHideOnWatchedHeroChanged = true
  }

  MULTIFUNCTIONAL_MENU = {
    hintType = g_hud_hint_types.COMMON
    locId = "hotkeys/ID_SHOW_MULTIFUNC_WHEEL_MENU"
    showEvent = "hint:suggest_mfm:show"
    hideEvent = "hint:suggest_mfm:hide"
    shortcuts = "ID_SHOW_MULTIFUNC_WHEEL_MENU"
    lifeTime = 5.0
    delayTime = 2.0
    uid = 32
    maskId = 32
    totalCount = 3
    countIntervals = [{ timeInterval = 15 * 60 }]
  }

  ENABLE_SHELL_FPV_LOCK = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/enable_shell_fpv_lock"
    showEvent = "hint:enable_shell_fpv_lock:show"
    getShortcuts = @(_data)
      getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER ? "ID_TOGGLE_LOCK_SHELL_FPV_HELICOPTER"
      : "ID_TOGGLE_LOCK_SHELL_FPV"
    lifeTime = 5.0
    totalCount = 3
  }

  ENABLE_SHELL_FPV_CORRECTION = {
    hintType = g_hud_hint_types.COMMON
    locId = "hints/enable_shell_fpv_correction"
    showEvent = "hint:enable_shell_fpv_correction:show"
    getShortcuts = @(_data)
      getHudUnitType() == HUD_UNIT_TYPE.HELICOPTER ? "ID_TOGGLE_LOCK_SHELL_FPV_HELICOPTER"
      : "ID_TOGGLE_LOCK_SHELL_FPV"
    lifeTime = 5.0
    totalCount = 3
  }
},
function() {
  this.name = $"hint_{this.typeName.tolower()}"
  if (this.lifeTime > 0)
    this.selfRemove = true

  if (this.maskId >= 0)
    this.mask = 1 << this.maskId

  if (this.uid >= HINT_UID_LIMIT)
    log($"Hints: uid = {this.uid} has exceeded the uid limit {HINT_UID_LIMIT}.")
},
"typeName")

g_hud_hints.getByName <- function getByName(hintName) {
  return enums.getCachedType("name", hintName, this.cache.byName, this, this.UNKNOWN)
}

g_hud_hints.getByUid <- function getByUid(uid) {
  return enums.getCachedType("uid", uid, this.cache.byUid, this, this.UNKNOWN)
}


register_command(@(uid) resetHintShowCount(uid), "smart_hints.resetHintShowCount")
register_command(@(uid) logHintInformashionById(uid), "smart_hints.logHintByUid")
register_command(@(hintName) logHintInformashionByName(hintName), "smart_hints.logHintByName")

return {
  g_hud_hints
  getHintSeenCount
  getHintSeenTime
  increaseHintShowCount
  resetHintShowCount
  getHintByShowEvent
}