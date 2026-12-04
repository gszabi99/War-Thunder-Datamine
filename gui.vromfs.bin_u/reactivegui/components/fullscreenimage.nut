

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys

const WND_KEY = "fullscreenImage"
const RESIZE_SEC = 0.2
let framePad = cssConst("imgFramePad")
let closeFullscreenImage = @() removeModalWindow(WND_KEY)

function fitSize(size) {
  let k = min(1.0, 0.9 * sw(100) / size[0], 0.9 * sh(100) / size[1])
  return [(size[0] * k).tointeger(), (size[1] * k).tointeger()]
}

let mkAnims = @(prop, from, to, onFinish = null) [
  { prop, from, to, duration = RESIZE_SEC, play = true, easing = OutQuad, onFinish }
  { prop, to = from, duration = RESIZE_SEC, playFadeOut = true, easing = InQuad }
]

function openFullscreenImage(image, fromRect, maxSize, onClosed = null) {
  if (fromRect == null || hasDaguiModalOverBattle.get())
    return
  function close() {
    if (!hasDaguiModalOverBattle.get() && closeFullscreenImage())
      onClosed?()
  }
  let [w, h] = fitSize(maxSize)
  let fromScale = [(fromRect.r - fromRect.l).tofloat() / w, (fromRect.b - fromRect.t).tofloat() / h]
  let fromShift = [(fromRect.l + fromRect.r) / 2 - sw(50), (fromRect.t + fromRect.b) / 2 - sh(50)]
  let isGrown = Watched(false)
  let closeBtn = closeButton(close, "")
  addModalWindow({
    key = WND_KEY
    hotkeys = null
    blockControls = true
    onClick = close
    waitForChildrenFadeOut = true
    children = [
      { ...wndBlurPanel, animations = mkAnims(AnimProp.opacity, 0.0, 1.0) }
      {
        key = "fullscreenImageFrame"
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        transform = {}
        animations = mkAnims(AnimProp.scale, fromScale, [1.0, 1.0], @() isGrown.set(true))
          .extend(mkAnims(AnimProp.translate, fromShift, [0, 0]))
        children = [
          { size = FLEX, children = commonBg({ image = "ui/gameuiskin#window_body", repeat = "expand", position = "6,6" }) }
          { size = [w, h], margin = framePad, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, image = Picture(image) }
          @() { watch = isGrown, hplace = ALIGN_RIGHT, children = isGrown.get() ? closeBtn : null }
        ]
      }
      mkBattleCloseKeys(close)
    ]
  })
}

return freeze({ openFullscreenImage, closeFullscreenImage })
