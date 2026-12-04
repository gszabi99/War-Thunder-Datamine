


from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture, pictureName
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%appGlobals/dynCampaign/campaignPreviewState.nut" import campaignPreviewScreen, campaignPreviewItemW,
  campaignStatRows
from "%rGui/components/statsTable.nut" import mkStatsTable, statIcon
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
import "%rGui/components/tacticalMapPreview.nut" as tacticalMapPreview
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let commonTextColor = cssColor("commonTextColor")
let controlColor = cssColor("controlColor")
let [bw, bh, rw, rh, dpPx] = ["bw", "bh", "rw", "rh", "dp"].map(cssConst)
let btnMargin = cssConst("buttonMargin")
let [scrW, scrH] = [px("sw"), px("sh")]


let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)
let ofs = @(k, v) roundPx(k * v)

let textPad = freeze([1, 0])

let panelY = px("1@bh - 0.03@rh")
let panelContentW = rw - ofs(0.13, rh)
let mapBackW = min(ofs(0.7, rh), px("88%sw - 1@bw - 56%sh"))
let mapBackH = min(ofs(0.65, rh), roundPx(mapBackW - 0.05 * px("sh")))
let mapBackX = bw + ofs(0.12, panelContentW)
let mapSide = min(ofs(0.95, mapBackW), ofs(0.95, mapBackH))
let [sideH, sideY] = [ofs(0.64, rh), panelY + ofs(0.18, rh)]
let [shadowH, shadeW, shadeH] = [ofs(0.35, rh), ofs(0.4, rw), roundPx(0.64 * rh + 1)]
let infoW = panelContentW - ofs(0.12, panelContentW) - mapBackW
let infoH = ofs(0.45, rh)
let navBarH = px("2*@buttonHeight + 4*@sf/@pf_outdated")

let sendAction = @(action, params = {}) eventbus_send("campaignPreview.action", { ...params, action })
let onButton = @(id) sendAction("button", { id })

let field = @(name) Computed(@() campaignPreviewScreen.get()[name])
let [titleW, dateW, flagW, statsW, logLinesW, isMapShownW, isLogShownW] =
  ["title", "date", "flag", "stats", "logLines", "isMapShown", "isLogShown"].map(field)

let image = @(pos, size, img, ovr = {}) { pos, size, rendObj = ROBJ_IMAGE, image = Picture(pictureName(img)) }
  .__update(ovr)
let solid = @(pos, size, color) { pos, size, rendObj = ROBJ_SOLID, color }
let clipped = @(pos, size, child) { pos, size, clipChildren = true, children = child }

let tacticalMap = tacticalMapPreview.__merge({ size = mapSide,
  pos = [mapBackX + centerPx(mapBackW, mapSide), panelY + centerPx(rh, mapBackH) + centerPx(mapBackH, mapSide)] })
let flagBox = { pos = [bw + px("-2*sw/sh"), sideY], size = [ofs(0.32, rh), sideH], rendObj = ROBJ_IMAGE }
let shadeY = panelY + roundPx(0.5 * rh - 0.5 * shadeH + 1)
let shade = @(x, innerX, ovr = {}) clipped([x, shadeY], [shadeW, shadeH],
  image([innerX, 0], [shadeW, shadeH], "ui/shadeside.ddsx", { color = 0xAAAAAAAA }.__update(ovr)))
let shadowImg = "#ui/gameuiskin#optionlist_background_top"
let rotated = freeze({ transform = { rotate = 180 } })

let mkDecor = @() [
  image([bw, panelY + ofs(0.03, rh)], [rw, rh], "ui/campaign_back.ddsx")
  image([mapBackX, panelY + centerPx(rh, mapBackH)], [mapBackW, mapBackH], "ui/map_back.ddsx")
  @() { watch = isMapShownW, children = isMapShownW.get() ? tacticalMap : null }
  clipped([bw + rw - ofs(0.25, rh), sideY], [ofs(0.25, rh), sideH],
    image([ofs(0.1, ofs(0.25, rh)), 0], [ofs(0.25, rh), sideH], "ui/decor3.ddsx"))
  @() flagBox.__merge({ watch = flagW, image = flagW.get() == "" ? null : Picture(pictureName(flagW.get())) })
  image([bw, panelY + ofs(0.1, rh)], [rw, shadowH], shadowImg)
  image([bw, panelY + ofs(0.9, rh) - shadowH], [rw, shadowH], shadowImg, rotated)
  shade(bw, -ofs(0.25, rh), rotated)
  shade(bw + rw - shadeW, ofs(0.25, rh))
]


let iconColW = px("50*@sf/@pf") + 2 * cssConst("tablePad")
let statW = px("0.12@sf")
let infoPadX = ofs(0.01, infoW)
let dateColor = cssColor("blogDateColor")
let datePos = [infoPadX, ofs(0.09, infoH)]

let mkInfo = @() { pos = [mapBackX + mapBackW, panelY + centerPx(rh, infoH)], size = [infoW, infoH], children = [
  { size = [infoW - 10, SIZE_TO_CONTENT], pos = [infoPadX, ofs(0.02, infoH)],
    children = textArea(loc("multiplayer/tablename"), fontNormal, commonTextColor) }
  @() { watch = dateW, pos = datePos, children = mkText(dateW.get(), fontNormal, dateColor, { padding = textPad }) }
  mkStatsTable(campaignStatRows, [iconColW, infoW - iconColW - 2 * statW, statW, statW], statsW,
    { pos = [infoPadX, ofs(0.14, infoH) + cssConst("baseTrHeight")] })
] }


let [bwInVr, bhInVr, barW] = ["bwInVr", "bhInVr", "swOrRwInVr"].map(cssConst)
let [topBarH, bottomBarH] = [px("0.15@rh+1@bh-1@bhInVr"), px("0.21@rh+1@bh-1@bhInVr")]
let lineColor = cssColor("commonMenuButtonColor")
let mkBars = @() [
  solid([0, bh], [bw - bwInVr, rh], 0xFF000000)
  solid([scrW - bw + bwInVr, bh], [bw - bwInVr, rh], 0xFF000000)
  solid([bwInVr, bhInVr], [barW, topBarH], 0xFF000000)
  solid([bwInVr, bhInVr + topBarH - dpPx], [barW, dpPx], lineColor)
  solid([bwInVr, scrH - bhInVr - bottomBarH], [barW, bottomBarH], 0xFF000000)
  solid([bwInVr, scrH - bhInVr - bottomBarH], [barW, dpPx], lineColor)
]

let titleColor = cssColor("mainTitleTextColor")
let titlePos = [cssConst("titlePos"), cssConst("topBarHeight")]
let title = @() { watch = [titleW, isLogShownW], pos = titlePos,
  children = isLogShownW.get() ? null : mkText(titleW.get(), fontMedium, titleColor, { padding = textPad }) }

const LOG_SHOW_SEC = 6.0
const LOG_HIDE_SEC = 0.5
let tickerAnims = freeze([
  { prop = AnimProp.opacity, from = 0.0, to = 1.0, duration = 0.3, easing = InQuad, play = true }
  { prop = AnimProp.opacity, from = 1.0, to = 0.0, duration = 0.5, easing = OutQuad, playFadeOut = true }
])


function mkTicker() {
  let shownIdx = Watched(-1)
  local nextIdx = 0
  local showLine = null
  function hideLine() {
    shownIdx.set(-1)
    gui_scene.resetTimeout(LOG_HIDE_SEC, showLine)
  }
  showLine = function() {
    let lines = logLinesW.get()
    let count = lines.len()
    if (count == 0)
      return gui_scene.resetTimeout(LOG_HIDE_SEC, showLine)
    let idx = nextIdx % count
    shownIdx.set(lines[idx].isInSmallLog ? idx : -1)
    nextIdx = array(count).map(@(_, n) (idx + n + 1) % count).findvalue(@(i) lines[i].isInSmallLog) ?? idx
    gui_scene.resetTimeout(LOG_SHOW_SEC, hideLine)
  }
  function start() {
    nextIdx = 0
    shownIdx.set(-1)
    gui_scene.resetTimeout(LOG_HIDE_SEC, showLine)
  }
  let stop = @() [showLine, hideLine].each(@(f) gui_scene.clearTimer(f))
  let pos = [bw + px("2*@sf/@pf_outdated"), bh + ofs(0.83, rh)]
  let size = [rw, px("10%sh")]
  return @() { watch = [shownIdx, logLinesW], pos, size, clipChildren = true, onAttach = start, onDetach = stop,
    children = shownIdx.get() < 0 ? null : { key = shownIdx.get(), size = FLEX_H, animations = tickerAnims,
      children = textArea(logLinesW.get()?[shownIdx.get()].text ?? "", fontNormal, 0xFFFFFFFF) } }
}

const APPLY_KEY = "campaignPreviewApply"
function mkNav() {
  let { textButton } = mkNavButtons(campaignPreviewItemW, onButton)
  let applyItem = campaignPreviewItemW("btn_apply")
  let applyBtn = mkBattleButton({ text = Computed(@() applyItem.get()?.value ?? loc("mainmenu/btnApply")),
    isActive = Watched(true), height = cssConst("navBarBattleButtonHeight"),
    minWidth = cssConst("navBarBattleButtonMinWidth"), onClick = @() onButton("btn_apply") })
  let buttons = [
    { hplace = ALIGN_RIGHT, valign = ALIGN_BOTTOM, flow = FLOW_HORIZONTAL, gap = btnMargin,
      children = [textButton("btn_back", loc("mainmenu/btnExit"), JB.B), { key = APPLY_KEY, children = applyBtn }] }
    { pos = [btnMargin, ofs(0.6, navBarH)], hplace = ALIGN_RIGHT, padding = btnMargin,
      children = textButton("btn_battlelog", loc("mainmenu/btnBattlelog"), "J:Y") }
  ]
  let pos = [bw, px("1@bh + 0.81@rh")]
  let size = [rw, navBarH]
  return @() { watch = isLogShownW, pos, size, onAttach = @() moveCursorToKey(APPLY_KEY),
    children = isLogShownW.get() ? null : buttons }
}

let lossIconH = px("3.0*@scrn_tgt/100.0")
let lossIconW = roundPx(1.8 * lossIconH)
let lossText = @(text) mkText(text, fontNormal, commonTextColor, { padding = textPad })
let lossesRow = @(caption, losses, bottomGap) { margin = [0, 0, bottomGap, 0], flow = FLOW_HORIZONTAL,
  valign = ALIGN_CENTER, children = [lossText(caption)].extend(losses.map(@(l, idx) {
    flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children = [
      { size = [lossIconW, lossIconH], rendObj = ROBJ_IMAGE, color = controlColor,
        image = mkIconPicture(statIcon(l.id), lossIconW, lossIconH) }
      lossText(idx < losses.len() - 1 ? $"{l.count}," : $"{l.count}")
    ] })) }

let sideIconSize = [px("34*@sf/@pf"), px("30*@sf/@pf")]
let logGap = px("0.03sh")
function mkLogLine(line) {
  let { text, sideIcon, allyLosses = null, enemyLosses = null } = line
  return { size = FLEX_H, flow = FLOW_VERTICAL, children = [
    { size = FLEX_H, children = [textArea(text, fontNormal, commonTextColor),
      { pos = [-sideIconSize[0], roundPx(0.025 * px("@scrn_tgt") - sideIconSize[1] / 2.0)], size = sideIconSize,
        rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, color = controlColor,
        image = mkIconPicture(sideIcon, sideIconSize[0], sideIconSize[1]) }] }
    allyLosses == null ? null : lossesRow($"{loc("log/losses_ally")}: ", allyLosses, 0)
    enemyLosses == null ? { size = [0, logGap] } : lossesRow($"{loc("log/losses_enemy")}: ", enemyLosses, logGap)
  ] }
}

function mkLogBox() {
  let [width, framePad, frameTopPad] = [px("@srw"), cssConst("framePadding"), cssConst("frameTopPadding")]
  let [listTop, listPad, listH] = [px("0.01*@scrn_tgt"), px("0.01*@scrn_tgt"), px("66*@scrn_tgt/100.0")]
  let contentH = listTop + listH
  let listW = width - 2 * framePad + px("0.5*@scrn_tgt/100.0")
  let [contentHeight, offset] = [Watched(0), Watched(0)]
  let list = @(innerW, _offset, _viewH) @() { watch = logLinesW, size = [innerW, SIZE_TO_CONTENT],
    flow = FLOW_VERTICAL, behavior = Behaviors.RecalcHandler,
    onRecalcLayout = @(_initial, elem) contentHeight.set(elem.getHeight()),
    children = (clone logLinesW.get()).reverse().map(mkLogLine) }
  
  let sepY = contentH + framePad - cssConst("frameFooterHeight") + cssConst("blockInterval")
  let content = { size = [FLEX, contentH], children = [
    { pos = [width - 2 * framePad - listW, listTop + listPad],
      children = scrollBox({ size = [listW, sepY - listTop - 2 * listPad], contentHeight, scrollOffsY = offset }, list) }
    solid([0, sepY], [FLEX, dpPx], cssColor("frameSeparatorColor"))
  ] }
  let boxTitle = loc("mainmenu/btnBattlelog")
  let headerLeft = { size = FLEX_V, children = mkText(boxTitle, fontMedium,
    cssColor("activeTextColor"), { margin = [0, 0, 0, cssConst("frameHeaderPadding")],
      pos = [0, centerPx(cssConst("frameHeaderHeight"), calc_str_box(boxTitle, { font = fontMedium })[1])] }) }
  let box = wndNavFrame({ headerLeft, width, content, onClose = @() sendAction("closeLog"),
    pos = [centerPx(scrW, width), roundPx(0.45 * scrH - 0.4 * (frameTopPad + contentH + framePad))],
    closeHotkey = $"^Esc | {JB.B}" }).__update({ onDetach = @() offset.set(0) })
  return @() { watch = isLogShownW, size = FLEX, children = isLogShownW.get() ? box : null }
}


let backHotkeys = freeze([["^Esc", @() onButton("btn_back")]])
let backItemW = campaignPreviewItemW("btn_back")
let gamercardTop = @() { watch = backItemW,
  children = mkGamercardTop({ onBack = backItemW.get()?.shown == false ? null : @() onButton("btn_back") }) }

let mkCampaignPreviewScreen = @() { size = FLEX, hotkeys = backHotkeys,
  children = mkDecor().append(mkInfo()).extend(mkBars()).append(title, mkTicker(), mkNav(), gamercardTop,
    mkGamercardBottom(), mkLogBox()) }

return mkCampaignPreviewScreen
