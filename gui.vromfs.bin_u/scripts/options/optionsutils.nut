import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/options/optionsStorage.nut" import get_thermovision_colors
from "%scripts/slotbar/playerCurUnit.nut" import showedUnit
from "%scripts/missions/missionsUtils.nut" import getDynamicLayouts
from "%scripts/missions/missionsStates.nut" import get_mission_settings
from "gameOptions" import get_option_bool
from "%sqstd/datablock.nut" import blkFromPath
from "guiOptions" import get_gui_option
from "mission" import get_game_mode
from "%sqstd/string.nut" import startsWith
from "%scripts/dagui_natives.nut" import get_thermovision_index, set_thermovision_index
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "%scripts/utils_sa.nut" import findNearest

let { GUI } = require("%scripts/utils/configs.nut")

let changedOptionReqRestart = mkHardPersistWatched("options.optionsUtils")("changedOptionReqRestart", {})

let createDefaultOption = function() {
  return {
    type = -1
    id = ""
    title = null 
    hint = null  
    value = null
    controlType = optionControlType.LIST
    hasWarningIcon = false
    context = null
    optionCb = null
    items = null
    icons = null
    values = null
    needShowValueText = false
    needCommonCallback = true
    needRestartClient = false
    diffCode = null
    defaultValue = null
    prevValue = null

    getTrId = @() $"{this.id}_tr"

    getTitle = @() this.title || loc($"options/{this.id}")

    getCurrentValueLocText = @() this.getValueLocText(this.value)

    getValueLocText = function(val) {
      let ctype = this.controlType
      if (ctype == optionControlType.CHECKBOX) {
        if (val == true)
          return loc("options/yes")
        else if (val == false)
          return loc("options/no")
      }

      else if ( ctype == optionControlType.LIST) {
        let result = this.items?[this.values.indexof(val)]
        local locKey = (u.isString(result)) ? result : (result?.text ?? "")
        if (startsWith(locKey, "#"))
          locKey = locKey.slice(1)
        return loc(locKey)
      }
      else {
        if (val != null)
          return val.tostring()
      }
      return ""
    }

    onChangeCb = null
  }
}

let fillBoolOption = function(descr, id, optionIdx, customHintId = null) {
  descr.id = id
  descr.controlType = optionControlType.CHECKBOX
  descr.controlName <- "switchbox"
  descr.value = get_option_bool(optionIdx)
  descr.boolOptionIdx <- optionIdx
  if (customHintId) {
    descr.title = loc($"options/{customHintId}")
    descr.hint = loc($"guiHints/{customHintId}")
  }
}

let setHSVOption_ThermovisionColor = function(_desrc, value) {
  set_thermovision_index(value)
}

let fillHSVOption_ThermovisionColor = function(descr) {
  descr.id = "color_picker_hue_tank_tv"
  descr.items = []
  descr.values = []

  local idx = 0
  foreach (it in get_thermovision_colors()) {
    descr.items.append({ rgb = it.menu_rgb })
    descr.values.append(idx)
    idx++
  }

  descr.value = get_thermovision_index()
}

function addHueParamsToOptionDescr(descr, hue, text = null, sat = null, val = null) {
  let defV = hue > 360 ? 1.0 : 0.7
  descr.items.append({ hue, sat = sat ?? defV, val = val ?? defV, text })
  descr.values.append(hue)
}


function fillHueSaturationBrightnessOption(descr, id, defHue = null, defSat = null, defBri = null,
  curHue = null) {
  let hueStep = 22.5
  if (curHue == null)
    curHue = get_gui_option(descr.type)
  if (!is_numeric(curHue))
    curHue = -1

  descr.id = id
  descr.items = []
  descr.values = []
  if (defHue != null)
    addHueParamsToOptionDescr(descr, defHue, loc("options/hudDefault"), defSat, defBri)

  
  local even = false
  for (local hue = 0.0001; hue < 360.0 - 0.5 * hueStep; hue += hueStep) {
    addHueParamsToOptionDescr(descr, hue + (even ? 360.0 : 0))
    addHueParamsToOptionDescr(descr, hue + (even ? 0 : 360.0))
    even = !even
  }

  if ((defSat ?? 0) >= 0.000001) 
    addHueParamsToOptionDescr(descr, 10.0, null, 0.0, 0.9)

  
  addHueParamsToOptionDescr(descr, 0.0, null, 0.0, 0.0)

  local valueIdx = findNearest(curHue, descr.values)
  if (curHue == -1)
    valueIdx = 0 
  if (valueIdx >= 0)
    descr.value = valueIdx
}

function fillHueOption(descr, id, curHue = null, defHue = null, defSat = null, defBri = null) {
  let hueStep = 22.5
  if (curHue == null)
    curHue = get_gui_option(descr.type)
  if (!is_numeric(curHue))
    curHue = -1

  descr.id = id
  descr.items = []
  descr.values = []
  if (defHue != null)
    addHueParamsToOptionDescr(descr, defHue, loc("options/hudDefault"), defSat, defBri)

  
  local even = false
  for (local hue = 0.0001; hue < 360.0 - 0.5 * hueStep; hue += hueStep) {
    addHueParamsToOptionDescr(descr, hue + (even ? 360.0 : 0))
    addHueParamsToOptionDescr(descr, hue + (even ? 0 : 360.0))
    even = !even
  }

  local valueIdx = findNearest(curHue, descr.values)
  if (curHue == -1)
    valueIdx = 0 
  if (valueIdx >= 0)
    descr.value = valueIdx
}

function fillMultipleHueOption(descr, id, currentHueIndex) {
  descr.id = id
  descr.items = []
  descr.values = []
  let alertHueBlock = GUI.get()?.alertHue
  if (!u.isDataBlock(alertHueBlock))
    return
  for (local i = 0; i < alertHueBlock.blockCount(); ++i) {
    let hueValues = []
    let hueBlock = alertHueBlock.getBlock(i)
    for (local j = 0; j < hueBlock.paramCount(); ++j) {
      hueValues.append(hueBlock.getParamValue(j))
    }
    if (i == 0)
      descr.items.append({ hues = hueValues, text = loc("options/hudDefault") })
    else
      descr.items.append({ hues = hueValues })
    descr.values.append(hueValues)
  }
  descr.value = currentHueIndex
}

let fillDynMapOption = function(descr) {
  let curMap = get_mission_settings()?.layout
  let dynLayouts = getDynamicLayouts()
  foreach (layout in dynLayouts) {
    if (get_game_mode() == GM_BUILDER) {
      let db = blkFromPath(layout.mis_file)
      let tags = db.mission_settings.mission.tags.getAllByName("tag")
      let airTags = showedUnit.get()?.tags ?? []
      local skip = false
      foreach (tag in tags) {
        local found = false
        foreach (atag in airTags)
          if (atag == tag) {
            found = true
            break
          }
        if (!found) {
          skip = true
          log($"SKIP {layout.name} because of tag {tag}")
          break
        }
      }
      if (skip)
        continue
    }
    descr.items.append($"#dynamic/{layout.name}")
    let map = layout.mis_file
    descr.values.append(map)
    if (map == curMap)
      descr.value <- descr.values.len() - 1
  }

  if (descr.items.len() == 0 && dynLayouts.len() > 0) {
    log($"[WARNING] All dynamic layouts are skipped due to tags of current aircraft. Adding '{dynLayouts[0].name}' to avoid empty list.")

    
    descr.items.append($"#dynamic/{dynLayouts[0].name}")
    descr.values.append(dynLayouts[0].mis_file)
  }
}

function setOptionReqRestartValue(option) {
  if (option.type in changedOptionReqRestart.get())
    return

  changedOptionReqRestart.get()[option.type] <- option.value
}

function isOptionReqRestartChanged(option, newValue) {
  let baseValue = changedOptionReqRestart.get()?[option.type]
  return baseValue != null && baseValue != newValue
}

return freeze({
  createDefaultOption
  fillBoolOption
  fillHueSaturationBrightnessOption
  fillHueOption
  fillMultipleHueOption
  fillDynMapOption
  setHSVOption_ThermovisionColor
  fillHSVOption_ThermovisionColor
  isOptionReqRestartChanged
  setOptionReqRestartValue
})