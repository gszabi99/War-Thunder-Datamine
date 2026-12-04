import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/aimPointSelector.nut" as mkAimPointSelector
from "%rGui/components/unitSlot.nut" import mkUnitSlot, unitSlotSize
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/teamColors.nut" as teamColors
from "%rGui/dagui/units.nut" import px, roundPx
from "%rGui/style/screenState.nut" import rw
from "%rGui/components/commonBg.nut" import commonBg, toColor
from "%rGui/components/textButton.nut" import commonTextButton
from "%rGui/components/text.nut" import pictureName
from "%rGui/tacticalMap/mapControls.nut" import mkMapControls, mapControlsColumnW
from "%rGui/hud/hintNestLayers.nut" import mapMissionHints
from "%appGlobals/tacticalMapScreenState.nut" import tacticalMapScreen, tacticalMapBox
from "%appGlobals/hud/hudMapColumnState.nut" import hudMapBgColor
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu
from "eventbus" import eventbus_send
from "%sqstd/underscore.nut" import isEqual
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/globals/ui_library.nut" import *
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/chat/battleVoiceChat.nut" as battleVoiceChat
from "%rGui/components/tooltipCard.nut" import showTooltipCard, hideTooltipCard



let sendAction = @(action, params = {}) eventbus_send("tacticalMap.action", { ...params, action })

let field = @(name) Computed(@() tacticalMapScreen.get()[name])
let titleW = field("title")
let conditionsW = field("conditions")
let isActiveTacticalW = field("isActiveTactical")
let objectivesW = field("objectives")
let pilotsW = field("pilots")
let focusW = field("focus")
let unitTextW = field("unitText")
let unitCardW = field("unitCard")

let panelW = px("1@rw")
let panelH = px("66*@scrn_tgt/100.0")
let panelPad = px("10@sf/@pf")
let leftW = (panelW - 2 * panelPad) / 2
let blockInterval = px("1@blockInterval")
let lineH = px("5*@scrn_tgt/100.0")
let objGap = px("0.5*@scrn_tgt/100.0")
let rowH = px("1@rows16height")

let mapSize = min(panelH - 2 * panelPad, leftW - blockInterval - mapControlsColumnW)
let navTop = px("sh - 1@bh - 0.15@rh")

let mkText = @(text, font, ovr = {}) { rendObj = ROBJ_TEXT, text, font, color = cssColors.activeTextColor }.__update(ovr)

let headerPos = [px("@titlePos"), px("1@topBarHeight")]
let titleFx = freeze({ fontFx = FFT_GLOW, fontFxColor = 0xFF000000 })
let header = @() {
  watch = [titleW, conditionsW]
  pos = headerPos
  flow = FLOW_VERTICAL
  children = [
    mkText(titleW.get(), fontsState.get("medium"), titleFx)
    {
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      text = conditionsW.get()
      font = fontsState.get("small")
      color = cssColors.commonTextColor
      colorTable = cssColors
    }
  ]
}

let lineHeader = @(locId) {
  size = [FLEX, lineH]
  valign = ALIGN_CENTER
  halign = ALIGN_RIGHT
  padding = [0, px("3*@scrn_tgt/100.0")]
  children = [
    ...commonBg({ image = "#ui/gameuiskin#optionlist_background_middle", position = "0, 4", repeat = "expand",
      bgcolor = cssColors.optionListLineColor })
    mkText(loc(locId), fontsState.get("normal"))
  ]
}

let primaryListH = (0.53 * mapSize).tointeger()
let objIconSize = px("0.029@scrn_tgt")

let mkObjective = @(o) {
  key = $"tacticalMapObjective{o.type}_{o.id}"
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  margin = [0, 0, objGap, 0]
  children = [
    @() {
      watch = teamColors
      size = FLEX_H
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      halign = ALIGN_RIGHT
      text = o.text
      font = fontsState.get("normal")
      color = cssColors.activeTextColor
      colorTable = teamColors.get()
    }
    {
      size = objIconSize
      margin = [0, objGap]
      rendObj = ROBJ_IMAGE
      image = o.image == "" ? null : Picture($"{pictureName(o.image)}:{objIconSize}:{objIconSize}:P")
    }
  ]
}

let listPad = [0, 0, px("0.8*@scrn_tgt/100.0"), 0]

let mkObjectivesList = @(isPrimary, height) @() {
  watch = objectivesW
  size = [FLEX, height]
  clipChildren = true
  children = {
    size = FLEX_H
    minHeight = height
    vplace = ALIGN_BOTTOM
    padding = listPad
    flow = FLOW_VERTICAL
    children = objectivesW.get().filter(@(o) o.isPrimary == isPrimary).map(mkObjective)
  }
}

let objectivesPanel = @() {
  size = [leftW, FLEX]
  flow = FLOW_VERTICAL
  children = [
    lineHeader("map/primary_objectives")
    mkObjectivesList(true, primaryListH)
    lineHeader("map/secondary_objectives")
    mkObjectivesList(false, mapSize - 2 * lineH - primaryListH)
  ]
}

let mkPilotRow = @(pilot, isFocus) watchElemState(@(sf) {
  key = $"tacticalMapPilot{pilot.idx}"
  size = [FLEX, rowH]
  rendObj = ROBJ_SOLID
  color = isFocus ? cssColors.rowFocusBackgroundColor : (sf & S_HOVER) != 0 ? 0x30FFFFFF : 0
  behavior = pilot.isActive ? Behaviors.Button : null
  onClick = @() sendAction("pilot", { idx = pilot.idx })
  onDoubleClick = @() showConsoleButtons.get() ? null : sendAction("start")
  valign = ALIGN_CENTER
  padding = [0, blockInterval]
  children = mkText(pilot.name, fontsState.get("normal"), {
    color = !pilot.isActive ? cssColors.commonTextColor
      : pilot.isPlayer ? cssColors.userlogColoredText
      : cssColors.activeTextColor
  })
})

let pilotsMargin = [px("1*@scrn_tgt/100.0"), 0, 0, 0]
let pilotsListH = Computed(@() pilotsW.get().len() * rowH)
let pilotsList = scrollBox({ size = [leftW, mapSize - lineH - pilotsMargin[0]], contentHeight = pilotsListH },
  @(innerW, _offset, _h) @() {
    watch = [pilotsW, focusW]
    size = [innerW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = pilotsW.get().map(@(p) mkPilotRow(p, p.idx == focusW.get()))
  })
let pilotsPanel = @() {
  size = [leftW, FLEX]
  flow = FLOW_VERTICAL
  children = [
    lineHeader("map/pilot_list")
    { margin = pilotsMargin, children = pilotsList }
  ]
}

let leftPanel = @() {
  watch = isActiveTacticalW
  size = [leftW, FLEX]
  children = isActiveTacticalW.get() ? pilotsPanel : objectivesPanel
}

let controlColumn = mkMapControls(field, sendAction, tacticalMapBox, { pos = [mapSize + blockInterval, 0] })

function onMapLayout(_initial, elem) {
  let box = {
    pos = [elem.getScreenPosX().tointeger(), elem.getScreenPosY().tointeger()]
    size = [elem.getWidth().tointeger(), elem.getHeight().tointeger()]
  }
  if (!isEqual(box, tacticalMapBox.get()))
    tacticalMapBox.set(box)
}

let mapChildren = [
  {
    size = FLEX
    key = "tacticalMapView"
    rendObj = ROBJ_TACTICAL_MAP
    behavior = [Behaviors.Button, TacticalMap, Behaviors.RecalcHandler]
    mapMenu = MapForMenu.TACTICAL_MAP
    onClick = @(evt) evt.button == 0 ? sendAction("mapClick") : null
    onCursor = @(cursor) sendAction("cursor", { cursor })
    onHover = @(on) on ? null : sendAction("cursor", { cursor = "normal" })
    onRecalcLayout = onMapLayout
    skipDirPadNav = true
  }
  mkAimPointSelector([mapSize, mapSize])
  controlColumn
]

let mapView = @() {
  watch = hudMapBgColor
  size = mapSize
  rendObj = hudMapBgColor.get() == null ? null : ROBJ_SOLID
  color = toColor(hudMapBgColor.get() ?? 0)
  children = mapChildren
}

let panel = @() {
  size = [panelW, panelH]
  hplace = ALIGN_CENTER
  pos = [0, ((sh(100) - panelH) / 2.0 + 0.5).tointeger()]
  children = [
    ...commonBg({ image = "#ui/gameuiskin#option_select_odd", position = "1, 5", repeat = "expand" })
    {
      size = FLEX
      padding = panelPad
      flow = FLOW_HORIZONTAL
      children = [leftPanel, mapView]
    }
  ]
}

let unitTextPos = [px("1@bw"), px("0.925@rh - 0.1@scrn_tgt")]
let unitText = @() {
  watch = unitTextW
  pos = unitTextPos
  children = mkText(unitTextW.get(), fontsState.get("normal"))
}

const UNIT_CARD_KEY = "tacticalMapUnitCard"
let unitCardPos = [px("1@bw - 1@buttonMargin + 1@slot_interval"), navTop]
let unitCardSize = [unitSlotSize[0], px("1@slot_height + 2@slot_vert_pad")]

let mkCardHover = @(key, tooltipId) @(on, evt) on ? showTooltipCard(key, tooltipId, evt.targetRect)
  : hideTooltipCard(key)

function unitCard() {
  let view = unitCardW.get()
  let tooltipId = view?.tooltipId ?? ""
  return {
    watch = unitCardW
    key = UNIT_CARD_KEY
    pos = unitCardPos
    behavior = tooltipId != "" ? Behaviors.Button : null
    eventPassThrough = true
    skipDirPadNav = true
    onHover = tooltipId != "" ? mkCardHover(UNIT_CARD_KEY, tooltipId) : null
    onDetach = @() hideTooltipCard(UNIT_CARD_KEY)
    children = view == null ? null : mkUnitSlot(view, { size = unitCardSize })
  }
}

let navButtonsPos = [-px("1@bw"), navTop]
let selectButton = commonTextButton(loc("mainmenu/btnSelect"), @() sendAction("start"), { hotkeys = [[$"^{JB.A}"]] })
let navButtons = @() {
  watch = isActiveTacticalW
  pos = navButtonsPos
  hplace = ALIGN_RIGHT
  children = isActiveTacticalW.get() ? selectButton : null
}

let hintColumnH = sh(100) - px("@hudActionBarItemHeight")
let hintColumn = @() {
  watch = rw
  key = "tacticalMapHintColumn"
  hplace = ALIGN_CENTER
  size = [roundPx(rw.get() * 2.0 / 3), hintColumnH]
  children = mapMissionHints
}


let backHotkeys = freeze([["^Esc", { action = @() sendAction("back") }]])

return {
  size = FLEX
  rendObj = ROBJ_SOLID
  color = cssColors.shadeBackgroundColor
  behavior = Behaviors.Button
  hotkeys = backHotkeys
  onClick = @() sendAction("outsideClick")
  children = [header, panel, unitText, unitCard, navButtons, hintColumn, battleVoiceChat]
}
