import "%rGui/style/colors.nut" as colors
from "%rGui/globals/ui_library.nut" import *
from "types" import Function, Array


let scrollbarWidth = fpx(8)

let styling = {
  Knob = {
    rendObj = ROBJ_SOLID
    colorCalc = @(sf) (sf & (S_ACTIVE | S_HOVER))
      ? colors.menu.scrollbarSliderColorHover
      : colors.menu.scrollbarSliderColor
  }

  Bar = @(has_scroll) has_scroll
    ? freeze({
        rendObj = ROBJ_SOLID
        color = colors.menu.scrollbarBgColor
        opacity = 1
        _width = scrollbarWidth
        _height = scrollbarWidth
        skipDirPadNav = true
      })
    : freeze({
        opacity = 0
        _width = scrollbarWidth
        _height = scrollbarWidth
        skipDirPadNav = true
      })

  ContentRoot = freeze({
    size = FLEX
    skipDirPadNav = true
  })
}


let DEF_SIDE_SCROLL_OPTIONS = {
  styling
  rootBase = null
  scrollAlign = ALIGN_RIGHT
  size = FLEX
  maxWidth = null
  maxHeight = null
  needReservePlace = true
  clipChildren  = true
  joystickScroll = true
  wheelStep = 0.8
  wheelScroll = true
}


let resolveBarClass = @(bar, has_scroll) bar instanceof Function ? bar(has_scroll) : bar


function daguiThumbSizes(viewSize, contentSize, scrollPos) {
  let maxScroll = contentSize - viewSize
  let knobSize = min(viewSize, max(10, (viewSize * viewSize / contentSize).tointeger()))
  let position = clamp(scrollPos.tointeger(), 0, maxScroll)
  let offset = (position * (viewSize - knobSize) / maxScroll).tointeger()
  return [offset, knobSize, viewSize - offset - knobSize]
    .map(@(length) [FLEX, length])
}


function scrollbar(scroll_handler, options = {}) {
  let stateFlags = Watched(0)
  let sbStyling = options?.styling ?? styling
  let barClass = options?.barStyle ?? sbStyling.Bar

  let emptyBaCls = resolveBarClass(barClass, false)
  let emptyBarRes = emptyBaCls.__merge({
    key = scroll_handler
    behavior = Behaviors.Slider
    watch = scroll_handler
    size = (options?.needReservePlace ?? true) ? [emptyBaCls._width, FLEX] : null
  })

  return function() {
    let elem = scroll_handler.elem
    if (!elem)
      return emptyBarRes

    let contentSize = elem.getContentHeight()
    let elemSize = elem.getHeight()
    if (contentSize <= elemSize)
      return emptyBarRes

    let maxV = contentSize - elemSize
    let fValue = elem.getScrollOffsY()
    let color = sbStyling.Knob.colorCalc(stateFlags.get())

    let [beforeSize, knobSize, afterSize] = options?.roundThumbAsDagui
      ? daguiThumbSizes(elemSize, contentSize, fValue)
      : [[flex(fValue), flex(fValue)], [flex(elemSize), flex(elemSize)],
          [flex(maxV - fValue), flex(maxV - fValue)]]

    let knob = sbStyling.Knob.__merge({
      size = knobSize
      color = color
      key = options?.scrollbarKnobKey ?? "knob"
    })

    let cls = resolveBarClass(barClass, true)
    return cls.__merge({
      key = scroll_handler
      behavior = options?.scrollbarBehavior ?? Behaviors.Slider
      watch = [scroll_handler, stateFlags]
      fValue = fValue
      knob = knob
      min = 0
      max = maxV
      unit = 1
      flow = FLOW_VERTICAL
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      pageScroll = maxV / 100.0
      orientation = O_VERTICAL
      size = [cls._width, FLEX]
      children = [
        { size = beforeSize }
        knob
        { size = afterSize }
      ]
      onChange = @(val) scroll_handler.scrollToY(val)
      onElemState = @(sf) stateFlags.set(sf)
    })
  }
}


function makeSideScroll(content, options = {}) {
  options = DEF_SIDE_SCROLL_OPTIONS.__merge(options)

  let scrollHandler = options?.scrollHandler ?? ScrollHandler()
  let rootBase = options.rootBase ?? options.styling.ContentRoot
  let scrollAlign = options.scrollAlign
  let overflow = options?.joystickScrollOnOverflow ? Watched(false) : null

  function contentRoot() {
    local bhv = rootBase?.behavior ?? []
    if (!(bhv instanceof Array))
      bhv = [bhv]
    else
      bhv = clone bhv
    if (options.wheelScroll)
      bhv.append(Behaviors.WheelScroll)
    bhv.append(Behaviors.ScrollEvent)

    let root = rootBase.__merge({
      size = options.size
      behavior = bhv
      scrollHandler = scrollHandler
      wheelStep = options.wheelStep
      joystickScroll = options.joystickScroll && (overflow?.get() ?? true)
      maxHeight = options.maxHeight
      maxWidth = options.maxWidth
      children = content
    })
    if (overflow != null) {
      root.watch <- overflow
      root.onDetach <- @() overflow.set(false)
      root.onScroll <- @(elem) overflow.set(elem.getContentHeight() > elem.getHeight())
    }
    return root
  }

  let childrenContent = scrollAlign == ALIGN_LEFT
    ? [scrollbar(scrollHandler, options), contentRoot]
    : [contentRoot, scrollbar(scrollHandler, options)]

  return {
    size = options.size
    maxHeight = options.maxHeight
    maxWidth = options.maxWidth
    flow = FLOW_HORIZONTAL
    clipChildren = options.clipChildren
    children = childrenContent
  }
}


return {
  scrollbarWidth
  scrollbar
  makeSideScroll
  styling
}
