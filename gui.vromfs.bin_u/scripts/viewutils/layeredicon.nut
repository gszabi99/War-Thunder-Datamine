from "math" import round
from "string" import format, split_by_chars
from "%sqStdLibs/helpers/daguiString.nut" import stripTags
from "%sqstd/datablock.nut" import convertBlk
from "%sqstd/underscore.nut" import isDataBlock
from "%scripts/dagui_library.nut" import *
from "types" import String

let { GUI } = require("%scripts/utils/configs.nut")





















let layersCfgParams = {
  x = {
    formatValue = "%.2fpw",
    defaultValue = "(pw-w)/2",
    returnParamName = "posX"
  }
  y = {
    formatValue = "%.2fph",
    defaultValue = "(ph-h)/2",
    returnParamName = "posY"
  }
  w = {
    formatValue = "%.2fpw",
    defaultValue = "pw",
    returnParamName = "width"
  }
  h = {
    formatValue = "%.2fph",
    defaultValue = "ph",
    returnParamName = "height"
  }
  position = {
    defaultValue = "absolute"
    returnParamName = "position"
  }
}

const iconLayer = @"iconLayer {
  {id} size:t='{size}'; pos:t='{posX},{posY}'; position:t='{pos}'
  background-image:t='{image}'; background-svg-size:t='{texSize}'; {props} }"

local layersIconConfig = null

let LayersIcon = {
  function replaceIconByIconData(iconObj, iconData) {
    if (!iconObj?.isValid())
      return

    let guiScene = iconObj.getScene()
    guiScene.replaceContentFromText(iconObj, iconData, iconData.len(), null)
  }
}

LayersIcon.initConfigOnce <- function initConfigOnce(blk = null) {
  if (layersIconConfig)
    return

  if (!blk)
    blk = GUI.get()
  let config = isDataBlock(blk?.layered_icons) ? convertBlk(blk.layered_icons) : {}
  if (!("styles" in config))
    config.styles <- {}
  if (!("layers" in config))
    config.layers <- {}
  layersIconConfig = config
}

LayersIcon.refreshConfig <- function refreshConfig() {
  layersIconConfig = null
  LayersIcon.initConfigOnce(null)
}

LayersIcon.getIconData <- function getIconData(iconStyle, image = null, ratio = null,
  defStyle = null, iconParams = null, iconConfig = null, containerSizePx = 0) {
  this.initConfigOnce()

  local data = ""
  let styles = layersIconConfig.styles
  let styleCfg = iconConfig ? iconConfig
    : iconStyle && (iconStyle in styles) && styles[iconStyle]
  let defStyleCfg = defStyle && (defStyle in styles) && styles[defStyle]

  let usingStyle = styleCfg ? styleCfg : defStyleCfg
  if (usingStyle) {
    let layers = split_by_chars(usingStyle, "; ")
    foreach (layerName in layers) {
      local layerCfg = this.findLayerCfg(layerName)
      if (!layerCfg)
        continue

      let layerId = (layerCfg?.id ?? layerName)
      let layerParams = iconParams?[layerId]
      if (layerParams) {
        layerCfg = clone layerCfg
        foreach (id, value in layerParams)
          layerCfg[id] <- value
      }

      if ((layerCfg?.type ?? "image") == "text")
        data = "".concat(data, LayersIcon.getTextDataFromLayer(layerCfg))
      else
        data = "".concat(data, LayersIcon.genDataFromLayer(layerCfg, "", containerSizePx))
    }
  }
  else if (image && image != "") {
    ratio = (ratio && ratio > 0) ? ratio : 1.0
    let size = (ratio == 1.0) ? "ph, ph"
      : (ratio > 1.0) ? format("ph, %.2fph", 1 / ratio)
      : format("%.2fph, ph", ratio)
    local texSize = size
    if (containerSizePx > 0) {
      let texSz = (ratio == 1.0) ? [ containerSizePx, containerSizePx ]
        : (ratio > 1.0) ? [ containerSizePx, 1 / ratio * containerSizePx ]
        : [ ratio * containerSizePx, containerSizePx ]
      texSize = ", ".join(texSz.map(@(v) round(v)))
    }
    let { imageProps = "" } = iconParams
    data = iconLayer.subst({ id = "id:t='iconLayer0'", size, texSize,
      posX = "(pw-w)/2", posY = "(ph-h)/2",
      pos = "absolute", image, props = imageProps })
  }

  return data
}

LayersIcon.getIconLayers <- function getIconLayers(iconStyle) {
  this.initConfigOnce()
  let style = layersIconConfig.styles?[iconStyle]
  if (!style)
    return []
  return split_by_chars(style, "; ").map(function(name) {
    let cfg = LayersIcon.findLayerCfg(name)
    if (cfg == null || (cfg?.type ?? "image") != "image")
      throw null
    return { image = cfg?.img ?? "", w = cfg?.w ?? 1.0, h = cfg?.h ?? 1.0, x = cfg?.x, y = cfg?.y }
  })
}

LayersIcon.getCustomSizeIconData <- function getCustomSizeIconData(image, size, pos = null) {
  return iconLayer.subst({ id = "id:t='iconLayer0'", size, texSize = size,
    posX = pos?[0] ?? "(pw-w)/2", posY = pos?[1] ?? "(ph-h)/2",
    pos = "absolute", image, props = "" })
}

LayersIcon.findLayerCfg <- function findLayerCfg(id) {
  this.initConfigOnce()
  return "layers" in layersIconConfig ? layersIconConfig.layers?[id.tolower()] : null
}

LayersIcon.findStyleCfg <- function findStyleCfg(id) {
  this.initConfigOnce()
  return "styles" in layersIconConfig ? layersIconConfig?.styles?[id.tolower()] : null
}

function calcLayerBaseParams(layerCfg, overrideCfg, containerSizePx) {
  let res = {}

  foreach (paramName, table in layersCfgParams) {
    local result = table?.defaultValue ?? ""
    let param = overrideCfg?[paramName] ?? layerCfg?[paramName]
    if (param != null) {
      if (param instanceof String)
        result = param
      else if ("formatValue" in table)
        result = format(table.formatValue, param.tofloat())
    }
    res[table.returnParamName] <- result
  }

  local texW = res.width
  local texH = res.height
  if (containerSizePx > 0 && is_numeric(layerCfg?.w) && is_numeric(layerCfg?.h)) {
    texW = round((layerCfg?.w ?? 1.0) * containerSizePx)
    texH = round((layerCfg?.h ?? 1.0) * containerSizePx)
  }
  res.texSize <- $"{texW}, {texH}"

  return res
}

LayersIcon.genDataFromLayer <- function genDataFromLayer(layerCfg, insertLayers = "", containerSizePx = 0, overrideCfg = null) {  
                                     
  let baseParams = calcLayerBaseParams(layerCfg, overrideCfg, containerSizePx)

  let offsetX = (layerCfg?.offsetX ?? "")
  let offsetY = (layerCfg?.offsetY ?? "")

  let id = layerCfg?.id ? "".concat("id:t='", layerCfg.id, "';") : ""
  let img = (layerCfg?.img ?? "")

  local props = []
  foreach (key in [ "background-svg-size" ])
    if (key in layerCfg)
      props.append($"{key}:t='{layerCfg[key]}';")
  props = "".join(props)

  return iconLayer.subst({
    id,
    size = $"{baseParams.width}, {baseParams.height}",
    texSize = $"{baseParams.texSize}",
    posX = baseParams.posX + offsetX, posY = baseParams.posY + offsetY,
    pos = baseParams.position, image = img, props = $"{props} {insertLayers}" })
}


LayersIcon.genInsertedDataFromLayer <- function genInsertedDataFromLayer(mainLayerCfg, insertLayersArrayCfg) {
  local insertLayers = ""
  foreach (layerCfg in insertLayersArrayCfg)
    if (layerCfg) {
      if ((layerCfg?.type ?? "image") == "text")
        insertLayers = "".concat(insertLayers, LayersIcon.getTextDataFromLayer(layerCfg))
      else
        insertLayers = "".concat(insertLayers, LayersIcon.genDataFromLayer(layerCfg))
    }

  return LayersIcon.genDataFromLayer(mainLayerCfg, insertLayers)
}

LayersIcon.replaceIcon <- function replaceIcon(iconObj, iconStyle, image = null, ratio = null,
  defStyle = null, iconParams = null, iconConfig = null, containerSizePx = 0) {
  if (!checkObj(iconObj))
    return

  let guiScene = iconObj.getScene()
  let data = this.getIconData(iconStyle, image, ratio, defStyle, iconParams, iconConfig, containerSizePx)
  guiScene.replaceContentFromText(iconObj, data, data.len(), null)
}

LayersIcon.getTextDataFromLayer <- function getTextDataFromLayer(layerCfg) {
  let props = [format("color:t='%s';", (layerCfg?.color ?? "@commonTextColor"))]
  props.append(format("font:t='%s';", (layerCfg?.font ?? "@fontNormal")))
  foreach (id in ["font-ht", "max-width", "text-align", "shadeStyle"])
    if (id in layerCfg)
      props.append(format("%s:t='%s';", id, layerCfg[id]))

  let idTag = ("id" in layerCfg) ? format("id:t='%s';", stripTags(layerCfg.id)) : ""

  let posX = ("x" in layerCfg) ? layerCfg.x.tostring() : "(pw-w)/2"
  let posY = ("y" in layerCfg) ? layerCfg.y.tostring() : "(ph-h)/2"
  let position = (layerCfg?.position ?? "absolute")

  return format("blankTextArea {%s text:t='%s'; pos:t='%s, %s'; position:t='%s'; %s}",
                      idTag,
                      stripTags((layerCfg?.text ?? "")),
                      posX, posY,
                      position,
                      "".join(props))
}

LayersIcon.getOffset <- @(itemsLen, minOffset, maxOffset) itemsLen <= 1 ? 0 : max(minOffset, maxOffset / (itemsLen - 1))

return freeze({LayersIcon = freeze(LayersIcon)})
