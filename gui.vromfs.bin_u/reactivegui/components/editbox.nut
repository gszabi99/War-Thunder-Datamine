





from "%rGui/globals/ui_library.nut" import *
from "%appGlobals/popups/battlePopupsState.nut" import hasDaguiPopup
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/tooltip.nut" import withHint
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("small")
let dpPx = cssConst("dp")
let padding = [px("5@sf/@pf"), px("8@sf/@pf")]

let focusLine = freeze({
  size = [FLEX, 2 * dpPx]
  vplace = ALIGN_BOTTOM
  rendObj = ROBJ_SOLID
  color = cssColors.editboxFgColorFocus
})

function editBox(p, state = null, onChangeCb = null, size = null) {
  let id = p?.id
  let text = state ?? Watched(p?.value ?? "")
  let elemSf = Watched(0)
  
  let boxSf = Watched(0)
  let inputKey = id ?? {}
  let isHovered = @() (boxSf.get() & S_HOVER) != 0
  let editHint = p?.editHint ?? ""
  let paddingInInput = p?.paddingInInput ?? false
  let inputPadding = paddingInInput ? padding : 0
  let layoutPadding = paddingInInput ? 0 : padding
  let { warning = null, tooltip = null, onCancel = null, onReturn = null, onHover = null } = p
  let onElemState = @(s) elemSf.set(s & S_KB_FOCUS)
  let setBoxSf = tooltip == null ? @(s) boxSf.set(s) : withHint(boxSf, id, tooltip, S_HOVER)
  function onBoxState(s) {
    let wasHovered = isHovered()
    setBoxSf(s & S_HOVER)
    if (((s & S_HOVER) != 0) != wasHovered)
      onHover?(!wasHovered)
  }
  
  function refreshHint(_) {
    let sf = boxSf.get()
    setBoxSf(sf & ~S_HOVER)
    setBoxSf(sf)
  }
  let onAttach = tooltip == null ? null : @() warning?.subscribe(refreshHint)
  function onDetach() {
    let sf = elemSf.get()
    if (tooltip != null)
      warning?.unsubscribe(refreshHint)
    elemSf.set(0)
    
    if ((sf & S_KB_FOCUS) != 0)
      p?.onBlur?()
  }
  let inputStatic = freeze({
    key = inputKey
    size = FLEX
    padding = inputPadding
    halign = p?.halign
    rendObj = ROBJ_TEXT
    behavior = Behaviors.TextInput
    skipDirPadNav = p?.skipDirPadNav
    valign = ALIGN_CENTER
    font = p?.font ?? font
    maxChars = p?.maxLen
    charMask = p?.charMask
    password = p?.password ? loc("password_mask_char", "*") : null
    inputType = p?.inputType
    title = p?.title
    onElemState
    onAttach
    onDetach
    onFocus = p?.onFocus
    onBlur = p?.onBlur
    function onChange(v) {
      if (state == null)
        text.set(v)
      onChangeCb?(id, v)
    }
    onEscape = onCancel == null ? null : @() hasDaguiPopup.get() ? null : onCancel(id)
    onReturn = @() onReturn?(id)
    onImeFinish = @(_) onReturn?(id)
    imeOnFocus = p?.imeOnFocus ?? false
  })
  let inputWatch = [text, elemSf, boxSf, warning]
  let input = @() {
    ...inputStatic
    watch = inputWatch
    color = warning?.get() ? cssColors.warningTextColor
      : (elemSf.get() & S_KB_FOCUS) != 0 || isHovered() ? cssColors.activeTextColor
      : cssColors.commonTextColor
    text = text.get()
  }
  let hint = mkText(editHint, font, cssColors.editboxHintColor, { vplace = ALIGN_CENTER, padding = inputPadding })
  let boxSize = size ?? [FLEX, cssConst("buttonHeight")]
  let focusFrame = mkFocusFrame()
  let onBoxClick = @() set_kb_focus(inputKey)
  let onBoxDetach = @() onBoxState(0)
  return function() {
    let isFocused = (elemSf.get() & S_KB_FOCUS) != 0
    let isPadHover = !isFocused && isHovered() && showConsoleButtons.get()
    return {
      watch = [text, elemSf, boxSf, warning, showConsoleButtons]
      size = boxSize
      behavior = Behaviors.Button
      skipDirPadNav = true
      onElemState = onBoxState
      onClick = onBoxClick
      onDetach = onBoxDetach
      rendObj = ROBJ_BOX
      fillColor = isFocused ? cssColors.editboxColorFocus : cssColors.editboxColor
      borderColor = warning?.get() ? cssColors.warningTextColor
        : isFocused ? cssColors.editboxBorderColorFocus
        : cssColors.editboxBorderColor
      borderWidth = dpPx
      children = [
        !isFocused ? null : focusLine
        {
          size = FLEX
          padding = layoutPadding
          children = [
            text.get() != "" || isFocused ? null : hint
            input
          ]
        }
        isPadHover ? focusFrame : null
      ]
    }
  }
}

return editBox
