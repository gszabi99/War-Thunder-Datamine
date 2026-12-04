

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, pictureName
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

let font = fontsState.get("medium")
let height = cssConst("mainMenuButtonHeight")
let padding = freeze([px("3@sf/@pf"), px("40@sf/@pf")])
const STRIP_COLOR_HOVER = 0x48484848

let cursorNavAnchor = [elemw(50), elemh(80)]

let textColor = @(sf) (sf & S_ACTIVE) ? cssColors.pushedMenuButtonColor
  : (sf & S_HOVER) ? cssColors.hoverMenuButtonColor
  : cssColors.commonMenuButtonColor

function menuButton(p, onClickCb = null) {
  let stripImage = Picture(pictureName("#ui/gameuiskin#bottom_bar_straight"))
  let { id, text, margin = 0, onHover, xmbNode = null, onAttach = null } = p
  return watchElemState(@(sf) {
    key = id
    size = [FLEX, height]
    margin
    padding
    rendObj = ROBJ_IMAGE
    image = stripImage
    color = (sf & S_HOVER) ? STRIP_COLOR_HOVER : 0
    behavior = Behaviors.Button
    cursorNavAnchor
    xmbNode
    onAttach
    onHover = @(on) on ? onHover(id) : null
    function onClick() {
      soundWt?.playSound("click")
      onClickCb?()
    }
    children = mkText(text, font, textColor(sf), const { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  })
}

return menuButton
