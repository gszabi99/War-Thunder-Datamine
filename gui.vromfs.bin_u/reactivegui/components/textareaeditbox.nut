


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("small")
let dpPx = cssConst("dp")

let padding = [px("10@sf/@pf"), px("8@sf/@pf"), px("8@sf/@pf"), px("17@sf/@pf")]
let focusLine = freeze({
  size = [FLEX, 2 * dpPx]
  vplace = ALIGN_BOTTOM
  rendObj = ROBJ_SOLID
  color = cssColors.editboxFgColorFocus
})

function textAreaEditBox(p, text, onChangeCb, size) {
  let { id = null, maxLen = null } = p
  let elemSf = Watched(0)
  let inputStatic = freeze({
    key = id
    size = FLEX
    rendObj = ROBJ_TEXTAREA
    behavior = [Behaviors.TextAreaEdit, Behaviors.WheelScroll]
    editableText = EditableText(text)
    font
    maxChars = maxLen
    imeOnFocus = true
    onElemState = @(s) elemSf.set(s)
    onChange = @(etext) onChangeCb(id, etext.text)
  })
  let input = @() {
    ...inputStatic
    watch = elemSf
    color = (elemSf.get() & (S_KB_FOCUS | S_HOVER)) != 0 ? cssColors.activeTextColor : cssColors.commonTextColor
  }
  let inputBox = { size = FLEX, padding, clipChildren = true, children = input }
  let focusFrame = mkFocusFrame()
  return function() {
    let isFocused = (elemSf.get() & S_KB_FOCUS) != 0
    let isPadHover = !isFocused && (elemSf.get() & S_HOVER) != 0 && showConsoleButtons.get()
    return {
      watch = [elemSf, showConsoleButtons]
      size
      rendObj = ROBJ_BOX
      fillColor = isFocused ? cssColors.editboxColorFocus : cssColors.editboxColor
      borderColor = isFocused ? cssColors.editboxBorderColorFocus : cssColors.editboxBorderColor
      borderWidth = dpPx
      children = [
        isFocused ? focusLine : null
        inputBox
        isPadHover ? focusFrame : null
      ]
    }
  }
}

return textAreaEditBox
