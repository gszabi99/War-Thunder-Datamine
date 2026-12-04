import "%rGui/hints/hints.nut" as getHintContent
from "%appGlobals/hud/hudHintsState.nut" import hudHintNests, hudHintNestPlaces, HINT_HIDE_SEC
from "%appGlobals/hud/displayTimerRecord.nut" import timerRingFill, mkCountdownUpdate
from "%appGlobals/style/cssColors.nut" import red, highlightedTextColor, textShadeColor, hudTextBgShade
from "%rGui/components/text.nut" import pictureName
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade, mkWinkAnim
from "%rGui/hudState.nut" import unitType
from "%rGui/globals/ui_library.nut" import *


let navalTopShade = freeze(hudHeaderShade.__merge({ fontFx = FFT_SHADOW, fontFxColor = textShadeColor }))

let hintStyles = freeze({
  hudHintCommon = { font = Fonts.medium_text_hud, color = 0xFFFFFFFF, place = "hudHint", infantryPlace = "hudHintInfantry",
    imageSize = fsh(6), smallImageSize = fsh(4), ...hudHeaderShade }
  hudHintAction = { font = Fonts.tiny_text_hud, color = 0xFFFFFFFF, place = "hudHintAction",
    infantryPlace = "hudHintActionInfantry", ...hudHeaderShade }
  warningHints = { font = Fonts.medium_text_hud, color = red, ...hudHeaderShade }
  hudNavalTop = { font = Fonts.medium_text_hud, color = highlightedTextColor, shortcutMargin = [0, 0, 0, shHud(0.7)],
    ...navalTopShade }
  hudMinor = { font = Fonts.small_text_hud, color = 0xFFFFFFFF, place = "hudMinor", infantryPlace = "hudMinorInfantry",
    ...hudHeaderShade }
  hudCrosshair = { font = Fonts.tiny_text_hud, color = 0xFFFFFFFF, place = "hudCrosshair", imageSize = fsh(2),
    smallImageSize = fsh(2), ...hudHeaderShade }
})

let winkAnim = freeze(mkWinkAnim(1.5, 170.0 / 255))


let backdropPos = [0, -shHud(10)]
let backdropPadding = [shHud(10), shHud(15)]
let mkBackdrop = @(content) {
  pos = backdropPos
  padding = backdropPadding
  rendObj = ROBJ_IMAGE
  image = Picture("ui/gameuiskin#circle_gradient_white")
  color = hudTextBgShade
  children = content
}

let imageCellMargin = [0, shHud(3.8)]
let imageRowMargin = [0, 0, shHud(1.5), 0]
let captionMargin = [shHud(0.5), 0, 0, 0]

let mkTopImageCell = @(img, maxSize) {
  margin = imageCellMargin
  flow = FLOW_VERTICAL
  halign = ALIGN_CENTER
  children = [
    {
      size = [img.size, maxSize]
      children = {
        size = img.size
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        keepAspect = KEEP_ASPECT_FIT
        image = Picture($"{pictureName(img.image)}:{img.size}:{img.size}:P")
      }
    }
    img.caption == null ? null : {
      margin = captionMargin
      rendObj = ROBJ_TEXT
      text = img.caption
      font = Fonts.small_text_hud
      color = highlightedTextColor
      ...navalTopShade
    }
  ]
}

function mkTopImages(topImages) {
  let maxSize = topImages.reduce(@(res, img) max(res, img.size), 0)
  return {
    margin = imageRowMargin
    hplace = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    children = topImages.map(@(img) mkTopImageCell(img, maxSize))
  }
}

let hasHintTags = @(text) text.contains("{{") || text.contains("<color")
let hasImageTag = @(text) text.contains("{{img=")

let timerSize = shHud(6)

let leftTimerCenterY = shHud(1.85)
let leftTimerSlot = [0, leftTimerCenterY + timerSize / 2]
let leftTimerPos = [-timerSize, leftTimerCenterY - timerSize / 2]

let mkTimerRing = @(timer) {
  size = timerSize
  pos = timer.isLeft ? leftTimerPos : null
  rendObj = ROBJ_PROGRESS_CIRCULAR
  image = Picture($"ui/gameuiskin#circular_progress_1.svg:{timerSize}:{timerSize}:P")
  fgColor = 0xFFFFFFFF
  bgColor = 0x33555555
  behavior = Behaviors.RtPropUpdate
  update = @() { fValue = timerRingFill(timer.ring) }
  children = {
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    rendObj = ROBJ_TEXT
    font = Fonts.medium_text_hud
    color = 0xFFFFFFFF
    ...hudHeaderShade
    behavior = Behaviors.RtPropUpdate
    update = mkCountdownUpdate(timer.textEnd)
  }
}

let mkHintTimer = @(timer) !timer.isLeft ? mkTimerRing(timer)
  : { size = leftTimerSlot, vplace = ALIGN_TOP, children = "ring" in timer ? mkTimerRing(timer) : null }

let fadeInAnim = freeze([{ prop = AnimProp.opacity, from = 0, to = 1, duration = 0.3, easing = InQuad, play = true }])
let fadeOutAnim = freeze([{ prop = AnimProp.opacity, from = 1, to = 0, duration = HINT_HIDE_SEC, easing = OutQuad,
  play = true }])
let hiddenProps = freeze({ opacity = 0 })

let overFadeProps = freeze({ zOrder = Layers.Upper })

function mkHintEntry(entry, halign, styleName, width, isInfantry) {
  let { id, text, style, isBlinking, topImages, hasBackdrop, timer = null, isFadeIn = false, isHiding = false,
    mouseAimHelpersMode = null, isVerticalAlignText = false, isOverFade = false } = entry
  let styleId = styleName ?? style
  let styleBase = hintStyles?[styleId] ?? hintStyles.hudHintCommon
  let { infantryPlace = null } = styleBase
  let hintStyle = styleBase.__merge({
    halign
    textMaxWidth = width
    timer = timer == null ? null : mkHintTimer(timer)
    
    rowValign = ALIGN_TOP
    textVplace = isVerticalAlignText || styleId == "hudHintAction" || hasImageTag(text) ? ALIGN_CENTER : null
    ...(isInfantry && infantryPlace != null ? { place = infantryPlace } : null)
    mouseAimHelpersMode
  })
  
  let fallback = hasHintTags(text) ? null : { rendObj = ROBJ_TEXT, text }.__update(hintStyle)
  let content = {
    flow = FLOW_VERTICAL
    halign
    children = [
      topImages == null ? null : mkTopImages(topImages)
      getHintContent(text, hintStyle.__merge({ fallback }))
    ]
  }
  return {
    key = isHiding ? $"hide{id}" : id
    hplace = halign
    ...(isOverFade ? overFadeProps : null)
    animations = isHiding ? fadeOutAnim : isBlinking ? winkAnim : isFadeIn ? fadeInAnim : null
    children = hasBackdrop ? mkBackdrop(content) : content
    ...(isHiding ? hiddenProps : null)
  }
}



function mkHudHintNest(nestId, params = {}) {
  let { showWithMapOnly = false } = params
  let entries = Computed(@() showWithMapOnly ? (hudHintNests.get()?[nestId] ?? []).filter(@(e) e?.showWithMap)
    : (hudHintNests.get()?[nestId] ?? []))
  let place = Computed(@() hudHintNestPlaces.get()?[nestId])
  return function() {
    let { halign = null, style = null, width = null, left = 0, top = 0 } = (place.get() ?? {}).__merge(params)
    
    let align = halign ?? (style == "hudHintAction" ? ALIGN_LEFT : ALIGN_CENTER)
    let isInfantry = unitType.get() == "human"
    return {
      watch = [entries, place, unitType]
      size = [width ?? FLEX, SIZE_TO_CONTENT]
      pos = [left, top]
      flow = FLOW_VERTICAL
      children = entries.get().map(@(e) mkHintEntry(e, align, style, width, isInfantry))
    }
  }
}

return mkHudHintNest
