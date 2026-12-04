


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
import "%rGui/style/cssColor.nut" as cssColor

let soundWt = require_optional("sound_wt")
let dpPx = cssConst("dp")
const normalColor = cssColor("buttonFontColor")

function tournamentButton(p) {
  let { key, size, onClick, hotkey = null, content } = p
  let hotkeys = hotkey == null ? null : [[$"^{hotkey}"]]
  let sf = Watched(0)
  function click() {
    soundWt?.playSound("click")
    onClick()
  }
  let focusFrame = mkFocusFrame()
  return function() {
    let isHover = (sf.get() & S_HOVER) != 0
    let color = isHover ? 0xFFFFFFFF : normalColor
    return { watch = [sf, showConsoleButtons], key, size, rendObj = ROBJ_FRAME, borderWidth = dpPx, color,
      behavior = Behaviors.Button, hotkeys, onElemState = @(s) sf.set(s), onDetach = @() sf.set(0), onClick = click,
      children = [content(sf.get(), color), isHover && showConsoleButtons.get() ? focusFrame : null] }
  }
}

return tournamentButton
