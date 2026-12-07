from "%sqStdLibs/helpers/enums.nut" import addTypes
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "string" import format
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import save_to_json
from "types" import Table

let tooltipTypes = {
  types = []
}

let tooltipMarkupBlk =
  @"title:t='$tooltipObj'
    tooltipObj {
      tooltipId:t='%s'
      display:t='hide'
      on_tooltip_open:t='onGenericTooltipOpen'
      on_tooltip_close:t='onTooltipObjClose'
    }"

tooltipTypes.template <- {
  typeName = "" 

  _buildId = function(id, params = null) {
    let t = params ? clone params : {}
    t.ttype <- this.typeName
    t.id    <- id
    return save_to_json(t)
  }
  
  getTooltipId = function(id, params = null, _p2 = null, _p3 = null) {
    return this._buildId(id, params)
  }

  mkMarkup = @(tooltipId) format(tooltipMarkupBlk, tooltipId)
  getMarkup = @(id, params = null, p2 = null, p3 = null) this.mkMarkup(this.getTooltipId(id, params, p2, p3))

  getTooltipContent = function(_id, _params) { return "" }
  isCustomTooltipFill = false 
  fillTooltip = function(_obj, _handler, _id, _params) { 
    return false
  }
  onClose = @(_obj) null
  isModalTooltip = false 
  modalPreferredSide = "right" 
  modalOffsetX = "" 
  modalOffsetY = ""
  isEmptyTooltipObjClass = false
}

function addTooltipTypes(tTypes) {
  addTypes(tooltipTypes, tTypes, null, "typeName")
  return tTypes.map(@(_, id) tooltipTypes[id])
}

addTooltipTypes({
  EMPTY = {
  }
})

const TOOLTIP_ID_ATTR = "tooltipId:t='"


function getTooltipIdOfMarkup(markup) {
  let start = (markup ?? "").indexof(TOOLTIP_ID_ATTR)
  if (start == null)
    return null
  let idStart = start + TOOLTIP_ID_ATTR.len()
  return markup.slice(idStart, markup.indexof("'", idStart))
}

function getTooltipType(typeName) {
  let res = tooltipTypes?[typeName]
  if (res instanceof Table)
    return res
  script_net_assert_once($"tooltip type {typeName}", $"getTooltipType: tooltip type '{typeName}' is not registered")
  return tooltipTypes.EMPTY
}

return freeze({
  addTooltipTypes
  getTooltipType
  getTooltipIdOfMarkup
})