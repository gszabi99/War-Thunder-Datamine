

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/commonBg.nut" import toColor
from "%rGui/components/text.nut" import mkText, mulAlpha, pictureName
from "%rGui/components/unitSlot.nut" import mkUnitSlot, unitSlotSize
from "%rGui/components/tooltip.nut" import withHoverTooltip, withHint, hideTooltip
from "%rGui/components/tooltipCard.nut" import showTooltipCard, hideTooltipCard
from "%rGui/components/battleButtonView.nut" import battleButtonBg, mkBattleButtonText
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/activeOrder.nut" import activeOrderComps
from "%rGui/orderState.nut" import showOrder
from "%rGui/hudSpectatorState.nut" import isDedicatedSpectator
from "%rGui/components/missionInfo.nut" import mkMissionInfo, mkRightInfoLine
from "%rGui/gamercard/gamercard.nut" import mkGamercardBottom
from "%rGui/tacticalMap/mapControls.nut" import mkMapControls, mkHintRow as mkMapHintRow, mkInputImg as mkMapInputImg, withTip as withMapTip,
  mapControlsColumnW
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen, respawnItems, respawnItemW, respawnMapBox
from "%rGui/respawn/respawnUnitHoldWnd.nut" import isCursorOnUnitHold
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu
from "eventbus" import eventbus_send
from "json" import parse_json
from "math" import sin, PI
from "%sqstd/underscore.nut" import isEqual
import "%rGui/components/aimPointSelector.nut" as mkAimPointSelector
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/switchBox.nut" as switchBox
import "%rGui/components/slider.nut" as slider
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/chat/windowChat.nut" as mkWindowChat
import "%rGui/chat/voiceChat.nut" as voiceChat
import "%rGui/chat/battleVoiceChat.nut" as battleVoiceChat
from "%rGui/respawn/respawnSlotbar.nut" import slotbarRow, slotbarBlockHW
from "%rGui/respawn/respawnStyle.nut" import respawnHeaderH, respawnItemHeaderBg
from "%rGui/respawn/supplyPointTooltip.nut" import showSupplyPointTooltip
from "guiRespawn" import setSupplyTooltipShown
import "%rGui/respawn/respawnUnitsLeft.nut" as unitsLeft
import "%rGui/respawn/respawnMarkerFilter.nut" as markerFilter
import "%rGui/respawn/respawnWeapons.nut" as respawnWeapons
from "%rGui/respawn/respawnShellGraphCard.nut" import shellGraphHover
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/teamColors.nut" as teamColors
import "%rGui/hud/dlDataStat.nut" as dlDataStat
from "%rGui/items/orderActivationWnd.nut" import mkOrderActivationLayer
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/control/gui_buttons.nut" as JB

const OPTION_COLUMNS = 2
const OPTION_LABEL_ALPHA = 170

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let blockInterval = cssConst("blockInterval")
let boxY = px("1@bh + 1@multiplayerScoreHeightWithOffset")
let boxH = min(px("1@rh - 0.08@scrn_tgt - (1@bottomMenuPanelHeight + 1@blockInterval)"),
  px("1@respawnOptListContainerWidth - 3@modCellWidth + 1@slotbarHeight"))
let panelNoMapW = px("(3@modCellWidth + 1@scrollBarSize) + (0.12@scrn_tgt * 1@isWide) + 8*@sf/@pf_outdated")
let panelTopGap = px("1*@scrn_tgt/100.0")
let leftW = px("3@modCellWidth")
let mapPanelGap = px("8*@sf/@pf_outdated")
let mapPad = 2
let slotbarH = cssConst("slotbarHeight")
let optionPad = px("1@comboOptionPadding")
let optionCellH = px("59@sf/@pf")
let optionLabelH = px("22@sf/@pf")
let comboH = optionCellH - optionLabelH
let sliderH = cssConst("sliderHeight") + 2 * cssConst("sliderIncHeight")
let dpPx = cssConst("dp")
let sepMinH = px("0.01@scrn_tgt")
let minChatH = px("1@minChat3LinesHeight")
let maxChatH = px("1@maxChatHeight")
let minObjH = px("1@minMisObjHeight")
let objHeaderH = px("31@sf/@pf")
let objIconSize = px("0.029@scrn_tgt")
let objGap = px("0.5*@scrn_tgt/100.0")
let objListPad = px("0.8*@scrn_tgt/100.0")
let objArrowW = px("1@sIco")
let objArrowH = roundPx(objArrowW * 0.55)
let infoNestPad = cssConst("scrollBarSize")
let topInfoPos = [px("1@bw+1@blockInterval*@isInVr"), px("1@bh+1@blockInterval*@isInVr")]
let selectBtnSize = [px("224@sf/@pf"), px("46@sf/@pf")]
let battleBtnFont = fontsState.get("normalBold")
let btnTextPad = cssConst("buttonTextPadding")
let btnMargin = cssConst("buttonMargin")
let spectatorTitleY = px("1@bh + 0.09@scrn_tgt")
let spectatorBottom = px("sh - 1@bh - 1@bottomMenuPanelHeight - 1@sIco")
let spectatorBoxH = px("103@sf/@pf")
let sIco = cssConst("sIco")
let mapBtnH = cssConst("buttonHeight")

let sendAction = @(action, params = {}) eventbus_send("respawn.action", { ...params, action })
let comboModalHooks = freeze({
  onListAttach = @() sendAction("modalOpen", { isOpen = true })
  onListDetach = @() sendAction("modalOpen", { isOpen = false })
})

let field = @(name) Computed(@() respawnScreen.get()[name])
let isHudShownW = field("isHudShown")
let canTouchBackW = field("canTouchBack")
let isSpectateW = field("isSpectate")
let haveSlotbarW = field("haveSlotbar")
let needWaitSlotbarW = field("needWaitSlotbar")
let optionRowsW = field("optionRows")
let unitInfoW = field("unitInfo")
let airCardW = field("airCard")
let objectivesW = field("objectives")
let isChatFullSizeW = field("isChatFullSize")
let noRespawnTextW = field("noRespawnText")
let spectatorNameW = field("spectatorName")
let mapBgColorW = field("mapBgColor")
let mapHintW = field("mapHint")
let mapHintIconW = field("mapHintIcon")
let baseTimerTextW = field("baseTimerText")
let isKickAlertW = field("isKickAlert")
let autostartTextW = field("autostartText")
let isLoadAnimW = field("isLoadAnim")
let hasAssistantQrW = field("hasAssistantQr")
let selectButtonW = field("selectButton")
let hasGamercardW = field("hasGamercard")
let focusKeyW = keepref(field("focusKey"))
let supplyTooltipW = keepref(field("supplyTooltip"))

focusKeyW.subscribe(function(focus) {
  
  if (focus != null && !isCursorOnUnitHold())
    moveCursorToKey(focus.key)
})

let slotbarBlockH = Computed(@() !haveSlotbarW.get() ? 0 : slotbarBlockHW.get())
let panelH = Computed(@() boxH - 3 * panelTopGap - slotbarBlockH.get())

function onMapLayout(initial, elem) {
  let box = { pos = [elem.getScreenPosX().tointeger(), elem.getScreenPosY().tointeger()],
    size = [elem.getWidth().tointeger(), elem.getHeight().tointeger()] }
  if (!initial && isEqual(box, respawnMapBox.get()))
    return
  respawnMapBox.set(box)
  sendAction("mapBox")
}

function setOptionTooltip(key, tooltipId = null, rect = null) {
  if (tooltipId == null || tooltipId == "" || rect == null || parse_json(tooltipId)?.ttype != "DECORATION")
    return hideTooltipCard(key)
  showTooltipCard(key, tooltipId, rect, @() null)
}

function mkOptionTooltipLayer(row, itemW, navHover, anchorX) {
  let { id, kind } = row
  let key = $"respawnOptionTip_{id}"
  let onTextHover = withHoverTooltip(key, @() { content = itemW.get()?.tooltip ?? "" })
  return {
    key
    size = FLEX
    behavior = Behaviors.Button
    eventPassThrough = true
    cursorNavAnchor = kind == "switchbox" ? [cssConst("switchBoxWidth") / 2, optionLabelH + cssConst("switchBoxHeight") / 2]
      : [anchorX, kind == "slider" ? optionLabelH / 2 : optionLabelH + comboH / 2]
    function onHover(on) {
      navHover.set(on)
      setOptionTooltip(key, on ? itemW.get()?.tooltipId : null, on ? gui_scene.getCompAABBbyKey(key) : null)
      if ((itemW.get()?.tooltip ?? "") != "" || !on)
        onTextHover(on)
    }
    function onDetach() {
      navHover.set(false)
      hideTooltipCard(key)
      hideTooltip(key)
    }
  }
}

function mkOptionControl(row, itemW, cellW, navHover) {
  let { id, kind } = row
  let isEnabled = Computed(@() itemW.get()?.enabled ?? true)
  let value = Computed(@() itemW.get()?.value)
  let onChange = @(_id, val) sendAction("option", { id, value = val })
  let controlSize = [cellW - 2 * optionPad, comboH]
  if (kind == "switchbox")
    return switchBox({ id, textChecked = loc("options/yes"), textUnchecked = loc("options/no"), isEnabled }, value, onChange)
  if (kind == "slider") {
    let shape = Computed(@() { min = itemW.get()?.min ?? 0, max = itemW.get()?.max ?? 1, step = itemW.get()?.step ?? 1 })
    let valueText = Computed(@() itemW.get()?.valueText ?? "")
    
    function stepValue(dir) {
      let s = shape.get()
      if (isEnabled.get())
        onChange(id, clamp((value.get() ?? s.min) + dir * s.step, s.min, s.max))
    }
    let navHotkeys = [["Left | J:D.Left", @() stepValue(-1)], ["Right | J:D.Right", @() stepValue(1)]]
    let children = [
      {
        size = FLEX
        valign = ALIGN_CENTER
        children = @() { watch = valueText, margin = [0, 0, 0, optionPad],
          rendObj = ROBJ_TEXT, font = fontNormal, color = cssColors.commonTextColor, text = valueText.get() }
      }
      @() { watch = shape, margin = [0, 0, dpPx, 0],
        children = slider({ id, minVal = shape.get().min, maxVal = shape.get().max, step = shape.get().step,
          isEnabled, skipDirPadNav = true }, value, onChange, [controlSize[0], sliderH]) }
    ]
    return @() {
      watch = navHover
      size = FLEX
      hotkeys = navHover.get() ? navHotkeys : null
      flow = FLOW_VERTICAL
      children
    }
  }
  let items = Computed(@() itemW.get()?.items ?? [])
  let key = $"respawnOptionComboTip_{id}"
  let onHover = @(idx, rect) setOptionTooltip(key, items.get()?[idx]?.tooltipId, rect)
  return @() {
    watch = items
    children = {
      key = items.get()
      children = comboBox({ id, options = items.get(), isEnabled, skipDirPadNav = true, onHover, 
        ...comboModalHooks
        onUnhover = @() setOptionTooltip(key) }, value, onChange, controlSize)
    }
  }
}

let optionCells = {}
let optionLabelColor = mulAlpha(cssColors.commonTextColor, OPTION_LABEL_ALPHA)

function mkOptionCell(row, cellW) {
  let { id } = row
  let key = $"{id}_{cellW}"
  if (key in optionCells)
    return optionCells[key]
  let itemW = respawnItemW(id)
  let labelW = Computed(@() itemW.get()?.label ?? row.label)
  let navHover = Watched(false)
  let control = mkOptionControl(row, itemW, cellW, navHover)
  let tooltipLayer = mkOptionTooltipLayer(row, itemW, navHover, (cellW - 2 * optionPad) / 10)
  optionCells[key] <- {
    size = [cellW, optionCellH]
    padding = [0, optionPad]
    children = [
      {
        size = FLEX
        flow = FLOW_VERTICAL
        children = [
          @() {
            watch = labelW
            size = [FLEX, optionLabelH]
            valign = ALIGN_CENTER
            clipChildren = true
            children = mkText(labelW.get(), fontSmall, optionLabelColor)
          }
          control
        ]
      }
      tooltipLayer
    ]
  }
  return optionCells[key]
}

let shownOptionRowsW = Computed(@() optionRowsW.get().filter(@(row) respawnItems.get()?[row.id].shown ?? false))

let optionLineCountW = Computed(@() (shownOptionRowsW.get().len() + OPTION_COLUMNS - 1) / OPTION_COLUMNS)
let optionsContentH = Computed(@() optionLineCountW.get() * optionCellH)

let optionsList = @(innerW, _offset, _h) @() {
  watch = [shownOptionRowsW, optionLineCountW]
  size = [innerW, SIZE_TO_CONTENT]
  flow = FLOW_VERTICAL
  children = array(optionLineCountW.get()).map(@(_, line) {
    flow = FLOW_HORIZONTAL
    children = [shownOptionRowsW.get()[line * OPTION_COLUMNS], shownOptionRowsW.get()?[line * OPTION_COLUMNS + 1]]
      .map(@(row) row == null ? null : mkOptionCell(row, innerW / OPTION_COLUMNS))
  })
}

let unitHeaderH = Watched(0)

function mkUnitInfo(info) {
  let { roleText = "", roleIcon = "", text = "" } = info
  return {
    size = [leftW / 2, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [
      {
        size = [FLEX, respawnHeaderH]
        children = [
          respawnItemHeaderBg
          {
            size = FLEX
            padding = [0, optionPad]
            flow = FLOW_HORIZONTAL
            valign = ALIGN_CENTER
            gap = blockInterval
            children = [
              roleIcon == "" ? null : mkText(roleIcon, fontSmall, cssColors.activeTextColor)
              roleText == "" ? null : mkText(roleText, fontSmall, cssColors.commonTextColor)
            ]
          }
        ]
      }
      {
        size = FLEX_H
        margin = [px("0.01@scrn_tgt"), 0, 0, px("0.01@scrn_tgt")]
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        font = fontNormal
        color = cssColors.commonTextColor
        colorTable = cssColors
        text
      }
    ]
  }
}

let unitHeader = @() {
  watch = unitInfoW
  flow = FLOW_HORIZONTAL
  size = FLEX_H
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) unitHeaderH.set(elem.getHeight().tointeger())
  children = [
    unitInfoW.get() == null ? null
      : mkUnitInfo(unitInfoW.get()),
        respawnWeapons
    ]
}

let objectiveListH = Watched(0)

let objectivesH = Computed(@() objHeaderH + objectiveListH.get() + 2 * objListPad)
let unitOptionsNaturalH = Computed(@() !haveSlotbarW.get() ? (airCardW.get() == null ? 0 : unitSlotSize[1])
  : unitHeaderH.get() + optionsContentH.get())
let unitOptionsH = Computed(function() {
  let natural = unitOptionsNaturalH.get()
  let oversize = natural + objectivesH.get() + minChatH + sepMinH - panelH.get()
  return oversize > 0 ? max(natural - oversize, natural / 2) : natural
})
let canSwitchChatW = Computed(@() panelH.get() - unitOptionsH.get() - sepMinH - objectivesH.get() < maxChatH
  && objectivesH.get() > minObjH)
let objectivesAreaH = Computed(@() canSwitchChatW.get() && isChatFullSizeW.get() ? minObjH
  : min(objectivesH.get(), panelH.get() - unitOptionsH.get() - sepMinH - minChatH))
let chatH = Computed(@() min(maxChatH, panelH.get() - unitOptionsH.get() - sepMinH - objectivesAreaH.get()))

let optionsBoxH = Computed(@() max(0, unitOptionsH.get() - unitHeaderH.get()))

let optionsScrollY = Watched(0)
let objectivesScrollY = Watched(0)
function resetScrolls() {
  optionsScrollY.set(0)
  objectivesScrollY.set(0)
}
let optionsBox = @() {
  watch = optionsBoxH
  children = scrollBox({ size = [leftW, optionsBoxH.get()], contentHeight = optionsContentH, scrollOffsY = optionsScrollY }, 
    optionsList)
}

let airCard = @() {
  watch = airCardW
  key = "respawnAirCard"
  margin = [0, 0, 0, infoNestPad]
  children = airCardW.get() == null ? null : mkUnitSlot(airCardW.get(), { size = unitSlotSize })
}

let unitOptions = @() {
  watch = haveSlotbarW
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = haveSlotbarW.get() ? [unitHeader, optionsBox] : airCard
}

let mkObjective = @(o) {
  key = $"respawnObjective{o.type}_{o.id}"
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  margin = [0, 0, objGap, 0]
  children = [
    {
      size = objIconSize
      margin = [0, objGap]
      rendObj = ROBJ_IMAGE
      image = o.image == "" ? null : Picture($"{pictureName(o.image)}:{objIconSize}:{objIconSize}:P")
    }
    @() {
      watch = teamColors
      size = FLEX_H
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      text = o.text
      font = fontNormal
      color = cssColors.commonTextColor
      colorTable = teamColors.get()
    }
  ]
}

function onObjectivesLayout(_initial, elem) {
  objectiveListH.set(elem.getHeight().tointeger())
}

let objectivesList = @() {
  watch = objectivesW
  key = "respawnObjectivesList"
  size = FLEX_H
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = onObjectivesLayout
  children = objectivesW.get().map(mkObjective)
}

let objectivesTitle = mkText(loc("mission_objectives"), fontNormal, cssColors.commonTextColor)

let mkSwitchChatArrow = @(rotate, color) {
  size = [objArrowW, objArrowH]
  vplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#drop_menu_icon.svg:{objArrowW}:{objArrowH}:K")
  color
  transform = { rotate }
}

let switchChatContentSize = FLEX_V

function mkSwitchChatContent(_sf, _isEnabled, textColor) {
  let title = mkText(loc("mission_objectives"), fontNormal, textColor)
  return @() {
    watch = isChatFullSizeW
    size = switchChatContentSize
    flow = FLOW_HORIZONTAL
    gap = blockInterval
    valign = ALIGN_CENTER
    children = [
      mkSwitchChatArrow(isChatFullSizeW.get() ? 0 : 180, textColor)
      title
      mkSwitchChatArrow(isChatFullSizeW.get() ? 0 : 180, textColor)
    ]
  }
}

let switchChatButton = button({ id = "respawnSwitchChat", margin = 0, content = mkSwitchChatContent }, @() sendAction("switchChat"))
let objectivesHeader = @() {
  watch = canSwitchChatW
  size = [FLEX, objHeaderH]
  valign = ALIGN_CENTER
  children = canSwitchChatW.get() ? switchChatButton : objectivesTitle
}

let objectives = @() {
  watch = objectivesAreaH
  size = [FLEX, objectivesAreaH.get()]
  clipChildren = true
  flow = FLOW_VERTICAL
  children = [objectivesHeader, scrollBox({ size = [leftW, max(0, objectivesAreaH.get() - objHeaderH)], 
    contentHeight = objectiveListH, scrollOffsY = objectivesScrollY }, @(_w, _o, _h) objectivesList)]
}

let panelSeparator = { size = FLEX, minHeight = sepMinH }

let panelChat = mkWindowChat()
let leftPanel = @() {
  watch = [panelH, chatH]
  size = [leftW, panelH.get()]
  flow = FLOW_VERTICAL
  
  onDetach = resetScrolls
  children = [
    unitOptions
    panelSeparator
    objectives
    { size = [FLEX, chatH.get()], children = panelChat }
  ]
}

let qrImgSize = mapControlsColumnW - 4 * cssConst("buttonImgPadding")
function mkQrContent(_sf, _isEnabled, textColor) {
  return { key = "respawnQrImage", size = qrImgSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, color = textColor,
    image = Picture($"ui/gameuiskin#qr_icon.svg:{qrImgSize}:{qrImgSize}:K") }
}

let qrBtn = button({ id = "btn_assistant_map_qr", visualStyle = "flatDark", size = [mapControlsColumnW, mapControlsColumnW],
  minWidth = mapControlsColumnW, margin = [0, 0, 2 * blockInterval, blockInterval], content = mkQrContent },
  @() sendAction("assistantQr"))
let qrButton = @() {
  watch = hasAssistantQrW
  children = hasAssistantQrW.get() ? qrBtn : null
}


let textGlow = freeze({ fontFx = FFT_GLOW, fontFxColor = 0xFF000000 })
let kickAlertText = mkText(loc("respawn/timeToKickAlert"), fontsState.get("bigBold"), cssColors.warningTextColor, {
  transform = {}
  animations = [{ prop = AnimProp.scale, from = [1, 1], to = [1.28, 1.28], duration = 1, play = true, loop = true,
    easing = @(t) t < 0.2 ? sin(PI * t * 5) : 0 }]
})

let mapHintBlock = @() {
  watch = [mapHintW, mapHintIconW, baseTimerTextW, isKickAlertW, autostartTextW]
  size = FLEX_H
  vplace = ALIGN_BOTTOM
  flow = FLOW_VERTICAL
  halign = ALIGN_CENTER
  children = [
    {
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        mapHintIconW.get() == "" ? null : {
          size = mapBtnH
          rendObj = ROBJ_IMAGE
          keepAspect = KEEP_ASPECT_FIT
          image = Picture(pictureName(mapHintIconW.get()))
        }
        mapHintW.get() == "" ? null : {
          rendObj = ROBJ_TEXTAREA
          behavior = Behaviors.TextArea
          font = fontNormal
          color = cssColors.commonTextColor
          colorTable = cssColors
          fontFx = FFT_GLOW
          fontFxColor = 0xFF000000
          text = mapHintW.get()
        }
      ]
    }
    baseTimerTextW.get() == "" ? null : mkText(baseTimerTextW.get(), fontNormal, cssColors.warningTextColor, textGlow)
    isKickAlertW.get() ? kickAlertText : null
    autostartTextW.get() == "" ? null : {
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      font = fontNormal
      colorTable = cssColors
      text = autostartTextW.get()
    }
  ]
}

let tacticalMap = {
  key = "respawnMapView"
  size = FLEX
  rendObj = ROBJ_TACTICAL_MAP
  behavior = [Behaviors.Button, TacticalMap, Behaviors.RecalcHandler]
  mapMenu = MapForMenu.TACTICAL_MAP
  onClick = @(evt) evt.button == 0 ? sendAction("mapClick") : null
  onRecalcLayout = onMapLayout
  skipDirPadNav = true
  function onAttach() {
    setSupplyTooltipShown(true)
    supplyTooltipW.subscribe(showSupplyPointTooltip)
    showSupplyPointTooltip(supplyTooltipW.get())
  }
  function onDetach() {
    supplyTooltipW.unsubscribe(showSupplyPointTooltip)
    showSupplyPointTooltip(null)
    setSupplyTooltipShown(false)
  }
}

let attentionHintW = field("hasAttentionHint")
let attentionHint = @() {
  watch = attentionHintW
  
  children = !attentionHintW.get() ? null : withMapTip(mkMapHintRow("new_icon.svg", mkMapInputImg("mouse_left.avif")), 
    "respawnMapAttention", "voice_message_attention_to_point_2")
}
let mapControls = { vplace = ALIGN_BOTTOM, flow = FLOW_VERTICAL, children = [qrButton,
  mkMapControls(field, sendAction, respawnMapBox, { key = "respawnMapControls" }, [markerFilter], [attentionHint],
    comboModalHooks)] }

let panelW = Computed(@() min(px("1@respawnOptListContainerWidth"), panelNoMapW + panelH.get()))
let rightW = Computed(@() panelW.get() - leftW - mapPanelGap)
let mapSizeW = Computed(@() min(panelH.get(), rightW.get()) - 2 * mapPad)
let mapBox = @() {
  watch = [panelH, rightW, mapSizeW, mapBgColorW]
  size = [rightW.get(), panelH.get()]
  margin = [0, 0, 0, mapPanelGap]
  children = [
    {
      pos = [mapPad, mapPad]
      size = mapSizeW.get()
      rendObj = mapBgColorW.get() == null ? null : ROBJ_SOLID
      color = toColor(mapBgColorW.get() ?? 0)
      children = [tacticalMap, mkAimPointSelector([mapSizeW.get(), mapSizeW.get()]), mapHintBlock, unitsLeft] 
    }
    @() { watch = rightW, pos = [rightW.get() + blockInterval, 0], size = FLEX_V, children = mapControls }
  ]
}

let slotbarWait = {
  size = [SIZE_TO_CONTENT, slotbarH]
  valign = ALIGN_CENTER
  children = mkText(loc("mainmenu/waitSlotbarData"), fontNormal, cssColors.commonTextColor)
}

let slotbarPlace = @() {
  watch = [haveSlotbarW, needWaitSlotbarW, slotbarBlockH]
  size = [FLEX, slotbarBlockH.get()]
  halign = ALIGN_CENTER
  children = !haveSlotbarW.get() ? null
    : needWaitSlotbarW.get() ? slotbarWait
    : slotbarRow
}

let optionsPanel = @() {
  watch = panelW
  hplace = ALIGN_CENTER
  margin = [panelTopGap, 0, 0, 0]
  size = [panelW.get(), SIZE_TO_CONTENT]
  flow = FLOW_HORIZONTAL
  children = [leftPanel, mapBox]
}

let flightMenuBox = @() {
  watch = isSpectateW
  pos = [0, boxY]
  hplace = ALIGN_CENTER
  size = [FLEX, boxH]
  padding = [panelTopGap, 0]
  flow = FLOW_VERTICAL
  children = isSpectateW.get() ? null : [slotbarPlace, optionsPanel]
}

let topInfo = {
  pos = topInfoPos
  children = mkMissionInfo(field, "respawnWeather")
}

let topRightInfo = {
  pos = [-topInfoPos[0], topInfoPos[1]]
  hplace = ALIGN_RIGHT
  flow = FLOW_VERTICAL
  halign = ALIGN_RIGHT
  children = ["spawnScore", "wpBalance", "raceCheckpoints"].map(@(name) mkRightInfoLine(field(name)))
}

let orderStatusPos = [-topInfoPos[0], topInfoPos[1] + px("1@multiplayerScoreHeightWithOffset")]

let isOrderShownW = Computed(@() showOrder.get() && !isDedicatedSpectator.get())
let orderStatus = @() {
  watch = isSpectateW
  pos = orderStatusPos
  hplace = ALIGN_RIGHT
  children = isSpectateW.get() ? @() activeOrderComps(isOrderShownW) : null
}

let noRespawnText = @() {
  watch = noRespawnTextW
  pos = [0, topInfoPos[1]]
  hplace = ALIGN_CENTER
  children = noRespawnTextW.get() == "" ? null
    : mkText(noRespawnTextW.get(), fontNormal, cssColors.activeTextColor, textGlow)
}

let spectatorTitleText = mkText(loc("multiplayer/spectator"), fontsState.get("medium"), cssColors.activeTextColor, textGlow)
let spectatorTitle = @() {
  watch = isSpectateW
  pos = [0, spectatorTitleY]
  hplace = ALIGN_CENTER
  children = isSpectateW.get() ? spectatorTitleText : null
}

let { textButton, imageButton } = mkNavButtons(respawnItemW, @(id) sendAction("nav", { id }),
  ["btn_mpStat", "btn_spectator", "btn_personal_tasks", "btn_activateorder", "btn_back", "btn_spectator_prev",
    "btn_spectator_next", "btn_spectator_hide_hud"])

let spectatorPrevBtn = textButton("btn_spectator_prev", loc("mainmenu/btnSpectatorPrev"), null, { hintKey = "J:LB" })
let spectatorNextBtn = textButton("btn_spectator_next", loc("mainmenu/btnSpectatorNext"), null, { hintKey = "J:RB" })
let spectatorHideBtn = textButton("btn_spectator_hide_hud", loc("hotkeys/ID_HIDE_HUD"), null, { hintKey = "J:R.Thumb" })

let spectatorName = @() {
  watch = [spectatorNameW, teamColors]
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  font = fontNormal
  colorTable = teamColors.get()
  fontFx = FFT_GLOW
  fontFxColor = 0xFF000000
  text = spectatorNameW.get()
}

let spectatorBox = {
  pos = [0, spectatorBottom - spectatorBoxH]
  size = [px("1@rw"), spectatorBoxH]
  hplace = ALIGN_CENTER
  children = [
    {
      size = FLEX
      flow = FLOW_VERTICAL
      halign = ALIGN_CENTER
      gap = sIco
      children = [
        spectatorName
        {
          flow = FLOW_HORIZONTAL
          gap = btnMargin
          children = [spectatorPrevBtn, spectatorNextBtn]
        }
      ]
    }
    { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, children = spectatorHideBtn }
  ]
}

let spectatorChatSize = [px("0.33@rw"), px("0.25@scrn_tgt")]
let spectatorChat = {
  pos = [px("1@bw"), px("sh - 1@bh - 1@bottomMenuPanelHeight") - spectatorChatSize[1]]
  size = spectatorChatSize
  children = [
    mkWindowChat(cssColors.hudTextBgShade, cssColors.listboxBgColor)
    { size = [FLEX, 0], pos = [0, -px("0.005@scrn_tgt")], valign = ALIGN_BOTTOM, children = voiceChat }
  ]
}

let spectatorControls = @() {
  watch = isSpectateW
  size = FLEX
  children = isSpectateW.get() ? [spectatorBox, spectatorChat] : null
}

const SELECT_KEY = "btn_select"

function navBattleContent(text, isActive, sf, style = null) {
  let hintWidth = showConsoleButtons.get() ? selectBtnSize[1] : 0
  let textW = calc_str_box(text, { font = battleBtnFont })[0]
  let size = [max(selectBtnSize[0], (hintWidth > 0 ? hintWidth : btnTextPad) + textW + btnTextPad), selectBtnSize[1]]
  return {
    size
    children = battleButtonBg(isActive, sf, size, style).append(
      hintWidth == 0 ? null : mkImageCompByDargKey("J:X", null,
        { height = hintWidth, pos = [cssConst("buttonImgMargin"), 0], hplace = ALIGN_LEFT }),
      { size = FLEX, padding = [0, 0, 0, hintWidth], halign = ALIGN_CENTER, valign = ALIGN_CENTER,
        children = mkBattleButtonText(text, isActive, sf, style) })
  }
}

let selectBtnSf = Watched(0)
let onSelectState = withHint(selectBtnSf, SELECT_KEY, @() selectButtonW.get()?.tooltip)
let selectButton = @() {
  watch = [selectButtonW, selectBtnSf, showConsoleButtons]
  children = selectButtonW.get() == null ? null : {
    key = SELECT_KEY
    behavior = Behaviors.Button
    hotkeys = [[selectButtonW.get().hasEnterKey ? "^J:X | Enter | NumEnter" : "^J:X", @() sendAction("spawn")]]
    onElemState = onSelectState
    function onDetach() {
      selectBtnSf.set(0)
      hideTooltip(SELECT_KEY)
    }
    onClick = @() sendAction("spawn")
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
  }.__update(navBattleContent(selectButtonW.get().text, selectButtonW.get().isActive, selectBtnSf.get(), selectButtonW.get().style))
}


let quitItemW = respawnItemW("btn_QuitMission")
let quitShownW = Computed(@() quitItemW.get()?.shown ?? false)
let quitSf = Watched(0)
let onQuit = @() sendAction("nav", { id = "btn_QuitMission" })
let quitHotkeys = freeze([["^J:X", onQuit]])
let quitButton = @() {
  watch = [quitShownW, quitSf, showConsoleButtons]
  children = !quitShownW.get() ? null : {
    key = "btn_QuitMission"
    behavior = Behaviors.Button
    hotkeys = quitHotkeys
    onElemState = @(s) quitSf.set(s)
    onDetach = @() quitSf.set(0)
    onClick = onQuit
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
  }.__update(navBattleContent(loc("flightmenu/btnQuitMission"), true, quitSf.get()))
}

let loadAnimText = mkText(loc("loading"), fontsState.get("bigBold"), cssColors.mainTitleTextColor)
let waitIconH = px("@waitIconWidth")
let loadAnim = @() {
  watch = isLoadAnimW
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = blockInterval
  
  children = !isLoadAnimW.get() ? null : [mkSpinner({ height = waitIconH }), loadAnimText] 
}

let navPlaceW = Watched(0)
let navLeftW = Watched(0)
let navRestW = Watched(0)
let [tasksTitle, orderTitle] = [loc("mainmenu/personalTasks/title"), loc("flightmenu/btnActivateOrder")]
let tasksItemW = respawnItemW("btn_personal_tasks")
let orderItemW = respawnItemW("btn_activateorder")
let orderLabel = Computed(@() orderItemW.get()?.value ?? orderTitle)
let labelW = @(text) calc_str_box(text, { font = fontNormal })[0]
let navPairShape = Computed(@() $"{showConsoleButtons.get()} {tasksItemW.get()?.shown} {orderItemW.get()?.shown}")

let navPairText = Watched({ w = 0, shape = "" })
let isNavNarrow = Computed(@() navPlaceW.get() > 0 && navLeftW.get() + 2 * btnMargin + navRestW.get()
  + (navPairText.get().shape == navPairShape.get() ? navPairText.get().w + labelW(orderLabel.get()) : 0) > navPlaceW.get())

let navLeft = {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = btnMargin
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) navLeftW.set(elem.getWidth().tointeger())
  children = [
    textButton("btn_mpStat", loc("hotkeys/ID_MPSTATSCREEN"), "J:Back")
    textButton("btn_spectator", loc("multiplayer/spectator"), "J:Y")
  ]
}

let tasksText = textButton("btn_personal_tasks", tasksTitle, "J:L.Thumb")
let orderText = textButton("btn_activateorder", orderTitle, "J:R.Thumb")

let tasksIcon = imageButton("btn_personal_tasks", "task_check.svg", "J:L.Thumb", tasksTitle)
let orderIcon = imageButton("btn_activateorder", "icon_order_set.svg", "J:R.Thumb", null, { tooltip = @() orderLabel.get() })
let backButton = textButton("btn_back", loc("mainmenu/btnBack"), "J:B")

function onNavPairRecalc(_initial, elem) {
  if (!isNavNarrow.get())
    navPairText.set({ w = elem.getWidth().tointeger() - labelW(orderLabel.get()), shape = navPairShape.get() })
}

let navPair = @() {
  watch = isNavNarrow
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = btnMargin
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = onNavPairRecalc
  children = isNavNarrow.get() ? [tasksIcon, orderIcon] : [tasksText, orderText]
}

let navRight = {
  flow = FLOW_HORIZONTAL
  hplace = ALIGN_RIGHT
  valign = ALIGN_CENTER
  gap = btnMargin
  children = [
    navPair
    {
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      gap = btnMargin
      behavior = Behaviors.RecalcHandler
      onRecalcLayout = @(_initial, elem) navRestW.set(elem.getWidth().tointeger())
      children = [selectButton, backButton, quitButton, loadAnim]
    }
  ]
}

let navPlace = { size = FLEX, valign = ALIGN_CENTER, behavior = Behaviors.RecalcHandler,
  onRecalcLayout = @(_initial, elem) navPlaceW.set(elem.getWidth().tointeger()), children = [navLeft, navRight] }
let gamercardW = px("1@respawnOptListContainerWidth")
let gamercard = @() {
  watch = hasGamercardW
  size = FLEX
  
  children = !hasGamercardW.get() ? [battleVoiceChat, dlDataStat]
    : mkGamercardBottom({ width = gamercardW, navPlace, isClanOnly = true }).__update({ key = "respawnGamercard" })
}

let isPoiSettingW = field("isPoiSetting")

let poiResetter = @() {
  watch = isPoiSettingW
  size = isPoiSettingW.get() ? FLEX : null
  behavior = isPoiSettingW.get() ? Behaviors.Button : null
  onClick = @() sendAction("outsideClick")
}

function mkRespawnKey(combo, id) {
  local isFreePress = false
  return freeze({
    hotkeys = freeze([[combo, @() isFreePress ? sendAction("key", { id }) : null]])
    function onElemState(sf) {
      if ((sf & S_HOTKEY_ACTIVE) != 0)
        isFreePress = !hasDaguiModalOverBattle.get()
    }
    onDetach = @() isFreePress = false
  })
}

let menuKeys = [
  mkRespawnKey("^Esc", "esc")
  mkRespawnKey("^J:Start", "menu")
]
let showHudKey = freeze(mkRespawnKey($"^{JB.B}", "showHud").__merge({ behavior = Behaviors.ProcessKeyInput }))
let spectatorKeys = [
  mkRespawnKey("^J:LB | Left | PageUp", "prev")
  mkRespawnKey("^J:RB | Right | PageDown", "next")
  mkRespawnKey("^J:RS", "toggleHud")
]

let touchBack = {
  size = FLEX
  behavior = Behaviors.Button
  onClick = @() sendAction("nav", { id = "btn_back" })
}

let screenChildren = [poiResetter, flightMenuBox, topInfo, topRightInfo, orderStatus, noRespawnText, spectatorTitle,
  spectatorControls, gamercard]

return mkOrderActivationLayer({ sendAction, hasBlur = true }, @() {
  watch = [isHudShownW, isSpectateW, canTouchBackW]
  size = FLEX
  children = [
    canTouchBackW.get() ? touchBack : null
    ...(isHudShownW.get() ? screenChildren : [dlDataStat])
    ...menuKeys
    
    isHudShownW.get() ? shellGraphHover : showHudKey
    ...(isSpectateW.get() ? spectatorKeys : [])
  ]
})
