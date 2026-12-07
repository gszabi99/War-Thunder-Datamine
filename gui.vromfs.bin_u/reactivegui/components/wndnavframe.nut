










from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/text.nut" import mkText
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/blurPanel.nut" import wndBlurPanel
import "%rGui/components/navBar.nut" as mkNavBar
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontMedium = fontsState.get("medium")

let framePadding = cssConst("framePadding")
let frameTopPadding = cssConst("frameTopPadding")
let defNavBarH = cssConst("frameFooterHeight")
let headerH = cssConst("frameHeaderHeight")
let headerTextPad = cssConst("frameHeaderPadding")
let headerPad = cssConst("frameHeaderPad")
let closeBtnH = cssConst("buttonCloseHeight")

function wndNavFrame(p) {
  let { title = "", width, content, onClose, navLeft = [], navMiddle = [], navRight = [], pos = null,
    height = SIZE_TO_CONTENT, topShare = null, navBarH = defNavBarH, headerLeft = null, headerRight = null,
    hasBlur = true, closeHotkey = null, onBackdropClick = null, frameOvr = {}, isModal = true } = p
  let hasNavBar = navLeft.len() + navMiddle.len() + navRight.len() > 0
  let titleW = type(title) == "string" ? null : title
  let frame = {
    
    behavior = isModal && onBackdropClick != null ? Behaviors.Button : null
    skipDirPadNav = true
    size = [width, height]
    pos
    hplace = pos == null ? ALIGN_CENTER : null
    vplace = pos == null ? ALIGN_CENTER : null
    
    padding = [frameTopPadding, 0, hasNavBar ? navBarH : framePadding, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkTransparentBgColor
    children = [
      {
        size = [FLEX, headerH]
        pos = [0, -frameTopPadding]
        rendObj = ROBJ_SOLID
        color = cssColors.frameHeaderBackgroundColor
        valign = ALIGN_CENTER
        children = [
          headerLeft ?? @() {
            watch = titleW
            margin = [0, 0, 0, headerTextPad]
            children = mkText(titleW?.get() ?? title, fontMedium, cssColors.activeTextColor)
          }
          headerRight == null ? null
            : { size = [SIZE_TO_CONTENT, closeBtnH], hplace = ALIGN_RIGHT, vplace = ALIGN_TOP,
                pos = [-closeBtnH - headerPad, headerPad], flow = FLOW_HORIZONTAL, gap = framePadding,
                valign = ALIGN_CENTER, children = headerRight }
          closeButton(onClose, closeHotkey)
        ]
      }
      {
        size = [FLEX, height == SIZE_TO_CONTENT ? SIZE_TO_CONTENT : FLEX]
        padding = [0, framePadding]
        children = [
          content
          !hasNavBar ? null
            : mkNavBar({ navLeft, navMiddle, navRight, height = navBarH, hasSeparator = true })
                .__update({ key = "wndNavBar", vplace = ALIGN_BOTTOM, pos = [0, navBarH] })
        ]
      }
    ]
  }.__update(frameOvr)
  if (!isModal)
    return frame
  return {
    size = FLEX
    behavior = Behaviors.Button
    skipDirPadNav = true
    stopMouse = true
    stopHotkeys = true
    
    onClick = onBackdropClick == null ? null : @(evt = null) (evt?.button ?? 0) == 0 ? onBackdropClick() : null
    children = [
      hasBlur ? wndBlurPanel : null
      topShare == null || pos != null ? frame
        : { size = FLEX, flow = FLOW_VERTICAL, children = [{ size = flex(topShare) }, frame, { size = flex(1 - topShare) }] }
    ]
  }
}

return wndNavFrame
