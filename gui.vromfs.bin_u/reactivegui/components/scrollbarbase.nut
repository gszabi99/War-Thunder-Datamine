from "%rGui/globals/ui_library.nut" import *
from "types" import Function, Array

let defStyling = {
  Bar = function(has_scroll) {
    if (has_scroll) {
      return {
        rendObj = ROBJ_SOLID
        color = Color(40, 40, 40, 160)
        _width = sh(1)
        _height = sh(1)
      }
    }
    else
      return{
        _width = sh(1)
        _height = sh(1)
    }
  }
  Knob = {
    rendObj = ROBJ_SOLID
    colorCalc = @(sf) (sf & S_ACTIVE) ? Color(255, 255, 255)
                    : (sf & S_HOVER)  ? Color(110, 120, 140, 80)
                                      : Color(110, 120, 140, 160)
  }

  ContentRoot = {
    size = FLEX
  }
}


function resolveBarClass(bar, has_scroll) {
  if (bar instanceof Function) {
    return bar(has_scroll)
  }
  return bar
}

function calcBarSize(bar_class, axis) {
  return axis == 0 ? [FLEX, bar_class._height] : [bar_class._width, FLEX]
}


function daguiThumbSizes(viewSize, contentSize, scrollPos, axis) {
  let maxScroll = contentSize - viewSize
  let knobSize = min(viewSize, max(10, (viewSize * viewSize / contentSize).tointeger()))
  let position = clamp(scrollPos.tointeger(), 0, maxScroll)
  let offset = (position * (viewSize - knobSize) / maxScroll).tointeger()
  return [offset, knobSize, viewSize - offset - knobSize]
    .map(@(length) axis == 0 ? [length, FLEX] : [FLEX, length])
}


function scrollbar(scroll_handler, options = {}) {
  let stateFlags = Watched(0)
  let styling   = options?.styling ?? defStyling
  let barClass  = options?.barStyle ?? styling.Bar
  let knobClass = options?.knobStyle ?? styling.Knob

  let orientation = options?.orientation ?? O_VERTICAL
  let axis        = orientation == O_VERTICAL ? 1 : 0

  return function() {
    let elem = scroll_handler.elem

    if (!elem) {
      let cls = resolveBarClass(barClass, false)
      return cls.__merge({
        key = scroll_handler
        behavior = Behaviors.Slider
        watch = scroll_handler
        size = (options?.needReservePlace ?? true) ? calcBarSize(cls, axis) : null
      })
    }

    local contentSize, elemSize, scrollPos
    if (axis == 0) {
      contentSize = elem.getContentWidth()
      elemSize = elem.getWidth()
      scrollPos = elem.getScrollOffsX()
    }
    else {
      contentSize = elem.getContentHeight()
      elemSize = elem.getHeight()
      scrollPos = elem.getScrollOffsY()
    }

    if (contentSize <= elemSize) {
      let cls = resolveBarClass(barClass, false)
      return cls.__merge({
        key = scroll_handler
        behavior = Behaviors.Slider
        watch = scroll_handler
        size = (options?.needReservePlace ?? true) ? calcBarSize(cls, axis) : null
      })
    }


    const minV = 0
    let maxV = contentSize - elemSize
    let fValue = scrollPos

    let color = "colorCalc" in knobClass
      ? knobClass.colorCalc(stateFlags.get())
      : knobClass?.color

    let [beforeSize, knobSize, afterSize] = options?.roundThumbAsDagui
      ? daguiThumbSizes(elemSize, contentSize, fValue, axis)
      : [[flex(fValue), flex(fValue)], [flex(elemSize), flex(elemSize)],
          [flex(maxV - fValue), flex(maxV - fValue)]]
    let knob = knobClass.__merge({
      size = knobSize
      color = color
      key = "knob"

      children = "hoverChild" in knobClass ? knobClass.hoverChild(stateFlags.get()) : null
    })

    let cls = resolveBarClass(barClass, true)
    return cls.__merge({
      key = scroll_handler
      behavior = Behaviors.Slider

      watch = [scroll_handler, stateFlags]
      fValue = fValue

      knob = knob
      min = minV
      max = maxV
      unit = 1

      flow = axis == 0 ? FLOW_HORIZONTAL : FLOW_VERTICAL
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER

      pageScroll = (axis == 0 ? -1 : 1) * (maxV - minV) / 100.0 

      orientation = orientation
      size = calcBarSize(cls, axis)

      children = [
        { size = beforeSize }
        knob
        { size = afterSize }
      ]

      onChange = @(val) axis == 0
        ? scroll_handler.scrollToX(val)
        : scroll_handler.scrollToY(val)

      onElemState = @(sf) stateFlags.set(sf)
    })
  }
}

let DEF_SIDE_SCROLL_OPTIONS = { 
  styling = defStyling
  rootBase = null
  scrollAlign = ALIGN_RIGHT
  orientation = O_VERTICAL
  size = FLEX
  maxWidth = null
  maxHeight = null
  needReservePlace = true 
  clipChildren  = true
  joystickScroll = true
}

function makeSideScroll(content, options = DEF_SIDE_SCROLL_OPTIONS) {
  options = DEF_SIDE_SCROLL_OPTIONS.__merge(options)

  let styling = options.styling
  let scrollHandler = options?.scrollHandler ?? ScrollHandler()
  let rootBase = options.rootBase ?? styling.ContentRoot
  let scrollAlign = options.scrollAlign

  function contentRoot() {
    local bhv = rootBase?.behavior ?? []
    if (!(bhv instanceof Array))
      bhv = [bhv]
    else
      bhv = clone bhv
    bhv.append(Behaviors.WheelScroll, Behaviors.ScrollEvent)

    return rootBase.__merge({
      size = options.size
      behavior = bhv
      scrollHandler = scrollHandler
      wheelStep = 0.8
      orientation = options.orientation
      joystickScroll = options.joystickScroll
      maxHeight = options.maxHeight
      maxWidth = options.maxWidth
      children = content
    })
  }

  let childrenContent = scrollAlign == ALIGN_LEFT || scrollAlign == ALIGN_TOP
    ? [scrollbar(scrollHandler, options), contentRoot]
    : [contentRoot, scrollbar(scrollHandler, options)]

  return {
    size = options.size
    maxHeight = options.maxHeight
    maxWidth = options.maxWidth
    flow = (options.orientation == O_VERTICAL) ? FLOW_HORIZONTAL : FLOW_VERTICAL
    clipChildren = options.clipChildren

    children = childrenContent
  }
}


function makeHVScrolls(content, options = {}) {
  let styling = options?.styling ?? defStyling
  let scrollHandler = options?.scrollHandler ?? ScrollHandler()
  let rootBase = options?.rootBase ?? styling.ContentRoot

  function contentRoot() {
    local bhv = rootBase?.behavior ?? []
    if (!(bhv instanceof Array))
      bhv = [bhv]
    else
      bhv = clone bhv
    bhv.append(Behaviors.WheelScroll, Behaviors.ScrollEvent)

    return rootBase.__merge({
      behavior = bhv
      scrollHandler = scrollHandler
      joystickScroll = true

      children = content
    })
  }

  return {
    size = FLEX
    flow = FLOW_VERTICAL

    children = [
      {
        size = FLEX
        flow = FLOW_HORIZONTAL
        clipChildren = true
        children = [
          contentRoot
          scrollbar(scrollHandler, options.__merge({ orientation = O_VERTICAL }))
        ]
      }
      scrollbar(scrollHandler, options.__merge({ orientation = O_HORIZONTAL }))
    ]
  }
}


function makeVertScroll(content, options = {}) {
  let o = clone options
  o.orientation <- O_VERTICAL
  o.scrollAlign <- o?.scrollAlign ?? ALIGN_RIGHT
  return makeSideScroll(content, o)
}


function makeHorizScroll(content, options = {}) {
  let o = clone options
  o.orientation <- O_HORIZONTAL
  o.scrollAlign <- o?.scrollAlign ?? ALIGN_BOTTOM
  return makeSideScroll(content, o)
}


return {
  styling = defStyling
  scrollbar = scrollbar
  makeHorizScroll
  makeVertScroll
  makeHVScrolls
  makeSideScroll
}
