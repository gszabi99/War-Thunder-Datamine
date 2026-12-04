from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, constText, roundPx
from "%rGui/components/commonBg.nut" import commonBg, mkPattern
from "%rGui/components/battleButtonView.nut" import battleButtonBg, mkBattleButtonText
from "%rGui/components/text.nut" import mkText
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/login/loginFrame.nut" import centerPos, mkMenuLink, mkPlate, titleLogo, companyLogo, mkTopBarBg, bottomPanel
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/navButtons.nut" as mkNavButtons
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
from "%appGlobals/login/loginScreenState.nut" import loginScreen, loginItemW, setLoginItem, isShownItem,
  HIDDEN_BY_DEFAULT
from "eventbus" import eventbus_send
from "sound_wt" import playSound
from "math" import floor
from "%sqstd/platform.nut" import is_steam_deck
from "guiScriptUtils" import is_steam_big_picture
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors



const SHADE_COLOR = 0x91020509
const RED_LIGHT_COLOR = 0x00550000
const HELP_LINE_COLOR = 0xFFFFFFFF

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")

let pct = @(size, percent) roundPx(size * percent / 100.0)

let screenW = px("sw")
let screenH = px("sh")
let bwPx = cssConst("bw")
let bhPx = cssConst("bh")
let topBarH = cssConst("topBarHeight")
let bottomBarH = cssConst("bottomBarHeight")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let btnH = cssConst("navBarBattleButtonHeight")
let btnImgPadding = cssConst("buttonImgPadding")
let btnTextPadding = cssConst("buttonTextPadding")
let btnPadding = [btnImgPadding, btnTextPadding]
let hintSize = cssConst("cIco")
let editH = px("@cIco + 2@buttonImgPadding")

let colX = px("@bw + 10%@rw")
let colW = px("0.35*@sf")
let plateW = pct(colW, 90)
let plateX = centerPos(colW, plateW)
let logoPlateH = pct(screenH, 20)
let mainH = pct(screenH, 65)
let mainPadX = px("4@dp")
let mainInnerW = plateW - 2 * mainPadX - 2 * blockInterval
let formW = mainInnerW - px("0.03@scrn_tgt")
let innerX = colX + plateX + mainPadX + blockInterval
let formX = innerX + centerPos(mainInnerW, formW)
let helpX = colX + colW + px("70@sf/@pf")
let helpW = px("400@sf/@pf")
let normalTextH = calc_str_box("A", { font = fontNormal })[1]

let isHelpShownW = Computed(@() loginScreen.get().isHelpShown)
let shardItemsW = Computed(@() loginScreen.get().shardItems)
let langsW = Computed(@() loginScreen.get().langs)
let versionTextW = Computed(@() loginScreen.get().versionText)
let focusSeqW = keepref(Computed(@() loginScreen.get().focusSeq))

let sendAction = @(action, params = {}) eventbus_send("loginScreen.action", params.__merge({ action }))

function changeValue(id, value) {
  setLoginItem(id, "value", value)
  sendAction("changed", { id })
}

let withBg = @(bg, content, ovr = {}) { children = [].extend(commonBg(bg), [content]) }.__update(ovr)

function mkLink(id, text, action) {
  let item = loginItemW(id)
  let link = mkMenuLink(text, @() sendAction(action))
  return @() {
    watch = item
    children = !isShownItem(id, item.get()) ? null : link
  }
}

function mkButtonContent(hint, content) {
  let isHintShown = hint != null
  return {
    size = FLEX
    padding = btnPadding
    flow = FLOW_HORIZONTAL
    halign = isHintShown ? ALIGN_LEFT : ALIGN_CENTER
    gap = btnImgPadding
    children = [hint, content]
  }
}

function battleButtonView(text, isEnabled, sf, size, hint) {
  let shownSf = isEnabled ? sf : 0
  return battleButtonBg(isEnabled, shownSf, size)
    .append(mkButtonContent(hint, mkBattleButtonText(text, isEnabled, shownSf)))
}

function plainButtonView(text, isEnabled, sf, size, hint) {
  let [w, h] = size
  let isHover = isEnabled && (sf & S_HOVER) != 0
  let isPushed = isEnabled && (sf & S_ACTIVE) != 0
  let state = !isEnabled ? "Disabled" : isPushed ? "Pushed" : isHover ? "Hover" : ""
  return [].extend(
    commonBg({ bgcolor = cssColors[$"buttonColor{state}"], border = true, borderColor = cssColors[$"buttonBorderColor{state}"] }),
    [
      mkPattern("#ui/gameuiskin#pattern_bright_texture", [w - 2 * btnTextPadding, h - 2 * btnImgPadding],
        { pos = [btnTextPadding, btnImgPadding] })
      mkButtonContent(hint,
        mkText(text, fontNormal, cssColors[$"buttonFontColor{state}"], { vplace = ALIGN_CENTER })
      )
    ])
}

let btnSize = [mainInnerW, btnH]

function mkStyledButton(id, text, action, mkButtonView, hotkey, ovr = {}) {
  let sf = Watched(0)
  let item = loginItemW(id)
  let hotkeys = [[$"^{hotkey}"]]
  let hintParams = { height = hintSize, vplace = ALIGN_CENTER }
  return @() {
    watch = [sf, item, showConsoleButtons]
    size = FLEX_H
    children = !isShownItem(id, item.get()) ? null : {
      key = id
      size = btnSize
      behavior = Behaviors.Button
      hotkeys
      onElemState = @(s) sf.set(s)
      onClick = function() {
        if (!(item.get()?.enabled ?? true))
          return
        playSound("click")
        sendAction(action)
      }
      children = mkButtonView(text, item.get()?.enabled ?? true, sf.get(), btnSize,
        showConsoleButtons.get() ? mkImageCompByDargKey(hotkey, null, hintParams) : null)
    }.__update(ovr)
  }
}

let signInBtn = mkStyledButton("login_action_button", loc("msgbox/btn_signIn"), "ok",
  battleButtonView, "J:X")

let guestBtn = mkStyledButton("guest_login_action_button", loc("mainmenu/loginWithGuest"), "guest",
  plainButtonView, "J:LT", { margin = [0, 0, blockInterval, 0] })

const NAV_ACTIONS = {
  steam_login_action_button = "steam"
  sso_login_action_button = "sso"
}
let { textButton, linkButton } = mkNavButtons(loginItemW, @(id) sendAction(NAV_ACTIONS[id]), HIDDEN_BY_DEFAULT)

let ssoBtn = linkButton("sso_login_action_button", loc("mainmenu/loginWithSso"),
  { size = btnSize, margin = [blockInterval, 0, blockInterval, 0], hotkey = "J:RB", minWidth = mainInnerW })

let steamBtn = textButton("steam_login_action_button", loc("mainmenu/loginWithSteam"), "J:LB",
  { size = btnSize, margin = [blockInterval, 0, blockInterval, 0], minWidth = mainInnerW, visualStyle = "secondary" })

let tabOrder = ["loginbox_username", "loginbox_password"]
let focusedEditId = Watched(null)

function applyFocus() {
  let { focusId } = loginScreen.get()
  if (tabOrder.contains(focusId))
    set_kb_focus(focusId)
}

focusSeqW.subscribe(@(_) gui_scene.resetTimeout(0.01, applyFocus))

function focusNextEdit() {
  let idx = tabOrder.indexof(focusedEditId.get()) ?? -1
  set_kb_focus(tabOrder[(idx + 1) % tabOrder.len()])
}

let editSize = [FLEX, editH]

function mkEditBox(id, isPassword, returnAction) {
  let item = loginItemW(id)
  return editBox({
      id
      password = isPassword
      imeOnFocus = isPassword && (is_steam_deck || is_steam_big_picture())
      inputType = isPassword ? null : "mail"
      title = loc(isPassword ? "mainmenu/password" : "mainmenu/login")
      warning = Computed(@() item.get()?.warning ?? false)
      tooltip = @() item.get()?.warning ? loc("tooltip/invalidEmail/possibly") : null
      onFocus = @() focusedEditId.set(id)
      onBlur = @() focusedEditId.set(null)
      onCancel = @(_) sendAction("exit")
      onReturn = @(_) sendAction(returnAction)
    },
    Computed(@() item.get()?.value ?? ""), changeValue, editSize)
}

let editLabel = @(text) mkText(text, fontNormal, cssColors.commonTextColor, { padding = [0, 0, 0, 5] })

let usernameBox = mkEditBox("loginbox_username", false, "usernameEnter")
let passwordBox = mkEditBox("loginbox_password", true, "passwordEnter")

let capsItem = loginItemW("loginbox_password_caps_indicator")
let layoutItem = loginItemW("loginbox_password_layout_indicator")
let capsText = mkText(loc("mainmenu/password/capslock"), fontSmall, cssColors.warningTextColor)
let layoutTextPadding = [0, 0, 0, blockInterval]
let keyboardIndicator = @() {
  watch = [capsItem, layoutItem]
  hplace = ALIGN_RIGHT
  flow = FLOW_HORIZONTAL
  children = [
    !isShownItem("loginbox_password_caps_indicator", capsItem.get()) ? null : capsText
    mkText(layoutItem.get()?.value ?? "", fontSmall, cssColors.commonTextColor, { padding = layoutTextPadding })
  ]
}

function mkCheckbox(id, textId, locId, topMargin = 0) {
  let item = loginItemW(id)
  let textItem = textId == null ? null : loginItemW(textId)
  let box = mkFormCheckbox({
      id
      text = textItem == null ? loc(locId) : Computed(@() textItem.get()?.value ?? loc(locId))
      isEnabled = Computed(@() item.get()?.enabled ?? true)
    },
    Computed(@() item.get()?.value ?? false), changeValue)
  let margin = [topMargin, 0, 0, 0]
  return @() !isShownItem(id, item.get()) ? { watch = item }
    : { watch = item, size = FLEX_H, margin, children = box }
}

let shardItem = loginItemW("sharding_block")
let shardListItem = loginItemW("sharding_list")
let shardIdx = Computed(@() shardListItem.get()?.value ?? 0)
let shardLabel = editLabel(loc("mainmenu/server"))
let shardComboSize = [pct(formW, 60), cssConst("baseTrHeight") - px("4@dp")]
let shardRow = {
  size = [pct(formW, 90), SIZE_TO_CONTENT]
  margin = [px("0.02@scrn_tgt"), 0, 0, 0]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = px("0.032@scrn_tgt")
}

let shardSelector = @() {
  watch = [shardItem, shardItemsW]
  children = !isShownItem("sharding_block", shardItem.get()) ? null
    : shardRow.__merge({
        children = [shardLabel,
          comboBox({ id = "sharding_list", options = shardItemsW.get() }, shardIdx, changeValue, shardComboSize)]
      })
}

let checkTopMargin = px("0.015@scrn_tgt")
let checkboxesBlock = {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    mkCheckbox("loginbox_remote_comp", null, "options/remote_device")
    mkCheckbox("loginbox_code_remember_this_device", null, "options/remember_cur_device")
    mkCheckbox("loginbox_autosave_login", null, "mainmenu/saveLogin", px("0.02@scrn_tgt"))
    mkCheckbox("loginbox_autosave_password", "loginbox_autosave_password_text", "mainmenu/savePassword",
      checkTopMargin)
    mkCheckbox("loginbox_disable_ssl_cert", null, "mainmenu/disableSSLCert", checkTopMargin)
    mkCheckbox("loginbox_autologin", null, "options/auto_login", checkTopMargin)
    { margin = [px("0.01@scrn_tgt"), 0, 0, 0], children = mkLink("btn_recovery_link", loc("msgbox/btn_recovery"), "forgetPassword") }
    shardSelector
  ]
}

let mkHelpBox = @(text, width, ovr) withBg({ bgcolor = cssColors.frameBackgroundColor, border = true, borderColor = cssColors.frameBorderColor },
  {
    size = [width == null ? SIZE_TO_CONTENT : FLEX, SIZE_TO_CONTENT]
    padding = blockInterval + px("10@sf/@pf")
    children = {
      size = [width == null ? SIZE_TO_CONTENT : FLEX, SIZE_TO_CONTENT]
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      font = fontNormal
      color = cssColors.commonTextColor
      text = text
    }
  },
  { size = [width ?? SIZE_TO_CONTENT, SIZE_TO_CONTENT], vplace = ALIGN_CENTER }.__update(ovr))

let helpLineW = px("@helpLineWidth")
let helpDotSize = px("5@dp")
let helpShadowOffs = px("1@helpLineShadowOffset")
let helpShadowColor = cssColorToInt(constText("helpLineShadowColor"))


function mkHelpLink(startX, endX, anchorTop, anchorH) {
  let lineY = anchorTop + floor(anchorH / 2.0 - helpLineW / 2.0).tointeger()
  let dotX = roundPx(endX - helpDotSize / 2.0)
  let dotY = roundPx(lineY + helpLineW / 2.0 - helpDotSize / 2.0)
  let line = @(offs, color) { pos = [startX + offs, lineY + offs], size = [dotX + helpDotSize - startX, helpLineW],
    rendObj = ROBJ_SOLID, color }
  
  return [
    line(helpShadowOffs, helpShadowColor)
    line(0, HELP_LINE_COLOR)
    { pos = [dotX, dotY], size = helpDotSize, rendObj = ROBJ_SOLID, color = HELP_LINE_COLOR }
  ]
}

let credentialsH = 2 * editH + normalTextH

let credentialsHelpView = [
  mkHelpBox(loc("login/seems_registered_help"), helpW, { key = "loginbox_help", pos = [helpX - formX, 0], minHeight = credentialsH })
].extend(
  mkHelpLink(formW, helpX - formX, 0, editH),
  mkHelpLink(formW, helpX - formX, editH + normalTextH, editH))

let mkHelpShown = @(view) @() { watch = isHelpShownW, size = FLEX, children = isHelpShownW.get() ? view : null }
let credentialsHelp = mkHelpShown(credentialsHelpView)

let credentialsBlock = {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    editLabel(loc("mainmenu/login"))
    {
      size = FLEX_H
      children = [
        {
          size = FLEX_H
          flow = FLOW_VERTICAL
          children = [usernameBox, editLabel(loc("mainmenu/password")), passwordBox]
        }
        credentialsHelp
      ]
    }
    { size = FLEX_H, margin = [px("8@sf/@pf"), 0, 0, 0], children = keyboardIndicator }
  ]
}

let signInHelpView = [mkHelpBox(loc("login/signin_help"), null, { pos = [helpX - innerX, 0] })]
  .extend(mkHelpLink(mainInnerW, helpX - innerX, 0, btnH))

let signInHelp = mkHelpShown(signInHelpView)

let existingAccountContent = {
  key = "existing_account_block"
  size = FLEX_H
  flow = FLOW_VERTICAL
  padding = [0, 0, 2 * framePadding, 0]
  onAttach = @() gui_scene.resetTimeout(0.01, applyFocus)
  children = [
    {
      size = [formW, SIZE_TO_CONTENT]
      hplace = ALIGN_CENTER
      flow = FLOW_VERTICAL
      children = [credentialsBlock, checkboxesBlock]
    }
    steamBtn
    { size = FLEX_H, margin = [blockInterval, 0, 0, 0], children = [signInBtn, signInHelp] }
    ssoBtn
  ]
}

let frameBg = { bgcolor = cssColors.frameBackgroundColor, border = true, borderColor = cssColors.frameBorderColor }

let mainFrame = withBg(frameBg, {
  size = FLEX_H
  padding = blockInterval
  flow = FLOW_VERTICAL
  children = [existingAccountContent, guestBtn]
}, { key = "main_panel_frame", size = FLEX_H })

let linksItem = loginItemW("links_block")
let linksList = {
  pos = [px("0.015@scrn_tgt"), 0]
  flow = FLOW_VERTICAL
  children = [
    { margin = [px("0.015@scrn_tgt"), 0, 0, 0], children = mkLink("btn_signUp_link", loc("mainmenu/signUp"), "signUp") }
    mkLink("btn_faq_link", loc("mainmenu/faq"), "faq")
    mkLink("btn_support_link", loc("mainmenu/support"), "support")
  ]
}
let linksFrame = withBg(frameBg, @() {
  watch = linksItem
  size = FLEX
  padding = blockInterval
  children = isShownItem("links_block", linksItem.get()) ? linksList : null
}, { size = FLEX, margin = [blockInterval, 0, 0, 0] })

let versionTextH = px("0.03@scrn_tgt")
let versionText = {
  pos = [px("0.02@scrn_tgt"), logoPlateH - versionTextH]
  size = [SIZE_TO_CONTENT, versionTextH]
  valign = ALIGN_CENTER
  children = @() { watch = versionTextW, rendObj = ROBJ_TEXT, font = fontSmall, color = cssColors.commonTextColor,
    text = versionTextW.get() }
}

let redLight = @(y, h, isFlipped) {
  pos = [centerPos(colW, 3 * colW), y]
  size = [3 * colW, h]
  rendObj = ROBJ_IMAGE
  image = Picture("ui/gameuiskin#top_bar_light")
  color = RED_LIGHT_COLOR
  flipY = isFlipped
}

let shade = @(y, h) { pos = [0, y], size = [colW, h], rendObj = ROBJ_SOLID, color = SHADE_COLOR }

let bottomPlateH = pct(screenH, 15)
let leftColumn = @() {
  pos = [colX, 0]
  size = [colW, screenH]
  children = [
    shade(topBarH, screenH - topBarH - bottomBarH)
    redLight(0, topBarH, true)
    shade(0, topBarH)
    { pos = [plateX, -4], children = [mkPlate(plateW, logoPlateH, titleLogo), versionText] }
    {
      pos = [plateX, logoPlateH]
      size = [plateW, mainH]
      padding = [0, mainPadX]
      flow = FLOW_VERTICAL
      children = [mainFrame, linksFrame]
    }
    redLight(screenH - bottomBarH, bottomBarH, false)
    shade(screenH - bottomBarH, bottomBarH)
    { pos = [plateX, pct(screenH, 85) + 4], children = mkPlate(plateW, bottomPlateH, companyLogo) }
  ]
}

let langSelectorItem = loginItemW("language_selector")
let langLabelItem = loginItemW("label_language")
let langLabelOvr = { margin = [0, px("@sIco/4"), 0, px("@sIco/8")] }
let onLanguage = @(_, idx) sendAction("language", { langId = langsW.get()[idx].id })
let langSelector = @() {
  watch = [langSelectorItem, langLabelItem, langsW]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = !isShownItem("language_selector", langSelectorItem.get()) ? null : [
    mkText(langLabelItem.get()?.value ?? "", fontNormal, cssColors.commonTextColor, langLabelOvr)
    comboBox({ id = "language", options = langsW.get(), hotkey = "J:Y" }, null, onLanguage)
  ]
}

let topPanel = @() {
  size = [FLEX, topBarH]
  children = mkTopBarBg().append({
    pos = [-bwPx, bhPx]
    hplace = ALIGN_RIGHT
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [langSelector, closeButton(@() sendAction("exit"))]
  })
}

let bugDisclaimerItem = loginItemW("browser_bug_disclaimer")
let bugDisclaimerW = px("0.8sw - 0.8*@sf")
let bugDisclaimerPanel = {
  size = FLEX_H
  vplace = ALIGN_CENTER
  padding = [px("0.01sh"), px("0.005sw"), px("0.02sh"), px("0.005sw")]
  rendObj = ROBJ_SOLID
  color = cssColors.shadeBackgroundColor4
  children = {
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    font = fontNormal
    color = cssColors.warningTextColor
    text = loc("browser_bug_disclaimer")
  }
}
let bugDisclaimerPos = [centerPos(screenW, bugDisclaimerW), pct(screenH, 83) - bhPx]
let bugDisclaimerSize = [bugDisclaimerW, 0]
let bugDisclaimer = @() {
  watch = bugDisclaimerItem
  pos = bugDisclaimerPos
  size = bugDisclaimerSize
  children = isShownItem("browser_bug_disclaimer", bugDisclaimerItem.get()) ? bugDisclaimerPanel : null
}

return {
  size = [screenW, screenH]
  hotkeys = [["Tab", focusNextEdit]]
  children = [topPanel, bottomPanel, leftColumn, bugDisclaimer]
}
