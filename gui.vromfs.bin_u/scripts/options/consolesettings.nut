import "%scripts/utils/datablockConverter.nut" as blkUtil
import "%scripts/clientState/applyRendererSettingsChange.nut" as applyRendererSettingsChange
from "graphicsOptions" import is_hfr_supported
from "blkGetters" import get_settings_blk
from "%sqstd/platform.nut" import platformAlias, platformId, isSony
from "consoleUserConfig" import console_save_user_config
from "%scripts/dagui_library.nut" import *
from "app" import is_dev_version

enum consoleGraphicsPreset {
  QUALITY, 
  PERFORMANCE,
  RAYTRACED,
  RAYTRACED_QUALITY,
  QUALITY_FSR
}

let consoleGraphicsPresetMappingNames = {
  quality = consoleGraphicsPreset.QUALITY,
  performance = consoleGraphicsPreset.PERFORMANCE,
  raytraced = consoleGraphicsPreset.RAYTRACED,
  raytraced_quality = consoleGraphicsPreset.RAYTRACED_QUALITY,
  quality_fsr = consoleGraphicsPreset.QUALITY_FSR
}


let vDefaultSyncModeNames = [ "thirty", "sixty", "unlimited" ]
let vHfrSyncModeNames = [ "fourty", "sixty", "hundred_twenty", "unlimited" ]

let allLfrModes = {
  xbox = { thirty    = { video = { vsync = true  freqLevel = 0 } },
           sixty     = { video = { vsync = true  freqLevel = 2 } },
           unlimited = { video = { vsync = false freqLevel = 4 } } }
  ps4  = { thirty    = { video = { vsync = true  frameSkip = 1 } },
           sixty     = { video = { vsync = true  frameSkip = 0 } },
           unlimited = { video = { vsync = false frameSkip = 0 } } }
  ps5  = { thirty    = { video = { vsync = true  freqLevel = 0 } },
           sixty     = { video = { vsync = true  freqLevel = 1 } },
           unlimited = { video = { vsync = false freqLevel = 4 } } }
}

let allHfrModes = {
  xbox = { fourty         = { video = { vsync = true  freqLevel = 1 } },
           sixty          = { video = { vsync = true  freqLevel = 2 } },
           hundred_twenty = { video = { vsync = true  freqLevel = 3 } },
           unlimited      = { video = { vsync = false freqLevel = 4 } } }
  ps5  = { fourty         = { video = { vsync = true  freqLevel = 0 } },
           sixty          = { video = { vsync = true  freqLevel = 1 } },
           hundred_twenty = { video = { vsync = true  freqLevel = 2 } },
           unlimited      = { video = { vsync = false freqLevel = 4 } } }
}

let getModes = @(all) all?[platformId] ?? all?[platformAlias] ?? []
let lfrModes = getModes(allLfrModes)
let hfrModes = getModes(allHfrModes)

function canSetVSyncMode() {
  if (isSony && !is_dev_version())
    return false
  let modes = is_hfr_supported() ? allHfrModes : allLfrModes
  return (platformId in modes) || (platformAlias in modes)
}

function getAvailableVSyncModes() {
  return is_hfr_supported() ? vHfrSyncModeNames : vDefaultSyncModeNames
}


function getVSyncModeIdx(fromFreqLevel = false) {
  let settings = get_settings_blk()
  let modeNames = getAvailableVSyncModes()

  if (!fromFreqLevel) {
    let modeName = settings?["vsync_mode"]
    if (modeNames.contains(modeName))
      return modeNames.indexof(modeName)
  }

  let video = settings?.video
  if (video) {
    let modes = is_hfr_supported() ? hfrModes : lfrModes
    return modeNames.findindex(@(name) modes[name].video.vsync == video.vsync && modes[name].video?.freqLevel == video?.freqLevel) ?? 0
  }

  return modeNames.indexof("sixty");
}


function setVSyncMode(modeIdx) {
  if (getVSyncModeIdx() == modeIdx)
    return

  let modeName = getAvailableVSyncModes()[modeIdx]
  let cfg = blkUtil.dataToBlk(is_hfr_supported() ? hfrModes[modeName] : lfrModes[modeName])
  cfg["vsync_mode"] = modeName

  console_save_user_config(cfg)
  applyRendererSettingsChange()
}


return {
  canSetVSyncMode
  getAvailableVSyncModes
  getVSyncMode = getVSyncModeIdx
  setVSyncMode
  consoleGraphicsPresetMappingNames
}
