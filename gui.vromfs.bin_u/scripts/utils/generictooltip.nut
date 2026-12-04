from "dagor.workcycle" import defer
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/utils_sa.nut" import getObjIdByPrefix
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/modalInfo/modalInfo.nut" import openModalInfo, closeModalInfo, getModalTooltipParent
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener, addListenersWithoutEnv
from "json" import parse_json
from "%sqstd/string.nut" import startsWith
from "%scripts/dagui_library.nut" import *
from "types" import Table

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

dagui_propid_add_name_id("tooltipId")

local openedTooltipObjs = []
function removeInvalidTooltipObjs() {
  openedTooltipObjs = openedTooltipObjs.filter(@(t) t.isValid())
}

function getTooltipObjId(obj) {
  return obj?.tooltipId ?? getObjIdByPrefix(obj, "tooltip_")
}

function fillTooltip(obj, handler, tooltipType, id, params) {
  local isSucceed = true
  if (tooltipType.isCustomTooltipFill)
    isSucceed = tooltipType.fillTooltip(obj, handler, id, params)
  else {
    let content = tooltipType.getTooltipContent(id, params)
    if (content.len())
      obj.getScene().replaceContentFromText(obj, content, content.len(), handler)
    else
      isSucceed = false
  }
  return isSucceed
}

function addEventListenersTooltip(obj, handler, tooltipType, id, params) {
  let data = {
    obj         = obj
    handler     = handler
    tooltipType = tooltipType
    id          = id
    params      = params
    isValid     = function() { return checkObj(obj) && obj.isVisible() }
  }

  foreach (key, value in tooltipType)
    if (u.isFunction(value) && startsWith(key, "onEvent")) {
      let eventName = key.slice("onEvent".len())
      add_event_listener(eventName,
        @(eventParams) tooltipType[$"onEvent{eventName}"](eventParams, obj, handler, id, params), data)
    }
  return data
}

function openGenericTooltip(obj, handler, modalParent = null) {
  removeInvalidTooltipObjs()
  if (!checkObj(obj))
    return
  obj["class"] = "empty"

  if (!handlersManager.isHandlerValid(handler))
    return
  let tooltipId = getTooltipObjId(obj)
  if (!tooltipId || tooltipId == "")
    return
  let params = parse_json(tooltipId)
  if (!(params instanceof Table) || !("ttype" in params) || !("id" in params))
    return

  let tooltipType = getTooltipType(params.ttype)
  let id = params.id
  params.tooltipId <- tooltipId

  if (tooltipType.isModalTooltip) {
    modalParent = modalParent ?? getModalTooltipParent(obj)
    let modalInfo = openModalInfo(obj.getParent(), handler, tooltipType, id, params, modalParent)
    if (modalInfo == null)
      return false
    let { infoWnd = null } = modalInfo
    if (infoWnd != null) {
      let contentObj = infoWnd.findObject("modal_tooltip_content")
      openedTooltipObjs.append(addEventListenersTooltip(contentObj, handler, tooltipType, id, params))
    }
    return
  }

  let isSucceed = fillTooltip(obj, handler, tooltipType, id, params)

  if (!isSucceed || !checkObj(obj))
    return

  obj["class"] = tooltipType.isEmptyTooltipObjClass ? "empty" : ""
  openedTooltipObjs.append(addEventListenersTooltip(obj, handler, tooltipType, id, params))
}

function closeGenericTooltipObject(obj, handler) {
  let tIdx = !obj.isValid() ? null
    : openedTooltipObjs.findindex(@(v) v.obj.isValid() && v.obj.isEqual(obj))
  if (tIdx != null) {
    let tooltipData = openedTooltipObjs[tIdx]
    tooltipData.tooltipType.onClose(obj)
    openedTooltipObjs.remove(tIdx)
  }

  if (!checkObj(obj) || !obj.childrenCount())
    return
  let guiScene = obj.getScene()
  obj.show(false)

  defer(function() {
    if (!checkObj(obj) || !obj.childrenCount())
      return

    
    let dbg_event = obj?.on_tooltip_open
    if (!dbg_event)
      return

    if (!(dbg_event in handler)) {
      guiScene.replaceContentFromText(obj, "", 0, null) 
      return
    }

    guiScene.replaceContentFromText(obj, "", 0, handler)
  })
}

function closeGenericTooltip(obj, handler) {
  closeModalInfo()
  closeGenericTooltipObject(obj, handler)
}

function removeAllGenericTooltip() {
  removeInvalidTooltipObjs()

  while (openedTooltipObjs.len()) {
    let tooltipData = openedTooltipObjs.remove(0)
    closeGenericTooltip(tooltipData.obj, tooltipData.handler)
  }
  openedTooltipObjs.clear()
}

function onEventChangedCursorVisibility(params) {
  
  if (params.isVisible)
    return

  removeAllGenericTooltip()
}

function removeOpenedModalInfo(objs) {
  removeInvalidTooltipObjs()
  foreach (obj in objs) {
    if (!obj?.isValid())
      continue
    let tIdx = openedTooltipObjs.findindex(@(v) v.obj.isEqual(obj))
    if (tIdx != null)
      openedTooltipObjs.remove(tIdx)
  }
}

addListenersWithoutEnv({
  ChangedCursorVisibility = @(p) onEventChangedCursorVisibility(p)
  RemoveOpenedModalInfo = @(p) removeOpenedModalInfo(p.objs)
})

return freeze({
  fillTooltip
  removeAllGenericTooltip
  addEventListenersTooltip
  openGenericTooltip
  closeGenericTooltip
  closeGenericTooltipObject
  getTooltipObjId
})
