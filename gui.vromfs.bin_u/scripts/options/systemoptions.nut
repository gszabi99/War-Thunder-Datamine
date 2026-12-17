

import "%scripts/clientState/applyRendererSettingsChange.nut" as applyRendererSettingsChange
import "DataBlock" as DataBlock
import "regexp2" as regexp2
from "%scripts/utils/restartClient.nut" import applyRestartClient, canRestartClient
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings, NEED_SHOW_GRAPHICS_AA_SETTINGS_MODIFIED
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomEvent
from "%scripts/events/eventInfo.nut" import isVrModeAllowedInEvent
from "%scripts/missions/missionType.nut" import isHumanMission
from "%globalScripts/dataBlockExt.nut" import setBlkValueByPath, getBlkValueByPath, blkOptFromPath
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%globalScripts/systemConfig.nut" import getSystemConfigOption, setSystemConfigOption
from "blkGetters" import get_settings_blk
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "math" import round
from "string" import format, strip
from "graphicsOptions" import get_available_monitors, get_monitor_info, get_antialiasing_options, get_antialiasing_upscaling_options, get_supported_generated_frames, is_dynamic_mfg_supported, is_dx11_supported
  , is_dx12_supported, is_nvidia_gpu, is_amd_gpu, get_active_gfx_api, is_intel_gpu, getVideoModes, getDgsTexQuality
  , get_available_vsync_frequencies, get_video_memory_gb, is_dlss_nr_supported, is_dynamic_resolution_supported_by_driver
from "dagor.system" import get_primary_screen_info
from "debug.config" import was_screenshot_applied_to_config
from "%sqstd/datablock.nut" import eachBlock
from "eventbus" import eventbus_subscribe
from "dagor.localize" import doesLocTextExist
from "%sqstd/platform.nut" import is_win64, is_windows, is_linux, isPC, platformId, is_gdk
from "platform" import get_host_arch
from "%sqstd/globalState.nut" import hardPersistWatched
from "gameplayBinding" import isInFlight, isInHangar
from "%scripts/dagui_library.nut" import *
from "%scripts/dagui_natives.nut" import is_hdr_available, is_perf_metrics_available, is_low_latency_available, has_ray_query, is_direct_decals_available
from "app" import is_dev_version, get_config_name
from "%scripts/utils_sa.nut" import findNearest
from "%globalScripts/unitTypeConsts.nut" import *
from "types" import String, Function
from "%scripts/hud/hudExpoHelpers.nut" import isExpoActive
from "%scripts/missionBuilder/testFlightState.nut" import isTestFlightFromShowroom
let { has_enough_vram_for_rt = @() true } = require_optional("bvhSettings")
let unitTypes = require("%scripts/unit/unitTypesList.nut")



local mSettings = {}
local mShared = {}
local mSkipUI = false
local mBlk = null
local mHandler = null

local mView = null
let mCfgStartup = {}
local mCfgApplied = {}
local mCfgInitial = {}
local mCfgCurrent = {}
local mScriptValid = true
local mValidationError = ""
local mMaintainDone = false
let mCfgDiffs = {}
let mCfgCommon = {}
let mCfgDiffsCurrent = {} 
local mCfgDiffsInitial = {}
local mCfgDiffsApplied = {}

let mActiveTabTags = {}
const mMaxSliderSteps = 50

let riDistMulCapPct = round(100.0 * getBlkValueByPath(get_settings_blk(), "graphics/rendinstDistMulCap", 3.0)).tointeger()
local prevRtMode = null

const CONFIG_DIFF_PATH_PREFIX = "config_diff_"

let mQualityPresets = DataBlock()
mQualityPresets.load("%guiConfig/graphicsPresets.blk")

let isDx11Supported = hardPersistWatched("isDx11Supported", null)
let isDx12Supported = hardPersistWatched("isDx12Supported", null)
function initIsDxSupportedOnce() { 
  if (isDx11Supported.get() == null) {
    let is_dx11_sup = is_dx11_supported()
    isDx11Supported.set(is_dx11_sup)
  }
  if (isDx12Supported.get() == null) {
    let is_dx12_sup = is_dx12_supported()
    isDx12Supported.set(is_win64 && is_dx12_sup)
  }
}







let compModeGraphicsOptions = {
  qualityPresetsOptions = {
    texQuality        = { compMode = true }
    anisotropy        = { compMode = true }
    lastClipSize      = { compMode = true }
    compatibilityMode = { compMode = true }
    riGpuObjects      = { fullMode = false }
  }
  standaloneOptions = {
  }
}

let platformDependentOpts = {
  gfx_api = true
  resolution = true
  mode = true
  monitor = true
  vsync = true
}

const fpsUnlimitedVal = 0
const fpsUnlimitedTxt = "off"
const MIN_VMEM_FOR_MAX_AND_MOVIE_QUALITY = 4 

let initialGfxApi = get_active_gfx_api()
let fpsLimits = [30, 50, 60, 85, 100, 120, 144, 165, 180, 240, fpsUnlimitedVal]
let FALLBACK_RESOLUTIONS = [
  [ 1024, 768 ],
  [ 1280, 720 ],
  [ 1280, 1024 ],
  [ 1920, 1080 ],
  [ 2520, 1080 ],
  [ 2560, 1440 ],
  [ 3840, 1080 ],
  [ 3840, 2160 ],
].map(@(v) { resolution = $"{v[0]} x {v[1]}", w = v[0], h = v[1] })



let reloadSceneOptionIds = ["mode", "resolution", "enableVr"]

local mUiStruct = [
  {
    title = "options/display"
    hasTabs = true
    items = [
      "mode"
      "resolution"
      "vsync"
      "monitor"
      "fpsLimiter"
      "menuFpsLimiter"
      "dynamicResolutionEnabled"
      "dynamicResolutionTarget"
      "gfx_api"
      "backgroundScale"
      "antialiasingMode"
      "antialiasingdlssLegacyMode"
      "neuralRendering"
      "antialiasingUpscaling"
      "antialiasingSharpening"
      "anisotropy"
      "ssaa"
      "latency_nvidia"
      "latency_amd"
      "latency_intel"
      "frameGeneration"
    ]
  }
  {
    title = "options/dlss_quality"
    hasTabs = true
    items = [
      "graphicsQuality"
      "texQuality"
      "shadowQuality"
      "fxQuality"
      "fxDistortionStrength"
      "waterQuality"
      "waterEffectsQuality"
      "cloudsQuality"
      "panoramaResolution"
      "ssrQuality"
      "landquality"
      "ssaoQuality"
      "tireTracksQuality"
      "mirrorQuality"
      "giQuality"
      "physicsQuality"
      "displacementQuality"
      "volfogQuality"
      "grassQuality"
    ]
  }
  {
    title = "options/renderer"
    hasTabs = true
    items = [
      "rendinstDistMul"
      "rendinstExDistMul"
      "grassRadiusMul"
      "contactShadowsQuality"
      "bloomQuality"
      "advancedShore"
      "lastClipSize"
      "lenseFlares"
      "localTone"
      "lensDistortions"
      "crashDeformEnabled"
      "cameraInCamera"
    ]
  }
  {
    title = "options/rt"
    addTitleInfo = is_win64 && initialGfxApi != "dx12" ? "options/dx12_only" : null
    hasTabs = true
    items = [
      "rayTracing"
      "bvhDistance"
      "ptgi"
      "rtao"
      "rtsmQuality"
      "rtsm"
      "rtr"
      "rtrRes"
      "rtDecals"
      "rtrWater"
      "rtrWaterRes"
      "rtrTranslucent"
      "rayReconstruction"
    ]
  }
  {
    title = "options/vr"
    hasTabs = true
    items = [
      "enableVr"
      "vrMirror"
      "vrStreamerMode"
    ]
  }
  {
    title = "chapters/other"
    hasTabs = true
    items = [
      "perfMetrics"
      "motionBlurStrength"
      "motionBlurCancelCamera"
      "jpegShots"
      "hiResShots"
      "compatibilityMode"
      "enableHdr"
    ]
  }
]

let perfValues = [
  "off",
  "fps",
  "compact",
  "full"
  
]
enum GENERATED_FRAMES {
  DYNAMIC = -1
  OFF = 0
  ONE = 1
  TWO = 2
  THREE = 3
  FOUR = 4
  FIVE = 5
}
const generatedFramesGuiValues = {
  [GENERATED_FRAMES.DYNAMIC] = "dynamic",
  [GENERATED_FRAMES.OFF] = "off",
  [GENERATED_FRAMES.ONE] = "one",
  [GENERATED_FRAMES.TWO] = "two",
  [GENERATED_FRAMES.THREE] = "three",
  [GENERATED_FRAMES.FOUR] = "four",
  [GENERATED_FRAMES.FIVE] = "five"
}
let getGeneratedFramesGuiValue = @(num)
  generatedFramesGuiValues?[num] ?? generatedFramesGuiValues[GENERATED_FRAMES.OFF]
let getGeneratedFramesNum = @(guiValue)
  generatedFramesGuiValues.findindex(@(v) v == guiValue) ?? GENERATED_FRAMES.OFF
let isFrameGenerationOff = @(guiValue) getGeneratedFramesNum(guiValue) == GENERATED_FRAMES.OFF

let getGuiValue = @(id, defVal = null) (id in mCfgCurrent) ? mCfgCurrent[id] : defVal
let getOptionIdByObjId = @(objId) objId.slice(("sysopt_").len())

function logError(from = "", msg = "") {
  let fullMsg = $"[sysopt] ERROR {from}: {msg}"
  log(fullMsg)
  return fullMsg
}

function getOptionDesc(id) {
  if (!(id in mSettings)) {
    logError("sysopt.getOptionDesc()", $"Option '{id}' is UNKNOWN. It must be added to sysopt.settings table.")
    return null
  }
  return mSettings[id]
}

function tryGetOptionImageSrc(id, value = null) {
  value = value ?? mCfgCurrent?[id]
  if (value == null || value == "custom")
    return null
  let opt = getOptionDesc(id)
  let { infoImgPattern = null, availableInfoImgVals = null, imgInfoForDependentValueFn = null } = opt
  if (infoImgPattern == null && imgInfoForDependentValueFn == null)
    return null

  let { optRes = null, imgPatternRes = null } = imgInfoForDependentValueFn?(value)

  let imgPattern = imgPatternRes ?? infoImgPattern

  let imgVal = (optRes != null && imgPatternRes != null) ? optRes
    : availableInfoImgVals ? availableInfoImgVals[findNearest(value, availableInfoImgVals)]
    : value

  return format(imgPattern, (imgVal?.tostring() ?? "").replace(" ",  ""))

}

let tryUpdateOptionImage = @(id) mHandler?.setOptionInfoImage(tryGetOptionImageSrc(id))

function onSystemOptionValueHover(optId, valueIdx) {
  if (mHandler == null || optId not in mSettings)
    return
  mHandler.onOptionRowHover($"{optId}_tr")
  mHandler.setOptionInfoImage(tryGetOptionImageSrc(optId, getOptionDesc(optId).values[valueIdx]))
}

function configValueToGuiValue(id, value) {
  let desc = getOptionDesc(id)
  return desc?.configValueToGuiValue(value) ?? value
}

function readGuiValueFromBlk(id, blk) {
  let desc = mSettings?[id]
  if (desc == null)
    return null

  let v = desc?.getValueFromConfig(blk, desc) ?? getBlkValueByPath(blk, desc.blk, desc.def)
  return configValueToGuiValue(id, v)
}

function isOptionChangedFromCommon(optionId, isCommon, unitTypeTag) {
  if ((mSettings?[optionId].blk) == null)
    return false
  if (optionId not in mCfgCommon)
    return false

  let commonGui = mCfgCommon[optionId]
  if (isCommon) {
    foreach (_tag, tagCfg in mCfgDiffsCurrent) {
      if (optionId not in tagCfg)
        continue
      if (tagCfg[optionId] != commonGui)
        return true
    }
    return false
  }

  let tagCfg = mCfgDiffsCurrent?[unitTypeTag]
  if (tagCfg == null || optionId not in tagCfg)
    return false
  return tagCfg[optionId] != commonGui
}

function getOptionDiffTags(id) {
  let res = {}
  let blkPath = mSettings?[id].blk
  if (blkPath == null)
    return res
  foreach (tag, _diffBlk in mCfgDiffs)
    res[tag] <- isOptionChangedFromCommon(id, false, tag)
  return res
}

function getActiveTabDiffSectionTitles() {
  let res = []
  foreach (sectionIdx, tag in mActiveTabTags) {
    if (tag == "")
      continue
    let section = mUiStruct?[sectionIdx]
    if (section == null)
      continue
    let items = section?.items ?? []
    local hasDiff = false
    foreach (optionId in items)
      if (isOptionChangedFromCommon(optionId, false, tag)) {
        hasDiff = true
        break
      }
    if (hasDiff && section?.title != null)
      res.append(section.title)
  }
  return res
}

function hasActiveTabDiffs() {
  if (!hasFeature("HasTabsInGraphicsOption"))
    return false
  foreach (sectionIdx, tag in mActiveTabTags) {
    if (tag == "")
      continue
    let items = mUiStruct?[sectionIdx].items ?? []
    foreach (optionId in items)
      if (isOptionChangedFromCommon(optionId, false, tag))
        return true
  }
  return false
}

function getOptionSectionTitle(itemId) {
  foreach (section in mUiStruct) {
    let { title, id = null, items = null } = section
    if (items ? items.indexof(itemId) != null : id == itemId)
      return title
  }
  return null
}

function getOptionSectionIdx(itemId) {
  foreach (idx, section in mUiStruct) {
    let { id = null, items = null } = section
    if (items ? items.indexof(itemId) != null : id == itemId)
      return idx
  }
  return -1
}

let getActiveTagForOption = @(itemId) mActiveTabTags?[getOptionSectionIdx(itemId)] ?? ""

function updateOptionChangedIcon(optionId) {
  let widgetId = getOptionDesc(optionId)?.widgetId
  if (!hasFeature("HasTabsInGraphicsOption") || widgetId == null)
    return
  let activeTag = getActiveTagForOption(optionId)
  mView?.setItem(widgetId, { hasChangedRow = isOptionChangedFromCommon(optionId, activeTag == "", activeTag) })
}

function validateGuiValue(id, value) {
  if (!isPC)
    return value

  let desc = getOptionDesc(id)
  if (type(value) != desc.uiType) {
    logError("sysopt.validateGuiValue()", $"Can't set '{id}'='{value}', value type is invalid.")
    return desc.def
  }

  let {widgetType} = desc

  if ( widgetType == "checkbox") {
    return value ? true : false
  }
  else if ( widgetType == "slider" ) {
    if (value < desc.min || value > desc.max) {
      logError("sysopt.validateGuiValue()", $"Can't set '{id}'='{value}', value is out of range.")
      return (value < desc.min) ? desc.min : desc.max
    }
    let maxAvailable = desc?.getMaxAvailable()
    if (maxAvailable != null && value > maxAvailable)
      return maxAvailable
  }
  else if ( widgetType == "list") {
    if (desc.values.indexof(value) == null && (value not in desc?.hidden_values)) {
      logError("sysopt.validateGuiValue()", $"Can't set '{id}'='{value}', value is not in the allowed values list.")
      return desc.def
    }
  }
  else if ( widgetType == "editbox" ) {
    if (value.tostring().len() > desc.maxlength) {
      logError("sysopt.validateGuiValue()", $"Can't set '{id}'='{value}', value is too long.")
      return value
    }
  }
  else if (widgetType == "button") {
    return desc?.def ?? value
  }
  return value
}

function getViewValue(id, value) {
  let desc = getOptionDesc(id)
  let { widgetType, sliderPrintFormat = null } = desc
  return {
    value = (widgetType == "list" || widgetType == "options_bar") ? (desc.values.indexof(value) ?? -1)
      : widgetType == "editbox" ? value.tostring()
      : value
    valueText = sliderPrintFormat?(value)
  }
}

function setGuiValue(id, value, skipUI = false) {
  value = validateGuiValue(id, value)
  mCfgCurrent[id] = value

  let widgetId = getOptionDesc(id)?.widgetId
  if (!skipUI && !mSkipUI && widgetId != null)
    mView?.setItem(widgetId, getViewValue(id, value))
}

function setValue(id, value, skipUI = false) {
  setGuiValue(id, configValueToGuiValue(id, value), skipUI)
}

function getDisabledOptionTooltip(id) {
  let hintLocKey = getOptionDesc(id)?.disabledHintLocKeys() ?? $"guiHints/{id}/disabled"
  let locKeys = type(hintLocKey) == "array" ? hintLocKey : [hintLocKey]
  let lines = locKeys.filter(@(locKey) doesLocTextExist(locKey)).map(@(locKey) loc(locKey))
  return lines.len() > 0 ? "\n".join(lines) : null
}

function enableGuiOption(id, state) {
  let widgetId = getOptionDesc(id)?.widgetId
  if (!mSkipUI && widgetId != null)
    mView?.setItem(widgetId, { enabled = state, disabledTooltip = state ? null : getDisabledOptionTooltip(id) })
}

function checkChanges(config1, config2) {
  let changes = {
    needSave = false
    needClientRestart = false
    needEngineReload = false
  }

  foreach (id, desc in mSettings) {
    let value1 = config1[id]
    let value2 = config2[id]
    if (value1 != value2) {
      changes.needSave = true

      let needApply = id != "graphicsQuality"
      if (needApply) {
        let requiresRestart = desc?.restart
        if (requiresRestart)
          changes.needClientRestart = true
        else
          changes.needEngineReload = true
      }
    }
  }

  return changes
}

function getEffectiveDiffs() {
  let liveDiffs = {}
  foreach (tag, tagCfg in mCfgDiffsCurrent)
    liveDiffs[tag] <- clone tagCfg
  foreach (sectionIdx, tag in mActiveTabTags) {
    if (tag == "")
      continue
    if (tag not in liveDiffs)
      liveDiffs[tag] <- {}
    foreach (optionId in mUiStruct?[sectionIdx].items ?? [])
      if (optionId in mCfgCurrent)
        liveDiffs[tag][optionId] <- mCfgCurrent[optionId]
  }

  let res = {}
  foreach (tag, tagCfg in liveDiffs) {
    let diff = {}
    foreach (id, value in tagCfg)
      if (mCfgCommon?[id] != value)
        diff[id] <- value
    if (diff.len())
      res[tag] <- diff
  }
  return res
}

function areDiffsEqual(diffs1, diffs2) {
  if (diffs1.len() != diffs2.len())
    return false
  foreach (tag, cfg1 in diffs1) {
    let cfg2 = diffs2?[tag]
    if (cfg2 == null || cfg1.len() != cfg2.len())
      return false
    foreach (id, value in cfg1)
      if (cfg2?[id] != value)
        return false
  }
  return true
}

function getCommonViewCurrent() {
  let res = {}
  foreach (id, value in mCfgCurrent)
    res[id] <- getActiveTagForOption(id) == "" ? value : (mCfgCommon?[id] ?? value)
  return res
}

function stripDiffsId(diffs, ignoreId) {
  let res = {}
  foreach (tag, cfg in diffs) {
    let c = {}
    foreach (id, v in cfg)
      if (id != ignoreId)
        c[id] <- v
    if (c.len())
      res[tag] <- c
  }
  return res
}

let isRestartPending = @() checkChanges(mCfgStartup, getCommonViewCurrent()).needClientRestart

let isHotReloadPending = @() checkChanges(mCfgApplied, getCommonViewCurrent()).needEngineReload
  || !areDiffsEqual(stripDiffsId(mCfgDiffsApplied, "graphicsQuality"),
                    stripDiffsId(getEffectiveDiffs(), "graphicsQuality"))

let isSavePending = @() checkChanges(mCfgInitial, getCommonViewCurrent()).needSave
  || !areDiffsEqual(mCfgDiffsInitial, getEffectiveDiffs())

let canUseGraphicsOptions = @() isPC
let canShowGpuBenchmark = @() canUseGraphicsOptions() && !isInFlight()

local aaUseGui = false;

function updateGuiNavbar(show = true) {
  if (!(mHandler?.isValid() ?? false))
    return

  let showText = show && isRestartPending()
  let showRestartButton = showText && canRestartClient()
  let applyText = loc((show && !showRestartButton && isHotReloadPending()) ? "mainmenu/btnApply" : "mainmenu/btnOk")

  mHandler.showSceneItem("btn_reset", show && isSavePending())
  mHandler.showSceneItem("btn_reset_tab", show && hasActiveTabDiffs())
  mHandler.showSceneItem("restart_suggestion", showText)
  mHandler.showSceneItem("btn_restart", showRestartButton)

  let hasBenchmark = show && canShowGpuBenchmark()
  mHandler.showSceneItem("btn_gpu_benchmark", hasBenchmark)
  if (hasBenchmark) {
    let { curTabUnitType = "" } = mHandler
    let modeText = curTabUnitType == ""
      ? loc("unlocks/group/common")
      : loc($"unit_type/{curTabUnitType}")
    mHandler.setSceneItemValue("btn_gpu_benchmark", loc("gpuBenchmark/title", { modeText }))
  }

  mHandler.setSceneItemValue("btn_apply", applyText)
}

function pickQualityPreset() {
  local preset = "custom"
  mSkipUI = true
  let _cfgCurrent = mCfgCurrent
  let graphicsQualityDesc = getOptionDesc("graphicsQuality")
  foreach (presetId in graphicsQualityDesc.values) {
    if (presetId == "custom")
      continue
    mCfgCurrent = {}
    foreach (id, value in _cfgCurrent)
      mCfgCurrent[id] <- value
    mCfgCurrent["graphicsQuality"] = presetId
    mShared.graphicsQualityClick(true, true)
    let changes = checkChanges(mCfgCurrent, _cfgCurrent)
    if (!changes.needClientRestart && !changes.needEngineReload) {
      preset = presetId
      break
    }
  }
  mCfgCurrent = _cfgCurrent
  mSkipUI = false

  return preset
}

function localizaQualityPreset(presetName) {
  let txt = (presetName == "ultralow" || presetName == "min") ? "ultra_low"
    : presetName == "ultrahigh" ? "ultra_high"
    : presetName
  return loc($"options/quality_{txt}")
}

function localize(optionId, valueId) {
  if (optionId == "resolution") {
    if (valueId == "auto")
      return loc("options/auto")
    else
      return valueId
  }
  if (optionId == "anisotropy" || optionId == "ssaa")
    return loc($"options/{valueId}")
  if ((optionId == "fpsLimiter" || optionId == "menuFpsLimiter") && valueId == fpsUnlimitedTxt)
    return loc("options/off")
  if (optionId == "frameGeneration") {
    let num = getGeneratedFramesNum(valueId)
    if (num > GENERATED_FRAMES.OFF)
      return $"{num + 1}x"
  }

  if (optionId == "graphicsQuality" ||
      optionId == "texQuality" ||
      optionId == "shadowQuality" ||
      optionId == "waterEffectsQuality" ||
      optionId == "fxQuality" ||
      optionId == "tireTracksQuality" ||
      optionId == "waterQuality" ||
      optionId == "giQuality" ||
      optionId == "volfogQuality" ||
      optionId == "grassQuality"
    ) {
    if (valueId == "none")
      return loc("options/none")
    return localizaQualityPreset(valueId)
  }
  return loc(format("options/%s_%s", optionId, valueId), valueId)
}

function parseResolution(resolution) {
  let sides = resolution == "auto"
    ? [ 0, 0 ] 
    : resolution.split("x").apply(@(v) to_integer_safe(strip(v), 0, false))
  return {
    resolution = resolution
    w = sides?[0] ?? 0
    h = sides?[1] ?? 0
  }
}

function antiAliasingOptions() {
  let modesString = get_antialiasing_options(getGuiValue("enableVr"))
  return modesString.split(";").map(@(mode) mode.split("|")[0])
}

function antiAliasingOptionsWithVersion() {
  let modesString = get_antialiasing_options(getGuiValue("enableVr"))
  return modesString.split(";").map(function(mode) {
    let [name, version = null, replace_from = null, replace_to = null] = mode.split("|")
    local locName = localize("antialiasingMode", name)
    if (replace_from != null && replace_to != null)
      locName = locName.replace(replace_from, replace_to)
    let text = version != null
      ? " - v".concat(locName, version)
      : locName
    return { text }
  })
}

function getPrimaryScreenResolution() {
  try {
    let { pixelsWidth, pixelsHeight } = get_primary_screen_info()
    if (pixelsWidth > 0 && pixelsHeight > 0)
      return { resolution = $"{pixelsWidth} x {pixelsHeight}", w = pixelsWidth, h = pixelsHeight }
  }
  catch(e) {}
  return null
}

function isAutoResolutionOnPrimaryDisplay(blk, mode, monitor) {
  if (is_linux)
    return mode == "fullscreen" || mode == "fullscreenwindowed"
  if (!is_windows || monitor != "auto" || (mode != "fullscreen" && mode != "fullscreenwindowed"))
    return false
  if (get_active_gfx_api() != "dx11")
    return true
  let curMode = mCfgApplied?.mode ?? getBlkValueByPath(blk, "video/mode", "fullscreenwindowed")
  let curResolution = mCfgApplied?.resolution ?? getBlkValueByPath(blk, "video/resolution", "auto")
  return curMode != "fullscreen" || curResolution == "auto"
}

function getTargetResolution(blk) {
  let resolution = getGuiValue("resolution") ?? getBlkValueByPath(blk, "video/resolution", "auto")
  let res = parseResolution(resolution)
  if (res.w > 0 && res.h > 0)
    return res
  let mode = getGuiValue("mode") ?? getBlkValueByPath(blk, "video/mode", "fullscreenwindowed")
  let monitor = getGuiValue("monitor") ?? getBlkValueByPath(blk, "video/monitor", "auto")
  return isAutoResolutionOnPrimaryDisplay(blk, mode, monitor) ? (getPrimaryScreenResolution() ?? res) : res
}

function antiAliasingUpscalingOptions(blk) {
  let aa = aaUseGui ? getGuiValue("antialiasingMode", "off") : getBlkValueByPath(blk, "video/antialiasing_mode", "off")
  let res = getTargetResolution(blk)
  let modesString = get_antialiasing_upscaling_options(aa, res.w, res.h)
  return modesString.split(";")
}

function supportedGeneratedFrames(blk) {
  let aa = aaUseGui ? getGuiValue("antialiasingMode", "off") : getBlkValueByPath(blk, "video/antialiasing_mode", "off")
  let mode = aaUseGui ? getGuiValue("mode", "fullscreen") : getBlkValueByPath(blk, "video/mode", "fullscreenwindowed")
  let frames = get_supported_generated_frames(aa, mode == "fullscreen")
  let dynamicSupported = is_dynamic_mfg_supported(aa, mode == "fullscreen")
  return { frames, dynamicSupported }
}

function supportedGeneratedFramesValues(blk) {
  let { frames, dynamicSupported } = supportedGeneratedFrames(blk)
  let modes = [getGeneratedFramesGuiValue(GENERATED_FRAMES.OFF)]
  if (dynamicSupported)
    modes.append(getGeneratedFramesGuiValue(GENERATED_FRAMES.DYNAMIC))
  for (local num = GENERATED_FRAMES.ONE; num <= frames && num <= GENERATED_FRAMES.FIVE; num++)
    modes.append(getGeneratedFramesGuiValue(num))
  return modes
}

function hasAntialiasingUpscaling() {
  let aa = getGuiValue("antialiasingMode", "off")
  let res = getTargetResolution(mBlk)
  let modesString = get_antialiasing_upscaling_options(aa, res.w, res.h)
  return modesString.split(";").len() > 1
}

let getGuiOrConfigValue = @(id, defVal) getGuiValue(id) ?? readGuiValueFromBlk(id, mBlk) ?? defVal

function getAvailableLatencyModes() {
  let hasOn = is_low_latency_available(1)
  let forcedOn = hasOn && is_nvidia_gpu()
    && getGuiOrConfigValue("antialiasingMode", "off") == "dlss"
    && !isFrameGenerationOff(getGuiOrConfigValue("frameGeneration", null))
  let values = forcedOn ? [] : ["off"]
  if (hasOn)
    values.append("on")
  if (is_low_latency_available(2))
    values.append("boost")

  return values;
}

function getFxDistortionAvailable() {
  let fxQualityStr = getGuiValue("fxQuality")
  return fxQualityStr == "high" || fxQualityStr == "ultrahigh"
}

function getMenuFpsLimiterValues(fpsLimitValue) {
  let idx = fpsLimits.findindex(@(v) fpsLimitValue == fpsUnlimitedTxt
    ? v == fpsUnlimitedVal : fpsLimitValue == v.tostring())
  return idx == null ? [fpsUnlimitedTxt] : fpsLimits.slice(0, idx).append(fpsUnlimitedTxt)
}

let getAvailablePerfMetricsModes = @() perfValues.filter(@(_, id) id <= 1 || is_perf_metrics_available(id))

let is_platform_macosx = platformId == "macosx"
let hasRT = @() hasFeature("optionRT") && !is_platform_macosx && has_ray_query() && getGuiValue("graphicsQuality", "high") != "ultralow"
let hasRTGUI = @() getGuiValue("rayTracing", "off") != "off" && hasRT()
let hasRTAOGUI = @() getGuiValue("rayTracing", "off") != "off" && getGuiValue("ptgi", "off") == "off" && hasRT()
let hasRTR = @() getGuiValue("rtr", "off") != "off" && hasRTGUI()
let hasRTRWater = @() getGuiValue("rtrWater", false) != false && hasRTGUI()
let isDlssSelected = @() getGuiValue("antialiasingMode", "off") == "dlss"
let isRRSupported = @() hasRTGUI() && is_nvidia_gpu() && isDlssSelected()
let isRRGUIEnabled = @() getGuiValue("rayReconstruction", false) != false && isRRSupported()
let isNeuralRenderingSupported = @() (is_dev_version() || hasFeature("optionDlssNr")) && is_dlss_nr_supported()
let hasRayReconstructionGUI = @() hasRTGUI() && isRRSupported()
let hasRTRResGUI = @() hasRTR() && !isRRGUIEnabled()
let hasRTDecalsGUI = @() hasRTR()

function isRRInConfig(cfgBlk) {
  function readCfg(id) {
    let desc = getOptionDesc(id)
    return getBlkValueByPath(cfgBlk, desc.blk, null) ?? getBlkValueByPath(mBlk, desc.blk, desc.def)
  }
  return readCfg("rayReconstruction") && readCfg("antialiasingMode") == "dlss" && is_nvidia_gpu()
}

function canDynamicResolutionBeUsed() {
  if (!is_dynamic_resolution_supported_by_driver())
    return false
  let mode = getGuiValue("antialiasingMode", "off")
  return (mode == "tsr" || mode == "dlss" || mode == "fsr" || mode == "xess") && !getGuiValue("enableVr")
    && isFrameGenerationOff(getGuiValue("frameGeneration"));
}

function isVsyncEnabledFromLowLatency() {
  if (is_nvidia_gpu()) {
    
    return getGuiValue("latency_nvidia", "off") == "off"
  }
  if (is_amd_gpu()) {
    
    return true
  }
  if (is_intel_gpu()) {
    
    return true
  }
  return true
}

log($"Options hasRT is {hasRT()}")
if (!hasRT()) {
  log($"optionRT is {hasFeature("optionRT")}")
  log($"macosx is {is_platform_macosx}")
  log($"has_ray_query is {has_ray_query()}")
  log($"ultralow is {getGuiValue("graphicsQuality", "high") == "ultralow"}")
}

function canDoBackgroundScale() {
  let mode = getGuiValue("antialiasingMode", "off")
  return !(mode == "dlss" || mode == "xess" || hasRTGUI())
}

function getOptionValueItems(id, desc) {
  let customItems = ("items" in desc) ? desc.items : null
  let items = []

  foreach (index, valueId in desc.values)
    items.append(customItems ? customItems[index] : localize(id, valueId))
  return items
}

function getOptionShownValues(opt) {
  if ("values" in opt)
    return opt.values
  if (opt?.min == null || opt?.max == null)
    return []

  let values = []
  for (local value = opt.min; value <= opt.max; value++)
    values.append(value)
  return values
}

function getOptionValueHints(id, opt) {
  if (!(opt?.hasValueHints ?? false))
    return []

  let hints = []
  foreach (value in getOptionShownValues(opt)) {
    let valueLocKey = $"guiHints/{id}/{value}"
    if (doesLocTextExist(valueLocKey))
      hints.append("".concat(loc("ui/hyphen"), loc("ui/space"), localize(id, value.tostring()),
        loc("ui/colon"), loc(valueLocKey)))
  }
  return hints
}

function getOptionInfoView(id) {
  let opt = getOptionDesc(id)
  let title = loc(opt?.titleLocId ?? $"options/{id}")
  let descLocKey = $"guiHints/{id}"
  let description = doesLocTextExist(descLocKey) ? [loc(descLocKey)] : []
  description.extend(getOptionValueHints(id, opt))
  if (opt?.restart)
    description.append(colorize("warningTextColor", loc("guiHints/restart_required")))
  if (opt?.tooltipExtra)
    description.append(opt?.tooltipExtra)

  return {
    title
    description =  "\n".join(description)
    imageSrc = tryGetOptionImageSrc(id)
  }
}

function updateOption(id) {
  let desc = getOptionDesc(id)
  if (!desc)
    return

  desc.init(null, desc)

  if (desc.widgetType != "list" && desc.widgetType != "options_bar")
    return
  let guiVal = getGuiValue(id)
  setGuiValue(id, desc.values.contains(guiVal) ? guiVal : desc.def, true)
  if (desc.widgetId != null)
    mView?.setItem(desc.widgetId, getViewValue(id, mCfgCurrent[id]).__update({
      items = getOptionValueItems(id, desc)
      enabled = desc?.enabled() ?? true
    }))
}

function graphicsQualityClickImpl(silent, applyFn = @() null) {
  applyFn()
  mShared.graphicsQualityClick(silent)
  updateGuiNavbar(true)
}


mShared = {
  setQualityPreset = function(preset) {
    eachBlock(mQualityPresets, function(v, k) {
      let value = v?[preset] ?? v?["medium"]
      if (value == null)
        return
      setValue(k, value)
      if (mSkipUI)
        return
      
      
      let activeTag = getActiveTagForOption(k)
      if (activeTag == "")
        mCfgCommon[k] <- mCfgCurrent[k]
      else {
        if (activeTag not in mCfgDiffsCurrent)
          mCfgDiffsCurrent[activeTag] <- {}
        mCfgDiffsCurrent[activeTag][k] <- mCfgCurrent[k]
      }
      updateOptionChangedIcon(k)
    })

    if (mSkipUI)
      return
    
    updateOption("fxQuality")
    updateOption("shadowQuality")
    enableGuiOption("antialiasingdlssLegacyMode", isDlssSelected())
    enableGuiOption("neuralRendering", isDlssSelected())
  }

  setGraphicsQuality = function() {
    local quality = getGuiValue("graphicsQuality", "high")
    if (mQualityPresets?.texQuality[quality] == null && quality != "custom") {
      quality = getGuiValue("compatibilityMode", false) ? "ultralow" : "high"
      setGuiValue("graphicsQuality", quality)
    }
    if (quality == "custom") {
      return
    }
    else
      mShared.setQualityPreset(quality)
  }

  enableByCompMode = function(id, enable) {
    let desc = getOptionDesc(id)
    let enabled = enable && (desc?.enabled() ?? true)
    enableGuiOption(id, enabled)
  }

  setCompatibilityMode = function() {
    if (getGuiValue("compatibilityMode")) {
      setGuiValue("backgroundScale", 2)
      eachBlock(mQualityPresets, function(_, k) {
        let enabled = compModeGraphicsOptions.qualityPresetsOptions?[k].compMode ?? false
        mShared.enableByCompMode(k, enabled)
      })
      foreach (id, v in compModeGraphicsOptions.standaloneOptions)
        mShared.enableByCompMode(id, v?.compMode ?? true)
    }
    else {
      eachBlock(mQualityPresets, function(_, k) {
        let enabled = compModeGraphicsOptions.qualityPresetsOptions?[k].fullMode ?? true
        mShared.enableByCompMode(k, enabled)
      })
      foreach (id, v in compModeGraphicsOptions.standaloneOptions)
        mShared.enableByCompMode(id, v?.fullMode ?? true)
      setGuiValue("compatibilityMode", false)
    }
  }

  setCustomSettings = function() {
    mShared.setGraphicsQuality()
    mShared.setCompatibilityMode()
  }

  graphicsQualityClick = function(silent = false, skipRt = false) {
    let quality = getGuiValue("graphicsQuality", "high")
    if (!silent) {
      local ok_func = null
      local cancel_func = null
      local locMsg = ""
      local okBtnLoc = "yes"
      local cancelBtnLoc = "no"
      if (quality == "ultralow") {
        ok_func = @() graphicsQualityClickImpl(true, @() setGuiValue("rayTracing", "off"))
        cancel_func= @() graphicsQualityClickImpl(false, @() setGuiValue("graphicsQuality", "low"))
        locMsg = loc("msgbox/ultra_low_quality_preset")
      }
      else if (isPC && (quality == "movie" || quality == "max") && get_video_memory_gb() < MIN_VMEM_FOR_MAX_AND_MOVIE_QUALITY) {
        const highQualityId = "high"
        ok_func = @() graphicsQualityClickImpl(true)
        cancel_func= @() graphicsQualityClickImpl(false, @() setGuiValue("graphicsQuality", highQualityId))
        locMsg = loc("msgbox/movie_and_max_quality_preset_for_less_4gb_video", { selQualityMode = loc($"options/quality_{quality}") })
        okBtnLoc = $"#options/quality_{quality}"
        cancelBtnLoc = $"#options/quality_{highQualityId}"
      }
      if (locMsg != "")
        scene_msg_box("msg_proceed_change_quality_preset", null, locMsg,
          [
            [okBtnLoc, ok_func],
            [cancelBtnLoc, cancel_func],
          ], cancelBtnLoc,
          { cancel_fn = cancel_func, checkDuplicateId = true }
        )
    }
    mShared.setCustomSettings()
    mShared.manageDynamicResolutionEnabled();
    mShared.manageDynamicResolutionTarget();
    if (!skipRt)
      mShared.rayTracingClick(silent)
  }

  presetCheck = function() {
    let preset = pickQualityPreset()
    setGuiValue("graphicsQuality", preset)
    
    
    
    
    let activeTag = getActiveTagForOption("graphicsQuality")
    if (activeTag == "")
      mCfgCommon["graphicsQuality"] <- mCfgCurrent["graphicsQuality"]
    else {
      if (activeTag not in mCfgDiffsCurrent)
        mCfgDiffsCurrent[activeTag] <- {}
      mCfgDiffsCurrent[activeTag]["graphicsQuality"] <- mCfgCurrent["graphicsQuality"]
    }
    updateOptionChangedIcon("graphicsQuality")
  }

  resolutionClick = function() {
    enableGuiOption("antialiasingUpscaling", getOptionDesc("antialiasingUpscaling")?.enabled() ?? true)
    updateOption("antialiasingUpscaling")
  }

  modeClick = function() {
    aaUseGui = true

    enableGuiOption("monitor", getOptionDesc("monitor")?.enabled() ?? true)
    enableGuiOption("antialiasingUpscaling", getOptionDesc("antialiasingUpscaling")?.enabled() ?? true)
    updateOption("frameGeneration")
    updateOption("antialiasingUpscaling")

    aaUseGui = false
  }

  monitorClick = function() {
    aaUseGui = true

    enableGuiOption("antialiasingUpscaling", getOptionDesc("antialiasingUpscaling")?.enabled() ?? true)
    updateOption("antialiasingUpscaling")

    aaUseGui = false
  }

  manageDynamicResolutionEnabled = function() {
    let enabled = canDynamicResolutionBeUsed()
    enableGuiOption("dynamicResolutionEnabled", enabled)
    if (!enabled) {
      setGuiValue("dynamicResolutionEnabled", false)
    }
  }

  manageDynamicResolutionTarget = function() {
    enableGuiOption("dynamicResolutionTarget", canDynamicResolutionBeUsed() && getGuiValue("dynamicResolutionEnabled", true))
  }

  antialiasingModeClick = function() {
    aaUseGui = true

    if (isRRSupported()) {
      enableGuiOption("rayReconstruction", true)
    }
    else {
      setGuiValue("rayReconstruction", false)
      enableGuiOption("rayReconstruction", false)
      enableGuiOption("rtao", hasRTAOGUI())
    }
    enableGuiOption("rtrRes", hasRTRResGUI())
    mShared.updateRtrValues()

    let canBgScale = canDoBackgroundScale()

    enableGuiOption("ssaa", canBgScale)
    enableGuiOption("antialiasingUpscaling", hasAntialiasingUpscaling())

    updateOption("antialiasingUpscaling")
    updateOption("frameGeneration")

    mShared.manageDynamicResolutionEnabled();
    mShared.manageDynamicResolutionTarget();

    if (!canBgScale) {
      setGuiValue("ssaa", "none")
      setGuiValue("backgroundScale", 1.0)
    }

    aaUseGui = false

    if (is_nvidia_gpu())
      updateOption("latency_nvidia")

    enableGuiOption("antialiasingdlssLegacyMode", isDlssSelected())
    enableGuiOption("neuralRendering", isDlssSelected())
  }

  latencyClick = function() {
    if (!isVsyncEnabledFromLowLatency())
      setGuiValue("vsync", "vsync_off")
    enableGuiOption("vsync", getOptionDesc("vsync")?.enabled() ?? true)
  }

  cloudsQualityClick = function() {
    let cloudsQualityVal = getGuiValue("cloudsQuality", 1)
    setGuiValue("skyQuality", cloudsQualityVal == 0 ? 0 : 1)
  }

  ssaaClick = function() {
    if (getGuiValue("ssaa") == "4X") {
      function okFunc() {
        setGuiValue("backgroundScale", 2)
        updateOption("fxQuality")
        mShared.presetCheck()
        updateGuiNavbar(true)
      }
      function cancelFunc() {
        setGuiValue("ssaa", "none")
        updateOption("fxQuality")
        mShared.presetCheck()
        updateGuiNavbar(true)
      }
      scene_msg_box("msg_sysopt_ssaa", null, loc("msgbox/ssaa_warning"),
        [
          ["ok", okFunc],
          ["cancel", cancelFunc],
        ], "cancel",
        { cancel_fn = cancelFunc, checkDuplicateId = true })
    } else
      updateOption("fxQuality")
  }

  fxQualityClick = function() {
    if (getFxDistortionAvailable()) {
      enableGuiOption("fxDistortionStrength", true);
    }
    else {
      enableGuiOption("fxDistortionStrength", false);
    }

    if (getGuiValue("fxQuality") == "ultrahigh") {
      function okFunc() {
        setGuiValue("fxQuality", "ultrahigh")
        mShared.presetCheck()
        updateGuiNavbar(true)
      }
      function cancelFunc() {
        setGuiValue("fxQuality", "high")
        mShared.presetCheck()
        updateGuiNavbar(true)
      }
      scene_msg_box("msg_sysopt_fxres", null,
        loc("msgbox/fxres_warning"),
        [
          ["ok", okFunc],
          ["cancel", cancelFunc],
        ], "cancel",
        { cancel_fn = cancelFunc, checkDuplicateId = true })
    }
  }

  frameGenerationClick = function() {
    mShared.manageDynamicResolutionEnabled();
    mShared.manageDynamicResolutionTarget();

    if (is_nvidia_gpu())
      updateOption("latency_nvidia")
  }

  compatibilityModeClick = function() {
    let isEnable = getGuiValue("compatibilityMode")
    if (isEnable) {
      function ok_func() {
        mShared.setCompatibilityMode()
        mShared.presetCheck()
        updateGuiNavbar(true)
      }
      function cancel_func() {
        setGuiValue("compatibilityMode", false)
        mShared.setCompatibilityMode()
        mShared.presetCheck()
        updateGuiNavbar(true)
      }
      scene_msg_box("msg_sysopt_compatibility", null,
        loc("msgbox/compatibilityMode"),
        [
          ["yes", ok_func],
          ["no", cancel_func],
        ], "no",
        { cancel_fn = cancel_func, checkDuplicateId = true })
    }
    else
      mShared.setCompatibilityMode()
  }

  gfxApiClick = function() {
    let api = getGuiValue("gfx_api")
    let isSupportedApi = api == "dx12"
    enableGuiOption("rayTracing", isSupportedApi)
    if (!isSupportedApi) {
      setGuiValue("rayTracing", "off")
      mShared.rayTracingClick()
    }
  }

  rtOptionChanged = function() {
    setGuiValue("rayTracing", "custom")
  }

  rtrWaterClick = function() {
    enableGuiOption("rtrWaterRes", getGuiValue("rtrWater") && getGuiValue("rayTracing", "off") != "off")
    mShared.rtOptionChanged()
  }

  rtrClick = function() {
    enableGuiOption("rtrRes", hasRTRResGUI())
    enableGuiOption("rtDecals", hasRTDecalsGUI())
    mShared.rtOptionChanged()
  }

  updateRtrValues = function() {
    if (getGuiValue("rtr") == "ultra" && !isRRGUIEnabled())
      setGuiValue("rtr", "high")
    updateOption("rtr")
  }

  ptgiClick = function() {
    enableGuiOption("rtao", hasRTAOGUI())
    mShared.rtOptionChanged()
  }

  fpsLimiterClick = function() {
    enableGuiOption("menuFpsLimiter", getOptionDesc("menuFpsLimiter").enabled())
    if (getActiveTagForOption("menuFpsLimiter") == "")
      updateOption("menuFpsLimiter")
  }

  hideFpsLimiter = function() {
    enableGuiOption("menuFpsLimiter", getOptionDesc("menuFpsLimiter").enabled())
    enableGuiOption("fpsLimiter", getGuiValue("vsync") == "vsync_off")
  }

  rayReconstructionChanged = function() {
    enableGuiOption("rtao", hasRTAOGUI())
    enableGuiOption("rtrRes", hasRTRResGUI())
    mShared.updateRtrValues()
    mShared.rtOptionChanged()
  }

  rayTracingPresetHandler = function(rt) {
    let rtIsOn = rt != "off"

    if (!rtIsOn) {
      setGuiValue("ptgi", "off")
      setGuiValue("rtao", "off")
      setGuiValue("rtr", "off")
      setGuiValue("rtrRes", "half")
      setGuiValue("rtDecals", false)
      setGuiValue("rtsm", "off")
      setGuiValue("rtsmQuality", "low")
      setGuiValue("rtrWater", false)
      setGuiValue("rtrWaterRes", "half")
      setGuiValue("rtrTranslucent", "off")
    }
    if (rt == "low") {
      setGuiValue("bvhDistance", 1000)
      setGuiValue("ptgi", "off")
      setGuiValue("rtao", "low")
      setGuiValue("rtr", "low")
      setGuiValue("rtrRes", "half")
      setGuiValue("rtDecals", false)
      setGuiValue("rtsm", "sun")
      setGuiValue("rtsmQuality", "low")
      setGuiValue("rtrWater", false)
      setGuiValue("rtrWaterRes", "half")
      setGuiValue("rtrTranslucent", "medium")
    } else if (rt == "medium") {
      setGuiValue("bvhDistance", 2000)
      setGuiValue("ptgi", "medium")
      setGuiValue("rtao", "off")
      setGuiValue("rtr", "medium")
      setGuiValue("rtrRes", "half")
      setGuiValue("rtDecals", false)
      setGuiValue("rtsm", "sun")
      setGuiValue("rtsmQuality", "low")
      setGuiValue("rtrWater", true)
      setGuiValue("rtrWaterRes", "half")
      setGuiValue("rtrTranslucent", "medium")
    } else if (rt == "high") {
      setGuiValue("bvhDistance", 3000)
      setGuiValue("ptgi", "medium")
      setGuiValue("rtao", "off")
      setGuiValue("rtr", "high")
      setGuiValue("rtrRes", "half")
      setGuiValue("rtDecals", true)
      setGuiValue("rtsm", "sun_and_dynamic")
      setGuiValue("rtsmQuality", "medium")
      setGuiValue("rtrWater", true)
      setGuiValue("rtrWaterRes", "half")
      setGuiValue("rtrTranslucent", "high")
    } else if (rt == "ultra") {
      setGuiValue("bvhDistance", 4000)
      setGuiValue("ptgi", "medium")
      setGuiValue("rtao", "off")
      setGuiValue("rtr", "high")
      setGuiValue("rtrRes", "full")
      setGuiValue("rtDecals", true)
      setGuiValue("rtsm", "sun_and_dynamic")
      setGuiValue("rtsmQuality", "high")
      setGuiValue("rtrWater", true)
      setGuiValue("rtrWaterRes", "full")
      setGuiValue("rtrTranslucent", "high")
    }

    enableGuiOption("bvhDistance", rtIsOn)
    enableGuiOption("rtr", rtIsOn)
    enableGuiOption("ptgi", rtIsOn)
    enableGuiOption("rtao", rtIsOn && hasRTAOGUI())
    enableGuiOption("rtsm", rtIsOn)
    enableGuiOption("rtsmQuality", rtIsOn)

    enableGuiOption("rtrWater", rtIsOn)
    enableGuiOption("rtrWaterRes", getGuiValue("rtrWater") && rtIsOn)

    enableGuiOption("rtrTranslucent", rtIsOn)
    enableGuiOption("rayReconstruction", rtIsOn && isRRSupported())
    enableGuiOption("rtrRes", getGuiValue("rtr") != "off" && rtIsOn && !isRRGUIEnabled())
    enableGuiOption("rtDecals", hasRTDecalsGUI())
    mShared.updateRtrValues()

    prevRtMode = rt
  }

  rayTracingClick = function(silent = false) {
    let rt = getGuiValue("rayTracing", "off")
    if (silent || rt == "off" || prevRtMode != "off") {
      if (rt == "off") {
        setGuiValue("rayReconstruction", false)
      }
      mShared.rayTracingPresetHandler(rt)
      enableGuiOption("ssaa", true)
      mShared.ssaaClick()

      return
    }

    function okFunc() {
      mShared.rayTracingPresetHandler(rt)
      setGuiValue("ssaa", "none")
      enableGuiOption("ssaa", false)
      mShared.ssaaClick()
    }
    function cancelFunc() {
      setGuiValue("rayTracing", "off")
      mShared.rayTracingPresetHandler("off")
      enableGuiOption("ssaa", true)
      mShared.ssaaClick()
    }
    scene_msg_box("msg_sysopt_rt", null, loc("msgbox/rt_warning"),
      [
        ["ok", okFunc],
        ["cancel", cancelFunc],
      ], "cancel",
      { cancel_fn = cancelFunc, checkDuplicateId = true })
  }

  vrModeClick = function() {
    updateOption("antialiasingMode")
    updateOption("antialiasingUpscaling")
    setGuiValue("antialiasingMode", "off")
    enableGuiOption("antialiasingdlssLegacyMode", isDlssSelected())
    enableGuiOption("neuralRendering", isDlssSelected())
    setGuiValue("antialiasingUpscaling", "native")
    mShared.manageDynamicResolutionEnabled();
    mShared.manageDynamicResolutionTarget();
    if (getGuiValue("enableVr")) {
      setGuiValue("rayTracing", "off")
      mShared.rayTracingClick(true);
      enableGuiOption("rayTracing", false)
    } else if (hasRT()) {
      enableGuiOption("rayTracing", true)
      mShared.rayTracingClick(true);
    }
  }

  getVideoResolution = function(curResolution = null, isNeedAuto = true) {
    const minW = 1024
    const minH = 720

    let list = getVideoModes()
    let isListTruncated = list.len() <= 1
    let sortFunc = @(a, b) a.w <=> b.w  || a.h <=> b.h

    let parsedList = list.map(parseResolution)

    
    
    let enumerated = parsedList.filter(@(r) r.w >= minW && r.h >= minH)
    enumerated.sort(sortFunc)
    let listMaxW = enumerated?[enumerated.len() - 1].w ?? minW
    let listMaxH = enumerated?[enumerated.len() - 1].h ?? minH

    if (isNeedAuto)
      parsedList.append(parseResolution("auto"))
    if (curResolution != null && parsedList.findvalue(@(r) r.resolution == curResolution) == null)
      parsedList.append(parseResolution(curResolution))

    let data = parsedList.filter(@(r)
      (r.w >= minW && r.h >= minH) || r.resolution == curResolution || r.resolution == "auto")
    data.sort(sortFunc)

    
    
    
    if (is_windows || is_platform_macosx || is_linux) {
      local psi = {}
      try{
        psi = get_primary_screen_info()
      }
      catch(e) {
        log("get_primary_screen_info failed", e)
      }
      let screenW = psi?.pixelsWidth  ?? listMaxW
      let screenH = psi?.pixelsHeight ?? listMaxH

      if (isListTruncated || listMaxW < screenW || listMaxH < screenH) {
        let screenResolution = $"{screenW} x {screenH}"
        let candidatesRes = clone FALLBACK_RESOLUTIONS
        if (candidatesRes.findvalue(@(r) r.resolution == screenResolution) == null)
          candidatesRes.append({ resolution = screenResolution, w = screenW, h = screenH })
        let bonusRes = candidatesRes.filter(@(r)
          (r.w <= screenW && r.h <= screenH) && parsedList.findvalue(@(p) p.resolution == r.resolution) == null)
        data.extend(bonusRes)
        data.sort(sortFunc)
      }
    }

    return data.map(@(r) r.resolution)
  }

  getCurResolution = function(blk, desc) {
    let modes = mShared.getVideoResolution(null)
    let value = getBlkValueByPath(blk, desc.blk, "")

    let isListed = modes.indexof(value) != null
    if (isListed) 
      return value

    let looksReliable = regexp2(@"^\d+ x \d+$").match(value)
    if (looksReliable) 
      return value

    if (value == "auto")
      return value

    let screen = format("%d x %d", screen_width(), screen_height())
    return screen 

    
















  }

  perfMetricsChanged = function() {
    broadcastEvent("PerfMetricsOptionChanged", { idx = perfValues.indexof(getGuiValue("perfMetrics")) ?? 1 })
  }
}




































mSettings = {
  gfx_api = { widgetType = "list" def = "auto" blk = "video/driver" restart = true
    getValueFromConfig = function(blk, desc) {
      let configValue = getBlkValueByPath(blk, desc.blk, desc.def)
      if (configValue == "auto" || ("values" in desc && desc.values.contains(configValue)))
        return configValue
      return get_active_gfx_api()
    }
    init = function(blk, desc) {
      initIsDxSupportedOnce()
      desc.values <- [ "auto" ]

      if (isDx11Supported.get())
        desc.values.append("dx11")

      if (isDx12Supported.get())
        desc.values.append("dx12")

      if (is_win64 && get_host_arch() != "arm64" && hasFeature("optionGFXAPIVulkan"))
        desc.values.append("vulkan")

      let configValue = getBlkValueByPath(blk, desc.blk, desc.def)
      desc.items <- desc.values.map(function(value) {
        let optionLocText = loc($"options/gfx_api_{value}")
        if (is_win64 && value == "auto") {
          let currentAutoApiText = configValue == "auto"
            ? loc($"options/gfx_api_{get_active_gfx_api()}")
            : ""
          return {
            text = "".concat(
              optionLocText, currentAutoApiText == ""
                ? ""
                : loc("ui/parentheses/space", {text = $"{loc("options/currently")} {currentAutoApiText}"}))
            }
        }
        if (is_win64 && value == "vulkan")
          return { text = "".concat(optionLocText, loc("ui/parentheses/space", { text = "beta" })) }
        return { text = optionLocText }
      })
    }
    onChanged = "gfxApiClick"
    isVisible = @() is_win64
  }
  resolution = { widgetType = "list" def = "1024 x 768" blk = "video/resolution" restart = true
    init = function(blk, desc) {
      let curResolution = mShared.getCurResolution(blk, desc)
      desc.values <- mShared.getVideoResolution(curResolution)
      desc.def <- curResolution
      desc.restart <- !is_windows
    }
    onChanged = "resolutionClick"
  }
  mode = { widgetType = "list" def = "fullscreenwindowed" blk = "video/mode" restart = true
    init = function(_blk, desc) {
      desc.values <-
        (is_windows && is_gdk)
        ? ["windowed", "fullscreenwindowed"]
        : ((is_windows || is_linux)
          ? ["windowed", "fullscreenwindowed", "fullscreen"]
          : ["windowed", "fullscreen"]
        )
      desc.def = desc.values.top()
      desc.restart <- !is_windows
    }
    setGuiValueToConfig = function(blk, desc, val) {
      setBlkValueByPath(blk, desc.blk, val)
      setBlkValueByPath(blk, "video/windowed", val == "windowed")
    }
    onChanged = "modeClick"
  }
  monitor = { widgetType = "list" def = "auto" blk = "video/monitor" restart = true
    function init(_blk, desc) {
      let availableMonitors = get_available_monitors()
      desc.values <- availableMonitors?.list ?? ["auto"]
      desc.items <- desc.values.map(function(value) {
        if (value == "auto")
          return { text = loc("options/auto") }
        let info = get_monitor_info(value)
        return { text = info != null ? $"{info[0]} [#{info[1] + 1}]" : value }
      })
      desc.def = availableMonitors?.current ?? "auto"
      desc.restart <- !is_windows
    }
    setGuiValueToConfig = @(blk, desc, val) setBlkValueByPath(blk, desc.blk, val)
    enabled = @() getGuiValue("mode", "fullscreen") != "windowed"
    isVisible = @() (get_available_monitors()?.list ?? []).len() > 2
    onChanged = "monitorClick"
  }
  fpsLimiter = {
    widgetType = "list" def = fpsUnlimitedTxt blk = "video/fpsLimit" restart = false
    init = function(_blk, desc) {
      desc.values <- fpsLimits.map(@(v) v != fpsUnlimitedVal ? v.tostring() : fpsUnlimitedTxt)
    }
    getValueFromConfig = @(blk, desc) getBlkValueByPath(blk, desc.blk, fpsUnlimitedVal)
    setGuiValueToConfig = function(blk, desc, val) {
      setBlkValueByPath(blk, desc.blk, to_integer_safe(val, fpsUnlimitedVal, false))
    }
    configValueToGuiValue = @(val) val == fpsUnlimitedVal ? fpsUnlimitedTxt : val.tostring()
    onChanged = "fpsLimiterClick"
    enabled = @() getGuiValue("vsync") == "vsync_off"
  }
  menuFpsLimiter = {
    widgetType = "list" def = fpsUnlimitedTxt blk = "video/menuFpsLimit" restart = false
    init = function(blk, desc) {
      let fpsLimit = blk == null ? getGuiValue("fpsLimiter") : readGuiValueFromBlk("fpsLimiter", blk)
      desc.values <- getMenuFpsLimiterValues(fpsLimit)
        .map(@(v) v != fpsUnlimitedVal ? v.tostring() : fpsUnlimitedTxt)
    }
    getValueFromConfig = @(blk, desc) getBlkValueByPath(blk, desc.blk, fpsUnlimitedVal)
    setGuiValueToConfig = function(blk, desc, val) {
      setBlkValueByPath(blk, desc.blk, to_integer_safe(val, fpsUnlimitedVal, false))
    }
    configValueToGuiValue = @(val) val == fpsUnlimitedVal ? fpsUnlimitedTxt : val.tostring()
    enabled = @() getActiveTagForOption("menuFpsLimiter") == ""
      && getGuiValue("vsync") == "vsync_off"
      && getMenuFpsLimiterValues(getGuiValue("fpsLimiter")).len() > 1
    disabledHintLocKeys = function() {
      let locKeys = []
      if (getActiveTagForOption("menuFpsLimiter") != "")
        locKeys.append("guiHints/onlyCommonTab")
      if (getGuiValue("vsync") != "vsync_off")
        locKeys.append("guiHints/menuFpsLimiter/disabled")
      if (getMenuFpsLimiterValues(getGuiValue("fpsLimiter")).len() <= 1)
        locKeys.append("guiHints/menuFpsLimiter/disabled_fpsLimit")
      return locKeys
    }
    onlyCommonTabAvailable = true
    updateOnTabChange = function(_isCommon) {
      enableGuiOption("menuFpsLimiter", getOptionDesc("menuFpsLimiter").enabled())
    }
  }
  dynamicResolutionEnabled = {
    widgetType = "checkbox" def = false blk = "video/dynamicResolution/enabled" restart = false
    enabled = @() canDynamicResolutionBeUsed()
    disabledHintLocKeys = @() is_dynamic_resolution_supported_by_driver()
      ? "guiHints/dynamicResolutionEnabled/disabled"
      : "guiHints/dynamicResolutionEnabled/disabled_driver"
    onChanged = "manageDynamicResolutionTarget"
    isVisible = @() hasFeature("DynamicResolution")
  }
  dynamicResolutionTarget = {
    widgetType = "slider" def = 60 min = 30 max = 300 blk = "video/dynamicResolution/targetFPS" restart = false
    enabled = @() canDynamicResolutionBeUsed() && getGuiValue("dynamicResolutionEnabled", true)
    disabledHintLocKeys = @() !is_dynamic_resolution_supported_by_driver() ? "guiHints/dynamicResolutionEnabled/disabled_driver"
      : !canDynamicResolutionBeUsed() ? "guiHints/dynamicResolutionEnabled/disabled"
      : "guiHints/dynamicResolutionTarget/disabled"
    sliderPrintFormat = @(value) loc("options/dynamicResolutionTarget/targetFPS/sliderPrintFormat", {value})
    isVisible = @() hasFeature("DynamicResolution")
  }
  vsync = { widgetType = "list" def = "vsync_off" blk = "video/vsync" restart = false
    getValueFromConfig = function(blk, _desc) {
      let vsync = getBlkValueByPath(blk, "video/vsync", false)
      let vsync_interval = getBlkValueByPath(blk, "video/vsync_interval", 1)

      if (!vsync) {
        return "vsync_off"
      }

      if (vsync_interval == 2) {
        return "vsync_on_div2"
      }
      else if (vsync_interval == 3) {
        return "vsync_on_div3"
      }
      else if (vsync_interval == 4) {
        return "vsync_on_div4"
      }

      return "vsync_on"
    }
    setGuiValueToConfig = function(blk, _desc, val) {
      if (val == "vsync_off") {
        setBlkValueByPath(blk, "video/vsync", false)
      }
      else {
        setBlkValueByPath(blk, "video/vsync", true)
        if (val == "vsync_on") {
          setBlkValueByPath(blk, "video/vsync_interval", 1)
        }
        else if (val == "vsync_on_div2") {
          setBlkValueByPath(blk, "video/vsync_interval", 2)
        }
        else if (val == "vsync_on_div3") {
          setBlkValueByPath(blk, "video/vsync_interval", 3)
        }
        else if (val == "vsync_on_div4") {
          setBlkValueByPath(blk, "video/vsync_interval", 4)
        }
      }
    }
    init = function(_blk, desc) {
      let modes = get_available_vsync_frequencies()
      if (modes == null) {
        desc.values <- [ "vsync_off", "vsync_on" ]
      }
      else {
        let offm = loc("options/vsync_vsync_off")
        let onm = loc("options/vsync_vsync_on")
        let values = [ "vsync_off" ]
        let items = [ offm ]
        foreach (index, mode in modes) {
          values.append(index == 0 ? "vsync_on" : $"vsync_on_div{index + 1}")
          items.append($"{onm} - {mode}Hz")
        }
        desc.values <- values
        desc.items <- items
      }
    }
    enabled = @() isVsyncEnabledFromLowLatency() && isFrameGenerationOff(getGuiValue("frameGeneration"))
    disabledHintLocKeys = @() is_nvidia_gpu() ? "guiHints/vsync/disabled_nvidia" : "guiHints/vsync/disabled"
    onChanged = "hideFpsLimiter"
  }
  graphicsQuality = { widgetType = "list" def = "high" blk = "graphicsQuality" restart = false
    values = [ "ultralow", "low", "medium", "high", "max", "movie", "custom" ]
    onChanged = "graphicsQualityClick"
    infoImgPattern = "#ui/images/settings/graphicsQuality/%s"
    init = function(_blk, desc) {
      
      let isCommonTab = getActiveTagForOption("graphicsQuality") == ""
      desc.items <- desc.values.map(function(v) {
        let item = { text = localize("graphicsQuality", v) }
        if (v == "ultralow" && !isCommonTab)
          item.enabled <- false
        return item
      })
    }
    updateOnTabChange = function(isCommon) {
      updateOption("graphicsQuality")
      enableGuiOption("graphicsQuality", isCommon || mCfgCommon?["graphicsQuality"] != "ultralow")
    }
  }

  antialiasingMode = { widgetType = "list" def = "off" blk = "video/antialiasing_mode" restart = false
    init = function(_blk, desc) {
      desc.values <- antiAliasingOptions()
      desc.items <- antiAliasingOptionsWithVersion()
    }
    onChanged = "antialiasingModeClick"
    hidden_values = { low_fxaa = "low_fxaa", high_fxaa = "high_fxaa", taa = "taa", tsr = "tsr" }
    enabled = @() !getGuiValue("compatibilityMode")
    infoImgPattern = "#ui/images/settings/antiAliasing/%s"
  }

  antialiasingdlssLegacyMode = { widgetType = "list" def = "auto" blk = "video/dlssLegacyMode" restart = false
    isVisible = @() is_nvidia_gpu()
    enabled = @() isDlssSelected()
    init = function(_blk, desc) {
      desc.values <- [ "auto", "on", "off" ]
    }
    updateOnTabChange = @(_isCommon) enableGuiOption("antialiasingdlssLegacyMode", isDlssSelected())
  }

  neuralRendering = { widgetType = "checkbox" def = false blk = "video/neuralRendering" restart = false
    isVisible = isNeuralRenderingSupported
    enabled = @() isDlssSelected()
    updateOnTabChange = @(_isCommon) enableGuiOption("neuralRendering", isDlssSelected())
  }

  antialiasingUpscaling = { widgetType = "list" def = "native" blk = "video/antialiasing_upscaling" restart = false
    init = function(blk, desc) {
      desc.values <- antiAliasingUpscalingOptions(blk)
      desc.def = "native"
      if (desc.values.len() > 0 && !desc.values.contains(desc.def))
        desc.def = desc.values[0]
    }
    enabled = @() hasAntialiasingUpscaling() && !getGuiValue("compatibilityMode")
    infoImgPattern = "#ui/images/settings/upscaling/%s"
    needSkipCheckSystemConfigValue = true
  }

  antialiasingSharpening = { widgetType = "button" def = 0 blk = "video/antialiasing_sharpening" restart = false
    enabled = @() !getGuiValue("compatibilityMode")
    onClick = "onPostFxSettings"
    btnLocId = "options/setInPostFxSettings"
    delayed = true
  }

  ssaa = { widgetType = "list" def = "none" blk = "graphics/ssaa" restart = false
    values = [ "none", "4X" ]
    enabled = @() canDoBackgroundScale()
    onChanged = "ssaaClick"
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, 1.0)
    }
    infoImgPattern = "#ui/images/settings/ssaa/%s"
    setGuiValueToConfig = function(blk, desc, val) {
      let res = (val == "4X") ? 4.0 : 1.0
      setBlkValueByPath(blk, desc.blk, res)
    }
    configValueToGuiValue = @(val) (val == 4.0) ? "4X" : "none"
  }
  anisotropy = { widgetType = "options_bar" def = "2X" blk = "graphics/anisotropy" restart = false
    values = [ "off", "2X", "4X", "8X", "16X" ]
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, 2)
    }
    infoImgPattern = "#ui/images/settings/anisotropy/%s"
    setGuiValueToConfig = function(blk, desc, val) {
      let anis = (val == "16X") ? 16 : (val == "8X") ? 8 : (val == "4X") ? 4 : (val == "2X") ? 2 : 1
      setBlkValueByPath(blk, desc.blk, anis)
    }
    configValueToGuiValue = function(val) {
      if (val == 1)
        return "off"
      let strVal = val.tostring()
      return "".concat(strVal, "X")
    }

  }
  latency_nvidia = { widgetType = "list" def = "off" blk = "video/latency" restart = false
    init = function(_blk, desc) {
      desc.values <- getAvailableLatencyModes()
      desc.def = desc.values[0]
      desc.items <- desc.values.map(@(value) { text = localize("latency", value), tooltip = loc($"guiHints/latency_{value}") })
    }
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, -1)
    }
    setGuiValueToConfig = function(blk, desc, val) {
      let quality = (val == "on") ? 1 : (val == "boost") ? 2 : (val == "experimental") ? 4 : 0
      setBlkValueByPath(blk, desc.blk, quality)
    }
    configValueToGuiValue = function(val) {
      let value = (val == 1) ? "on" : (val == 2) ? "boost" : (val == 4) ? "experimental" : "off"
      return getAvailableLatencyModes().contains(value) ? value : "on"
    }
    onChanged = "latencyClick"
    isVisible = @() is_nvidia_gpu()
  }
  latency_amd = { widgetType = "list" def = "off" blk = "video/latency" restart = false
    init = function(_blk, desc) {
      desc.values <- getAvailableLatencyModes()
      desc.items <- desc.values.map(@(value) { text = localize("latency", value) })
    }
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, -1)
    }
    setGuiValueToConfig = function(blk, desc, val) {
      let quality = (val == "on") ? 1 : 0
      setBlkValueByPath(blk, desc.blk, quality)
    }
    configValueToGuiValue = function(val) {
      return (val == 0) ? "off" : "on"
    }
    onChanged = "latencyClick"
    enabled = @() isFrameGenerationOff(getGuiValue("frameGeneration"))
    isVisible = @() is_amd_gpu()
  }
  latency_intel = { widgetType = "list" def = "off" blk = "video/latency" restart = false
    init = function(_blk, desc) {
      desc.values <- getAvailableLatencyModes()
      desc.items <- desc.values.map(@(value) { text = localize("latency", value) })
    }
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, -1)
    }
    setGuiValueToConfig = function(blk, desc, val) {
      let quality = (val == "on") ? 1 : 0
      setBlkValueByPath(blk, desc.blk, quality)
    }
    configValueToGuiValue = function(val) {
      return (val == 0) ? "off" : "on"
    }
    onChanged = "latencyClick"
    enabled = @() isFrameGenerationOff(getGuiValue("frameGeneration"))
    isVisible = @() is_intel_gpu()
  }
  frameGeneration = { widgetType = "options_bar" def = getGeneratedFramesGuiValue(GENERATED_FRAMES.OFF) blk = "video/antialiasing_fgc" restart = false
    onChanged = "frameGenerationClick"
    hasValueHints = true
    init = function(blk, desc) {
      desc.values <- supportedGeneratedFramesValues(blk)
    }
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, GENERATED_FRAMES.OFF)
    }
    setGuiValueToConfig = function(blk, desc, val) {
      setBlkValueByPath(blk, desc.blk, getGeneratedFramesNum(val))
    }
    configValueToGuiValue = @(val) getGeneratedFramesGuiValue(val)
  }
  perfMetrics = { widgetType = "list" def = "fps" blk = "video/perfMetrics" restart = false
    onChanged = "perfMetricsChanged"
    hasValueHints = true
    init = function(_blk, desc) {
      desc.values <- getAvailablePerfMetricsModes()
    }
    function getValueFromConfig(blk, desc) {
      let mode = getBlkValueByPath(blk, desc.blk, -1)
      return perfValues?[mode] ?? desc.def
    }
    function setGuiValueToConfig(blk, desc, val) {
      
      setBlkValueByPath(blk, desc.blk, perfValues.findindex(@(name) name == val) ?? -1)
    }
  }
  texQuality = { widgetType = "options_bar" def = "high" blk = "graphics/texquality" restart = false
    init = function(_blk, desc) {
      let dgsTQ = getDgsTexQuality() 
      let configTexQuality = desc.values.indexof(getSystemConfigOption("graphics/texquality", "high")) ?? -1
      let sysTexQuality = [2, 1, 0].indexof(dgsTQ) ?? configTexQuality
      if (sysTexQuality == configTexQuality)
        return

      let restrictedValueName = localize("texQuality", desc.values[sysTexQuality])
      let restrictedValueItem = {
        text = colorize("badTextColor", $"{restrictedValueName} **")
        textStyle = "textStyle:t='textarea';"
      }
      desc.items <- []
      foreach (index, item in desc.values)
        desc.items.append((index <= sysTexQuality) ? localize("texQuality", item) : restrictedValueItem)
      desc.tooltipExtra <- colorize("badTextColor", "".concat("** ", loc("msgbox/graphicsOptionValueReduced/lowVideoMemory",
        { name = loc("options/texQuality"), value = restrictedValueName })))
      desc.hidden_values <- {ultralow = "ultralow"}
    }
    values = [ "low", "medium", "high" ]
    infoImgPattern = "#ui/images/settings/textureQuality/%s"
  }
  shadowQuality = { widgetType = "options_bar" def = "high" blk = "graphics/shadowQuality" restart = false
    init = function(_blk, desc) {
      desc.values <- !getGuiValue("compatibilityMode") ? [ "low", "medium", "high", "ultrahigh" ] : ["ultralow"]
    }
    infoImgPattern = "#ui/images/settings/shadowQuality/%s"
  }
  volfogQuality = { widgetType = "options_bar" def = "low" blk = "graphics/volfogQuality" restart = false
    values = [ "low", "medium", "high" ]
    isVisible = is_dev_version
  }
  grassQuality = { widgetType = "options_bar" def = "low" blk = "graphics/grassQuality" restart = false
    values = [ "low", "high" ]
    isVisible = is_dev_version
  }
  waterEffectsQuality = { widgetType = "options_bar" def = "high" blk = "graphics/waterEffectsQuality" restart = false
    values = [ "low", "medium", "high" ]
    infoImgPattern = "#ui/images/settings/waterFxQuality/%s"
  }
  fxQuality = { widgetType = "options_bar" def = "medium" blk = "graphics/fxQuality" restart = false
    onChanged = "fxQualityClick"
    enabled = @() !getGuiValue("compatibilityMode")
    infoImgPattern = "#ui/images/settings/fxQuality/%s"
    init = function(blk, desc) {
      local hasSsaa = false
      let ssaaDesc = getOptionDesc("ssaa")
      if (ssaaDesc.enabled()) {
        let guiVal = getGuiValue("ssaa")
        let hasGuiValue = guiVal != null
        hasSsaa = hasGuiValue
          ? guiVal != "none"
          : ssaaDesc.getValueFromConfig(blk, ssaaDesc) != 1.0
      }
      if (!getGuiValue("compatibilityMode")) {
        desc.values <- hasSsaa
          ? [ "low", "medium", "high" ]
          : [ "low", "medium", "high", "ultrahigh" ]
      }
      else {
        desc.values <- ["ultralow"]
      }
    }
  }
  fxDistortionStrength = { widgetType = "slider" def = 100 min = 0 max = 100 blk = "graphics/fxDistortionStrength" restart = false
    titleLocId = "options/haze"
    enabled = @() getFxDistortionAvailable()
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, desc.def / 100.0) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, val / 100.0) }
    configValueToGuiValue = @(val)(val * 100).tointeger()
    infoImgPattern = "#ui/images/settings/fxDistortionStrength/%s"
    availableInfoImgVals = [0, 20, 40, 60, 80, 100]
  }
  selfReflection = { widgetType = "checkbox" def = true blk = "render/selfReflection" restart = false
  }
  backgroundScale = { widgetType = "slider" def = 2 min = 0 max = 2 blk = "graphics/backgroundScale" restart = false
    blkValues = [ 0.7, 0.85, 1.0 ]
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, 1.0)
    }
    enabled = @() canDoBackgroundScale()
    setGuiValueToConfig = function(blk, desc, val) {
      local res = desc.blkValues?[val] ?? desc.def
      if (getGuiValue("ssaa") == "4X" && !getGuiValue("compatibilityMode"))
        res = 2.0
      setBlkValueByPath(blk, desc.blk, res)
    }
    infoImgPattern = "#ui/images/settings/resolution/%s"
    configValueToGuiValue = function(val) {
      if (getGuiValue("ssaa") == "4X" && !getGuiValue("compatibilityMode"))
        val = 2.0
      return findNearest(val, this.blkValues)
    }
  }
  landquality = { widgetType = "slider" def = 0 min = 0 max = 5 blk = "graphics/landquality" restart = false
    getMaxAvailable = @() is_direct_decals_available() ? 5 : 4
    hasValueHints = true
    infoImgPattern = "#ui/images/settings/terrainQuality/%s"
    availableInfoImgVals = [0, 1, 2, 3, 4, 5]
  }
  rendinstDistMul = { widgetType = "slider" def = 100 min = 50 max = riDistMulCapPct step = 10 blk = "graphics/rendinstDistMul" restart = false
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, desc.def / 100.0) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, val / 100.0) }
    configValueToGuiValue = @(val)(val * 100).tointeger()
    infoImgPattern = "#ui/images/settings/rendinstRange/%s"
    availableInfoImgVals = [50, 100, 150, 200, 250, 300, 350, 400, 450, 500]
  }
  rendinstExDistMul = { widgetType = "slider" def = 100 min = 50 max = riDistMulCapPct step = 10 blk = "graphics/rendinstExDistMul" restart = false
    getValueFromConfig = function(blk, desc) {
      
      return getBlkValueByPath(blk, desc.blk, getBlkValueByPath(blk, "graphics/rendinstDistMul", desc.def / 100.0))
    }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, val / 100.0) }
    configValueToGuiValue = @(val) round(val * 100).tointeger()
    infoImgPattern = "#ui/images/settings/rendinstExRange/%s"
    availableInfoImgVals = [50, 100, 150, 200, 250, 300, 350, 400, 450, 500]
  }
  skyQuality = { widgetType = "slider" def = 1 min = 0 max = 2 blk = "graphics/skyQuality" restart = false
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, 2 - desc.def) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, 2 - val) }
    configValueToGuiValue = @(val)(2 - val).tointeger()
  }
  cloudsQuality = { widgetType = "slider" def = 1 min = 0 max = 2 blk = "graphics/cloudsQuality" restart = false
    onChanged = "cloudsQualityClick"
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, 2 - desc.def) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, 2 - val) }
    configValueToGuiValue = @(val)(2 - val).tointeger()
    infoImgPattern = "#ui/images/settings/cloudQuality/%s"
    availableInfoImgVals = [0, 1, 2]
  }
  panoramaResolution = { widgetType = "slider" def = 8 min = 4 max = 16 blk = "graphics/panoramaResolution" restart = false
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, desc.def * 256) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, val * 256) }
    configValueToGuiValue = @(val)(val / 256).tointeger()
    infoImgPattern = "#ui/images/settings/panoramaQuality/%s"
    availableInfoImgVals = [7, 10, 13, 16]
  }
  physicsQuality = { widgetType = "slider" def = 3 min = 0 max = 5 blk = "graphics/physicsQuality" restart = false
  }
  grassRadiusMul = { widgetType = "slider" def = 80 min = 10 max = 180 blk = "graphics/grassRadiusMul" restart = false
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, desc.def / 100.0) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, val / 100.0) }
    configValueToGuiValue = @(val)(val * 100).tointeger()
    infoImgPattern = "#ui/images/settings/grassRange/%s"
    availableInfoImgVals = [10, 55, 100, 145, 180]
  }
  tireTracksQuality = { widgetType = "options_bar" def = "none" blk = "graphics/tireTracksQuality" restart = false
    values = [ "none", "medium", "high", "ultrahigh" ]
    configValueToGuiValue = @(val) this.values[val]
    getValueFromConfig = function(blk, desc) {
      return getBlkValueByPath(blk, desc.blk, 0)
    }
    setGuiValueToConfig = function(blk, desc, val) {
      let res = desc.values.indexof(val) ?? 0
      setBlkValueByPath(blk, desc.blk, res)
    }
    infoImgPattern = "#ui/images/settings/trackMarks/%s"
  }
  waterQuality = { widgetType = "options_bar" def = "high" blk = "graphics/waterQuality" restart = false
    values = [ "low", "medium", "high", "ultrahigh" ]
    infoImgPattern = "#ui/images/settings/waterQuality/%s"
  }
  giQuality = { widgetType = "options_bar" def = "low" blk = "graphics/giQuality" restart = false
    values = [ "low", "medium", "high" ], isVisible = @() true
    hasValueHints = true
    infoImgPattern = "#ui/images/settings/GI/%s"
  }
  ssaoQuality = { widgetType = "slider" def = 1 min = 1 max = 2 blk = "render/ssaoQuality" restart = false
    hasValueHints = true
    infoImgPattern = "#ui/images/settings/ssao/%s"
    availableInfoImgVals = [1, 2]
  }
  ssrQuality = { widgetType = "slider" def = 0 min = 0 max = 4 blk = "render/ssrQuality" restart = false
    infoImgPattern = "#ui/images/settings/ssr/%s"
    availableInfoImgVals = [0, 1, 2]
  }
  shadows = { widgetType = "checkbox" def = true blk = "render/shadows" restart = false
  }
  advancedShore = { widgetType = "checkbox" def = false blk = "graphics/advancedShore" restart = false
    infoImgPattern = "#ui/images/settings/advancedShores/%s"
  }
  mirrorQuality = { widgetType = "slider" def = 5 min = 0 max = 10 blk = "graphics/mirrorQuality" restart = false
    infoImgPattern = "#ui/images/settings/mirrorQuality/%s"
    availableInfoImgVals = [0, 1, 3, 5, 8, 10]
  }
  motionBlurStrength = { widgetType = "slider" def = 0 min = 0 max = 10 blk = "graphics/motionBlurStrength" restart = false
    enabled = @() !getGuiValue("compatibilityMode")
  }
  motionBlurCancelCamera = { widgetType = "checkbox" def = false blk = "graphics/motionBlurCancelCamera" restart = false
    enabled = @() !getGuiValue("compatibilityMode")
  }
  bloomQuality = { widgetType = "slider" def = 1 min = 0 max = 3 blk = "graphics/bloomQuality" restart = false
    enabled = @() !getGuiValue("compatibilityMode")
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, desc.def)}
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, val) }
    infoImgPattern = "#ui/images/settings/bloomQuality/%s"
    availableInfoImgVals = [0, 1, 2, 3]
  }
  cameraInCamera = { widgetType = "checkbox" def = false blk = "graphics/cameraInCamera" restart = false
    enabled = @() !getGuiValue("compatibilityMode") && is_dev_version()
    isVisible = @() is_dev_version()
  }
  lastClipSize = { widgetType = "checkbox" def = false blk = "graphics/lastClipSize" restart = false
    getValueFromConfig = function(blk, desc) { return getBlkValueByPath(blk, desc.blk, 4096) }
    setGuiValueToConfig = function(blk, desc, val) { setBlkValueByPath(blk, desc.blk, (val ? 8192 : 4096)) }
    configValueToGuiValue = @(val) val == 8192
    infoImgPattern = "#ui/images/settings/farTerrain/%s"
  }
  lenseFlares = { widgetType = "checkbox" def = false blk = "graphics/lenseFlares" restart = false
    enabled = @() !getGuiValue("compatibilityMode")
    infoImgPattern = "#ui/images/settings/lensFlare/%s"
  }
  localTone = { widgetType = "checkbox" def = false blk = "graphics/localTone" restart = false
    enabled = @() !getGuiValue("compatibilityMode")
  }
  lensDistortions = { widgetType = "checkbox" def = true blk = "graphics/lensDistortions" restart = false
    enabled = @() is_dev_version()
    isVisible = @() is_dev_version()
  }
  crashDeformEnabled = { widgetType = "checkbox" def = is_dev_version() blk = "graphics/crashDeformOn" restart = false
    enabled = @() is_dev_version() || hasFeature("crashDeformation")
    isVisible = @() is_dev_version() || hasFeature("crashDeformation")
  }

  jpegShots = { widgetType = "checkbox" def = true blk = "debug/screenshotAsJpeg" restart = false }
  hiResShots = { widgetType = "checkbox" def = false blk = "debug/screenshotHiRes" restart = false enabled = @() getGuiValue("ssaa") == "4X" }
  compatibilityMode = { widgetType = "checkbox" def = false blk = "video/compatibilityMode" restart = true
    onChanged = "compatibilityModeClick"
  }
  enableHdr = { widgetType = "checkbox" def = false blk = "video/enableHdr" enabled = @() is_hdr_available() }
  enableVr = {
    widgetType = "checkbox"
    blk = "gameplay/enableVR"
    def = false
    enabled = @() is_windows && (platformId == "win64" || is_dev_version()) && !getGuiValue("compatibilityMode")
      && (!isInFlight() || (!isExpoActive() && !isTestFlightFromShowroom() && isVrModeAllowedInEvent(getRoomEvent())))
      && getGuiValue("rayTracing", "off") == "off"
    onChanged = "vrModeClick"
  }
  vrMirror = { widgetType = "list" def = "left" blk = "video/vreye" restart = false values = [ "left", "right", "both" ]
  }
  vrStreamerMode = { widgetType = "checkbox" def = false blk = "video/vrStreamerMode" restart = false
  }
  displacementQuality = { widgetType = "slider" def = 2 min = 0 max = 4 blk = "graphics/displacementQuality" restart = false
    infoImgPattern = "#ui/images/settings/terrainDisplacement/%s"
    availableInfoImgVals = [0, 1, 2, 3, 4]
  }
  contactShadowsQuality = { widgetType = "slider" def = 0 min = 0 max = 2 blk = "graphics/contactShadowsQuality" restart = false
    infoImgPattern = "#ui/images/settings/contactShadows/%s"
    availableInfoImgVals = [0, 1, 2]
  }
  riGpuObjects = { widgetType = "checkbox" def = true blk = "graphics/riGpuObjects" restart = false
  }
  rayTracing = { widgetType = "list" def = "off" blk = "graphics/bvhMode" restart = false
    enabled = @() hasRT() && !getGuiValue("enableVr", false)
    values = has_enough_vram_for_rt() ? ["off", "low", "medium", "high", "ultra", "custom"] : ["off"]
    onChanged = "rayTracingClick"
    infoImgPattern = "#ui/images/settings/rtQuality/%s"
    getValueFromConfig = function(blk, desc) {
      let isEnabled = getBlkValueByPath(blk, "graphics/enableBVH", false)
      if (!isEnabled)
        return "off"
      return getBlkValueByPath(blk, desc.blk, desc.def)
    }
    setGuiValueToConfig = function(blk, desc, val) {
      let rtIsOn = val != "off"
      setBlkValueByPath(blk, "graphics/enableBVH", rtIsOn)
      setBlkValueByPath(blk, desc.blk, val)
    }
  }
  bvhDistance = { widgetType = "slider" def = 3000 min = 1000 max = 6000 blk = "graphics/bvhRiGenRange" restart = false enabled = hasRTGUI
    infoImgPattern = "#ui/images/settings/bvhDistance/%s"
    sliderPrintFormat = @(value) loc("options/bvhDistance/sliderPrintFormat", {value})
    availableInfoImgVals = [1000, 2650, 4300, 6000]
  }
  ptgi = { widgetType = "options_bar" def = "off" blk = "graphics/PTGIQuality" restart = false
    values = ["off", "medium"] enabled = hasRTGUI
    onChanged = "ptgiClick"
    infoImgPattern = "#ui/images/settings/ptGIQuality/%s"
  }
  rtao = { widgetType = "options_bar" def = "off" blk = "graphics/RTAOQuality" restart = false
    values = ["off", "low", "medium", "high"] enabled = hasRTAOGUI
    onChanged = "rtOptionChanged"
    infoImgPattern = "#ui/images/settings/rtAOQuality/%s"
  }
  rtsm = { widgetType = "options_bar" def = "off" blk = "graphics/enableRTSM" restart = false
    values = [ "off", "sun", "sun_and_dynamic" ]
    enabled = hasRTGUI
    onChanged = "rtOptionChanged"
    infoImgPattern = "#ui/images/settings/rtShadows/%s"
    getValueFromConfig = function(blk, desc) {
      if (getBlkValueByPath(blk, "graphics/bvhMode", "off") == "high")
        return "sun_and_dynamic"
      return getBlkValueByPath(blk, desc.blk, desc.def)
    }
  }
  rtsmQuality = { widgetType = "options_bar" def = "low" blk = "graphics/RTSMQuality" restart = false
    values = [ "low", "medium", "high" ]
    enabled = hasRTGUI
    onChanged = "rtOptionChanged"
    infoImgPattern = "#ui/images/settings/rtShadowsQuality/%s"
  }
  rtr = { widgetType = "options_bar" def = "off" blk = "graphics/RTRQuality" restart = false
    init = function(blk, desc) {
      let hasRR = blk == null ? isRRGUIEnabled() : isRRInConfig(blk)
      desc.values <- hasRR ? ["off", "low", "medium", "high", "ultra"] : ["off", "low", "medium", "high"]
    }
    getValueFromConfig = function(blk, desc) {
      let value = getBlkValueByPath(blk, desc.blk, desc.def)
      return (value == "ultra" && !isRRInConfig(blk)) ? "high" : value
    }
    enabled = hasRTGUI
    onChanged = "rtrClick"
    updateOnTabChange = @(_isCommon) mShared.updateRtrValues()
    infoImgPattern = "#ui/images/settings/rtReflections/%s"
    imgInfoForDependentValueFn = @(value) value == "ultra" ? { optRes = "high", imgPatternRes = "#ui/images/settings/rtReflections/%s" } : {}
  }
  rtrRes = { widgetType = "options_bar" def = "half" blk = "graphics/RTRRes" restart = false
    values = ["half", "full"]
    enabled = hasRTRResGUI
    onChanged = "rtOptionChanged"
    updateOnTabChange = @(_isCommon) enableGuiOption("rtrRes", hasRTRResGUI())
    infoImgPattern = "#ui/images/settings/rtResolution/%s"
  }
  rtDecals = { widgetType = "checkbox" def = false blk = "graphics/RTDecals" restart = false
    enabled = hasRTDecalsGUI
    onChanged = "rtOptionChanged"
    infoImgPattern = "#ui/images/settings/rtDecals/%s"
  }
  rtrWater = { widgetType = "checkbox" def = false blk = "graphics/RTRWater" restart = false
    enabled = hasRTGUI
    onChanged = "rtrWaterClick"
    infoImgPattern = "#ui/images/settings/rtWater/%s"
  }
  rtrWaterRes = { widgetType = "options_bar" def = "half" blk = "graphics/RTRWaterRes" restart = false
    values = ["half", "full"]
    enabled = hasRTRWater
    onChanged = "rtOptionChanged"
    infoImgPattern = "#ui/images/settings/rtWaterResolution/%s"
  }
  rtrTranslucent = { widgetType = "options_bar" def = "off" blk = "graphics/RTRTranslucent" restart = false
    values = ["off", "medium", "high"]
    enabled = hasRTGUI
    onChanged = "rtOptionChanged"
    infoImgPattern = "#ui/images/settings/rtTransQuality/%s"
  }
  rayReconstruction = { widgetType = "checkbox" def = false blk = "video/rayReconstruction" restart = false
    enabled = hasRayReconstructionGUI
    onChanged = "rayReconstructionChanged"
    infoImgPattern = "#ui/images/settings/rayReconstruction/%s"
  }
}

function validateInternalConfigs() {
  let errorsList = []
  foreach (id, desc in mSettings) {
    let widgetType = desc?.widgetType
    if (!isInArray(widgetType, ["list", "slider", "checkbox", "editbox", "options_bar", "button"]))
      errorsList.append(logError("sysopt.validateInternalConfigs()",
        $"Option '{id}' - 'widgetType' invalid or undefined."))
    if ((!("blk" in desc) || !(desc.blk instanceof String) || !desc.blk.len()) && (!("getValueFromConfig" in desc) || !("setGuiValueToConfig" in desc)))
      errorsList.append(logError("sysopt.validateInternalConfigs()",
        $"Option '{id}' - 'blk' invalid or undefined. It can be undefined only when both getValueFromConfig & setGuiValueToConfig are defined."))
    if (("onChanged" in desc) && !(desc.onChanged instanceof Function))
      errorsList.append(logError("sysopt.validateInternalConfigs()",
        $"Option '{id}' - 'onChanged' function not found in sysopt.shared."))

    let def = desc?.def
    if (def == null)
      errorsList.append(logError("sysopt.validateInternalConfigs()",
        $"Option '{id}' - 'def' undefined."))

    let uiType = desc.uiType
    if ( widgetType == "checkbox" ) {
      if (def != null && uiType != "bool")
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'widgetType'/'def' conflict."))
    }
    else if ( widgetType == "slider" ) {
      if (def != null && uiType != "integer")
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'widgetType'/'def' conflict."))
      const invalidVal = -1
      let vMin = desc?.min ?? invalidVal
      let vMax = desc?.max ?? invalidVal
      let safeDef = (def != null) ? def : invalidVal
      if (!("min" in desc) || !("max" in desc) || type(vMin) != uiType || type(vMax) != uiType
          || vMin > vMax || vMin > safeDef || safeDef > vMax)
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'min'/'def'/'max' conflict."))
    }
    else if ( widgetType == "options_bar") {
      if (!desc?.values.len())
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'values' is empty or undefined."))
    }
    else if ( widgetType == "list") {
      if (def != null && uiType != "string")
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'widgetType'/'def' conflict."))
      let values = desc?.values ?? []
      if (!values.len())
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'values' is empty or undefined."))
      if (def != null && values.len() && !isInArray(def, values))
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'def' is not listed in 'values'."))
    }
    else if ( widgetType == "editbox" ) {
      if (def != null && uiType != "integer" && uiType != "float" && uiType != "string")
        errorsList.append(logError("sysopt.validateInternalConfigs()",
                                   $"Option '{id}' - 'widgetType'/'def' conflict."))
      let maxlength = desc?.maxlength ?? -1
      if (maxlength < 0 || (def != null && def.tostring().len() > maxlength))
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Option '{id}' - 'maxlength'/'def' conflict."))
    }
    else if (widgetType == "button") {
      let { onClick = null } = desc
      if (onClick == null)
        errorsList.append(logError("sysopt.validateInternalConfigs()", $"Option '{id}' - missing onClick."))
    }
  }

  eachBlock(mQualityPresets, function(v, k) {
    if (v.paramCount() == 0)
      errorsList.append(logError("sysopt.validateInternalConfigs()",
       $"Quality presets - 'qualityPresets' k='{k}' contains invalid data."))
    if (!(k in mSettings))
      errorsList.append(logError("sysopt.validateInternalConfigs()",
        $"Quality presets - k='{k}' is not found in 'settings' table."))
    let desc = getOptionDesc(k)
    if (desc?.needSkipCheckSystemConfigValue ?? false)
      return
    if (("graphicsQuality" in mSettings) && ("values" in mSettings.graphicsQuality)) {
      let qualityValues = mSettings.graphicsQuality.values
      foreach (quality in qualityValues) {
        if (quality == "custom")
          continue
        if (v?[quality] == null) {
          errorsList.append(logError("sysopt.validateInternalConfigs()",
            $"Quality presets - k='{k}', graphics quality '{quality}' not exists."))
          continue
        }
        let guiValue = configValueToGuiValue(k, v[quality])
        if (guiValue != validateGuiValue(k, guiValue))
          errorsList.append(logError("sysopt.validateInternalConfigs()",
            $"Quality presets - k='{k}', v.{quality}='{guiValue}' is invalid value for '{k}'."))
      }
    }
  })

  foreach (section in mUiStruct) {
    let { id = null, items = null } = section
    let ids = items ? items : id ? [ id ] : []
    foreach (itemId in ids)
      if (!(itemId in mSettings))
        errorsList.append(logError("sysopt.validateInternalConfigs()",
          $"Array uiStruct - Option '{itemId}' not found in 'settings' table."))
  }

  mScriptValid = !errorsList.len()
  if (is_dev_version())
    mValidationError = "\n".join(errorsList, true)
  if (!mScriptValid)
    script_net_assert_once("system_options_not_valid",
      $"not valid system option list /*errorString = {"\n".join(errorsList, true)}*/")
}

function refreshCfgDiffsFromBlk() {
  mCfgDiffs.clear()
  if (!hasFeature("HasTabsInGraphicsOption"))
    return
  foreach (unitType in unitTypes.types) {
    if (!(unitType?.hasGraphicsPreset ?? false))
      continue
    let tag = unitType?.tag ?? ""
    if (tag == "")
      continue
    let diffBlk = mBlk?[$"{CONFIG_DIFF_PATH_PREFIX}{tag}"]
    if (diffBlk != null)
      mCfgDiffs[tag] <- diffBlk
  }
}

function configRead() {
  mCfgInitial = {}
  mCfgCurrent = {}
  mCfgCommon.clear()
  mCfgDiffsCurrent.clear()
  mActiveTabTags.clear()
  mBlk = blkOptFromPath(get_config_name())
  refreshCfgDiffsFromBlk()

  foreach (id, desc in mSettings) {
    if ("init" in desc)
      desc.init(mBlk, desc)
    local value = readGuiValueFromBlk(id, mBlk)
    let validated = validateGuiValue(id, value)
    mCfgInitial[id] <- (desc?.isVisible() ?? true) ? value : validated
    mCfgCurrent[id] <- validated
    mCfgCommon[id] <- mCfgCurrent[id]
  }

  foreach (tag, diffBlk in mCfgDiffs) {
    let tagCfg = {}
    foreach (id, desc in mSettings) {
      let blkPath = desc?.blk
      if (blkPath == null)
        continue
      if (getBlkValueByPath(diffBlk, blkPath, null) == null)
        continue
      tagCfg[id] <- validateGuiValue(id, readGuiValueFromBlk(id, diffBlk))
    }
    mCfgDiffsCurrent[tag] <- tagCfg
  }
  mCfgDiffsInitial = getEffectiveDiffs()

  if (!mCfgStartup.len())
    foreach (id, value in mCfgCurrent)
      mCfgStartup[id] <- value

  if (!mCfgApplied.len()) {
    foreach (id, value in mCfgCurrent)
      mCfgApplied[id] <- value
    mCfgDiffsApplied = mCfgDiffsInitial
  }
}

function configWrite() {
  if (! isPC)
    return;
  if (!mBlk)
    return

  if (was_screenshot_applied_to_config()) {
    log("[sysopt] Config was modified by screenshot, skipping save")
    return
  }

  log("[sysopt] Saving config:")
  foreach (optionId, value in mCfgCurrent) {
    let tag = getActiveTagForOption(optionId)
    if (tag == "")
      mCfgCommon[optionId] <- value
    else {
      if (tag not in mCfgDiffsCurrent)
        mCfgDiffsCurrent[tag] <- {}
      mCfgDiffsCurrent[tag][optionId] <- value
    }
  }

  foreach (id, _ in mCfgCurrent) {
    let value = mCfgCommon?[id] ?? getGuiValue(id)
    if (mCfgInitial?[id] != value)
      log($"[sysopt] {id}: {mCfgInitial?[id] ?? "null"} -> {value}")
    let desc = getOptionDesc(id)

    if (!(desc?.isVisible() ?? true))
      continue

    if ("setGuiValueToConfig" in desc)
      desc.setGuiValueToConfig(mBlk, desc, value)
    else
      setBlkValueByPath(mBlk, desc.blk, value)
  }

  foreach (tag, _diffBlk in mCfgDiffs)
    mBlk.removeBlock($"{CONFIG_DIFF_PATH_PREFIX}{tag}")

  foreach (tag, tagCfg in mCfgDiffsCurrent) {
    let blkName = $"{CONFIG_DIFF_PATH_PREFIX}{tag}"
    mBlk.removeBlock(blkName)
    local diffBlk = null
    foreach (id, value in tagCfg) {
      let desc = getOptionDesc(id)
      if (!(desc?.isVisible() ?? true))
        continue
      let commonValue = (id in mCfgCommon) ? mCfgCommon[id] : null
      if (value == commonValue)
        continue
      if (diffBlk == null)
        diffBlk = mBlk.addBlock(blkName)
      if ("setGuiValueToConfig" in desc)
        desc.setGuiValueToConfig(diffBlk, desc, value)
      else
        setBlkValueByPath(diffBlk, desc.blk, value)
    }
  }

  mBlk.saveToTextFile(get_config_name())
  refreshCfgDiffsFromBlk()
  log("[sysopt] Config saved.")
}

function init() {
  let blk = blkOptFromPath(get_config_name())
  foreach (_id, desc in mSettings) {
    if ("init" in desc)
      desc.init(blk, desc)
    if (("onChanged" in desc) && desc.onChanged instanceof String)
      desc.onChanged = (desc.onChanged in mShared) ? mShared[desc.onChanged] : null
    let uiType = ("def" in desc) ? type(desc.def) : null
    desc.uiType <- uiType
    desc.widgetId <- null
  }

  validateInternalConfigs()
}

function configFree() {
  mBlk = null
  mHandler = null
  mView = null
  mCfgInitial = {}
  mCfgCurrent = {}
  mCfgDiffsInitial = {}
  mCfgCommon.clear()
  mCfgDiffs.clear()
  mCfgDiffsCurrent.clear()
  mActiveTabTags.clear()
}

function resetGuiOptions() {
  mCfgCommon.clear()
  mCfgDiffsCurrent.clear()
  mActiveTabTags.clear()

  if (mBlk) {
    foreach (tag, _diffBlk in mCfgDiffs)
      mBlk.removeBlock($"{CONFIG_DIFF_PATH_PREFIX}{tag}")
  }
  mCfgDiffs.clear()

  foreach (id, value in mCfgInitial) {
    setGuiValue(id, value)
  }
  updateGuiNavbar()
}

function onGuiLoaded() {
  if (!mScriptValid)
    return

  mShared.setCustomSettings()
  mShared.presetCheck()
  updateGuiNavbar(true)
}

function onGuiUnloaded() {
  updateGuiNavbar(false)
}

function configMaintain() {
  if (mMaintainDone)
    return
  mMaintainDone = true
  if (!isPC)
    return
  if (!mScriptValid)
    return

  let graphicsQuality = getSystemConfigOption("graphicsQuality", "high")
  if (graphicsQuality == "user") { 
    let isCompatibilityMode = getSystemConfigOption("video/compatibilityMode", false)
    setSystemConfigOption("graphicsQuality", isCompatibilityMode ? "ultralow" : "high")
  }

  if (getSystemConfigOption("graphics/bvhMode", "off") != "off") {
    if (is_platform_macosx || graphicsQuality == "ultralow" || !has_ray_query())
      setSystemConfigOption("graphics/bvhMode", "off")
  }

  configRead()

  mShared.setCustomSettings()
  mShared.presetCheck()

  if (isSavePending()) {
    log("[sysopt] Graphics settings maintenance, config.blk repaired.")
    configWrite()
  }

  configFree()
}

function applyRestartEngine(reloadScene, shouldDoItOnSceneSwitch) {
  mCfgApplied = getCommonViewCurrent()
  mCfgDiffsApplied = getEffectiveDiffs()

  log("[sysopt] Resetting renderer.")
  applyRendererSettingsChange(reloadScene, shouldDoItOnSceneSwitch)
}

function isReloadSceneRerquired() {
  foreach (optionId in reloadSceneOptionIds)
    if (optionId in mCfgApplied && optionId in mCfgCurrent
        && mCfgApplied[optionId] != mCfgCurrent[optionId])
      return true
  return false
}

let isOnlyCommonOption = @(optionId) isInArray(optionId, reloadSceneOptionIds)
  || (mSettings?[optionId].restart ?? false)
  || (mSettings?[optionId].onlyCommonTabAvailable ?? false)


function onRestartClient() {
  configWrite()
  configFree()
  applyRestartClient()
}

function hotReloadOrRestart(shouldDoItOnSceneSwitch = true) {
  if (isSavePending())
    configWrite()

  let restartPending = isRestartPending()
  if (!restartPending && isHotReloadPending())
    applyRestartEngine(isReloadSceneRerquired(), shouldDoItOnSceneSwitch)

  configFree()

  if (restartPending) {
    let func_restart = function() {
      applyRestartClient()
    }

    if (canRestartClient()) {
      let message = "\n".concat(loc("msgbox/client_restart_required"), loc("msgbox/restart_now"))
      scene_msg_box("sysopt_apply", null, message, [
          ["restart", func_restart],
          ["no"],
        ], "restart", { cancel_fn = @() null })
    }
    else {
      let message = loc("msgbox/client_restart_required")
      scene_msg_box("sysopt_apply", null, message, [
          ["ok"],
        ], "ok", { cancel_fn = @() null })
    }
  }
}

function onConfigApply() {
  if (!mScriptValid)
    return

  if (mView == null)
    return

  mShared.presetCheck()
  onGuiUnloaded()
  hotReloadOrRestart()
}

function onConfigApplyWithoutUiUpdate() {
  if (!mScriptValid)
    return

  mShared.presetCheck()
  hotReloadOrRestart()
}

let isCompatibilityMode = @() mCfgStartup?.compatibilityMode
  ?? getSystemConfigOption("video/compatibilityMode", false)

let isVrModeEnable = @() getGuiValue("enableVr")
  ?? getSystemConfigOption("gameplay/enableVR", false)

function onGuiOptionChanged(obj) {
  let objId = obj?.isValid() ? obj.id : null
  if (!objId)
    return
  let id = getOptionIdByObjId(objId)

  let desc = getOptionDesc(id)
  if (!desc)
    return

  let curValue = mCfgCurrent?[id]
  if (curValue == null)  
    return

  local value = null
  let raw = obj.getValue()
  let { widgetType } = desc
  if (widgetType == "button")
    return

  if ( widgetType == "checkbox" ) {
    value = raw == true
  }
  else if ( widgetType == "slider" ) {
    value = raw.tointeger()
  }
  else if ( widgetType == "list" || widgetType == "options_bar") {
    value = desc.values[raw]
  }
  else if ( widgetType == "editbox") {
    let {uiType} = desc
    if (uiType == "integer")
      value = (regexp2(@"^\-?\d+$").match(strip(raw))) ? raw.tointeger() : null
    else if (uiType == "float")
      value = (regexp2(@"^\-?\d+(\.\d*)?$").match(strip(raw))) ? raw.tofloat() : null
    else if ( uiType == "string")
      value = raw.tostring()
    if (value == null) {
      value = curValue
      setGuiValue(id, value, false)
    }
  }

  if (value == curValue)
    return

  
  setGuiValue(id, value, widgetType == "editbox")

  let activeTag = getActiveTagForOption(id)
  if (activeTag == "")
    mCfgCommon[id] <- mCfgCurrent[id] 
  else {
    if (activeTag not in mCfgDiffsCurrent)
      mCfgDiffsCurrent[activeTag] <- {}
    mCfgDiffsCurrent[activeTag][id] <- mCfgCurrent[id]
  }
  if (("onChanged" in desc) && desc.onChanged)
    desc.onChanged()

  if (id != "graphicsQuality")
    mShared.presetCheck()
  updateGuiNavbar(true)

  updateOptionChangedIcon(id)

  tryUpdateOptionImage(id)
}

function isUnitTypeTabEnabled(esUnitType) {
  if (esUnitType == ES_UNIT_TYPE_HUMAN)
    return isInHangar() || isHumanMission()
  return true
}

function setCurTabIdx(unitTypesTabs) {
  if (!hasFeature("HasTabsInGraphicsOption"))
    return

  let curUnitType = isInFlight() && isHumanMission() ? ES_UNIT_TYPE_HUMAN : ES_UNIT_TYPE_INVALID
  let suitableTabIdx = unitTypesTabs.findindex(@(tab) tab?.esUnitType == curUnitType) ?? 0
  if (suitableTabIdx > 0) 
    mHandler.selectUnitTypeTab(suitableTabIdx, unitTypesTabs[suitableTabIdx]?.unitTypeTag ?? "")
}

let getUnitTypesTabs = @() [{ locId = "unlocks/group/common" }]
  .extend(unitTypes.types
    .filter(@(v) (v?.hasGraphicsPreset ?? false) && (v?.isAvailable() ?? false))
    .map(@(v) { image = v.testFlightIcon, unitTypeTag = v.tag, esUnitType = v.esUnitType }))


let isItemShown = @(itemId) !(itemId in platformDependentOpts && getVideoModes().len() == 0 && !is_windows)
  && (getOptionDesc(itemId)?.isVisible() ?? true)

const KIND_BY_WIDGET = { checkbox = "switchbox", list = "combobox" }


function mkViewRow(itemId, hasLabel) {
  let desc = getOptionDesc(itemId)
  desc.widgetId = $"sysopt_{itemId}"
  let { widgetType } = desc
  if (widgetType == "slider")
    desc.step <- desc?.step ?? max(1, round((desc.max - desc.min) / mMaxSliderSteps).tointeger())
  let isEnabled = desc?.enabled() ?? true
  let row = {
    id = $"{itemId}_tr"
    itemId = desc.widgetId
    optId = itemId
    label = !hasLabel ? ""
      : "".concat(loc(desc?.titleLocId ?? $"options/{itemId}"), (desc?.restart ?? false) ? $"{nbsp}*" : "")
    control = {
      kind = KIND_BY_WIDGET?[widgetType] ?? widgetType
      min = desc?.min
      max = desc?.max
      step = desc?.step
      hasValueText = desc?.sliderPrintFormat != null
      maxLength = desc?.maxlength
      text = widgetType == "button" ? loc(desc?.btnLocId ?? "") : null
      funcName = desc?.onClick
      isDelayed = desc?.delayed ?? false
    }
  }
  let item = getViewValue(itemId, mCfgCurrent[itemId]).__update({
    items = (widgetType == "list" || widgetType == "options_bar") ? getOptionValueItems(itemId, desc) : null
    enabled = isEnabled
    disabledTooltip = isEnabled ? null : getDisabledOptionTooltip(itemId)
    hasChangedRow = hasFeature("HasTabsInGraphicsOption") && isOptionChangedFromCommon(itemId, true, "")
  })
  return { row, item }
}

function fillViewOptions(handler, view) {
  mView = view
  mHandler = handler
  if (!mScriptValid)
    return view.showSections([], {}, "\n".concat(loc("msgbox/internal_error_header"), mValidationError))

  configRead()
  let unitTypesTabs = getUnitTypesTabs()
  let tabs = !hasFeature("HasTabsInGraphicsOption") ? null : unitTypesTabs.map(@(tab) {
    text = tab?.locId ? loc(tab.locId) : null
    image = tab?.image
    unitTypeTag = tab?.unitTypeTag ?? ""
    disabled = !isUnitTypeTabEnabled(tab?.esUnitType ?? ES_UNIT_TYPE_INVALID)
  })
  let viewItems = {}
  let sections = mUiStruct.map(function(section, sectionIdx) {
    let { title, id = null, items = null, addTitleInfo = null, hasTabs = false } = section
    let addTxt = addTitleInfo == null ? "" : loc("ui/parentheses/space", { text = loc(addTitleInfo) })
    return {
      sectionIdx
      titleId = title
      title = "".concat(loc(title), addTxt)
      tabs = hasTabs ? tabs : null
      rows = (items ?? (id ? [id] : [])).filter(isItemShown).map(function(itemId) {
        let { row, item } = mkViewRow(itemId, items != null)
        viewItems[row.itemId] <- item
        return row
      })
    }
  })
  view.showSections(sections, viewItems)
  onGuiLoaded()
  setCurTabIdx(unitTypesTabs)
}

function saveTabValues(sectionItems, tag) {
  foreach (optionId in sectionItems) {
    if (!(optionId in mCfgCurrent))
      continue
    let value = mCfgCurrent[optionId]
    if (tag == "")
      mCfgCommon[optionId] <- value
    else if (!isOnlyCommonOption(optionId)) {
      if (tag not in mCfgDiffsCurrent)
        mCfgDiffsCurrent[tag] <- {}
      mCfgDiffsCurrent[tag][optionId] <- value
    }
  }
}

function applyTabValues(sectionItems, isCommon, unitTypeTag) {
  foreach (optionId in sectionItems) {
    let widgetId = getOptionDesc(optionId)?.widgetId
    if (mView == null || widgetId == null)
      continue

    if (optionId in mCfgCommon) {
      local target = mCfgCommon[optionId]
      if (!isCommon && unitTypeTag != "" && unitTypeTag in mCfgDiffsCurrent
          && optionId in mCfgDiffsCurrent[unitTypeTag])
        target = mCfgDiffsCurrent[unitTypeTag][optionId]
      setGuiValue(optionId, target)
    }

    let isLocked = isOnlyCommonOption(optionId) ? !isCommon : null
    let hasChangedRow = hasFeature("HasTabsInGraphicsOption")
      ? isOptionChangedFromCommon(optionId, isCommon, unitTypeTag) : null
    mView.setItem(widgetId, { isLocked, hasChangedRow }.filter(@(v) v != null))
  }
}

function updateTabDependentOptions(sectionItems, isCommon) {
  foreach (optionId in sectionItems)
    getOptionDesc(optionId)?.updateOnTabChange(isCommon)
}

function updateGuiOptionsGroup(groupIdx, isCommon, unitTypeTag) {
  let prevTag = mActiveTabTags?[groupIdx] ?? ""
  unitTypeTag = isCommon ? "" : unitTypeTag
  let sectionItems = mUiStruct?[groupIdx].items ?? []

  if (prevTag != unitTypeTag) {
    saveTabValues(sectionItems, prevTag)
    mActiveTabTags[groupIdx] <- unitTypeTag
  }
  applyTabValues(sectionItems, isCommon, unitTypeTag)
  updateTabDependentOptions(sectionItems, isCommon)
  updateGuiNavbar(true)
}

function resetActiveTabDiffs() {
  if (!hasFeature("HasTabsInGraphicsOption"))
    return

  foreach (sectionIdx, tag in mActiveTabTags) {
    if (tag == "")
      continue
    let items = mUiStruct?[sectionIdx].items ?? []
    let tagCfg = mCfgDiffsCurrent?[tag]
    foreach (optionId in items) {
      if (tagCfg != null && optionId in tagCfg)
        tagCfg.$rawdelete(optionId)
      if (optionId in mCfgCommon)
        setGuiValue(optionId, mCfgCommon[optionId])
      updateOptionChangedIcon(optionId)
    }
    if (tagCfg != null && tagCfg.len() == 0)
      mCfgDiffsCurrent.$rawdelete(tag)

    updateTabDependentOptions(items, false)
  }
  updateGuiNavbar(true)
}

function checkShowGraphicSettingsWasModified() {
  if (!isPC)
    return
  let needShow = loadLocalAccountSettings(NEED_SHOW_GRAPHICS_AA_SETTINGS_MODIFIED, true)
  if (!needShow)
    return

  saveLocalAccountSettings(NEED_SHOW_GRAPHICS_AA_SETTINGS_MODIFIED, false)
  let graphicsQuality = getSystemConfigOption("graphicsQuality", "high")
  if (graphicsQuality != "high")
    return

  scene_msg_box(
    "graphic_aa_settings_was_modified",
    null,
    loc("msgbox/graphic_aa_settings_was_modified"),
    [
      [
        "open_settings",
        @() broadcastEvent("showOptionsWnd", { group = "graphicsParameters" })
      ],
      ["continue", function() {}]
    ],
    "continue"
  )
}

function disableVrModeValue() {
  if (mCfgInitial.len() == 0)
    configRead()

  if (!isVrModeEnable())
    return

  setGuiValue("enableVr", false)
  hotReloadOrRestart(false)
}

function setQualityPreset(presetName, force = false) {
  if (mCfgInitial.len() == 0)
    configRead()

  setGuiValue("graphicsQuality", presetName, mHandler == null)
  getOptionDesc("graphicsQuality")?.onChanged(true)
  updateGuiNavbar(true)
  if (force)
    configWrite()
}

eventbus_subscribe("on_force_graphics_preset", function(event) {
  let {graphicsPreset} = event
  setQualityPreset(graphicsPreset, true)
})

eventbus_subscribe("on_force_graphics_preset_and_apply", function(event) {
  let {graphicsPreset} = event
  setQualityPreset(graphicsPreset, true)
  hotReloadOrRestart()
})


init()


return freeze({
  fillSystemGuiOptions = fillViewOptions
  resetSystemGuiOptions = resetGuiOptions
  resetSystemActiveTabDiffs = resetActiveTabDiffs
  getActiveTabDiffSectionTitles
  onSystemGuiOptionChanged = onGuiOptionChanged
  onRestartClient = onRestartClient
  getVideoResolution = mShared.getVideoResolution
  isCompatibilityMode = isCompatibilityMode
  onSystemOptionsApply = onConfigApply
  canUseGraphicsOptions = canUseGraphicsOptions
  systemOptionsMaintain = configMaintain
  overrideUiStruct = @(struct) mUiStruct = struct
  setQualityPreset
  localizaQualityPreset
  onConfigApplyWithoutUiUpdate
  canShowGpuBenchmark
  getSystemOptionInfoView = getOptionInfoView
  onSystemOptionValueHover
  checkShowGraphicSettingsWasModified
  isVrModeEnable
  disableVrModeValue
  updateGuiOptionsGroup
  getOptionDiffTags
  getOptionSectionTitle
  getOptionIdByObjId
  isNeuralRenderingSupported
})
