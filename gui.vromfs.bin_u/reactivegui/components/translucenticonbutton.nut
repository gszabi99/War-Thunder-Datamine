


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
import "%rGui/style/cssColor.nut" as cssColor

let soundWt = require_optional("sound_wt")
let btnSize = cssConst("buttonHeight")
let iconSize = cssConst("cIco")
let dpPx = cssConst("dp")
let iconPos = freeze(array(2, ((btnSize - iconSize) / 2.0 + 0.5).tointeger()))
let fills = freeze([cssColor("buttonColorTranslucent"), cssColor("buttonColorTranslucentHover"),
  cssColor("buttonColorTranslucentPushed")])
let iconColors = freeze([cssColor("buttonHeaderTextColor"), cssColor("hoverMenuButtonColor"),
  cssColor("pushedMenuButtonColor")])
const borderColor = cssColor("buttonBorderColor")

function translucentIconButton(p) {
  let { key, image, tooltip, onHover = null, margin = 0, iconRotate = 0 } = p
  let iconTransform = iconRotate == 0 ? null : { rotate = iconRotate }
  function onClick() {
    soundWt?.playSound("click")
    p.onClick()
  }
  let sf = Watched(0)
  let hint = withHint(sf, key, @() tooltip)
  function onElemState(s) {
    hint(s)
    onHover?((s & S_HOVER) != 0)
  }
  let hideHint = tooltipDetach(sf, key)
  function onDetach() {
    hideHint()
    if ((sf.get() & S_HOVER) != 0)
      onHover?(false)
    sf.set(0)
  }
  let pic = Picture($"{pictureName(image)}:{iconSize}:{iconSize}:K")
  return function() {
    let s = sf.get()
    let state = (s & S_ACTIVE) != 0 ? 2 : (s & S_HOVER) != 0 ? 1 : 0
    return {
      watch = sf
      key
      size = btnSize
      margin
      rendObj = ROBJ_SOLID
      color = fills[state]
      behavior = Behaviors.Button
      stopHover = true
      onElemState
      onDetach
      onClick
      children = [
        { size = FLEX, rendObj = ROBJ_FRAME, borderWidth = dpPx, color = state == 0 ? borderColor : fills[state] }
        { size = iconSize, pos = iconPos, rendObj = ROBJ_IMAGE, image = pic, color = iconColors[state],
          transform = iconTransform }
      ]
    }
  }
}

return translucentIconButton
