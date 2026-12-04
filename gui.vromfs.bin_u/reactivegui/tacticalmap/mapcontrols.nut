




import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/hints/hints.nut" as getHintContent
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/switchBox.nut" as switchBox
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/dagui/units.nut" import px
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "daRg" import get_mouse_cursor_pos
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/globals/ui_library.nut" import *

let blockInterval = px("1@blockInterval")
let btnH = px("1@buttonHeight")
let icoSize = px("1@cIco")
let columnW = px("0.1@sf")

let mkText = @(text, font) { rendObj = ROBJ_TEXT, text, font, color = cssColors.activeTextColor }

let hintRowMargin = freeze([0, 0, blockInterval, 0])

let mkHintRow = @(icon, input, margin = hintRowMargin) {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  margin
  gap = blockInterval
  children = [
    {
      size = btnH
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      children = { size = icoSize, rendObj = ROBJ_IMAGE, image = Picture($"ui/gameuiskin#{icon}:{icoSize}:{icoSize}:P") }
    }
    input
  ]
}
let withTip = @(row, key, locId) row.__merge({ key, behavior = Behaviors.Button, skipDirPadNav = true,
  onHover = withHoverTooltip(key, @() { content = loc(locId) }), onDetach = @() hideTooltip(key) })

let keyHintStyle = freeze({ place = "controlsCell" })
let mkKeyHint = @(shortcutId) getHintContent("".concat("{{", shortcutId, "}}"), keyHintStyle)
let hudTypeKeyHint = mkKeyHint("ID_SWITCH_TACTICAL_MAP_TYPE")
let inputW = px("1@keyboardHintButtonHeight")
let mkInputImg = @(image, size = icoSize) {
  size = [inputW, btnH]
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = { size, rendObj = ROBJ_IMAGE, keepAspect = true, image = Picture($"ui/gameuiskin#{image}:{size}:{size}:P") }
}
let altKey = @() {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [mkText(loc("key/Alt"), fontsState.get("small")), mkText("+", fontsState.get("small"))]
}

const HUD_TYPE_KEY = "tacticalMapHudType"
let onHudTypeHover = withHoverTooltip(HUD_TYPE_KEY, @() { content = loc("options/forceHudType") })

function isCursorOnMap(mapBoxW) {
  let { x, y } = get_mouse_cursor_pos()
  let { pos = [0, 0], size = [0, 0] } = mapBoxW.get() ?? {}
  return x >= pos[0] && y >= pos[1] && x < pos[0] + size[0] && y < pos[1] + size[1]
}

let iconPresetMargin = [0, 0, blockInterval, 0]
let iconPresetSize = [columnW, btnH]
let switchFrame = [blockInterval / 2, blockInterval / 2]
let switchW = px("1@switchBoxShortWidth")
let dIco = px("1@dIco")
let aimHintMargin = [0, 0, px("20@sf/@pf"), 0]
let mkAltInput = @(image) { flow = FLOW_HORIZONTAL, children = [altKey, mkInputImg(image)] }

let mapHints = @() {
  watch = showConsoleButtons
  flow = FLOW_VERTICAL
  children = [
    withTip(mkHintRow("btn_search.svg", showConsoleButtons.get() ? mkInputImg("xone_r_stick_to_up_n_down.svg") 
      : mkInputImg("mouse_center_up_down.avif", dIco)), "tacticalMapZoomHint", "guiHints/mapZoomInOut") 
    withTip(mkHintRow("dnd_icon.svg", showConsoleButtons.get() ? mkImageCompByDargKey("J:RB") 
      : mkInputImg("mouse_right.avif")), "tacticalMapMoveHint", "options/rmbToMoveMap") 
  ]
}

function mkMapControls(field, sendAction, mapBoxW, ovr = {}, extraRows = [], topRows = [], iconPresetListHooks = null) {
  let canSetPoiW = field("canSetPoi")
  let isPoiActiveW = field("isPoiActive")
  let hudTypeImageW = field("hudTypeImage")
  let hudTypeHotkeyW = field("hudTypeHotkey")
  let iconPresetsW = field("iconPresets")
  let showMapTooltipsW = field("showMapTooltips")
  let aimPointsHintW = field("aimPointsHint")

  let iconPresetIdx = Computed(@() iconPresetsW.get()?.cur ?? 0)
  let iconPresetBox = @() {
    watch = iconPresetsW
    size = FLEX_H
    margin = iconPresetMargin
    children = iconPresetsW.get() == null ? null
      : comboBox({ id = "hud_icon_preset_select", options = iconPresetsW.get().items,
            tooltip = loc("iconPreset/hud_icon_preset_select_hint")
            onListAttach = iconPresetListHooks?.onListAttach
            onListDetach = iconPresetListHooks?.onListDetach },
          iconPresetIdx, @(_id, idx) sendAction("iconPreset", { idx }), iconPresetSize)
  }

  let hudTypeButton = @() {
    watch = [hudTypeImageW, hudTypeHotkeyW]
    children = hudTypeImageW.get() == null ? null : watchElemState(@(sf) { 
      hotkeys = hudTypeHotkeyW.get() == "" ? null : [[$"^{hudTypeHotkeyW.get()}"]]
      margin = [0, 0, blockInterval, 0]
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      gap = blockInterval
      rendObj = ROBJ_SOLID
      color = (sf & S_HOVER) != 0 ? cssColors.buttonColorHover : cssColors.buttonColor
      key = HUD_TYPE_KEY
      behavior = Behaviors.Button
      onHover = onHudTypeHover
      onClick = @() sendAction("hudType")
      onDetach = @() hideTooltip(HUD_TYPE_KEY)
      children = [
        { size = btnH, rendObj = ROBJ_IMAGE, image = Picture($"ui/gameuiskin#{hudTypeImageW.get()}:{btnH}:{btnH}:P") }
        hudTypeKeyHint
      ]
    })
  }

  
  let poiHotkeys = freeze([["^J:LT", { action = @() isCursorOnMap(mapBoxW) ? null : sendAction("poi") }]])

  
  let poiButton = @() {
    watch = [canSetPoiW, isPoiActiveW, showConsoleButtons]
    children = !canSetPoiW.get() ? null
      : withTip(mkHintRow(isPoiActiveW.get() ? "map_interestpoint_delete.svg" : "map_interestpoint.svg",
          showConsoleButtons.get() ? mkImageCompByDargKey("J:LT") 
            
            : @() withTip(mkInputImg("mouse_center.avif"), "tacticalMapPoiMouse", "options/mmbToSetPoi")
                .__merge({ eventPassThrough = true })),
          "tacticalMapPoi", "options/setPointOfInterest").__merge({ hotkeys = poiHotkeys, onClick = @() sendAction("poi") })
  }

  let tooltipsSwitchBox = switchBox({ id = "tooltips_switch_box", textChecked = "", textUnchecked = "", width = switchW },
    showMapTooltipsW, @(_id, value) sendAction("tooltips", { value }))
  let tooltipsSwitch = @() withTip(mkHintRow("tooltip_icon.svg", { 
    padding = switchFrame
    rendObj = ROBJ_SOLID
    color = cssColors.grayDark
    children = tooltipsSwitchBox
  }), "tacticalMapTooltips", "tacticalMapTooltipSwitch")

  let aimPointsHint = @() {
    watch = aimPointsHintW
    children = aimPointsHintW.get() == null ? null : {
      rendObj = ROBJ_SOLID
      color = cssColors.editboxColor
      padding = blockInterval
      margin = aimHintMargin
      flow = FLOW_VERTICAL
      children = [
        !aimPointsHintW.get().canEdit ? null
          : mkHintRow("ic_edit_aim_point.svg", mkInputImg("mouse_right.avif"), null) 
        mkHintRow("ic_select_aim_point.svg", mkInputImg("mouse_left.avif"), null) 
        mkHintRow("ic_remove_aim_point.svg", mkAltInput("mouse_right.avif"), null) 
        mkHintRow("ic_add_aim_point.svg", mkAltInput("mouse_left.avif"), null) 
      ]
    }
  }

  return {
    key = "tacticalMapControls"
    vplace = ALIGN_BOTTOM
    flow = FLOW_VERTICAL
    padding = [blockInterval, blockInterval, 0, blockInterval]
    children = [
      aimPointsHint
      {
        size = [columnW, SIZE_TO_CONTENT]
        rendObj = ROBJ_SOLID
        color = cssColors.editboxColor
        flow = FLOW_VERTICAL
        children = [iconPresetBox].extend(topRows, [mapHints, poiButton, hudTypeButton], extraRows, [tooltipsSwitch])
      }
    ]
  }.__update(ovr)
}

return freeze({
  mkMapControls
  mkHintRow
  mkInputImg
  withTip
  mapControlsColumnW = columnW
})
