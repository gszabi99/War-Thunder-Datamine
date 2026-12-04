from "%globalScripts/guiGeom/guiBox.nut" import GuiBox, cutBoxesAroundTargets
from "%globalScripts/guiGeom/linesGenerator.nut" import LinesPriorities, createLinkLines
from "%globalScripts/guiGeom/hintPlacement.nut" import findPlaceForHintByRect
from "%rGui/screenHelpOverlay/screenHelpOverlayState.nut" import screenHelpItems, screenHelpSafeArea, screenHelpStyle,
  closeScreenHelp
from "%rGui/hud/actionBarState.nut" import actionBarRect
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/fontsState.nut" as fontsState

let hudStyle = freeze({
  darkColor = 0xCC000000
  sizeIncAdd = -2 
  hintMaxWidth = hdpx(500)
  hintFont = Fonts.tiny_text_hud
  hintBgColor = 0xEE0F1419
  hintBorderColor = 0xFF37454D
  hintPadding = [hdpx(8), hdpx(12)]
  hintTextColor = 0xFFFFFFFF
  hintTextOvr = {}
  hintWrapCut = 0 
  hintBorderOut = 0 
  hintFillsWrap = false 
  autoHintGap = hdpx(8) 
  lineWidth = hdpx(2)
  lineColor = 0xFFFFFFFF
  lineInterval = hdpx(4) 
  dotSize = hdpx(8)
  dotColor = 0xFFFFFFFF
  shadowColor = null
  shadowOffset = 0
  targetBorderColor = null
})


let daguiHintPad = px("5*@sf/@pf_outdated")
let daguiHintFont = fontsState.get("tiny")
let daguiHelpStyle = freeze(hudStyle.__merge({
  darkColor = cssColor("modalShadeColor")
  hintMaxWidth = px("1.5@shopWidthMax")
  hintFont = daguiHintFont
  hintBgColor = cssColor("shadeBackgroundColor3")
  hintBorderColor = cssColor("commonTextColor")
  hintPadding = [daguiHintPad, daguiHintPad]
  hintTextColor = cssColor("commonTextColor")
  
  hintTextOvr = { lineSpacing = 2, parSpacing = 2 }
  hintFillsWrap = true
  hintWrapCut = 2 * daguiHintPad + 4 + calc_str_box(" ", { font = daguiHintFont })[0]
  hintBorderOut = 1
  lineWidth = px("1@helpLineWidth")
  lineInterval = px("1@helpLineInterval")
  dotSize = px("5@dp")
  shadowColor = 0x80000000 
  shadowOffset = px("1@helpLineShadowOffset")
  targetBorderColor = 0x70707070
}))

let mkSolidBox = @(box, color, offset = 0) {
  pos = [box.c1[0] + offset, box.c1[1] + offset]
  size = [box.c2[0] - box.c1[0], box.c2[1] - box.c1[1]]
  rendObj = ROBJ_SOLID
  color
}

let mkDotRect = @(p, size, color) {
  pos = [p.x - size / 2, p.y - size / 2]
  size
  rendObj = ROBJ_SOLID
  color
}

function calcHintSize(item, style) {
  let { textMaxWidth = style.hintMaxWidth, text } = item
  let textComp = {
    maxWidth = textMaxWidth - style.hintWrapCut
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    color = style.hintTextColor
    font = style.hintFont
    text
  }.__update(style.hintTextOvr)
  let [ textW, textH ] = calc_comp_size(textComp)
  let [ padY, padX ] = style.hintPadding
  let isWrapped = style.hintFillsWrap && calc_str_box(text, { font = style.hintFont })[0] > textComp.maxWidth
  let w = isWrapped ? textMaxWidth : (textW + 2 * padX).tointeger()
  let h = (textH + 2 * padY).tointeger()
  return { w, h, textComp }
}

let mkHintRender = @(rect, textComp, style) {
  pos = [rect.x - style.hintBorderOut, rect.y - style.hintBorderOut]
  size = [rect.w + 2 * style.hintBorderOut, rect.h + 2 * style.hintBorderOut]
  rendObj = ROBJ_BOX
  fillColor = style.hintBgColor
  borderColor = style.hintBorderColor
  borderWidth = dp(1)
  padding = style.hintPadding
  children = textComp
}

function resolveHintLayouts(items, safeAreaRect, actionBarRectV, style) {
  let hintLayouts = []  
  let occupiedRects = []
  let pendingAuto = []

  if (actionBarRectV)
    occupiedRects.append(actionBarRectV)

  foreach (it in items) {
    let { targetRect } = it
    let hintSize = calcHintSize(it, style)
    if (it?.hintPos != null) {
      let { halign = ALIGN_LEFT, valign = ALIGN_TOP } = it
      let dx = halign == ALIGN_CENTER ? -hintSize.w / 2
        : halign == ALIGN_RIGHT ? -hintSize.w
        : 0
      let dy = valign == ALIGN_CENTER ? -hintSize.h / 2
        : valign == ALIGN_BOTTOM ? -hintSize.h
        : 0
      let hintRect = {
        x = (it.hintPos[0] + dx).tointeger()
        y = (it.hintPos[1] + dy).tointeger()
        w = hintSize.w
        h = hintSize.h
      }
      hintLayouts.append({ targetRect, hintRect, textComp = hintSize.textComp })
      occupiedRects.append(targetRect)
      occupiedRects.append(hintRect)
    } else {
      pendingAuto.append({ targetRect, hintSize })
    }
  }

  foreach (entry in pendingAuto) {
    let hintRect = findPlaceForHintByRect(entry.targetRect, occupiedRects,
      { w = entry.hintSize.w, h = entry.hintSize.h }, style.autoHintGap, safeAreaRect)
    if (hintRect == null)
      continue
    hintLayouts.append({ targetRect = entry.targetRect, hintRect, textComp = entry.hintSize.textComp })
  }

  return hintLayouts
}

function buildLineGeometry(hintLayouts, style) {
  let pairs = []
  let targetBoxes = []
  let hintBoxes = []
  let hintViews = []
  foreach (layout in hintLayouts) {
    let { targetRect, hintRect, textComp } = layout
    let targetBox = GuiBox(targetRect.x, targetRect.y, targetRect.x + targetRect.w,
      targetRect.y + targetRect.h, LinesPriorities.TARGET)
    let hintBox = GuiBox(hintRect.x, hintRect.y, hintRect.x + hintRect.w,
      hintRect.y + hintRect.h, LinesPriorities.TEXT)
    pairs.append([targetBox, hintBox])
    targetBoxes.append(targetBox)
    hintBoxes.append(hintBox)
    hintViews.append(mkHintRender(hintRect, textComp, style))
  }
  return { pairs, targetBoxes, hintBoxes, hintViews }
}

function mkHelpContent(helpItems, safeAreaRect, actionBarRectV, style) {
  if (helpItems == null)
    return null

  let hintLayouts = resolveHintLayouts(helpItems, safeAreaRect, actionBarRectV, style)
  let { pairs, targetBoxes, hintBoxes, hintViews } = buildLineGeometry(hintLayouts, style)

  let extraObstacles = []
  foreach (item in helpItems) {
    if (!item?.extraObstacles)
      continue
    foreach (r in item.extraObstacles)
      extraObstacles.append(GuiBox(r.x, r.y, r.x + r.w, r.y + r.h, LinesPriorities.OBSTACLE))
  }

  if (actionBarRectV != null)
    extraObstacles.append(GuiBox(actionBarRectV.x, actionBarRectV.y,
      actionBarRectV.x + actionBarRectV.w, actionBarRectV.y + actionBarRectV.h,
      LinesPriorities.OBSTACLE)
    )

  let { sizeIncAdd, lineWidth, lineColor, dotSize, dotColor, shadowColor, shadowOffset, targetBorderColor } = style
  let root = GuiBox(0, 0, sw(100), sh(100))
  let darkInputs = targetBoxes.map(@(b) b.cloneBox())
  let dark = cutBoxesAroundTargets(root, darkInputs, sizeIncAdd)

  let obstacles = [].extend(targetBoxes, hintBoxes, extraObstacles)
  let lines = createLinkLines(pairs, obstacles, style.lineInterval, lineWidth)

  let res = dark.map(@(b) mkSolidBox(b, style.darkColor))
  if (targetBorderColor != null)
    res.extend(darkInputs.map(@(b) mkSolidBox(b, targetBorderColor).__update({ rendObj = ROBJ_FRAME, borderWidth = dp(1) })))
  
  if (shadowColor != null)
    res.extend(lines.lines.map(@(b) mkSolidBox(b, shadowColor, shadowOffset)))
  return res.extend(
    lines.lines.map(@(b) mkSolidBox(b, lineColor)),
    lines.dots0.map(@(p) mkDotRect(p, dotSize, dotColor)),
    hintViews
  )
}

let screenHelpOverlay = @() {
  watch = [screenHelpItems, screenHelpSafeArea, screenHelpStyle, actionBarRect]
  size = FLEX
  zOrder = Layers.Tooltip
  behavior = screenHelpItems.get() != null ? Behaviors.Button : null
  onClick = closeScreenHelp
  children = mkHelpContent(screenHelpItems.get(), screenHelpSafeArea.get(), actionBarRect.get(),
    screenHelpStyle.get() ?? hudStyle)
}

return freeze({ screenHelpOverlay, daguiHelpStyle })
