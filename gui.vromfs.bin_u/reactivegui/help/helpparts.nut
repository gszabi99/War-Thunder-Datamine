from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, constText
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
from "math" import max, min
from "fonts" import getFontName
import "regexp2"
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/hints/hints.nut" as getHintContent
from "%globalScripts/guiGeom/linesGenerator.nut" import createLinkLines, LinesPriorities
from "%globalScripts/guiGeom/guiBox.nut" import GuiBox

let fontTiny = fontsState.get("tiny")
let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let fontBigBold = fontsState.get("bigBold")
let hintPadding = px("5*@sf/@pf_outdated")
let framePadding = [px("2*@sf/@pf_outdated"), hintPadding]
let keyGap = px("0.01@sf")
let lineWidth = px("@helpLineWidth")
let dotSize = px("5@dp")
let shadowOffset = px("1@helpLineShadowOffset")
let borderWidth = px("1@dp")

function constColor(name) {
  let c = cssColors?[name] ?? constText(name)
  return type(c) == "string" ? cssColorToInt(c) : c
}
let lineShadowColor = constColor("helpLineShadowColor")


const WHITE = 0xFFFFFFFF
let LABEL = freeze({ font = fontSmall, color = WHITE })
let HINT = freeze({ font = fontTiny, color = cssColors.commonTextColor, padding = hintPadding,
  fillColor = cssColors.shadeBackgroundColor3, borderColor = cssColors.commonTextColor })
let BODY = freeze({ font = fontNormal, color = cssColors.commonTextColor })
let CAPTION = freeze({ font = fontMedium, color = cssColors.titleTextColor })

let tagsRe = regexp2(@"<[^>]*>")


function wrapText(text, fontParams, wrapW) {
  if (wrapW == null)
    return { text, width = null }
  let measure = @(s) calc_str_box(tagsRe.replace("", s), fontParams)[0]
  let spaceW = measure(" ")
  let lines = []
  local width = 0
  local isWrapped = false
  foreach (par in text.replace("\r", "").split("\n")) {
    let words = par.split(" ")
    local line = null
    foreach (idx, word in words) {
      let cand = line == null ? word : $"{line} {word}"
      if (line != null && measure(cand) + (idx < words.len() - 1 ? spaceW : 0) > wrapW) {
        lines.append(line)
        width = max(width, measure(line) + spaceW)
        isWrapped = true
        line = word
      }
      else
        line = cand
    }
    lines.append(line ?? "")
    width = max(width, measure(line ?? ""))
  }
  return { text = "\n".join(lines), width = isWrapped ? width : null }
}

let sumX = @(box) type(box) == "array" ? (box.len() == 4 ? box[1] + box[3] : 2 * (box?[1] ?? box[0])) : 2 * (box ?? 0)


let mkCanvas = @(size, cw, ch) [@(v) (v * size[0].tofloat() / cw + 0.5).tointeger(),
  @(v) (v * size[1].tofloat() / ch + 0.5).tointeger()]


function mkPageCanvas(size) {
  let area = [size[0], min(size[1], (size[0] * 900.0 / 1760 + 0.5).tointeger())]
  return [area].extend(mkCanvas(area, 1760, 900))
}

function mkKey(value, watches) {
  let hint = getHintContent(loc(value), { place = "helpFrame", font = fontNormal })()
  let { watch = null } = hint
  if (watch != null && !watches.contains(watch))
    watches.append(watch)
  
  return hint.__merge({ watch = null })
}


function mkLinkLines(links, obstacles, pageKey) {
  let boxes = []
  let pairs = []
  let boxOf = function(id, priority) {
    let aabb = gui_scene.getCompAABBbyKey($"help_{id}")
    if (aabb == null)
      return null
    let box = GuiBox(aabb.l, aabb.t, aabb.r, aabb.b, priority)
    boxes.append(box)
    return box
  }
  foreach (link in links) {
    let start = boxOf(link.start, LinesPriorities.TEXT)
    let end = start == null ? null : boxOf(link.end, LinesPriorities.TARGET)
    if (end != null)
      pairs.append([end, start])
  }
  foreach (id in obstacles ?? [])
    boxOf(id, LinesPriorities.OBSTACLE)
  let origin = gui_scene.getCompAABBbyKey(pageKey)
  let ox = origin?.l ?? 0
  let oy = origin?.t ?? 0
  let res = createLinkLines(pairs, boxes, px("@helpLineInterval"), lineWidth)
  let rect = @(box, offs, color) { pos = [box.c1[0] + offs - ox, box.c1[1] + offs - oy],
    size = [box.c2[0] - box.c1[0], box.c2[1] - box.c1[1]], rendObj = ROBJ_SOLID, color }
  let dot = @(p, offs, color) { pos = [(p.x - dotSize / 2 + offs - ox).tointeger(), (p.y - dotSize / 2 + offs - oy).tointeger()],
    size = dotSize, rendObj = ROBJ_SOLID, color }
  let shadow = lineShadowColor
  return [].extend(res.lines.map(@(b) rect(b, shadowOffset, shadow)), res.dots0.map(@(p) dot(p, shadowOffset, shadow)),
    res.lines.map(@(b) rect(b, 0, WHITE)), res.dots0.map(@(p) dot(p, 0, WHITE)))
}

function mkHelpParts(fill) {
  let watches = []
  let ovOf = @(id) id == null ? null : fill?[id]
  let keyOf = @(id) id == null ? null : $"help_{id}"

  function text(style, value, opts = {}) {
    let { id = null, width = null, minWidth = null, maxWidth = null, wrapWidth = null, padding = null, padY = null,
      margin = null, halign = null, font = null, color = null, fontHeightOf = null, children = null } = opts
    let ov = ovOf(id)
    if (ov?.hidden)
      return null
    let shown = ov?.text ?? value
    let pad = padding ?? (padY != null ? [padY, style?.padding ?? 0] : style?.padding ?? 0)
    
    let fontParams = { font = font ?? style.font,
      fontSize = fontHeightOf == null ? null : getFontDefHt(getFontName(fontHeightOf)) }
    let wrapW = width != null ? width - sumX(pad) : maxWidth != null ? maxWidth - sumX(pad) : wrapWidth
    let wrapped = wrapText(shown.startswith("#") ? loc(shown.slice(1)) : shown, fontParams, wrapW)
    let box = style?.fillColor == null ? {} : { rendObj = ROBJ_BOX, fillColor = style.fillColor,
      borderColor = style.borderColor, borderWidth }
    let tooltip = ov?.tooltip
    return box.__update({
      key = keyOf(id)
      behavior = tooltip == null ? null : Behaviors.Button
      onHover = tooltip == null ? null : withHoverTooltip(keyOf(id), @() { content = tooltip })
      onDetach = tooltip == null ? null : @() hideTooltip(keyOf(id))
      size = [width ?? SIZE_TO_CONTENT, SIZE_TO_CONTENT]
      minWidth
      maxWidth
      padding = pad
      margin
      
      children = [children, wrapped.text == "" ? null : {
        size = [width != null ? FLEX : (wrapped.width ?? SIZE_TO_CONTENT), SIZE_TO_CONTENT]
        padding = const [1, 0]
        children = fontParams.__merge({
          size = [width != null ? FLEX : (wrapped.width ?? SIZE_TO_CONTENT), SIZE_TO_CONTENT]
          rendObj = ROBJ_TEXTAREA
          behavior = Behaviors.TextArea
          text = wrapped.text
          color = color ?? style.color
          colorTable = cssColorTable
          halign
          lineSpacing = 2
          parSpacing = 2
        })
      }]
    })
  }

  
  
  function keyFrame(keys, value, opts = {}) {
    let { id = null, width = null, padY = null, margin = null, isVertical = null, keepFlow = false,
      keysFlow = FLOW_HORIZONTAL, fillColor = cssColors.shadeBackgroundColor3, textGap = 0, textMargin = null,
      borderColor = cssColors.commonTextColor, isKeyGroup = false, textAlign = null, textId = null } = opts
    let ov = ovOf(id)
    if (ov?.hidden)
      return null
    let padding = opts?.padding ?? (padY == null ? framePadding : [padY, framePadding[1]])
    let keyComps = (keys == null ? [] : type(keys) == "array" ? keys : [keys])
      .map(@(k) type(k) == "string" ? mkKey(k, watches) : k)
    
    let firstW = keyComps.len() == 0 || isKeyGroup ? 0 : calc_comp_size(keyComps[0])[0]
    let frameW = width == null ? null : max(width, firstW + px("0.02@sf"))
    let vertical = isVertical ?? (frameW != null && frameW * 0.4 < firstW && !keepFlow)
    let keyMargin = vertical ? 0 : [0, keyGap, 0, 0]
    let keysComp = isKeyGroup ? { flow = keysFlow, halign = ALIGN_CENTER, margin = keyMargin, children = keyComps }
      : { flow = vertical ? FLOW_VERTICAL : FLOW_HORIZONTAL, halign = ALIGN_CENTER,
          children = keyComps.map(@(k) { margin = keyMargin, children = k }) }
    let keyW = keyComps.len() == 0 ? 0 : calc_comp_size(keysComp)[0]
    let innerW = frameW == null ? null : frameW - sumX(padding)
    let textOpts = { id = textId, font = fontTiny, margin = textMargin, halign = vertical ? ALIGN_CENTER : textAlign,
      width = vertical || keyW == 0 ? innerW : innerW == null ? null : innerW - keyW }
    let textComp = value == null ? null
      : type(value) != "array" ? text(BODY, value, textOpts)
      : { flow = FLOW_VERTICAL, gap = textGap,
          children = value.map(@(v) type(v) == "table" ? text(BODY, v.text, textOpts.__merge({ color = v.color }))
            : text(BODY, v, textOpts)) }
    return {
      key = keyOf(id)
      size = [frameW ?? SIZE_TO_CONTENT, SIZE_TO_CONTENT]
      padding
      margin
      rendObj = ROBJ_BOX
      fillColor
      borderColor
      borderWidth
      flow = vertical ? FLOW_VERTICAL : FLOW_HORIZONTAL
      valign = vertical ? null : ALIGN_CENTER
      halign = vertical ? ALIGN_CENTER : null
      children = [keyComps.len() == 0 ? null : keysComp, textComp]
    }
  }

  
  function image(path, opts = {}) {
    let { id = null, size = null, keepAspect = KEEP_ASPECT_NONE, color = WHITE, rotate = null, children = null,
      ninePatch = 0 } = opts
    let ov = ovOf(id)
    if (ov?.hidden)
      return null
    let src = ov?.image ?? path
    return {
      key = keyOf(id)
      size
      rendObj = src == "" ? null : ninePatch > 0 ? ROBJ_9RECT : ROBJ_IMAGE
      image = src == "" ? null : Picture(pictureName(src))
      texOffs = ninePatch
      screenOffs = ninePatch
      keepAspect
      color
      transform = rotate == null ? null : { rotate }
      children
    }
  }

  
  let frame = @(opts, children) {
    key = keyOf(opts?.id)
    size = opts?.size
    padding = opts?.padding ?? framePadding
    margin = opts?.margin
    rendObj = ROBJ_BOX
    fillColor = cssColors.shadeBackgroundColor3
    borderColor = cssColors.commonTextColor
    borderWidth
    flow = opts?.flow
    halign = opts?.halign
    gap = opts?.gap
    children
  }

  
  function shortcutRows(id, width, opts = {}) {
    let { padding = px("@framePadding"), fillColor = constColor("frameBackgroundColor") } = opts
    let ov = ovOf(id)
    if (ov?.hidden)
      return null
    let rowW = width - 2 * padding
    return {
      key = keyOf(id)
      size = [width, SIZE_TO_CONTENT]
      padding
      flow = FLOW_VERTICAL
      rendObj = ROBJ_BOX
      fillColor
      borderColor = constColor("frameBorderColor")
      borderWidth
      children = (ov?.rows ?? []).map(@(r) keyFrame("".concat("{{", r.shortcutId, "}}"), r.text,
        { width = rowW, fillColor = 0, margin = [0, 0, 1, 0], textAlign = ALIGN_CENTER }))
    }
  }

  
  function actionBar(id, height) {
    let ov = ovOf(id)
    if (ov?.hidden)
      return null
    let mkItem = function(item) {
      let { selected, active } = item
      return {
        key = keyOf(item.id)
        size = height
        margin = [0, borderWidth]
        padding = borderWidth
        rendObj = ROBJ_SOLID
        color = 0x77333333
        children = [
          {
            size = FLEX
            rendObj = ROBJ_BOX
            fillColor = active ? 0xBB000000 : 0x55222222
            borderColor = !selected ? 0 : active ? WHITE : 0xFFEEB717
            borderWidth = selected ? borderWidth : 0
            children = { size = FLEX, rendObj = ROBJ_IMAGE, image = Picture(pictureName(item.icon)),
              keepAspect = KEEP_ASPECT_FIT }
          }
          { key = keyOf($"{item.id}_target_point"), size = px("1*@sf/@pf_outdated"), hplace = ALIGN_CENTER }
        ]
      }
    }
    return { key = keyOf(id), size = [SIZE_TO_CONTENT, height], flow = FLOW_HORIZONTAL,
      children = (ov?.items ?? []).map(mkItem) }
  }

  
  let box = @(desc) ovOf(desc?.id)?.hidden ? null : desc.__merge({ key = keyOf(desc?.id) })

  
  function kbKey(id, label, opts = {}) {
    let { size, font = fontNormal, mouseImage = null, pos = null } = opts
    let isMouse = mouseImage != null
    let ov = ovOf(id)
    let tooltip = ov?.tooltip
    let bg = tooltip == null ? (isMouse ? cssColors.mousekeyBgColor : cssColors.keyBgColor)
      : isMouse ? cssColors.mousekeyActiveBgColor
      : (ov?.mainKey ?? false) ? cssColors.keyMainBgColor
      : cssColors.keyActiveBgColor
    let sf = tooltip == null ? null : Watched(0)
    let keyPic = Picture(pictureName(mouseImage ?? "#ui/gameuiskin#key"))
    let mkBg = @(color) { size = FLEX, rendObj = ROBJ_9RECT, image = keyPic, texOffs = px("4"), screenOffs = px("4"), color }
    let hoverBg = tooltip == null ? null : mkBg(isMouse ? cssColors.mousekeyHoverBgColor : cssColors.keyHoverBgColor)
    let shown = ov?.text ?? label
    return {
      key = keyOf(id)
      size
      pos
      margin = isMouse ? null : px("1@kbPad")
      behavior = tooltip == null ? null : Behaviors.Button
      onHover = tooltip == null ? null : withHoverTooltip(keyOf(id), @() { content = tooltip })
      onElemState = tooltip == null ? null : @(s) sf?.set(s)
      onDetach = tooltip == null ? null : @() hideTooltip(keyOf(id))
      children = [
        mkBg(bg)
        sf == null ? null : @() { watch = sf, size = FLEX, children = (sf.get() & S_HOVER) != 0 ? hoverBg : null }
        {
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          rendObj = ROBJ_TEXT
          text = shown.startswith("#") ? loc(shown.slice(1)) : shown
          font
          color = tooltip == null ? (isMouse ? cssColors.black : cssColors.commonTextColor)
            : isMouse ? cssColors.mouseKeyColor
            : cssColors.hotkeyKeyColor
        }
      ]
    }
  }

  
  let point = @(id) { key = keyOf(id), size = borderWidth }

  
  function rangeScale(width) {
    let textW = width - 2 * framePadding[1]
    let tiny = @(value, opts = {}) text(BODY, value, { font = fontTiny }.__update(opts))
    return frame({ id = "bscope_range_scale_label", size = [width, SIZE_TO_CONTENT], flow = FLOW_VERTICAL }, [
      tiny("#controls/help/radar/range_scale", { width = textW })
      { flow = FLOW_HORIZONTAL, children = [
        tiny("*", { color = 0xFF0ACA0A })
        tiny(" = ")
        tiny("#controls/help/radar/range_scale/variable", { width = textW - calc_str_box("* = ", { font = fontTiny })[0] })
      ] }
    ])
  }


  return { text, keyFrame, frame, image, box, kbKey, point, shortcutRows, actionBar, rangeScale, dataOf = ovOf, watches }
}


let at = @(x, y, part, ax = 0, ay = 0) 
  part == null ? null : { pos = [x, y], size = 0, children = part,
  halign = ax == 0.5 ? ALIGN_CENTER : ax == 1 ? ALIGN_RIGHT : ALIGN_LEFT,
  valign = ay == 0.5 ? ALIGN_CENTER : ay == 1 ? ALIGN_BOTTOM : ALIGN_TOP }


function mkHelpPage(page, size, lines, build) {
  let { links = null, obstacles = null, overrides = {} } = page
  let parts = mkHelpParts(overrides)
  let keyConfigs = parts.watches
  let pageKey = {}
  let updateLines = @() lines.set(mkLinkLines(links, obstacles, pageKey))
  let scheduleLines = @(_) gui_scene.resetTimeout(0.1, updateLines)
  let pageComp = @() {
    watch = keyConfigs
    size
    children = build(parts, size) 
  }
  return {
    key = pageKey 
    size
    children = [
      pageComp
      @() { watch = lines, size = FLEX, children = lines.get() }
    ]
    function onAttach() {
      lines.set(null)
      if (links == null)
        return
      keyConfigs.each(@(w) w.subscribe(scheduleLines))
      scheduleLines(null)
    }
    function onDetach() {
      keyConfigs.each(@(w) w.unsubscribe(scheduleLines))
      gui_scene.clearTimer(updateLines)
    }
  }
}

return freeze({
  mkHelpPage
  mkCanvas
  mkPageCanvas
  at
  LABEL
  HINT
  BODY
  CAPTION
  fontTiny
  fontSmall
  fontNormal
  fontMedium
  fontBigBold
  constColor
  framePadding
  borderWidth
})
