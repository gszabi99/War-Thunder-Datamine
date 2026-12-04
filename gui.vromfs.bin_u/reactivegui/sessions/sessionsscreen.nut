

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%rGui/components/optionRows.nut" import optionRow
from "%appGlobals/sessions/sessionsScreenState.nut" import sessionsScreen, sessionsItemW
from "%rGui/components/mpTableRows.nut" import mkMpTableRows, rowH
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
import "%rGui/components/sessionInfoPanel.nut" as mkSessionInfoPanel
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/navBar.nut" as mkNavBar
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let font = fontsState.get("normal")
let [activeColor, commonColor, warningColor, selectedColor] =
  ["activeTextColor", "commonTextColor", "warningTextColor", "trSelectedTextColor"].map(cssColor)
let [tablePad, blockInterval, headerH, headerPad, dpPx, btnH, contentW, nameW, iconSize] = ["tablePad",
  "blockInterval", "frameHeaderHeight", "frameHeaderPadding", "dp", "buttonHeight", "slotbarWidthFull", "nameWidth",
  "tableIcoSize"].map(cssConst)
let contentH = px("sh - 1@bottomBarHeight - 1@blockInterval - 1@minYposWindow - 11@sf/@pf")
let [panelsH, infoPanelW, panelGap] = [contentH - cssConst("frameFooterHeight"), px("480@sf/@pf"), px("20@sf/@pf")]
let tableW = contentW - infoPanelW - panelGap

let pwdCellW = rowH + tablePad
let missionW = ((tableW - pwdCellW - nameW) * 50 / 60).tointeger()
let playersW = tableW - pwdCellW - nameW - missionW

let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)

let sendAction = @(action, params = {}) eventbus_send("sessionsScreen.action", { ...params, action })
let field = @(name) Computed(@() sessionsScreen.get()[name])
let [rowsW, selectedIdW, emptyTextW, infoW, optionW, noProgressTextW, titleW] =
  ["rows", "selectedRoomId", "emptyText", "info", "option", "noProgressText", "title"].map(field)

let textCell = @(width, children) { size = [width, rowH], padding = [0, tablePad], valign = ALIGN_CENTER, children }

let nameText = @(name, color) { size = FLEX_H, pos = const [1, 0], rendObj = ROBJ_TEXTAREA, text = psnIconToEmbed(name),
  behavior = Behaviors.TextArea, font, color, preformatted = FMT_NO_WRAP, textOverflow = TOVERFLOW_ELLIPSIS, 
  embed = psnIconToEmbed(name) == name ? null : mkPsnIconEmbed(font) }
let mkCells = @(lockIcon, mission, name, players, colors) [
  { size = [pwdCellW, rowH], children = lockIcon }
  textCell(missionW, mkText(mission, font, colors[0],
    { maxWidth = missionW - 2 * tablePad, textOverflow = TOVERFLOW_ELLIPSIS })) 
  textCell(nameW, nameText(name, colors[1]))
  textCell(playersW, mkText(players, font, colors[2], const { hplace = ALIGN_CENTER }))
]
let mkLockIcon = @() { pos = [centerPx(pwdCellW, iconSize), centerPx(rowH, iconSize)], size = iconSize,
  rendObj = ROBJ_IMAGE, image = Picture($"ui/gameuiskin#password.svg:{iconSize}:{iconSize}:K") }

function roomCells(lockIcon, r, isSelected) {
  let textColor = isSelected ? selectedColor : commonColor
  return mkCells(r.hasPassword ? lockIcon : null, r.mission.tostring(), r?.name ?? "", $"{r.numPlayers}/{r.numPlayersTotal}",
    [textColor, commonColor, r.numPlayers >= r.numPlayersTotal ? warningColor : textColor])
}

let mkHeaderRow = @() { size = [FLEX, rowH], pos = [0, centerPx(headerH, rowH)], flow = FLOW_HORIZONTAL,
  children = mkCells(mkLockIcon(), loc("options/mp_mission"), loc("multiplayer/game_host"),
    loc("multiplayer/numPlayers"), [activeColor, commonColor, activeColor]) }
let centeredText = @(text, color) textArea(text, font, color, const { halign = ALIGN_CENTER })


let searchW = tableW - px("0.02@scrn_tgt")
let mkEmptyText = @(areaH) @() { watch = [emptyTextW, areaH], size = [searchW, SIZE_TO_CONTENT],
  hplace = ALIGN_CENTER, pos = [0, centerPx(areaH.get(), calc_str_box(emptyTextW.get() ?? "", { font })[1] + 2)],
  children = emptyTextW.get() == null ? null : centeredText(emptyTextW.get(), commonColor) }

function mkRoomsArea() {
  let [areaH, offset, lockIcon] = [Watched(0), Watched(0), mkLockIcon()]
  let contentHeight = Computed(@() rowsW.get().len() * rowH)
  let rows = mkMpTableRows({ rowsW, idOf = @(r) r.roomId, selectedIdW, cells = @(r, s) roomCells(lockIcon, r, s),
    onSelect = @(roomId) sendAction("select", { roomId }), onDblClick = @() sendAction("start") })
  return { size = FLEX, behavior = Behaviors.RecalcHandler,
    onRecalcLayout = @(_initial, elem) areaH.set(elem.getHeight()), children = [
      @() { watch = areaH, pos = [0, blockInterval], children = areaH.get() <= 2 * blockInterval ? null
        : scrollBox({ size = [tableW, areaH.get() - 2 * blockInterval], contentHeight, scrollOffsY = offset }, rows) }
      mkEmptyText(areaH)
    ] }
}

let activeRowIdW = Watched(null)
let optionCtx = { itemW = sessionsItemW, activeRowIdW, onHover = @(row) activeRowIdW.set(row.id), leftW = @(w) w / 2,
  isLabelLeft = false, rightMaxW = cssConst("optContainerRightCellWidth"), onButton = @(_) null,
  onChange = @(_id, value) sendAction("difficulty", { value }), keepInView = @(_) null }
let footerRow = @(children) { size = FLEX_H, margin = [blockInterval, 0, 0, 0], children }
let footer = @() { watch = [optionW, noProgressTextW], size = FLEX_H, padding = [2 * blockInterval, headerPad],
  flow = FLOW_VERTICAL, children = [optionW.get() == null ? null : optionRow(optionCtx, optionW.get(), tableW - 2 * headerPad),
    centeredText(noProgressTextW.get(), warningColor)].map(@(c) c == null ? null : footerRow(c)) }

let mkRoomsPanel = @() { size = [tableW, panelsH], rendObj = ROBJ_SOLID, flow = FLOW_VERTICAL,
  color = cssColor("frameDarkTransparentBgColor"), children = [
    { size = [FLEX, headerH], rendObj = ROBJ_SOLID, color = cssColor("frameHeaderBackgroundColor"), children = mkHeaderRow() }
    mkRoomsArea()
    { size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color = cssColor("separatorBlockColor") }
    footer
  ] }

function mkNav() {
  let { textButton } = mkNavButtons(sessionsItemW, @(id) sendAction("button", { id }))
  return mkNavBar({ height = cssConst("frameFooterHeight"), hasSeparator = false,
    navLeft = [textButton("btn_back", loc("mainmenu/btnBack"), JB.B)], navRight = [
      textButton("btn_skirmish", loc("mainmenu/btnCreateSession"), "J:Y", { visualStyle = "secondary" })
      mkBattleButton({ text = Watched(loc("mainmenu/btnSelect")), isActive = Computed(@() selectedIdW.get() != null),
        font, height = btnH, minWidth = cssConst("buttonWidth"), isNav = false, onClick = @() sendAction("start") })
    ] })
}

let goBack = @() sendAction("button", { id = "btn_back" })

let backHotkeys = freeze([["^Esc", goBack]])
let requestUpdate = @() sendAction("update")
function onScreenDetach() {
  gui_scene.clearTimer(requestUpdate)
  activeRowIdW.set(null)
}

let mkSessionsScreen = @() { size = FLEX, hotkeys = backHotkeys, onAttach = @() gui_scene.setInterval(1, requestUpdate),
  onDetach = onScreenDetach,
  children = [wndBlurPanel, { size = [contentW, contentH], pos = [0, px("1@minYposWindow + 0.01@scrn_tgt")],
    hplace = ALIGN_CENTER, flow = FLOW_VERTICAL, children = [{ size = [contentW, panelsH], flow = FLOW_HORIZONTAL,
      gap = panelGap, children = [mkSessionInfoPanel(infoW, infoPanelW, panelsH), mkRoomsPanel()] }, mkNav()] },
    @() mkGamercardTop({ title = titleW, onBack = goBack }), @() mkGamercardBottom()] }

return mkSessionsScreen
