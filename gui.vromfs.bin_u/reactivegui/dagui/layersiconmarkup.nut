


from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/commonBg.nut" import toColor
from "%rGui/dagui/units.nut" import objPx, cssConst
from "%rGui/components/animatedFrame.nut" import mkAnimFrameIcon
import "DataBlock" as DataBlock
from "dagor.debug" import logerr
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable


let textOnIconFx = freeze({ fontFx = FFT_BLUR, fontFxColor = 0xAA000000,
  fontFxFactor = min(64, (24 * cssConst("dp")).tointeger()) })
const WHITE = 0xFFFFFFFF
const CENTERED = "(pw-w)/2, (ph-h)/2"


function pair(text, ups) {
  local s = text
  for (local i = ups.len() - 1; i >= 0; i--) {
    let prefix = "".join(array(i + 2, "p."))
    s = s.replace($"{prefix}w", $"({ups[i][0]})").replace($"{prefix}h", $"({ups[i][1]})")
  }
  let [a, b = null] = s.split(",")
  return [a.strip(), (b ?? a).strip()]
}


let colorOf = @[pure, nodiscard] (c) type(c) != "string" ? c
  : c.startswith("@") ? (cssColorTable?[c.slice(1)] ?? WHITE) : toColor(c)


let fontOf = @(text) (text.startswith("@font") ? fontsState.get("".concat(text.slice(5, 6).tolower(), text.slice(6))) : null)
  ?? fontsState.get("normal")

let unitsOf = @(parent, w, h) { pw = parent[0], ph = parent[1], w, h }

function sizeOf(text, parent, pp) {
  let [ws, hs] = pair(text, pp)
  let w = objPx(ws, unitsOf(parent, 0, 0))
  return [w, objPx(hs, unitsOf(parent, w, 0))]
}

function posOf(text, parent, w, h, pp) {
  let [xs, ys] = pair(text, pp)
  let units = unitsOf(parent, w, h)
  return [objPx(xs, units), objPx(ys, units)]
}

local readLayers = null


function readImageLayer(blk, parent, pp, style) {
  local [w, h] = sizeOf(blk?.size ?? "pw, ph", parent, pp)
  let ups = [parent].extend(pp)
  local [children, flowW, flowH] = readLayers(blk, [w, h], ups, style)
  if ((w == 0 && flowW > 0) || (h == 0 && flowH > 0)) {
    w = w == 0 ? flowW : w
    h = h == 0 ? flowH : h
    children = readLayers(blk, [w, h], ups, style)[0]
  }
  let image = pictureName(blk?["background-image"] ?? "")
  let animFramesCount = blk?["re-type"] == "animated" ? blk?["background-frames"] : null
  if (animFramesCount != null) {
    let frameElem = mkAnimFrameIcon(image, animFramesCount.tointeger(), null, style, [w, h])
    return {
      size = [w, h]
      pos = posOf(blk?.pos ?? CENTERED, parent, w, h, pp)
      children = [frameElem].extend(children)
    }
  }

  let lowerName = image.tolower()
  let isSvg = lowerName.endswith(".svg")
  let sizeExpr = blk?["background-svg-size"]
  let hasExplicitSize = sizeExpr != null && (isSvg || lowerName.endswith(".avif") || lowerName.endswith(".png")
    || lowerName.endswith(".tga") || lowerName.endswith(".jpg"))
  let rasterSize = hasExplicitSize ? sizeOf(sizeExpr, parent, pp)
    : isSvg ? [w, h] : null
  let imageName = (rasterSize != null && rasterSize[0] > 0 && rasterSize[1] > 0)
    ? $"{image}:{rasterSize[0]}:{rasterSize[1]}:K" : image
  let box = {
    size = [w, h]
    pos = posOf(blk?.pos ?? CENTERED, parent, w, h, pp)
    children
  }
  if (image == "")
    return box
  let picture = {
    rendObj = ROBJ_IMAGE
    image = Picture(imageName)
    color = style?.color ?? WHITE
    opacity = style?.opacity
    picSaturate = style?.picSaturate
  }
  if (style?.centerRaster && rasterSize != null && w > 0 && h > 0 && rasterSize[0] == w && rasterSize[1] == h) {
    children.insert(0, picture.__update({ size = SIZE_TO_CONTENT, imageAffectsLayout = true,
      hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, subPixel = true }))
    return box
  }
  return box.__update(picture, { keepAspect = KEEP_ASPECT_FIT })
}

function readTextLayer(blk, parent, pp) {
  let fontHt = blk?["font-ht"]
  let maxW = blk?["max-width"]
  let align = blk?["text-align"]
  let font = fontOf(blk?.font ?? "@fontNormal")
  let text = blk?.text ?? ""
  
  let metrics = fontHt == null ? null : get_font_metrics(font)
  let desc = {
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text = text.startswith("#") ? loc(text.slice(1)) : text
    font
    fontSize = metrics == null ? null
      : metrics._def_fontHt * sizeOf(fontHt, parent, pp)[0] / metrics.lineSpacing
    maxWidth = maxW == null ? null : sizeOf(maxW, parent, pp)[0]
    color = colorOf(blk?.color ?? "@commonTextColor")
    colorTable = cssColorTable
    halign = align == "center" ? ALIGN_CENTER : align == "right" ? ALIGN_RIGHT : null
  }.__update(blk?.shadeStyle == "textOnIcon" ? textOnIconFx : {})
  let [w, h] = calc_comp_size(desc)
  return desc.__update({ size = [w, h], pos = posOf(blk?.pos ?? CENTERED, parent, w, h, pp) })
}



readLayers = function(blk, parent, pp, style) {
  let res = []
  local flowX = 0
  local flowH = 0
  for (local i = 0; i < blk.blockCount(); i++) {
    let sub = blk.getBlock(i)
    let tag = sub.getBlockName()
    try {
      let layer = tag == "iconLayer" ? readImageLayer(sub, parent, pp, style)
        : tag == "blankTextArea" ? readTextLayer(sub, parent, pp)
        : null
      if (layer != null && sub?.position == "relative") {
        
        let [shiftX, shiftY] = posOf(sub?.pos ?? CENTERED, parent.map(@(v, a) v > 0 ? v : layer.size[a]),
          layer.size[0], layer.size[1], pp)
        layer.pos[0] += flowX
        flowX += shiftX + layer.size[0]
        flowH = max(flowH, shiftY + layer.size[1])
      }
      res.append(layer)
    }
    catch (e)
      logerr($"icon layer {tag}: {e}")
  }
  return [res, flowX, flowH]
}



function mkMarkupIcon(markup, size, style = null, ups = null) {
  let blk = DataBlock()
  if ((markup ?? "") == "")
    return null
  blk.loadFromText(markup, markup.len())
  return { size, children = readLayers(blk, size, [size].extend(ups ?? []), style)[0] }
}

return freeze({
  mkMarkupIcon
  colorOf
  textOnIconFx
})
