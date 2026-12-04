from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture, mulAlpha
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/layeredIcon.nut" import mkLayeredIcon
from "%appGlobals/weaponry/graphCompareBulletsState.nut" import graphCompareBulletsScreen
import "%rGui/components/button.nut" as button
import "%rGui/components/slider.nut" as slider
from "%rGui/utils/cacheByKey.nut" import cacheByKey
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/scrollBox.nut" as scrollBox
from "%rGui/weapons/shellSelectOptions.nut" import shellSelectOptions, labelRow, stepSlider
import "%rGui/weapons/bulletsGraphPanel.nut" as mkBulletsGraph
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let [fontTiny, fontNormal, fontMedium] = ["tiny", "normal", "medium"].map(@(f) fontsState.get(f))
let [dpPx, blockInterval, frameInterval, framePad, headerH, headerPad, closeH, btnH, slotH, pointSize, lineH,
  scrollBarW, rowH, radioSize, btnTextPad, waitIconW] = ["dp", "blockInterval", "weaponFrameBlockInterval",
  "weaponFramePadding", "frameHeaderHeight", "frameHeaderPadding", "buttonCloseHeight", "buttonHeight",
  "bulletGraphSlotHeight", "bulletGraphPointSize", "bulletGraphLineThickness", "scrollBarSize",
  "baseTrHeight", "checkboxSize", "buttonTextPadding", "waitIconWidth"].map(cssConst)
let frameW = cssConst("maxWindowWidth")
let frameH = cssConst("maxWindowHeightNoSrh")

let minYpos = cssConst("minYposWindow")
let frameTop = (minYpos + 0.3 * (sh(100) - minYpos - cssConst("bh") - cssConst("bottomMenuPanelHeight") - frameH))
  .tointeger()
let leftW = px("427@sf/@pf")
let rightW = frameW - leftW - frameInterval
let bulletsH = slotH + 2 * framePad + scrollBarW
let upperH = frameH - bulletsH - frameInterval
let barH = headerH - frameInterval / 2

let soundWt = require_optional("sound_wt")
let halfUp = @(space, size) roundPx((space - size) / 2.0)
let sendAction = @(action, params = {}) eventbus_send("graphCompareBullets.action", { ...params, action })
let goBack = @() sendAction("back")
let onTooltip = @(tooltipId, rect = null) sendAction("tooltip", tooltipId == null ? {} : { tooltipId, rect })

let [pagesW, pageIdxW, subPagesW, subPageIdxW, optionsW, canAddBulletW, shotSettingsW, playerW, isRequestingW,
  bulletsW] = ["pages", "pageIdx", "subPages", "subPageIdx", "options", "canAddBullet", "shotSettings", "player",
  "isRequesting", "bullets"].map(@(f) Computed(@() graphCompareBulletsScreen.get()[f]))

let block = @(size, children, ovr = {}) { size, rendObj = ROBJ_SOLID, color = cssColors.weaponCardBackgroundColor,
  children }.__update(ovr)


let mkAddButton = @(w) { size = [w + framePad, btnH + 2 * blockInterval], padding = [2 * blockInterval, 0, 0, 0],
  children = button({ id = "btn_add_bullet_for_compare", text = loc("mainmenu/addBulletForCompare"), hotkey = "J:X",
    size = [w, btnH], minWidth = w, margin = 0, isEnabled = canAddBulletW, canClickDisabled = true },
    @() sendAction("add")) }


let centerY = @(font, h) halfUp(h, calc_str_box("A", { font })[1])


function sliderRow(w, id) {
  let rowW = Computed(@() shotSettingsW.get().findvalue(@(r) r?.id == id))
  let header = @() { watch = rowW, children = labelRow(w, rowW.get()?.label, rowW.get()?.valueText) }
  return {
    flow = FLOW_VERTICAL
    children = [
      header
      { size = [w, rowH], valign = ALIGN_CENTER, children = stepSlider(w, rowW, @(v) sendAction("shot", { id, value = v })) }
    ]
  }
}


let selectedModeBtn = @(size, text, isConsole) { size, rendObj = ROBJ_BOX, fillColor = cssColors.buttonColorFocus,
  borderColor = cssColors.buttonBorderColorFocus, borderWidth = dpPx, children = mkText(text, fontNormal, cssColors.buttonFontColorFocus,
    { hplace = isConsole ? null : ALIGN_CENTER, pos = [isConsole ? btnTextPad : 0, centerY(fontNormal, size[1])] }) }
function modeRow(w, row) {
  let btnW = roundPx(w.tofloat() / row.items.len())
  return {
    size = [w, rowH]
    flow = FLOW_HORIZONTAL
    children = row.items.map(@(text, i) i == row.idx ? selectedModeBtn([btnW, btnH], text, showConsoleButtons.get())
      : button({ id = $"{row.id}_{i}", text, size = [btnW, btnH], minWidth = btnW, margin = 0 },
          @() sendAction("shot", { id = row.id, value = i })))
  }
}

function mkShotSettings(w) {
  let sliderOf = cacheByKey(@(id) sliderRow(w, id))
  let separator = { size = [w + framePad, dpPx], margin = [2 * blockInterval, 0], rendObj = ROBJ_SOLID,
    color = cssColors.separatorColor }
  let row = @(r) r.kind == "header" ? labelRow(w, r.label)
    : r.kind == "mode" ? @() { watch = showConsoleButtons, children = modeRow(w, r) }
    : sliderOf(r.id)
  return @() {
    watch = shotSettingsW
    flow = FLOW_VERTICAL
    children = [separator].extend(shotSettingsW.get().map(row))
  }
}

function mkLeftContent(innerW, contentH, filterText) {
  let w = innerW - 2 * framePad
  return {
    size = [innerW, SIZE_TO_CONTENT]
    padding = [0, 0, 0, framePad]
    flow = FLOW_VERTICAL
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_, elem) contentH.set(elem.getHeight())
    children = [
      shellSelectOptions({ optionsW, width = w, filterText, onTooltip, onBack = goBack,
        onSelect = @(id, idx) sendAction("option", { id, idx }), onFilter = @(text) sendAction("filter", { text }) })
      mkAddButton(w)
      mkShotSettings(w)
    ]
  }
}

function mkLeftPanel() {
  let contentH = Watched(0)
  let filterText = Watched("")
  return block([leftW, upperH], [
    { size = [leftW, headerH], rendObj = ROBJ_SOLID, color = cssColors.frameHeaderBackgroundColor, children = mkText(loc("mainmenu/bulletsParameters"),
      fontMedium, cssColors.activeTextColor, { pos = [headerPad, centerY(fontMedium, headerH)] }) }
    
    { pos = [0, headerH + framePad], children = scrollBox({ size = [leftW, upperH - headerH - 2 * framePad],
      contentHeight = contentH }, @(innerW, _, __) mkLeftContent(innerW, contentH, filterText)) }
  ])
}

let tabs = @() {
  watch = pagesW
  size = [rightW - closeH, headerH]
  children = headerTabs({ tabs = pagesW.get().map(@(tabName, idx) { id = $"page_{idx}", tabName }),
    prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right", hintsAtCurrent = true }, pageIdxW,
    @(idx) sendAction("page", { idx }))
}


function pressable(ovr, onClick, isOnW, mkChildren, watch = null) {
  let sf = Watched(0)
  return @() { watch = [sf, isOnW, watch], behavior = isOnW.get() ? Behaviors.Button : null, onElemState = @(s) sf.set(s),
    onDetach = @() sf.set(0), onClick, children = mkChildren(sf.get(), isOnW.get()) }.__update(ovr)
}


let [hoverBtnSize, hoverIconSize] = ["spectatorToolbarBtnSize", "sIco"].map(cssConst)
let [playerGap, trackH] = [8, 5].map(@(v) px($"{v}@sf/@pf"))
let iconColor = cssColors.commonTextColor
let disabledIconColor = mulAlpha(iconColor, 65)

function hoverButton(key, image, action, isOnW, transform = null, altImage = null, isAltW = null) {
  let pics = [image, altImage ?? image].map(@(i) mkIconPicture(i, hoverIconSize))
  function onClick() {
    soundWt?.playSound("click")
    sendAction(action)
  }
  return pressable({ key, size = hoverBtnSize, margin = [0, 0, 0, playerGap] }, onClick, isOnW,
    @(sf, isOn) { size = hoverIconSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
      image = pics[isAltW?.get() ? 1 : 0], transform,
      color = !isOn ? disabledIconColor : (sf & S_HOVER) ? cssColors.activeTextColor : iconColor }, isAltW)
}
let canBackW = Computed(@() (playerW.get()?.value ?? 0) > 0)
let hasPlayTimeW = Computed(@() playerW.get()?.hasPlayTime ?? false)
let canPlayW = Computed(@() hasPlayTimeW.get() && !(playerW.get()?.isPlayEnd ?? true))
let isPlayingW = Computed(@() playerW.get()?.isPlaying ?? false)

let timelineW = Computed(@() playerW.get()?.value ?? 0)
let timelineH = trackH + 2 * cssConst("sliderIncHeight")
let timeTextSize = [px("50@sf/@pf"), SIZE_TO_CONTENT]
let timeText = @(field, halign) @() { watch = playerW, size = timeTextSize, halign,
  children = mkText(playerW.get()?[field] ?? "", fontTiny, cssColors.commonTextColor) }

function mkPlayer() {
  let timeline = { size = [FLEX, timelineH], margin = [0, 0, 0, playerGap], children = slider({ id = "timeline_progress",
    maxVal = 1000, step = 1, isEnabled = hasPlayTimeW, skipDirPadNav = true }, timelineW,
    @(_, value) sendAction("timeline", { value }), [FLEX, timelineH]) }
  let bar = block([rightW, barH], {
    
    size = FLEX, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, padding = [0, framePad, 0, framePad + playerGap],
    children = [
      hoverButton("btn_backward", "#ui/gameuiskin#replay_restart.svg", "playBack", canBackW)
      hoverButton("btn_play", "#ui/gameuiskin#replay_play.svg", "playToggle", canPlayW, null,
        "#ui/gameuiskin#replay_pause.svg", isPlayingW)
      hoverButton("btn_forward", "#ui/gameuiskin#replay_restart.svg", "playForward", canPlayW, { rotate = 180 })
      timeline
      timeText("curText", ALIGN_RIGHT)
      mkText(loc("ui/slash"), fontTiny, cssColors.commonTextColor, { margin = [0, blockInterval] })
      timeText("totalText", ALIGN_LEFT)
    ]
  }, { margin = [0, 0, frameInterval / 2, 0] })
  let hasPlayerW = Computed(@() playerW.get() != null)
  return @() { watch = hasPlayerW, children = hasPlayerW.get() ? bar : null }
}


let radioTextY = centerY(fontNormal, radioSize)
function mkSubPages() {
  let pic = cacheByKey(@(name) mkIconPicture($"#ui/gameuiskin#radiobutton_{name}.svg", radioSize))
  function radio(text, idx) {
    let label = mkText(text, fontNormal, cssColors.commonMenuButtonColor, { pos = [0, radioTextY] })
    let isCurW = Computed(@() idx == subPageIdxW.get())
    function onClick() {
      if (!isCurW.get())
        soundWt?.playSound("choose")
      sendAction("subPage", { idx })
    }
    return pressable({ key = $"sub_page_{idx}", size = [SIZE_TO_CONTENT, radioSize],
      padding = [0, 6 * frameInterval, 0, radioSize] }, onClick, Watched(true), @(sf, _) [
        { size = radioSize, pos = [-radioSize, 0], rendObj = ROBJ_IMAGE, image = pic("".concat(
          isCurW.get() ? "checked_" : "unchecked_", (sf & S_ACTIVE) ? "active" : (sf & S_HOVER) ? "hover" : "")) }
        label
      ], isCurW)
  }
  let radios = {}
  let getRadio = @(text, idx) radios?[$"{idx}_{text}"] ?? radios.$rawset($"{idx}_{text}", radio(text, idx))[$"{idx}_{text}"]
  return @() {
    watch = subPagesW
    children = subPagesW.get().len() == 0 ? null : block([rightW, barH], {
      size = FLEX, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, padding = [0, 3 * framePad],
      children = subPagesW.get().map(getRadio) 
    }, { margin = [0, 0, frameInterval / 2, 0] })
  }
}

let hasBulletsW = Computed(@() bulletsW.get().len() > 0)
let hasBarW = Computed(@() playerW.get() != null || subPagesW.get().len() > 0)
let graphH = @(hasBar) upperH - headerH - (hasBar ? headerH : 0)
function mkGraphPart() {
  let emptyText = { size = FLEX, halign = ALIGN_CENTER, valign = ALIGN_CENTER,
    children = mkText(loc("mainmenu/needAddBulletForCompare"), fontNormal, cssColors.commonTextColor) }
  let graphs = [false, true].map(@(hasBar) mkBulletsGraph([rightW, graphH(hasBar)]))
  let shade = mkSpinner({ height = waitIconW, color = 0xAF000000 }).__update({ size = FLEX })
  return @() {
    watch = hasBarW
    children = block([rightW, graphH(hasBarW.get())], [
      graphs[hasBarW.get() ? 1 : 0]
      @() { watch = hasBulletsW, size = FLEX, children = hasBulletsW.get() ? null : emptyText }
      @() { watch = isRequestingW, size = FLEX, children = isRequestingW.get() ? shade : null }
    ])
  }
}

const legendPoints = [0, 0.5, 1.0]
let legendW = px("50@sf/@pf")
let slotPad = px("9@sf/@pf")
let descW = px("195@sf/@pf")
let deleteW = px("20@sf/@pf")
let iconSize = slotH - 2 * slotPad

function mkBulletsRow() {
  let pointPic = mkIconPicture("#ui/gameuiskin#controls_help_point.svg", pointSize)
  let closePic = mkIconPicture("#ui/gameuiskin#btn_close.svg", deleteW)
  let deleteContent = @(_, __, ___) { size = FLEX, valign = ALIGN_CENTER, halign = ALIGN_CENTER,
    children = { size = deleteW, rendObj = ROBJ_IMAGE, image = closePic } }
  let legend = @(color) {
    size = [legendW, pointSize]
    children = [{ size = [legendW - pointSize, lineH], pos = [pointSize / 2, halfUp(pointSize, lineH)],
      rendObj = ROBJ_SOLID, color }].extend(legendPoints.map(@(k) { size = pointSize,
        pos = [roundPx(k * (legendW - pointSize)), 0], rendObj = ROBJ_IMAGE, image = pointPic, color }))
  }
  function slot(b, idx, isLast) {
    let key = $"bullet_desc_{idx}"
    return {
      flow = FLOW_HORIZONTAL
      margin = [0, isLast ? 0 : framePad, 0, 0]
      children = [
        {
          key
          size = [descW, slotH]
          padding = slotPad
          rendObj = ROBJ_SOLID
          color = cssColors.frameHeaderBackgroundColor
          flow = FLOW_HORIZONTAL
          behavior = Behaviors.Button
          onHover = @(on) onTooltip(on ? b.tooltipId : null, on ? gui_scene.getCompAABBbyKey(key) : null)
          onDetach = @() onTooltip(null)
          children = [
            mkLayeredIcon(b.iconLayers, iconSize)
            { size = FLEX, flow = FLOW_VERTICAL, padding = [0, 0, 0, framePad], children = [
              { size = FLEX, clipChildren = true, children = mkText(b.name, fontTiny, cssColors.activeTextColor) }
              legend(b.color)
            ] }
          ]
        }
        button({ id = $"remove_{idx}", size = [deleteW, slotH], minWidth = deleteW, margin = [0, 0, 0, dpPx],
          content = deleteContent }, @() sendAction("remove", { idx }))
      ]
    }
  }
  
  let rowW = frameW - 2 * framePad
  let offset = Watched(0)
  let stride = descW + dpPx + deleteW + framePad
  let slotsW = Computed(@() max(0, bulletsW.get().len() * stride - framePad))
  let maxOffsetW = Computed(@() max(0, slotsW.get() - rowW))
  let curOffsetW = Computed(@() clamp(offset.get(), 0, maxOffsetW.get()))
  function setOffset(v) {
    offset.set(clamp(v, 0, maxOffsetW.get()))
    gui_scene.requestHoverUpdate()
  }
  let knob = { size = [flex(rowW), FLEX], rendObj = ROBJ_SOLID, color = cssColors.scrollbarSliderColor }
  let bar = @() {
    watch = [maxOffsetW, curOffsetW]
    size = [rowW, scrollBarW], pos = [framePad, bulletsH - scrollBarW]
    rendObj = ROBJ_SOLID, color = cssColors.scrollbarBgColor
    behavior = Behaviors.Slider, orientation = O_HORIZONTAL
    min = 0, max = maxOffsetW.get(), unit = 1, fValue = curOffsetW.get(), knob
    onChange = setOffset
    flow = FLOW_HORIZONTAL
    children = [{ size = [flex(curOffsetW.get()), FLEX] }, knob,
      { size = [flex(maxOffsetW.get() - curOffsetW.get()), FLEX] }]
  }
  let slots = @() {
    watch = bulletsW
    flow = FLOW_HORIZONTAL
    children = bulletsW.get().map(@(b, idx) slot(b, idx, idx == bulletsW.get().len() - 1))
  }
  let shifted = @() { watch = curOffsetW, pos = [-curOffsetW.get(), 0], children = slots }
  return block([frameW, bulletsH], [
    { pos = [framePad, framePad], size = [rowW, slotH], clipChildren = true, behavior = Behaviors.WheelScroll,
      onWheelScroll = @(d) d == 0 ? null : setOffset(curOffsetW.get() + (d > 0 ? -stride : stride)), children = shifted }
    @() { watch = slotsW, children = slotsW.get() > rowW ? bar : null }
  ], { margin = [frameInterval, 0, 0, 0] })
}

let frameX = halfUp(sw(100), frameW)

return function() {
  let frame = {
    size = [frameW, frameH], pos = [frameX, frameTop]
    rendObj = ROBJ_SOLID, color = 0xFF000000
    flow = FLOW_VERTICAL
    children = [
      { size = [frameW, upperH], flow = FLOW_HORIZONTAL, gap = frameInterval, children = [mkLeftPanel(),
        { size = [rightW, upperH], flow = FLOW_VERTICAL, children = [tabs, mkSubPages(), mkPlayer(), mkGraphPart()] }] }
      mkBulletsRow()
    ]
  }
  
  let closeBtn = { pos = [frameX + frameW - closeH - dpPx, frameTop], children = closeButton(goBack, $"^Esc | {JB.B}") }
  return { size = [sw(100), sh(100)], children = [wndBlurPanel, frame, closeBtn] }
}
