from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade
from "%rGui/components/commonBg.nut" import mkPattern
from "%rGui/login/loginFrame.nut" import mkPlate, titleLogo, companyLogo, mkTopBarBg, bottomPanel
from "%appGlobals/login/loginScreenState.nut" import loginScreen
from "%appGlobals/login/platformLoginState.nut" import platformLogin
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/hints/hints.nut" as getHintContent
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors



let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let fontBigBold = fontsState.get("bigBold")
let screenH = px("sh")
let notifyW = px("50%sw")
let eulaHintMaxW = px("2/3sw")
let blockInterval = cssConst("blockInterval")
let hintSize = cssConst("cIco")
let authButtonH = cssConst("navBarBattleButtonHeight")
let eulaHintStyle = freeze({ font = fontNormal, color = cssColors.activeTextColor, place = "loadingHint",
  wrapWidth = eulaHintMaxW, imageSize = hintSize, smallImageSize = hintSize, rowValign = ALIGN_TOP })

let authButtonOvr = freeze({ vplace = ALIGN_CENTER }.__merge(hudHeaderShade))
let mkAuthContent = @(_sf, _isEnabled, color) mkText(loc("HUD_PRESS_A_CNT"), fontBigBold, color, authButtonOvr)
let mkAuthButton = @(action) button({ id = "platformLoginAuth", visualStyle = "noBgr", hotkey = JB.A,
  size = [SIZE_TO_CONTENT, authButtonH], content = mkAuthContent }, action)

let eulaHotkeys = const [["^J:Start"]]
let mkEulaButton = @(hintW, action) @() {
  watch = hintW
  key = "platformLoginEula"
  size = [eulaHintMaxW, SIZE_TO_CONTENT]
  minHeight = hintSize
  halign = ALIGN_CENTER
  behavior = Behaviors.Button
  hotkeys = eulaHotkeys
  onClick = action
  children = getHintContent(hintW.get(), eulaHintStyle)
}


let captionColors = freeze({ mainPlayerColor = 0xFFDDA339 })
let mkCaption = @(textW, color) @() {
  watch = textW
  children = textW.get() == "" ? null : {
    maxWidth = notifyW
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    font = fontNormal
    color
    colorTable = captionColors
    text = textW.get()
  }.__update(hudHeaderShade)
}


function mkAuthorizationBlock(state, onAuth, onEula) {
  let hasAuthW = Computed(@() state.get().hasAuthButton)
  let eulaHintW = Computed(@() state.get().eulaHint)
  let authButton = mkAuthButton(onAuth)
  let authKeyboard = [["^Space | Enter | NumEnter | J:X", onAuth]]
  let eulaButton = mkEulaButton(eulaHintW, onEula)
  return {
    size = [FLEX, 0.4 * screenH]
    vplace = ALIGN_BOTTOM
    flow = FLOW_VERTICAL
    gap = blockInterval
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = [
      mkCaption(Computed(@() state.get().userTag), cssColors.commonTextColor)
      @() hasAuthW.get() ? { watch = hasAuthW, hotkeys = authKeyboard, children = authButton } : { watch = hasAuthW }
      @() { watch = eulaHintW, children = eulaHintW.get() == "" ? null : eulaButton }
      mkCaption(Computed(@() state.get().warningText), cssColors.warningTextColor)
      mkCaption(Computed(@() state.get().notifyText), cssColors.commonTextColor)
    ]
  }
}

const RED_LIGHT_COLOR = 0x00550000

let logoScale = cssConst("loginLogoScale")
let bhPx = cssConst("bh")
let plateTopPad = (0.5 * bhPx).tointeger()
let plateSize = [256 * logoScale + 4 * cssConst("titleLogoShadePaddingW"),
  128 * logoScale + 4 * cssConst("titleLogoShadePaddingH") + plateTopPad]
let topBarH = cssConst("topBarHeight")
let barLineH = cssConst("topGamercardDarkLineHeight")
let barPos = [0, bhPx - barLineH]
let barSize = [FLEX, topBarH - bhPx + barLineH]
let plateOuterY = barPos[1] - plateTopPad
let platePad = cssConst("titleLogoPlatePadding")
let versionGap = px("0.02@scrn_tgt")
let versionTextW = Computed(@() loginScreen.get().versionText)

let mkPlateLogo = @(size) {
  pos = [0, plateTopPad]
  children = titleLogo([size[0], size[1] - plateTopPad])
}

let topPlate = @() {
  pos = [0, plateOuterY + platePad]
  hplace = ALIGN_CENTER
  children = [
    mkPlate(plateSize[0], plateSize[1], mkPlateLogo)
    @() { watch = versionTextW, pos = [plateSize[0] + platePad + versionGap, topBarH - platePad], rendObj = ROBJ_TEXT,
      font = fontSmall, color = cssColors.commonTextColor, text = versionTextW.get() }
  ]
}

let companyLogoSize = [cssConst("companyLogoW"), cssConst("companyLogoH")]
let companyLogoPad = [cssConst("companyLogoPadW"), cssConst("companyLogoPadH")]
let companyLogoPos = [-cssConst("bw") - companyLogoPad[0],
  screenH - cssConst("bh") - cssConst("bottomMenuPanelHeight") - companyLogoSize[1] - companyLogoPad[1]]
let companyLogoPlace = @() {
  pos = companyLogoPos
  hplace = ALIGN_RIGHT
  size = companyLogoSize
  children = companyLogo(companyLogoSize)
}

function topBar() {
  let [strip, bar] = mkTopBarBg()
  bar.children.append({
    size = [pw(50), FLEX]
    hplace = ALIGN_CENTER
    rendObj = ROBJ_IMAGE
    image = Picture("ui/gameuiskin#top_bar_light")
    color = RED_LIGHT_COLOR
  })
  return { size = [FLEX, topBarH], children = [strip, bar.__update({ pos = barPos, size = barSize })] }
}

let bottomPanelSize = [cssConst("swOrRwInVr"), cssConst("bottomMenuPanelHeight")]
let bottomPanelPos = [cssConst("bwInVr"), screenH - bhPx - bottomPanelSize[1]]
let bottomPattern = @() mkPattern("#ui/gameuiskin#pattern_bright_texture", bottomPanelSize, { pos = bottomPanelPos })


let platformLoginScreen = @() {
  size = FLEX
  children = [
    topBar
    topPlate
    bottomPanel
    bottomPattern
    companyLogoPlace
    mkAuthorizationBlock(platformLogin, @() eventbus_send("platformLogin.auth", {}), 
      @() eventbus_send("platformLogin.eula", {}))
  ]
}

return freeze({ platformLoginScreen, mkAuthorizationBlock })
