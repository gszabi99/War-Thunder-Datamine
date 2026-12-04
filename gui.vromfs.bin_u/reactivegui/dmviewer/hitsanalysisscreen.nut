from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "lastInputMonitor" import DEV_GAMEPAD, get_last_used_device_mask
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture, textArea
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, showUnitPickerCard, leaveTooltipCard, hideTooltipCard
from "%appGlobals/dmViewer/hitsAnalysisScreenState.nut" import hitsAnalysisScreen
import "%rGui/components/button.nut" as button
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let [fontTiny, fontSmall, fontNormal, fontMedium] = ["tiny", "small", "normal", "medium"].map(@(f) fontsState.get(f))
let [dpPx, bw, blockInterval, framePad, frameTopPad, headerH, headerPad, cIco, rowH, comboPad, sliderH, btnH, bottomBarH] =
  ["dp", "bw", "blockInterval", "framePadding", "frameTopPadding", "frameHeaderHeight", "frameHeaderPadding", "cIco",
  "baseTrHeight", "comboOptionPadding", "sliderHeight", "buttonHeight", "bottomBarHeight"].map(cssConst)

let [panelW, panelY, listMaxH, sliderW, sliderRowH, textIndent] = [
  "1@sliderWidth + 1@blockInterval + 1@dmInfoTextWidth + 2@tablePad + 2@framePadding", "150@sf/@pf", "0.5@sf",
  "1@sliderWidth", "1@sliderRowHeight", "15@sf/@pf"].map(px)
let innerW = panelW - 2 * framePad
let boxH = rowH - 4 * dpPx
let halfBi = roundPx(0.5 * blockInterval)

let listPad = 2 * dpPx
let timeTextOvr = freeze({ padding = [1, 0], margin = [0, 0, 0, textIndent] })

let sendAction = @(action, params = {}) eventbus_send("hitsAnalysis.action", { ...params, action })
let soundWt = require_optional("sound_wt")

function selectShot(idx, isSelected) {
  if (isSelected)
    return
  soundWt?.playSound("choose")
  sendAction("shot", { idx })
}
let goBack = @() sendAction("back")
let [ownersW, ownerIdxW, shotsW, shotIdxW, shooterW, shellW, distanceW] = ["owners", "ownerIdx", "shots", "shotIdx",
  "shooter", "shell", "distance"].map(@(f) Computed(@() hitsAnalysisScreen.get()[f]))

let separator = { size = [innerW, dpPx], margin = [blockInterval, 0, 0, 0], rendObj = ROBJ_SOLID,
  color = cssColors.separatorBlockColor }


let mkPanel = @(key, pos, title, children) { key, pos, size = [panelW, SIZE_TO_CONTENT], rendObj = ROBJ_SOLID,
  color = cssColors.frameDarkTransparentBgColor, children = [
    { size = [panelW, headerH], padding = [1, headerPad, 0, headerPad], valign = ALIGN_CENTER, rendObj = ROBJ_SOLID,
      color = cssColors.frameHeaderBackgroundColor, children = mkText(loc(title), fontMedium, cssColors.activeTextColor) }
    { margin = [frameTopPad, framePad, framePad, framePad], flow = FLOW_VERTICAL, children }
  ] }

let shotsScrollOffs = Watched(0)

function selectOwner(_, idx) {
  shotsScrollOffs.set(0)
  sendAction("owner", { idx })
}
let ownerCombo = @() {
  watch = ownersW
  children = comboBox({ id = "hits_owner", options = ownersW.get().map(@(text) { text }) },
    ownerIdxW, selectOwner, [innerW, boxH])
}

let hoveredShotW = Watched(-1)
let shotRow = @(w, shot, idx, isSelected, isHovered) {
  size = [w, SIZE_TO_CONTENT]
  padding = [halfBi, halfBi, halfBi, 0]
  flow = FLOW_HORIZONTAL
  rendObj = ROBJ_SOLID
  color = isSelected ? cssColors.listboxSelOptionColor : isHovered ? cssColors.listboxHoverOptionColor : 0
  behavior = Behaviors.Button
  
  function onElemState(s) {
    let isHover = (s & S_HOVER) != 0
    if (isHover || hoveredShotW.get() == idx)
      hoveredShotW.set(isHover ? idx : -1)
    if (isHover && (get_last_used_device_mask() & DEV_GAMEPAD) != 0)
      selectShot(idx, isSelected)
  }
  onClick = @() selectShot(idx, isSelected)
  onDetach = @() hoveredShotW.get() == idx ? hoveredShotW.set(-1) : null
  
  children = [
    mkText(shot.time, fontSmall, isSelected ? 0xFFFFFFFF : cssColors.commonTextColor, timeTextOvr)
    textArea(shot.unitAndWeapon, fontSmall, isSelected ? 0xFFFFFFFF : cssColors.commonTextColor, const { halign = ALIGN_RIGHT })
  ]
}

let rowsH = Watched(0)
let onRowsLayout = @(_, elem) rowsH.set(elem.getHeight())

let shotsScroll = scrollBox({ size = [innerW - 2 * listPad, listMaxH - 2 * listPad], contentHeight = rowsH,
  scrollOffsY = shotsScrollOffs }, @(w, _, __) @() { watch = [shotsW, shotIdxW, hoveredShotW], size = [w, SIZE_TO_CONTENT],
    flow = FLOW_VERTICAL, behavior = Behaviors.RecalcHandler, onRecalcLayout = onRowsLayout,
    children = shotsW.get().map(@(s, i) shotRow(w, s, i, i == shotIdxW.get(), i == hoveredShotW.get())) })
let shotsList = @() { watch = rowsH, key = "shots_list", size = [innerW, min(rowsH.get() + 2 * listPad, listMaxH)],
  padding = listPad, clipChildren = true, onAttach = @() shotsScrollOffs.set(0), children = shotsScroll }

let mkButton = @(id, text, hotkey, action) button({ id, text = loc(text), hotkey, size = [innerW, btnH],
  margin = [blockInterval, 0, 0, 0] }, @() sendAction(action))


let mkLeftPanel = @() mkPanel("shots_analysis_left_panel", [bw, panelY], "hitsAnalisys/headerHits", [ownerCombo,
  separator, shotsList, separator, mkButton("btnSaveShot", "hitsAnalisys/saveToBlk", "J:X", "save"),
  mkButton("btnSimulateShot", "hitsAnalisys/simulateShot", "J:Y", "simulate")])

let label = @(text, top) mkText(loc(text), fontTiny, cssColors.commonTextColor, { margin = [top, 0, 0, 0], padding = [1, 0] })
const UNIT_CARD_KEY = "hitsAnalysisUnit"
const SHELL_CARD_KEY = "hitsAnalysisShell"
local shellOnHost = false
function hideShell(closeImmediately = false) {
  hideTooltipCard(SHELL_CARD_KEY)
  if (shellOnHost || closeImmediately) {
    shellOnHost = false
    sendAction("tooltip", { closeImmediately })
  }
}
shooterW.subscribe(@(_) hideTooltipCard(UNIT_CARD_KEY))
shellW.subscribe(@(_) hideShell(true))
shotIdxW.subscribe(function(_) {
  hideTooltipCard(UNIT_CARD_KEY)
  hideShell(true)
})

let infoBox = @(key, children, input = {}) {
  key
  size = [innerW, boxH]
  margin = [blockInterval, 0, 0, 0]
  padding = [dpPx, comboPad]
  rendObj = ROBJ_SOLID
  color = 0xFF000000
  flow = FLOW_HORIZONTAL
  gap = blockInterval
  valign = ALIGN_CENTER
  children
}.__update(input)
let tooltipInput = @(tooltipId, hover, onDetach) (tooltipId ?? "") == "" ? {} : {
  behavior = Behaviors.Button
  skipDirPadNav = true
  onHover = @(on, evt) hover(on, tooltipId, evt)
  onDetach
}
let hideUnit = @() hideTooltipCard(UNIT_CARD_KEY)
function hoverUnit(on, id, evt) {
  if (!on)
    leaveTooltipCard(UNIT_CARD_KEY)
  else if (!showUnitPickerCard(UNIT_CARD_KEY, id, evt.targetRect))
    requestTooltipCard(UNIT_CARD_KEY, id, evt.targetRect)
}
function hoverShell(on, id, evt) {
  hideShell()
  if (!on)
    return
  let rect = evt.targetRect
  requestTooltipCard(SHELL_CARD_KEY, id, rect, function() {
    shellOnHost = true
    sendAction("tooltip", { tooltipId = id, rect })
  })
}
let boxText = @(text) mkText(text, fontNormal, cssColors.commonTextColor)
let boxImage = @(key, image, size) image == "" ? null
  : { key, size, rendObj = ROBJ_IMAGE, image = mkIconPicture(image, size), keepAspect = KEEP_ASPECT_FIT }

let shooter = @() {
  watch = shooterW
  flow = FLOW_VERTICAL
  children = shooterW.get() == null ? null : [
    infoBox("unitType", boxText(shooterW.get().unitType))
    infoBox("unitCountry", [boxImage("unitCountryFlag", shooterW.get().flag, cIco), boxText(shooterW.get().country)])
    infoBox("unitRank", boxText(shooterW.get().rank))
    infoBox("unitName", [boxImage("unitIcon", shooterW.get().icon, boxH - 2 * dpPx),
      boxText(shooterW.get().name)], tooltipInput(shooterW.get().tooltipId, hoverUnit, hideUnit))
  ]
}
let shell = @() { watch = shellW,
  children = shellW.get() == null ? null
    : infoBox("bulletName", boxText(shellW.get().name), tooltipInput(shellW.get().tooltipId, hoverShell, @() hideShell())) }

let sliderBarPos = [0, roundPx((sliderRowH - sliderH) / 2.0)]
let distance = @() {
  watch = distanceW
  size = [innerW, SIZE_TO_CONTENT]
  margin = [blockInterval, 0, 0, 0]
  flow = FLOW_HORIZONTAL
  gap = blockInterval
  children = distanceW.get() == null ? null : [
    { key = "shotDistance", size = [sliderW, sliderRowH], children = { size = [FLEX, sliderH], pos = sliderBarPos,
      rendObj = ROBJ_SOLID, color = cssColors.sliderBgColor, children = { rendObj = ROBJ_SOLID,
        size = [pw(min(100, 0.05 * distanceW.get().value)), FLEX], color = cssColors.sliderFgColor } } }
    mkText(distanceW.get().text, fontSmall, cssColors.commonTextColor, const { key = "shotDistanceText", padding = [1, 0] })
  ]
}


let mkRightPanel = @() mkPanel("shots_analysis_right_panel", [sw(100) - 2 * bw - panelW, panelY], "hitsAnalisys/headerShooter",
  [label("mainmenu/threat", blockInterval), shooter, label("mainmenu/shell", 2 * blockInterval), shell,
    label("distance", 2 * blockInterval), distance])

let backMargin = [0, bw, bottomBarH + px("@bh"), 0]
let mkBackButton = @() { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, margin = backMargin,
  children = button({ id = "btn_back", text = loc("mainmenu/btnBack"), hintKey = JB.B, margin = 0 }, goBack) }

return @() {
  size = [sw(100), sh(100)]
  hotkeys = [[$"^Esc | {JB.B}", { action = goBack, description = loc("mainmenu/btnBack") }]]
  children = [mkLeftPanel(), mkRightPanel(), mkBackButton()]
}
