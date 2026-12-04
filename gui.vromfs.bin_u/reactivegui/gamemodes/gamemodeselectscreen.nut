from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mulAlpha, pictureName
from "%rGui/components/commonBg.nut" import commonBg, mkPattern
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/checkBoxImg.nut" import checkBoxImg, mkCheckBoxImgPic
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/gameModes/gameModeSelectState.nut" import gameModeSelectScreen, gameModeSelectItemW
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/focusBorder.nut" as focusBorder
import "%rGui/components/hFlowLayout.nut" as hFlowLayout
import "%rGui/components/translucentIconButton.nut" as translucentIconButton
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let blockMargin = cssConst("gameModeSelectWindowBlockMargin")
let blockWidths = freeze({ thirdWidth = cssConst("gameModeSelectWindowBlockWidth"),
  halfWidth = cssConst("gameModeSelectWindowBlockWidthHalf"), fullWidth = cssConst("gameModeSelectWindowBlockWidthWide") })
let blockH = px("0.094@scrn_tgt")
let wndW = px("1@gameModeSelectWindowWidth $min 1@rw")
let titleH = px("0.04@scrn_tgt")
let navH = cssConst("frameFooterHeight")
let blockInterval = cssConst("blockInterval")
let cIco = cssConst("cIco")
let imagePos = freeze([2 * dpPx, 3 * dpPx])
let trophyRowH = cssConst("mIco")
let trophyIconSize = cssConst("dIco")
let cornerSize = px("0.033@scrn_tgt")
let linkIconSize = freeze([px("0.022@scrn_tgt"), px("0.028@scrn_tgt")])
let titlePadding = freeze([px("0.003@scrn_tgt"), px("0.0125@scrn_tgt")])
let textLinePadding = freeze([1, px("11@sf/@pf"), 1, 0])
let staticRowPos = freeze(array(2, px("0.0014@scrn_tgt")))
let settingsRowPos = freeze([-blockInterval, blockInterval])
let settingsButtonMargin = freeze([0, 0, 0, blockInterval / 2])
let checkBoxOvr = freeze({ pos = [-blockInterval, -blockInterval], hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM })
const tileImageColor = cssColor("gray60")
const separatorColor = cssColor("gameModesSeparatorColor")
const commonTextColor = cssColor("commonTextColor")
const warningTextColor = cssColor("warningTextColor")
const INACTIVE_BG = 0xFF505050
const CORNER_COLOR = 0x99FFFFFF

let sendAction = @(action, params = {}) eventbus_send("gameModeSelect.action", { ...params, action })
let modesW = Computed(@() gameModeSelectScreen.get().modes)
let selectedIdxW = Computed(@() gameModeSelectScreen.get().selectedIdx)
let focusSeqW = keepref(Computed(@() gameModeSelectScreen.get().focusSeq))
let blockKey = @(idx) $"gameModeBlock{idx}"

focusSeqW.subscribe(function(_) {
  let idx = selectedIdxW.get()
  if (idx >= 0)
    moveCursorToKey(blockKey(idx))
})

let mkEmptyText = @(text, w) { size = [w, SIZE_TO_CONTENT], rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea,
  halign = ALIGN_CENTER, font = fontNormal, color = commonTextColor, text }

let flowItem = @(mode, lineW) mode.kind == "separator"
    ? { w = (0.9 * lineW + 0.5).tointeger(), h = dpPx, mx = 0, my = px("0.01@scrn_tgt"), isCentered = true }
  : mode.kind == "empty" ? { w = lineW, h = calc_comp_size(mkEmptyText(mode.text, lineW))[1], mx = 0, my = 0 }
  : { w = blockWidths[mode.widthType], h = blockH, mx = blockMargin, my = blockMargin }
let layoutModes = @(modes, lineW) hFlowLayout(modes.map(@(m) flowItem(m, lineW)), lineW)

let mkImage = @(image, size, ovr = {}) {
  size
  rendObj = ROBJ_IMAGE
  image = Picture(image.endswith(".svg") ? $"{pictureName(image)}:{size[0]}:{size[1]}:K" : pictureName(image))
}.__update(ovr)

let mkFlags = @(countries) countries.len() == 0 ? null : { margin = blockInterval, flow = FLOW_HORIZONTAL,
  children = countries.map(@(c) mkImage(c.img, [cIco, px("0.66@cIco")],
    { margin = [0, 0, 0, px("0.01@sf")], keepAspect = KEEP_ASPECT_FIT, picSaturate = c.needShowLocked ? 0 : 1 })) }

let linkCorner = @() { size = cornerSize, hplace = ALIGN_RIGHT, rendObj = ROBJ_IMAGE,
  image = Picture("ui/gameuiskin#block_angle_bg"), color = CORNER_COLOR,
  children = mkImage("#ui/gameuiskin#icon_shortcut.svg", linkIconSize, { hplace = ALIGN_RIGHT, color = CORNER_COLOR,
    pos = [0, ((cornerSize - linkIconSize[1]) / 2.0 + 0.5).tointeger()], margin = [0, (cornerSize - linkIconSize[1]) / 2] }) }

function mkTrophy(trophy, idx, isInactive, hoverW) {
  if (trophy == null)
    return null
  let { icon, tooltipId, isReceived } = trophy
  let key = $"{blockKey(idx)}_trophy_{tooltipId}"
  let color = cssColor(isInactive ? "disabledActiveTextColor" : isReceived ? "silver" : "activeTextColor")
  return {
    size = [SIZE_TO_CONTENT, trophyRowH]
    padding = [0, 0, 0, px("0.0125@scrn_tgt")]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      mkText(loc("reward/everyDay"), fontNormal, color, const { padding = [1, 0] })
      {
        key
        behavior = Behaviors.Button
        eventPassThrough = true
        
        stopHover = true
        onHover = @(on, evt) on ? requestTooltipCard(key, tooltipId, evt.targetRect) : hideTooltipCard(key)
        
        onElemState = @(s) hoverW.set((s & S_HOVER) != 0)
        
        onDetach = @() hideTooltipCard(key)
        children = [
          mkImage(icon, [trophyIconSize, trophyIconSize])
          !isReceived ? null : mkImage("#ui/gameuiskin#check.svg", [trophyRowH, trophyRowH],
            { pos = [(0.5 * trophyIconSize - 0.2 * trophyRowH).tointeger(), (trophyIconSize - trophyRowH) / 2] })
        ]
      }
    ]
  }
}


let mkTextLine = @(text, color) { padding = textLinePadding, children = { rendObj = ROBJ_TEXTAREA,
  behavior = Behaviors.TextArea, preformatted = FMT_NO_WRAP | FMT_KEEP_SPACES, font = fontNormal, color, text } }

function mkTitle(mode, item, isLit, newIcon) {
  let { text, isCurrentGameMode = false, inactiveColor, crossPlayRestricted } = mode
  let color = cssColor(inactiveColor ? "disabledActiveTextColor" : isLit ? "highlightedTextColor"
    : isCurrentGameMode ? "activeTextColor" : "commonTextColor")
  let description = item?.description ?? ""
  return { size = FLEX_H, vplace = ALIGN_BOTTOM, padding = titlePadding, flow = FLOW_HORIZONTAL, children = [
    { flow = FLOW_VERTICAL, children = [mkTextLine(text, crossPlayRestricted ? warningTextColor : color),
      description == "" ? null : mkTextLine(description, color)] }
    item?.isNew ? newIcon : null
  ] }
}

let mkGlow = @(color) { size = FLEX,
  children = commonBg({ image = "#ui/gameuiskin#item_glow", repeat = "expand", position = "4, 4, 4, 9", bgcolor = color }) }

function mkModeBlock(mode, idx, box) {
  let [x, y, w, h] = box
  let key = blockKey(idx)
  let sf = Watched(0)
  let { id, isCurrentGameMode = false, inactiveColor, image, videoPreview = null, checkBox, linkIcon,
    countries = [], trophy = null, tooltip, settingsButtons = [] } = mode
  let itemW = gameModeSelectItemW(id)
  let onElemState = withHint(sf, key, @() tooltip)
  let onDetach = tooltipDetach(sf, key)
  let imageSize = [w - 4 * dpPx, h - 7 * dpPx]
  let childHoverW = Watched(false)
  let trophyRow = mkTrophy(trophy, idx, inactiveColor, childHoverW)
  let flags = mkFlags(countries)
  let staticRow = trophyRow == null && flags == null ? null
    : { pos = staticRowPos, flow = FLOW_HORIZONTAL, children = [trophyRow, flags] }
  let pattern = !inactiveColor ? null : mkPattern("#ui/gameuiskin#pattern_dark_diag_lines", [w, h])
  let bg = commonBg({ image = "#ui/gameuiskin#item", repeat = "expand", position = "3, 4, 3, 5",
    bgcolor = !inactiveColor ? 0xFFFFFFFF : isCurrentGameMode ? cssColor("inactiveButtonBgColor") : INACTIVE_BG })
  let xmbNode = XmbNode({ onFocus = @() sendAction("focus", { idx }) })
  let tilePic = Picture(pictureName(image))
  let settingsRow = settingsButtons.len() == 0 ? null : { pos = settingsRowPos, hplace = ALIGN_RIGHT,
    flow = FLOW_HORIZONTAL, children = settingsButtons.map(@(b) translucentIconButton({ key = $"{id}_{b.settingsButtonClick}",
      image = b.settingsButtonImg, tooltip = b.settingsButtonTooltip, margin = settingsButtonMargin,
      onHover = @(on) childHoverW.set(on), onClick = @() sendAction(b.settingsButtonClick, { id }) })) }
  let corner = linkIcon ? linkCorner() : null
  let focusFrame = focusBorder()
  let glowHover = mkGlow(0xFFDAAD9C)
  let glowCurrent = isCurrentGameMode ? mkGlow(0xFFE99777) : null
  let newIcon = mkImage("#ui/gameuiskin#new_icon.svg", array(2, px("1@newWidgetIconHeight")), const { vplace = ALIGN_BOTTOM })
  let checkPic = checkBox ? mkCheckBoxImgPic() : null
  let movie = videoPreview == null ? null
    : { pos = imagePos, size = imageSize, rendObj = ROBJ_MOVIE, behavior = Behaviors.Movie, movie = videoPreview, loop = true }
  return function() {
    let isHovered = (sf.get() & S_HOVER) != 0 || childHoverW.get()
    let isLit = isHovered || (showConsoleButtons.get() && selectedIdxW.get() == idx)
    let factor = inactiveColor ? 50 : isLit || isCurrentGameMode ? 255 : 100
    return {
      watch = [sf, childHoverW, itemW, selectedIdxW, showConsoleButtons]
      key
      pos = [x, y]
      size = [w, h]
      behavior = Behaviors.Button
      xmbNode
      onElemState
      onDetach
      onHover = @(on) on ? sendAction("hover", { id }) : null
      onClick = @() sendAction("select", { id })
      children = [
        ...bg
        { pos = imagePos, size = imageSize, rendObj = ROBJ_IMAGE, image = tilePic, keepAspect = KEEP_ASPECT_FILL,
          imageValign = ALIGN_TOP, color = mulAlpha(tileImageColor, factor) }
        isHovered ? movie : null
        isLit ? glowHover : glowCurrent
        pattern
        mkTitle(mode, itemW.get(), isLit, newIcon)
        staticRow
        isLit || isCurrentGameMode ? settingsRow : null
        checkBox && (isLit || isCurrentGameMode) ? checkBoxImg(isCurrentGameMode, isHovered, checkPic, checkBoxOvr) : null
        corner
        isLit && showConsoleButtons.get() ? focusFrame : null
      ]
    }
  }
}

let mkListItem = @(mode, idx, box) mode.kind == "dummy" ? null
  : mode.kind == "separator" ? { pos = [box[0], box[1]], size = [box[2], box[3]], rendObj = ROBJ_SOLID, color = separatorColor }
  : mode.kind == "empty" ? mkEmptyText(mode.text, box[2]).__update({ pos = [box[0], box[1]] })
  : mkModeBlock(mode, idx, box)

function mkList() {
  let contentHeight = Computed(@() layoutModes(modesW.get(), wndW - cssConst("scrollBarSize")).height)
  let scrollOffsY = Watched(0)
  let viewH = Computed(@() min(cssConst("rh") - navH - titleH, contentHeight.get()))
  return @() {
    watch = viewH
    children = scrollBox({ size = [wndW, viewH.get()], contentHeight, scrollOffsY }, function(innerW, offset, boxH) {
      let innerLayoutW = Computed(@() { modes = modesW.get() }.__update(layoutModes(modesW.get(), innerW)))
      let listXmb = XmbContainer({ wrap = false, isViewport = true, screenSpaceNav = true })
      
      function keepSelectedInView(idx) {
        let box = innerLayoutW.get().boxes?[idx]
        if (box == null)
          return
        let top = max(0, box[1] - blockMargin)
        let bottom = box[1] + box[3] + blockMargin
        let off = offset.get()
        let next = top < off ? top : bottom > off + boxH ? bottom - boxH : off
        if (next != off)
          offset.set(next)
      }
      function onAttach() {
        keepSelectedInView(selectedIdxW.get())
        selectedIdxW.subscribe(keepSelectedInView)
      }
      let onDetach = @() selectedIdxW.unsubscribe(keepSelectedInView)
      return function() {
        let { modes, boxes, height } = innerLayoutW.get()
        
        return { watch = innerLayoutW, size = [innerW, height], xmbNode = listXmb, onAttach, onDetach,
          children = modes.map(@(mode, idx) mkListItem(mode, idx, boxes[idx])) } 
      }
    })
  }
}


let navTextPadding = const [1, 0, 0, 0]
let warningWink = const [{ prop = AnimProp.opacity, from = 1.0, to = 40 / 255.0, duration = 0.5, easing = CosineFull,
  loop = true, play = true }]
let warningIconMargin = freeze([0, px("3@sf/@pf"), 0, 0])
let clusterTextMaxW = cssConst("bigButtonWidth") - 2 * cssConst("buttonTextPadding")
let navBarPadding = freeze([((navH + cssConst("navBarTopPadding") - cssConst("buttonHeight")) / 2.0 + 0.5).tointeger(), 0, 0, 0])
const CLUSTER_BTN = "cluster_select_button"

function mkNavBar() {
  let { textButton, linkButton } = mkNavButtons(gameModeSelectItemW,
    @(id) sendAction(id, { rect = gui_scene.getCompAABBbyKey(id) }),
    [CLUSTER_BTN, "event_description_console_button", "map_preferences_console_button", "wiki_link"])
  let clusterW = gameModeSelectItemW(CLUSTER_BTN)
  let warningPic = Picture($"ui/gameuiskin#urgent_warning.svg:{cIco}:{cIco}:K")
  function clusterContent(_, _, textColor) {
    let warningIcon = { size = cIco, margin = warningIconMargin, rendObj = ROBJ_IMAGE, image = warningPic,
      color = textColor, animations = warningWink }
    return @() { watch = clusterW, size = FLEX_V, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
      children = [
        clusterW.get()?.hasWarning ? warningIcon : null
        
        { padding = navTextPadding, children = { rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea,
          preformatted = FMT_NO_WRAP | FMT_KEEP_SPACES, font = fontNormal, color = textColor,
          text = clusterW.get()?.value ?? "", textOverflow = TOVERFLOW_ELLIPSIS,
          maxWidth = clusterTextMaxW - (clusterW.get()?.hasWarning ? cIco + warningIconMargin[1] : 0) } }
      ] }
  }
  let btnMargin = cssConst("buttonMargin")
  return { size = [wndW - cssConst("scrollBarSize") - 2 * blockMargin, navH], margin = [0, blockMargin], padding = navBarPadding,
    children = [
      { flow = FLOW_HORIZONTAL, gap = btnMargin, children = [
        textButton(CLUSTER_BTN, "", "J:X", { minWidth = cssConst("bigButtonWidth"), content = clusterContent })
        textButton("event_description_console_button", loc("mainmenu/titleEventDescription"), "J:LS")
        textButton("map_preferences_console_button", "", "J:Y")
      ] }
      { hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, gap = btnMargin, children = [
        linkButton("wiki_link", loc("profile/wiki_matchmaking"), { hotkey = "J:RS" })
        textButton("back_button", loc("mainmenu/btnBack"), null, { hintKey = JB.B })
      ] }
    ] }
}

let backHotkeys = freeze([[$"^Esc | {JB.B}", @() sendAction("back_button")]])


let gameModeSelectWnd = @() { size = [sw(100), sh(100)], hotkeys = backHotkeys,
  children = [wndBlurPanel, { size = [wndW, cssConst("rh")], hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
    children = { size = [wndW, SIZE_TO_CONTENT], vplace = ALIGN_CENTER, flow = FLOW_VERTICAL, children = [
      { size = [SIZE_TO_CONTENT, titleH], children = mkText(loc("mainmenu/gameModeChoice"), fontNormal,
        cssColor("activeTextColor"), const { padding = [1, 0] }) }
      mkList()
      mkNavBar()
    ] } }] }

return gameModeSelectWnd
