from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/blurPanel.nut" import blurPanel
from "%rGui/login/loginFrame.nut" import mkMenuLink
from "%appGlobals/login/twoStepState.nut" import twoStepScreen, setTwoStepField
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors



const CODE_LEN = 6
const CODE_ID = "loginbox_code"
const STATUS_KEY = "twoStepStatus"

let fontNormal = fontsState.get("normal")
let fontNormalBold = fontsState.get("normalBold")
let fontMedium = fontsState.get("medium")
let fontSmall = fontsState.get("small")
let fontBigBold = fontsState.get("bigBold")
let blockInterval = cssConst("blockInterval")
let wndSize = [cssConst("twoStepLoginBgrImgWidth"), cssConst("twoStepLoginBgrImgHeight")]
let wndInnerW = wndSize[0] - 2 * blockInterval
let wndInnerH = wndSize[1] - 2 * blockInterval
let authImageSize = [cssConst("twoStepLoginImgWidth"), cssConst("twoStepLoginImgHeight")]
let authImagePos = [(0.77 * wndInnerW - authImageSize[0] / 2).tointeger(), (wndInnerH - authImageSize[1]) / 2]
let formW = (0.4 * wndInnerW).tointeger()
let formPos = [(0.14 * wndInnerW).tointeger(), 0]
let inputSize = [px("290@sf/@pf"), px("60@sf/@pf")]

function mkTwoStepWindow(state, setField, onAction) {
  let code = Computed(@() state.get().code)
  let isRememberDevice = Computed(@() state.get().isRememberDevice)
  let curTime = Computed(@() state.get().curTime)
  let authImage = Computed(@() state.get().authImage)
  let hasRestoreLink = Computed(@() state.get().hasRestoreLink)
  let statusText = Computed(@() state.get().statusText)
  let title = Computed(@() state.get().isWrongCode
    ? "".concat(loc("mainmenu/2step/wrongCode"), loc("ui/colon"), curTime.get())
    : loc("mainmenu/2step/confirmSign"))
  let titleColor = Computed(@() state.get().isWrongCode ? cssColors.badTextColor : cssColors.commonTextColor)
  let codeBox = editBox({ id = CODE_ID, maxLen = CODE_LEN, charMask = "1234567890", inputType = "num", font = fontBigBold,
      halign = ALIGN_CENTER, onReturn = @(_) onAction("onSubmit"), onCancel = @(_) onAction("goBack") },
    code, @(_, value) setField("code", value), inputSize)
  let statusSf = Watched(0)
  let onStatusState = withHint(statusSf, STATUS_KEY, @() loc("mainmenu/2stepVerifCode/tooltip"))
  let onStatusDetach = tooltipDetach(statusSf, STATUS_KEY)
  let statusLine = @() {
    watch = statusText
    key = STATUS_KEY
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = const [Behaviors.TextArea, Behaviors.Button]
    skipDirPadNav = true
    onElemState = onStatusState
    onDetach = onStatusDetach
    font = fontNormal
    color = cssColors.commonTextColor
    text = statusText.get()
  }
  let rememberBox = mkFormCheckbox({ id = "twoStepRemember", text = loc("options/remember_cur_device") },
    isRememberDevice, @(_, value) setField("isRememberDevice", value))
  let rememberHotkeys = [["^J:Y", @() setField("isRememberDevice", !isRememberDevice.get())]]
  let submitBtn = button({ id = "twoStepSubmit", hotkey = "J:X", size = inputSize, minWidth = inputSize[0], margin = 0,
    bgColor = cssColors.buttonGPColor,
    content = @(_sf, _isEnabled, color) mkText(loc("msgbox/btn_confirm"), fontNormalBold, color, const { vplace = ALIGN_CENTER })
  }, @() onAction("onSubmit"))
  let restoreLink = mkMenuLink(loc("mainmenu/2step/lostAccess"), @() onAction("onRestoreLink"))
  let troublesLink = mkMenuLink(loc("mainmenu/2step/signInTroubles"), @() onAction("onTroublesLink"))
  let bgImage = Picture("ui/images/two_step_form_bg")
  let caption = mkText(loc("mainmenu/2step/EnhancedProtection"), fontNormal, cssColors.commonTextColor)
  let closeBtn = closeButton(@() onAction("goBack"))

  let form = {
    pos = formPos
    size = [formW, SIZE_TO_CONTENT]
    vplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    gap = blockInterval
    children = [
      @() {
        watch = [title, titleColor]
        size = FLEX_H
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        font = fontMedium
        color = titleColor.get()
        text = title.get()
      }
      statusLine
      codeBox
      { size = FLEX_H, hotkeys = rememberHotkeys, children = rememberBox }
      submitBtn
    ]
  }

  let bottomRow = @() {
    watch = [hasRestoreLink, curTime]
    size = FLEX_H
    vplace = ALIGN_BOTTOM
    children = [
      {
        flow = FLOW_HORIZONTAL
        gap = 2 * blockInterval
        children = [hasRestoreLink.get() ? restoreLink : null, troublesLink]
      }
      mkText(curTime.get(), fontSmall, cssColors.commonTextColor, const { hplace = ALIGN_RIGHT })
    ]
  }

  return @() {
    watch = authImage
    key = "twoStepWindow"
    size = wndSize
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    padding = blockInterval
    rendObj = ROBJ_IMAGE
    image = bgImage
    children = [
      caption
      authImage.get() == "" ? null : {
        pos = authImagePos
        size = authImageSize
        rendObj = ROBJ_IMAGE
        keepAspect = KEEP_ASPECT_FIT
        image = Picture(authImage.get())
      }
      form
      bottomRow
      closeBtn
    ]
  }
}

let sendAction = @(action) eventbus_send("twoStep.action", { action })

return freeze({
  mkTwoStepWindow
  
  twoStepScreenComp = @() {
    size = FLEX
    stopMouse = true
    stopHotkeys = true
    onAttach = @() gui_scene.resetTimeout(0.01, @() set_kb_focus(CODE_ID))
    children = [
      blurPanel
      mkTwoStepWindow(twoStepScreen, setTwoStepField, sendAction) 
    ]
  }
})
