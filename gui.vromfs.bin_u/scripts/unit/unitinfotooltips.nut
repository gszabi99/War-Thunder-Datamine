from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType, addTooltipTypes
from "%scripts/unit/unitParams.nut" import getEsUnitType, getFullUnitBlk
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%sqStdLibs/helpers/u.nut" import appendOnce
from "string" import format
from "math" import abs
from "blkGetters" import get_unittags_blk
from "gameplayBinding" import isInFlight
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dargTooltipCards.nut" import addTooltipCardView

let dmViewer = require("%scripts/dmViewer/dmViewer.nut")

let anyAirVehicle = [ ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER ]
let anyWaterVehicle = [ ES_UNIT_TYPE_BOAT, ES_UNIT_TYPE_SHIP ]
let notTankVehicle = [].extend(anyAirVehicle, anyWaterVehicle)

function getSimpleTooltipView(params) {
  let { value = null, textLoc = null, text = null, title = null, shortDesc = null } = params
  return { title, shortDesc, description = text ?? loc(textLoc ?? $"info/{value}/tooltip") }
}

addTooltipCardView("UNIT_SIMPLE_TOOLTIP", @(_id, params, _onUpdate) { view = getSimpleTooltipView(params) })

function getShipEngineView(unitId) {
  let engines = getFullUnitBlk(unitId)?.ShipPhys?.engines?.getAllByName("engine")
  if (engines == null)
    return null
  let engineParts = []
  let transmissionParts = []
  foreach (engine in engines) {
    foreach (part in engine.getAllByName("engineDmPart"))
      appendOnce(part, engineParts)
    foreach (part in engine.getAllByName("transmissionDmPart"))
      appendOnce(part, transmissionParts)
  }
  let isBoat = get_unittags_blk()?[unitId]?.tags.type_boat == true
  let first = loc(isBoat ? "info/num_engines" : "info/num_boilers", { num = engineParts.len() })
  let second = loc(isBoat ? "info/num_transmissions" : "info/num_engine_rooms", { num = transmissionParts.len() })
  return getSimpleTooltipView({ title = loc("armor_class/engine"), text = "\n".join([first, second]) })
}

addTooltipCardView("SHIP_ENGINE_TOOLTIP", @(_id, params, _onUpdate) { view = getShipEngineView(params.unitId) })

let getProtectionDescription = @(material) loc($"info/material/{material}/tooltip")
let canOpenProtectionWindow = @(params) !isInFlight() && params.canOpenOtherWindows
let getProtectionCard = @(params, material) canOpenProtectionWindow(params) ? null
  : { view = getSimpleTooltipView({ text = getProtectionDescription(material) }) }

addTooltipCardView("UNIT_INFO_ARMOR", @(_id, params, _onUpdate) getProtectionCard(params, params.armor))
addTooltipCardView("UNIT_INFO_PROTECTION_TYPE", @(_id, params, _onUpdate) getProtectionCard(params, params.protectionType))

function getDmTooltipView(params) {
  let { unitId, value = null, dmPart = null } = params
  if (getAircraftByName(unitId) == null || (value == null && dmPart == null))
    return null
  return dmViewer.getXrayPartTooltipInfo(unitId, value, dmPart ?? $"{value}1_dm")
}

addTooltipCardView("UNIT_DM_TOOLTIP", function(_id, params, _onUpdate) {
  let view = getDmTooltipView(params)
  return view == null ? null : { view }
})

let objectsWithTooltip = {
  horsePowers = {
    showForTypes = [ES_UNIT_TYPE_TANK]
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "engine"
      }

      return getTooltipType("UNIT_DM_TOOLTIP").getTooltipId(id, params)
    }
  }
  maxSpeed = {
    showForTypes = notTankVehicle
    getTooltipId = function(id, p) {
      let params = {
        unitId = id
        value = "engine"
      }
      return anyWaterVehicle.contains(p.unitType) ? getTooltipType("SHIP_ENGINE_TOOLTIP").getTooltipId(id, params)
        : getTooltipType("UNIT_SIMPLE_TOOLTIP").getTooltipId(id, { unitId = id, value = "maxSpeed" })
    }
  }
  maxSpeedBoth = {
    showForTypes = [ES_UNIT_TYPE_TANK]
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "transmission"
      }

      return getTooltipType("UNIT_DM_TOOLTIP").getTooltipId(id, params)
    }
  }
  climbSpeed = {
    showForTypes = anyAirVehicle
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "climbSpeed"
      }

      return getTooltipType("UNIT_SIMPLE_TOOLTIP").getTooltipId(id, params)
    }
  }
  turnTime = {
    showForTypes = anyAirVehicle
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "turnTime"
      }

      return getTooltipType("UNIT_SIMPLE_TOOLTIP").getTooltipId(id, params)
    }
  }
  maxAltitude = {
    showForTypes = anyAirVehicle
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "maxAltitude"
      }

      return getTooltipType("UNIT_SIMPLE_TOOLTIP").getTooltipId(id, params)
    }
  }
  wingLoading = {
    showForTypes = anyAirVehicle
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "wingLoading"
      }

      return getTooltipType("UNIT_SIMPLE_TOOLTIP").getTooltipId(id, params)
    }
  }
  rcs = {
    showForTypes = anyAirVehicle
    getTooltipId = function(id, _params) {
      let params = {
        unitId = id
        value = "rcs"
      }

      return getTooltipType("UNIT_SIMPLE_TOOLTIP").getTooltipId(id, params)
    }
  }
}


function getUnitStatTooltipIds(unit, allUnitTypes = false) {
  let unitType = getEsUnitType(unit)
  if (!allUnitTypes && !anyAirVehicle.contains(unitType))
    return null
  let result = {}
  foreach (id, data in objectsWithTooltip)
    if (data.showForTypes.contains(unitType))
      result[id == "maxAltitude" ? "altitude" : id] <- data.getTooltipId(unit.name, { unitType })
  return result
}

function fillTooltipsIds(holderObj, unit) {
  let unitType = getEsUnitType(unit)
  let params = { unitType }
  foreach (objId, data in objectsWithTooltip) {
    if (!isInArray(unitType, data.showForTypes))
      continue

    let tooltipId = objectsWithTooltip[objId].getTooltipId(unit.name, params)
    let tooltipNest = holderObj.findObject($"{objId}-tooltip")
    if (!tooltipNest?.isValid())
      continue

    if (showConsoleButtons.get())
      tooltipNest.tooltipId = tooltipId
    else {
      let tooltipObj = tooltipNest.findObject($"{objId}-tooltip-obj")
      if (tooltipObj?.isValid()) {
        tooltipNest.tooltip = "$tooltipObj"
        tooltipObj.tooltipId = tooltipId
      }
    }
  }
}

function updateDMTooltipView(obj, info) {
  info.title = info.title.replace(" ", nbsp)
  obj.findObject("dmviewer_title").setValue(info.title)

  let shortDescObj = showObjById("dmviewer_short_desc", info.shortDesc != "", obj)
  shortDescObj.setValue(info.shortDesc)

  let descObj = obj.findObject("dmviewer_desc")

  if (info.desc != null) {
    let items = info.desc.map(@(v) "value" in v ? v : { value = v })
    let data = handyman.renderCached("%gui/dmViewer/dmViewerHintDescItem.tpl", { items })
    obj.getScene().replaceContentFromText(descObj, data, data.len(), null)
    obj.findObject("topValueHint").show(info.desc.findindex(@(v) "topValue" in v) != null)
  }

  showObjById("dmviewer_anim", !!info.animation, obj)["movie-load"] = info.animation
  let needShowExtHint = info.extDesc != ""
  let extHintObj = obj.findObject("dmviewer_ext_hint")
  extHintObj.show(needShowExtHint)
  if (needShowExtHint) {
    obj.getScene().applyPendingChanges(false)
    extHintObj.width = max(extHintObj.getSize()[0], descObj.getSize()[0])
    obj.findObject("dmviewer_ext_hint_desc").setValue(info.extDesc)
    obj.findObject("dmviewer_ext_hint_icon")["background-image"] = info.extIcon
    obj.findObject("dmviewer_ext_hint_shortcut").setValue(info.extShortcut)
  }
}

function getAPSTooltipView(aps) {
  let { model, reactionTime = null,
    reloadTime = null, targetSpeed = null,
    shotCount = null, horAngles = null,
    verAngles = null
  } = aps

  let deg = loc("measureUnits/deg")
  let colon = loc("ui/colon")

  let title = "".concat(loc("xray/model"), loc("ui/colon"), loc($"aps/{model}"))
  let desc = []

  if (horAngles)
    desc.append("".concat(loc("xray/aps/protected_sector/hor"), colon,
      (horAngles.x + horAngles.y == 0
        ? format("±%d%s", abs(horAngles.y), deg)
        : format("%+d%s/%+d%s", horAngles.x, deg, horAngles.y, deg))))
  if (verAngles)
    desc.append("".concat(loc("xray/aps/protected_sector/vert"), colon,
      (verAngles.x + verAngles.y == 0
        ? format("±%d%s", abs(verAngles.y), deg)
        : format("%+d%s/%+d%s", verAngles.x, deg, verAngles.y, deg))))
  if (reloadTime)
    desc.append("".concat(loc("xray/aps/reloadTime"), colon,
      reloadTime, " ", loc("measureUnits/seconds")))
  if (reactionTime)
    desc.append("".concat(loc("xray/aps/reactionTime"), colon,
      reactionTime * 1000, " ", loc("measureUnits/milliseconds")))
  if (targetSpeed)
    desc.append("".concat(loc("xray/aps/targetSpeed"), colon,
      $"{targetSpeed.x}-{targetSpeed.y}", " ", loc("measureUnits/metersPerSecond_climbSpeed")))
  if (shotCount)
    desc.append("".concat(loc("xray/aps/shotCount"), colon,
      shotCount, " " , loc("measureUnits/pcs")))
  return { title, desc }
}

addTooltipCardView("UNIT_INFO_APS", function(_id, params, _onUpdate) {
  let aps = getFullUnitBlk(params.unitId)?.ActiveProtectionSystem
  return aps == null ? null : { view = getAPSTooltipView(aps).__update({
    shortDesc = "", animation = null, extDesc = "", extIcon = "", extShortcut = ""
  }) }
})

addTooltipTypes({
  UNIT_DM_TOOLTIP = {
    isCustomTooltipFill = true
    isEmptyTooltipObjClass = true
    fillTooltip = function(obj, handler, _id, params) {
      if (!obj?.isValid())
        return false

      let view = getDmTooltipView(params)
      if (view == null)
        return false

      let guiScene = obj.getScene()
      guiScene.replaceContent(obj, "%gui/unitInfo/dmViewerHint.blk", handler)
      updateDMTooltipView(obj, view)
      return true
    }
  }
  UNIT_INFO_ARMOR = {
    isCustomTooltipFill = true
    isModalTooltip = true
    fillTooltip = function(obj, handler, _id, params) {
      if (!obj?.isValid())
        return false

      let { unitId, armor } = params

      let guiScene = obj.getScene()
      guiScene.createElementByObject(obj, "%gui/unitInfo/protectionHint.blk", "modalInfoContent", handler)
      obj.findObject("description").setValue(getProtectionDescription(armor))

      if (!canOpenProtectionWindow(params)) {
        showObjById("button-div", false, obj)
        return true
      }

      let btn = showObjById("protection-btn", true, obj)
      btn["unit"] = unitId
      showObjById("analysis-btn", false, obj)
      return true
    }
  }
  UNIT_INFO_PROTECTION_TYPE = {
    isCustomTooltipFill = true
    isModalTooltip = true
    fillTooltip = function(obj, handler, _id, params) {
      if (!obj?.isValid())
        return false

      let { unitId, protectionType } = params

      let guiScene = obj.getScene()
      guiScene.createElementByObject(obj, "%gui/unitInfo/protectionHint.blk", "modalInfoContent", handler)
      obj.findObject("description").setValue(getProtectionDescription(protectionType))
      obj.findObject("protection-btn").show(false)

      if (!canOpenProtectionWindow(params)) {
        showObjById("button-div", false, obj)
        return true
      }

      let btn = showObjById("analysis-btn", true, obj)
      btn["unit"] = unitId
      return true
    }
  }

  UNIT_SIMPLE_TOOLTIP = {
    isCustomTooltipFill = true
    isEmptyTooltipObjClass = true
    fillTooltip = function(obj, handler, _id, params) {
      if (!obj?.isValid())
        return false

      let { title, shortDesc, description } = getSimpleTooltipView(params)
      let guiScene = obj.getScene()
      guiScene.replaceContent(obj, "%gui/unitInfo/simpleTooltip.blk", handler)
      if (title)
        obj.findObject("title").setValue(title)
      let shortDescObj = showObjById("shortDesc", !!shortDesc, obj)
      if (shortDesc)
        shortDescObj.setValue(shortDesc)
      obj.findObject("description").setValue(description)
      obj.findObject("button-div").show(false)
      return true
    }
  }

  UNIT_INFO_APS = {
    isCustomTooltipFill = true
    isEmptyTooltipObjClass = true
    fillTooltip = function(obj, handler, _id, params) {
      if (!obj?.isValid())
        return false

      let aps = getFullUnitBlk(params.unitId)?.ActiveProtectionSystem
      if (aps == null)
        return false

      let guiScene = obj.getScene()
      guiScene.replaceContent(obj, "%gui/unitInfo/dmViewerHint.blk", handler)
      let { title, desc } = getAPSTooltipView(aps)
      obj.findObject("dmviewer_title").setValue(title)
      if (desc.len() > 0) {
        let items = desc.map(@(value) { value })
        let data = handyman.renderCached("%gui/dmViewer/dmViewerHintDescItem.tpl", { items })
        guiScene.replaceContentFromText(obj.findObject("dmviewer_desc"), data, data.len(), null)
      }
      return true
    }
  }

  SHIP_ENGINE_TOOLTIP = {
    isCustomTooltipFill = true
    isEmptyTooltipObjClass = true
    fillTooltip = function(obj, handler, _id, params) {
      if (!obj?.isValid())
        return false

      let view = getShipEngineView(params.unitId)
      if (view == null)
        return false

      let guiScene = obj.getScene()
      guiScene.replaceContent(obj, "%gui/unitInfo/simpleTooltip.blk", handler)
      obj.findObject("title").setValue(view.title)
      obj.findObject("description").setValue(view.description)
      obj.findObject("button-div").show(false)
      return true
    }
  }


})

return freeze({
  fillTooltipsIds
  getUnitStatTooltipIds
})
