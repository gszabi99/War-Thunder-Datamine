import "%rGui/style/colors.nut" as colors
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
from "%rGui/hints/shortcuts.nut" import getShortcut
from "fonts" import getFontName
from "%rGui/components/text.nut" import pictureName
from "%rGui/globals/ui_library.nut" import *
from "%sqstd/path.nut" import fileName

let hintTags = {
  function shortcut(config, override, addChild) {
    let res = getShortcut(config, override, addChild)
    let { shortcutMargin = null } = override
    return shortcutMargin == null || res == null ? res : { margin = shortcutMargin, children = res }
  }
  text = function(config, override) {
    let { font = Fonts.medium_text_hud, scale = 1, textMaxWidth = null, wrapWidth = null } = override
    function mkText(text) {
      
      let hasColorTags = text.contains("<color")
      let res = {
        rendObj = hasColorTags ? ROBJ_TEXTAREA : ROBJ_TEXT
        behavior = hasColorTags ? Behaviors.TextArea : null
        
        preformatted = hasColorTags ? FMT_KEEP_SPACES : null
        color = colors.menu.commonTextColor
        font
        fontSize = getFontDefHt(getFontName(font)) * scale
        text
      }.__update(override)
      if (wrapWidth == null)
        return res
      res.margin <- const [1, 0]
      return res
    }
    
    if (textMaxWidth != null)
      return mkText("".join(config.text.map(@(t) t.textValue)).replace("\r", "")).__update({
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        maxWidth = textMaxWidth
        
        preformatted = FMT_KEEP_SPACES
        
        lineSpacing = 2
        margin = const [1, 0]
        halign = ALIGN_CENTER
        vplace = override?.textVplace
      })
    return {
      flow = FLOW_HORIZONTAL
      vplace = override?.textVplace
      children = config.text.map(@(t) mkText(t.textValue))
    }
  }
  function image(slice, override) {
    let { imageSize = fsh(4), smallImageSize = fsh(3) } = override
    let size = slice?.sizeStyle == "small" ? smallImageSize : imageSize
    let imgPath = pictureName(slice.image)
    return {
      size
      rendObj = ROBJ_IMAGE
      keepAspect = true
      image = Picture(fileName(imgPath).contains(".") ? $"{imgPath}:{size}:{size}:P" : imgPath)
      color = slice?.color == null ? null : cssColorToInt(slice.color)
    }
  }
}

function getSlice(slice, override, addChild = []) {
  if ("shortcut" in slice)
    return hintTags.shortcut(slice.shortcut, override, addChild)
  if ("text" in slice)
    return hintTags.text(slice, override)
  if ("image" in slice)
    return hintTags.image(slice, override)
  if ("timer" in slice)
    return override?.timer

  return null
}


function wrapPieces(pieces, wrapWidth, valign) {
  let lines = []
  local line = []
  local lineW = 0
  local lastMargin = 0
  foreach (piece in pieces) {
    let w = piece?.rendObj == ROBJ_TEXT ? calc_str_box(piece.text, piece)[0] : calc_comp_size(piece)[0]
    
    let margin = piece?.margin?[1] ?? 0
    if (line.len() > 0 && lineW + max(lastMargin, margin) + w + margin > wrapWidth) {
      lines.append(line)
      line = []
      lineW = 0
      lastMargin = 0
    }
    line.append(piece)
    lineW += max(lastMargin, margin) + w
    lastMargin = margin
  }
  lines.append(line)
  return {
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    children = lines.map(@(children) { flow = FLOW_HORIZONTAL, valign, children })
  }
}

function getHintBySlices(slices, override, addChild = []) {
  local { wrapWidth = null } = override
  
  if (wrapWidth != null && slices.len() == 1 && "text" in slices[0]) {
    override = override.__merge({ textMaxWidth = wrapWidth, wrapWidth = null })
    wrapWidth = null
  }
  let children = []
  foreach (slice in slices)
    if (wrapWidth != null && "text" in slice)
      children.extend(hintTags.text(slice, override).children)
    else {
      let piece = getSlice(slice, override, addChild)
      if (piece != null)
        children.append(piece)
    }
  if (children.len() == 0)
    return null
  if (wrapWidth != null)
    return wrapPieces(children, wrapWidth, override?.rowValign ?? ALIGN_CENTER)

  return {
    size = [SIZE_TO_CONTENT, override?.rowHeight ?? SIZE_TO_CONTENT]
    flow = FLOW_HORIZONTAL
    valign = override?.rowValign ?? ALIGN_CENTER
    halign = ALIGN_CENTER
    children
  }
}

return getHintBySlices
