









import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
from "sound_wt" import playSound
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame

let boxSize = [hdpx(20), hdpx(20)]
const checkboxGap = hdpx(5)
const checkboxPadding = hdpx(2)

let formBoxSize = cssConst("checkboxImgSize")
let formRowH = px("30@sf/@pf")
let formBoxMargin = [0, (formRowH - formBoxSize) / 2]
let formGap = px("4@sf/@pf")
let formBorder = cssConst("dp")
let checkOut = roundPx(0.33 * formBoxSize)

let daguiCheckOvr = freeze({ size = formBoxSize + checkOut, pos = [0, -checkOut] })
let formDisabledCheckColor = cssColor("checkboxCheckDisabledColor")
let formDisabledTextColor = cssColor("minorTextColor")
let sideRowH = cssConst("buttonHeight")
let sidePad = cssConst("blockInterval")
let sideGap = px("40@sf/@pf") - formBoxSize - sidePad
let sideLitBgColor = cssColor("buttonColor")
let sideTextColor = cssColor("commonMenuButtonColor")
let sideLitTextColor = cssColor("activeTextColor")

let checkboxBoxColor = {
  active = {
    fillColor =   cssColor("checkboxPushedBgColor")
    borderColor = cssColor("checkboxPushedBorderColor")
  }
  hover = {
    fillColor =   cssColor("checkboxHoveredBgColor")
    borderColor = cssColor("checkboxHoveredBorderColor")
  }
  normal = {
    fillColor =   cssColor("checkboxBgColor")
    borderColor = cssColor("checkboxBorderColor")
  }
  disabled = {
    fillColor =   cssColor("checkboxDisabledBgColor")
    borderColor = cssColor("checkboxDisabledBorderColor")
  }
}

let calcTextColor = @(sf) sf & S_ACTIVE ? 0xFFC0C0C0
  : sf & S_HOVER ? 0xFFFFFFFF
  : 0xFFA0A0A0

let calcBoxColor = @(sf) sf & S_ACTIVE ? checkboxBoxColor.active
  : sf & S_HOVER ? checkboxBoxColor.hover
  : checkboxBoxColor.normal

function calcCheckColor(sf, isCheck) {
  if (!isCheck) {
    if (sf & S_HOVER)
      return cssColor("checkboxCheckHoveredUncheckedColor")
    return 0
  }
  return sf & S_ACTIVE ? cssColor("checkboxCheckPushedColor")
    : sf & S_HOVER ? cssColor("checkboxCheckHoveredColor")
    : cssColor("checkboxCheckColor")
}

let mkBackground = @(stateFlags) @() {
  watch = stateFlags
  size = FLEX
  rendObj = ROBJ_SOLID
  color = stateFlags.get() & S_HOVER ? 0xFF3A474F
   : 0
}

let mkCheckComp = @(stateFlags, state) @() {
  watch = [stateFlags, state]
  size = boxSize
  rendObj = ROBJ_IMAGE
  image =  Picture($"ui/gameuiskin#check.svg:{boxSize[0]}:{boxSize[1]}:P")
  color = calcCheckColor(stateFlags.get(), state.get())
}

let mkBox = @(stateFlags, state) @() {
  watch = stateFlags
  size = boxSize
  rendObj = ROBJ_BOX
  borderWidth = hdpx(1)
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = mkCheckComp(stateFlags, state)
}.__update(calcBoxColor(stateFlags.get()))

function mkLabel(stateFlags, params) {
  return @() {
    watch = stateFlags
    rendObj = ROBJ_TEXT
    color = calcTextColor(stateFlags.get())
    font = fontsState.get("normal")
    behavior = Behaviors.Marquee
    speed = hdpx(40)
    delay = 0.3
    scrollOnHover = true
  }.__update(params)
}

function mkImage(stateFlags, image) {
  return @() {
    watch = stateFlags
    size = boxSize
    rendObj = ROBJ_IMAGE
    color = calcTextColor(stateFlags.get())
    image = image == "" ? null : image
  }
}

function mkCheckbox(state, labelTextParams = {}, params = {}) {
  let stateFlags = Watched(0)
  let { setValue = @(v) state.set(v), image = null } = params
  function onClick(){
    setValue(!state.get())
    playSound(state.get() ? "check" : "uncheck")
  }
  return {
    behavior = Behaviors.Button
    onElemState = @(sf) stateFlags.set(sf)
    onClick
    children = [
      mkBackground(stateFlags)
      {
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        gap = checkboxGap
        padding = checkboxPadding
        children = [
          image != null ? mkImage(stateFlags, image) : null
          mkLabel(stateFlags, labelTextParams)
          mkBox(stateFlags, state)
        ]
      }
    ]
  }.__update(params?.override ?? {})
}

let mkFormCheckPic = @() Picture($"ui/gameuiskin#check.svg:{formBoxSize}:{formBoxSize}:K")


function formCheckBox(sf, isChecked, isEnabled, checkPic, checkOvr = null) {
  let markColor = isEnabled ? calcCheckColor(sf, isChecked)
    : isChecked ? formDisabledCheckColor
    : 0
  return {
    size = formBoxSize
    rendObj = ROBJ_BOX
    borderWidth = formBorder
    children = markColor == 0 ? null
      : { size = FLEX, rendObj = ROBJ_IMAGE, image = checkPic, keepAspect = KEEP_ASPECT_FIT, color = markColor }
          .__update(checkOvr ?? {})
  }.__update(isEnabled ? calcBoxColor(sf) : checkboxBoxColor.disabled)
}

function mkFormCheckbox(p, state, onChange) {
  let { id, text, isEnabled = null, font = fontsState.get("small"), color = cssColor("commonTextColor"),
    width = FLEX, hotkey = null } = p
  let textW = type(text) == "string" ? null : text
  let stateFlags = Watched(0)
  let checkPic = mkFormCheckPic()
  let hint = hotkey == null ? null
    : mkImageCompByDargKey(hotkey, null, { height = cssConst("buttonIconHeight"), vplace = ALIGN_CENTER })
  let hotkeys = hotkey == null ? null : [[$"^{hotkey}"]]
  let focusFrame = mkFocusFrame()
  let rowSize = width == SIZE_TO_CONTENT ? FLEX_V : FLEX
  return function() {
    let enabled = isEnabled?.get() ?? true
    let isChecked = state.get()
    return {
      watch = [stateFlags, state, isEnabled, textW, showConsoleButtons]
      key = id
      size = [width, formRowH]
      behavior = enabled ? Behaviors.Button : null
      hotkeys = enabled ? hotkeys : null
      onElemState = @(s) stateFlags.set(s)
      function onClick() {
        playSound(isChecked ? "uncheck" : "check")
        onChange(id, !isChecked)
      }
      children = [
        {
          size = rowSize
          flow = FLOW_HORIZONTAL
          gap = formGap
          valign = ALIGN_CENTER
          children = [
            formCheckBox(stateFlags.get(), isChecked, enabled, checkPic, daguiCheckOvr).__update({ margin = formBoxMargin })
            hint != null && showConsoleButtons.get() ? hint : null
            {
              size = width == SIZE_TO_CONTENT ? SIZE_TO_CONTENT : FLEX_H
              rendObj = ROBJ_TEXTAREA
              behavior = Behaviors.TextArea
              font
              color = enabled ? color : formDisabledTextColor
              text = textW?.get() ?? text
            }
          ]
        }
        showConsoleButtons.get() && (stateFlags.get() & S_HOVER) != 0 ? focusFrame : null
      ]
    }
  }
}

function mkSideCheckbox(p, state, onChange) {
  let { id, text, font = fontsState.get("normal") } = p
  let stateFlags = Watched(0)
  let checkPic = mkFormCheckPic()
  let focusFrame = mkFocusFrame()
  return function() {
    let sf = stateFlags.get()
    let isChecked = state.get()
    let isLit = (sf & (S_HOVER | S_KB_FOCUS)) != 0
    return {
      watch = [stateFlags, state, showConsoleButtons]
      key = id
      size = [SIZE_TO_CONTENT, sideRowH]
      rendObj = ROBJ_SOLID
      color = isLit ? sideLitBgColor : 0
      behavior = Behaviors.Button
      onElemState = @(s) stateFlags.set(s)
      function onClick() {
        playSound(isChecked ? "uncheck" : "check")
        onChange(id, !isChecked)
      }
      children = [
        {
          size = FLEX_V
          padding = [0, sidePad]
          flow = FLOW_HORIZONTAL
          gap = sideGap
          valign = ALIGN_CENTER
          children = [
            { rendObj = ROBJ_TEXT, font, text, color = isLit ? sideLitTextColor : sideTextColor }
            formCheckBox(sf, isChecked, true, checkPic)
          ]
        }
        showConsoleButtons.get() && (sf & S_HOVER) != 0 ? focusFrame : null
      ]
    }
  }
}

return freeze({
  mkCheckbox
  mkFormCheckbox
  formCheckBox
  mkFormCheckPic
  formCheckBoxSize = formBoxSize
  daguiCheckOvr
  mkSideCheckbox
})
