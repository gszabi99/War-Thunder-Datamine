import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/hints/hints.nut" as getHintContent
from "%appGlobals/hud/hudTutorialElementsState.nut" import tutorialElementsShown
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade
from "%rGui/style/screenState.nut" import safeAreaSizeMenu, safeAreaSizeHud
from "%rGui/dagui/units.nut" import px, roundPx
from "%rGui/globals/ui_library.nut" import *

let tutPx = @[pure, nodiscard](value) shHud(value / 7.2)
let scrnGap = fontsState.getSizeByScrnTgt(0.01)

const enemyColor = 0xFFC93E3E
const allyColor = 0xFF276CFF
let center = freeze({ halign = ALIGN_CENTER })
let right = freeze({ halign = ALIGN_RIGHT })
let gapLeft = freeze({ margin = [0, 0, 0, scrnGap] })

let hudFontStyle = freeze({ font = Fonts.small_text_hud, color = 0xFFFFFFFF }.__update(hudHeaderShade))
let hudTextStyle = freeze({ rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, lineSpacing = 2 }.__update(hudFontStyle))

let boxKeys = freeze({ width = true, hplace = true, margin = true })

let spaceWidth = @(font) calc_str_box("  ", { font })[0] - calc_str_box(" ", { font })[0]

function hudText(locId, ovr = {}) {
  let { width = SIZE_TO_CONTENT, hplace = null, margin = null, maxWidth = null } = ovr
  let canWrap = width != SIZE_TO_CONTENT
  let space = canWrap || maxWidth != null ? spaceWidth(ovr?.font ?? hudFontStyle.font) : 0
  return {
    size = [width, SIZE_TO_CONTENT]
    hplace
    margin
    padding = const [1, 0]
    children = {
      size = [canWrap ? FLEX : SIZE_TO_CONTENT, SIZE_TO_CONTENT]
      margin = canWrap ? [0, space, 0, 0] : null
      text = loc(locId)
    }.__update(hudTextStyle, ovr.filter(@(_, key) key not in boxKeys), maxWidth == null ? {} : { maxWidth = maxWidth - space })
  }
}

let centeredText = @(locId, ovr = {}) hudText(locId, center.__merge(ovr))
let mediumText = @(locId, ovr = {}) hudText(locId, { font = Fonts.medium_text_hud }.__merge(ovr))

let tutorialImage = @(name, size, ovr = {}) {
  rendObj = ROBJ_IMAGE
  size
  image = Picture($"!ui/images/tutorial/{name}")
}.__update(ovr)

let skinImage = @(name, size, ovr = {}) {
  rendObj = ROBJ_IMAGE
  size
  image = Picture(name.endswith(".svg") ? $"!ui/gameuiskin#{name}:{size[0]}:{size[1]}:P" : $"!ui/gameuiskin#{name}")
}.__update(ovr)

let rotated = @(rotate) { transform = { rotate } }

let arrow = @(size, rotate = 0, ovr = {})
  tutorialImage("tutorial_tank_arrow_yellow", size, rotated(rotate).__update(ovr))

let pointerArrowSize = [tutPx(30), tutPx(50)]
let arrowRight = @(size, ovr = {}) tutorialImage("tutorial_tank_arrow_yellow_right", size, ovr)
let arrowLeft = @(size, ovr = {}) tutorialImage("tutorial_tank_arrow_yellow_left", size, ovr)


let longArrowScreenOffs = freeze([33, 3, 7, 3].map(@(v) v * px("1@dp")))
let longArrow = @(size, rotate = 0) {
  rendObj = ROBJ_9RECT
  size
  image = Picture("!ui/images/tutorial/tutorial_tank_arrow_yellow")
  texOffs = const [33, 3, 7, 3]
  screenOffs = longArrowScreenOffs
}.__update(rotated(rotate))

let screenshot = @(name, ovr = {}) {
  rendObj = ROBJ_IMAGE
  size = FLEX
  image = Picture($"ui/images/tutorial/{name}")
}.__update(ovr)
let labeledScreenshot = @(name, labels) @() screenshot(name, { watch = safeAreaSizeMenu, children = labels() })

let movie = @[pure, nodiscard](path) {
  rendObj = ROBJ_MOVIE
  behavior = Behaviors.Movie
  size = FLEX
  movie = path
  loop = false
}


let underlay = @(comp) { size = 0, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, 
  children = comp.__merge({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER }) }

let framePadding = px("@framePadding")
let frameStyle = freeze({
  rendObj = ROBJ_BOX
  fillColor = cssColor("frameBackgroundColor")
  borderColor = cssColor("frameBorderColor")
  borderWidth = max(hdpx(1), 1)
  padding = framePadding
})

let frame = @(size, children, ovr = {}) { size, children }.__update(frameStyle, ovr) 

const frameWidthPart = 0.95
const frameAspect = 720.0 / 1280
let getScreenFrameWidth = @(widthPart) roundPx(widthPart * safeAreaSizeMenu.get().size[0])
let getScreenFrameContentWidth = @(widthPart = frameWidthPart) getScreenFrameWidth(widthPart) - 2 * framePadding
let getScreenFrameContentHeight = @() roundPx(frameAspect * getScreenFrameWidth(frameWidthPart)) - 2 * framePadding

let screenFrame = @(children, cfg = {}) function() {
  let { widthPart = frameWidthPart, aspect = frameAspect, top = null, topPart = null } = cfg
  let width = getScreenFrameWidth(widthPart)
  let height = roundPx(aspect * width)
  let pos = [
    roundPx((sw(100) - width) / 2.0)
    top ?? (topPart == null ? roundPx((sh(100) - height) / 2.0) : roundPx(topPart * safeAreaSizeHud.get().size[1]))
  ]
  return frame([width, height], children,
    { watch = topPart == null ? safeAreaSizeMenu : [safeAreaSizeMenu, safeAreaSizeHud], pos })
}

let screenFrameElement = @(id, content, cfg = {}) { id, isOnScreen = true, content = screenFrame(content, cfg) }
let videoFrame = @(name) screenFrameElement(name, @() movie($"video/tutorial_video/{name}.ivf"))
let screenshotFrame = @(id, name = null) screenFrameElement(id, @() screenshot(name ?? id))

let asTable = @(comp) type(comp) == "function" ? { children = comp } : comp

function placed(comp, at, self = [0, 0], offset = null) { 
  let elem = asTable(comp)
  let transform = offset == null ? elem?.transform
    : (elem?.transform ?? {}).__merge({ translate = offset })
  return {
    size = FLEX
    pos = [pw(100 * at[0]), ph(100 * at[1])]
    children = elem.__merge({ pos = [elemw(-100 * self[0]), elemh(-100 * self[1])], transform })
  }
}

let toggled = @(id, comp) @() id in tutorialElementsShown.get()
  ? { watch = tutorialElementsShown }.__update(comp)
  : { watch = tutorialElementsShown }

let hintStyle = freeze(hudFontStyle.__merge({ font = Fonts.medium_text_hud, place = "hudHint" }))
let hint = @(locId, ovr = {}) getHintContent(loc(locId), hintStyle.__merge(ovr))
let yellowHint = @(locId) hint(locId, { color = cssColor("yellow") })

return freeze({
  tutPx
  scrnGap
  framePadding
  getScreenFrameContentWidth
  getScreenFrameContentHeight
  enemyColor
  allyColor
  center
  right
  gapLeft
  hudText
  centeredText
  mediumText
  tutorialImage
  skinImage
  arrow
  pointerArrowSize
  arrowRight
  arrowLeft
  longArrow
  screenshot
  labeledScreenshot
  underlay
  frame
  screenFrameElement
  videoFrame
  screenshotFrame
  placed
  toggled
  hint
  yellowHint
})
