from "colorCorrector" import getRgbStrFromHsv
from "eventbus" import eventbus_subscribe
from "string" import format
from "%scripts/dagui_library.nut" import *
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "%scripts/sqDagui/daguiUtil.nut" import removeTextareaTags
import "%appGlobals/style/cssColors.nut" as cssColors
from "%appGlobals/wndLib/dargModalState.nut" import hasDargModalWindows
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener




let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let locText = @(text) type(text) != "string" ? "" : text.startswith("#") ? loc(text.slice(1)) : text


let resolveColorTags = @(text) "<color=".join(text.split("<color=@").map(function(part, idx) {
  if (idx == 0)
    return part
  let close = part.indexof(">") ?? part.len()
  let color = cssColors?[part.slice(0, close)]
  return "".concat(type(color) == "integer" ? format("#%08X", color) : $"@{part.slice(0, close)}", part.slice(close))
}))


let mkComboItems = @(items) (items ?? []).map(function(item) {
  let { text = null, image = null, images = null, hue = null, hues = null, rgb = null, enabled = true,
    tooltip = null, fontSize = null, inactive = null, hueColor = null, imageInHueBlock = null
  } = type(item) == "string" ? { text = item } : item
  return {
    
    text = removeTextareaTags(locText(text))
    isDim = inactive == "yes" || (type(text) == "string" && text.indexof("@disabledTextColor") != null)
    fontSize
    images = type(image) == "string" ? [{ image }] : images
    hueColor = rgb ?? (hue == null ? hueColor : getRgbStrFromHsv(hue, item?.sat ?? 0.7, item?.val ?? 0.7))
    imageInHueBlock
    smallHueColor = hues?.map(@(h) { color = getRgbStrFromHsv(h, 1.0, 1.0) })
    enabled
    tooltip = locText(tooltip)
    tooltipId = item?.tooltipObj?.id
  }
})


let mkControlObj = @(handler, id) {
  id
  isValid = @() handler.isValid()
  getValue = @() handler.getControlValue(id)
  setValue = @(value) handler.setControlValue(id, value)
}


const HOTKEY_BY_BTN_NAME = { R3 = "J:RS", X = "J:X" }

let locOrDefault = @(text, defLocId) (text ?? "") != "" ? locText(text) : loc(defLocId)

let controlKind = @(option) option.controlName == "list" || option.controlName == "spinner" ? "combobox"
  : option.controlName


function mkRowView(option) {
  let { id, controlType, controlName } = option
  let isHeader = controlType == optionControlType.HEADER
  let hasTitle = controlName != "button" || (option?.showTitle ?? false)
  return {
    id = option.getTrId()
    itemId = id
    isHeader
    label = hasTitle ? option.getTitle() : ""
    hint = resolveColorTags(option.hint ?? "")
    hasWarningIcon = option.hasWarningIcon
    control = isHeader ? null : {
      kind = controlKind(option)
      min = option?.min ?? 0
      max = option?.max ?? 100
      step = option?.step ?? 5
      hasValueText = option.needShowValueText
      textChecked = locOrDefault(option?.textChecked, "options/yes")
      textUnchecked = locOrDefault(option?.textUnchecked, "options/no")
      funcName = option?.funcName
      isDelayed = option?.delayed ?? false
      hotkey = HOTKEY_BY_BTN_NAME?[option?.shortcut]
    }
  }
}

let mkOptionItem = @(option) {
  shown = true
  enabled = option?.enabled ?? true
  value = option.controlType == optionControlType.BUTTON ? locText(option?.text) : option.value
  valueText = option.needShowValueText ? option.getValueLocText(option.value) : null
  items = controlKind(option) == "combobox" ? mkComboItems(option?.items) : null
}


let mkScreenTextObj = @(screen, setField, fieldName) {
  isValid = @() true
  getValue = @() screen.get()[fieldName]
  setValue = @(text) setField(fieldName, resolveColorTags(text))
}


let subscribeScreenActions = @(eventName, handlerClass, actions) eventbus_subscribe(eventName, function(p) {
  let handler = handlersManager.findHandlerClassInScene(handlerClass)
  if (handler != null)
    actions?[p.action](handler, p)
})


let whenNoModals = @(action) @(h, p) h.isSceneActiveNoModals() ? action(h, p) : null


local isModalOverShell = hasDargModalWindows.get()
let delayOwner = {}
let endModalOverShell = @() isModalOverShell = hasDargModalWindows.get()
function onDargModalWindows(isOpen) {
  let scene = isOpen ? null : get_cur_gui_scene()
  if (scene == null)
    return endModalOverShell()
  
  scene.performDelayed(delayOwner, @() scene.performDelayed(delayOwner, endModalOverShell))
}
hasDargModalWindows.subscribe(onDargModalWindows)
add_event_listener("GuiSceneCleared", @(_) endModalOverShell())
let isDargModalOverShell = @() isModalOverShell || hasDargModalWindows.get()

let hasDargSceneNoModals = @() handlersManager.handlers.findvalue(@(group) group.findvalue(@(h)
  handlersManager.isHandlerValid(h, true) && (h?.getWidgetsList() ?? []).len() > 0 && h.isSceneActiveNoModals()))
  != null
eventbus_subscribe("dargScreenBridge.ifNoModals", @(p) hasDargSceneNoModals() ? p.action() : null)

return freeze({
  locText
  resolveColorTags
  mkComboItems
  mkControlObj
  mkScreenTextObj
  subscribeScreenActions
  whenNoModals
  isDargModalOverShell
  mkRowView
  mkOptionItem
})
