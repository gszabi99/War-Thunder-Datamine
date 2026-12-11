










from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "sound_wt" import playSound
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, pictureName, mkIconPicture
from "%rGui/components/avatar.nut" import mkAvatarImage
from "%rGui/components/popupMenu.nut" import mkPopupMenuArrow
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/components/button.nut" as button
from "%appGlobals/clientState/touchScreen.nut" import useTouchscreen
from "%rGui/squads/squadWidget.nut" import mkSquadWidget
import "%rGui/chat/voiceChat.nut" as voiceChat
from "%rGui/components/commonBg.nut" import commonBg, winkAnimations
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach, withHoverTooltip
from "%appGlobals/squads/squadWidgetState.nut" import squadWidgetView
from "%rGui/login/loginFrame.nut" import mkPlate
from "%appGlobals/gamercard/gamercardState.nut" import gamercardView, gamercardCounters, topMenuRightView
from "%rGui/gamercard/topMenu.nut" import mkTopMenuSections
import "%rGui/hud/dlDataStat.nut" as dlDataStat
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let fontTiny = fontsState.get("tiny")

let screenW = px("sw")
let screenH = px("sh")
let bwVr = px("1@bwInVr")
let bhVr = px("1@bhInVr")
let bhPx = cssConst("bh")
let rwPx = px("1@rw")
let bwPx = cssConst("bw")
let dpPx = cssConst("dp")
let topBarH = cssConst("topBarHeight")
let btnH = cssConst("bigButtonHeight")
let btnW = cssConst("buttonCloseHeight")
let gcH = cssConst("gamercardHeight")
let iconSize = cssConst("cIco")
let btnGap = cssConst("gcButtonsInterval")
let sepH = roundPx(btnH * 0.5)
let toBattlePlaceW = cssConst("gcToBattleButtonPlaceWidth")
let buttonsTop = cssConst("topGamercardButtonsPos")
let darkLineH = cssConst("topGamercardDarkLineHeight")
let blockGap = cssConst("blockInterval")
let textPad = cssConst("bigButtonTextPadding")
let bottomPanelH = cssConst("bottomMenuPanelHeight")
let bottomGcW = cssConst("bottomGcWidth")
let voiceChatW = fpx(400)
let talkListW = cssConst("gamercardVoiceChatWidth")
const TALK_ROWS = 2 
let talkRowH = gcH / TALK_ROWS
let idleIconSize = freeze([cssConst("voiceChatBaseIconWidth"), cssConst("voiceChatBaseIconHeight")])
let talkIconSize = freeze([cssConst("voiceChatSmallIconWidth"), cssConst("voiceChatSmallIconHeight")])
let shadeH = px("1@topBarHeight + 0.015@sf - 1@bhInVr")
let shadeLineH = px("0.02@sf")
let shadeLinePos = $"0, {roundPx(shadeLineH * 0.25)}, 0, 0"
let logoPlateW = cssConst("titleLogoPlateWidth")
let logoPlateH = cssConst("titleLogoPlateHeight")
let plateW = cssConst("titleLogoFullWidth")
let plateH = cssConst("titleLogoFullHeight")
let logoTop = px("1@titleLogoSafeareaOffsetTop")
let rankBlockH = px("0.025@sf")
let moneyTextMinW = px("0.05@sf")
let moneyIconMargin = freeze([0, 0, 0, px("5@sf/@pf")])
let moneyPadding = freeze([0, textPad, 0, 0])
let headerBtnH = cssConst("buttonHeight")
let headerBtnMargin = cssConst("buttonMargin")
let headerSepW = cssConst("gcSeparatorSize")
let headerSepX = px("0.5@gcButtonsInterval") + headerSepW / 2
let infoLeft = cssConst("offsetBetweenScreenAndAirinfo")
let infoW = px("50%sw - 1@offsetBetweenScreenAndAirinfo - 0.5@titleLogoPlateWidth")
let progressSize = freeze([FLEX, px("3@sf/@pf")])
let profilePadding = freeze([0, textPad])
let alertSize = px("22/720@sf")
let bonusCornerSize = px("22@sf/@pf")
let markerSize = freeze([cssConst("markerWidth"), cssConst("markerHeight")])
let waitIconW = cssConst("waitIconWidth")
let glowSize = roundPx(1.1 * btnH)
const SHADE_COLOR = 0x90000000
const SHADE_LINE_COLOR = 0x90909090
const SEPARATOR_COLOR = 0xFF383838
const ICON_COLOR = 0xFFE0E0E0
const HOVER_COLOR = 0xFFFFFFFF
const ICON_INACTIVE_COLOR = 0x211D1D1D
const TEXT_COLOR = 0xFFA0A0A0
const TEXT_INACTIVE_COLOR = 0x38232323
const INACTIVE_BG_COLOR = 0x22000000
const RED_LIGHT_COLOR = 0x00550000

const BONUS_CORNERS = [["hasBonusPersonal", "ui/gameuiskin#booster_green_corner"],
  ["hasBonusCommon", "ui/gameuiskin#booster_yellow_corner"]]

let sendAction = @(action) eventbus_send("gamercard.action", { action })

let buttonW = @(id) Computed(@() gamercardView.get()?.buttons[id] ?? { isShown = false, isActive = false })
let isShownW = Computed(@() gamercardView.get()?.isShown ?? false)

let iconColor = @(sf, isActive) !isActive ? ICON_INACTIVE_COLOR
  : (sf & S_HOVER) != 0 ? HOVER_COLOR
  : ICON_COLOR

let textColor = @(sf, isActive) !isActive ? TEXT_INACTIVE_COLOR
  : (sf & S_HOVER) != 0 ? HOVER_COLOR
  : TEXT_COLOR


let iconComp = @(pic, color, ovr = {}) {
  size = iconSize
  vplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  image = pic
  color
}.__update(ovr)


let separator = freeze({
  size = [dpPx, sepH]
  pos = [roundPx((btnGap + dpPx) / 2.0), 0]
  hplace = ALIGN_RIGHT
  vplace = ALIGN_CENTER
  rendObj = ROBJ_SOLID
  color = SEPARATOR_COLOR
})

let bottomIconLayout = freeze({ pos = [roundPx(0.5 * (btnW - iconSize)), roundPx(0.5 * (btnH - iconSize))],
  hplace = ALIGN_LEFT, vplace = ALIGN_TOP })

let cornerText = @(text) mkText(text, fontTiny, cssColors.userlogColoredText, const { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM })

let cornerColor = @(sf, isActive) !isActive ? cssColors.buttonFontColorDisabled
  : (sf & S_ACTIVE) != 0 ? cssColors.buttonFontColorPushed
  : 0xFFFFFFFF


function mkBonusCorners(field) {
  let corners = BONUS_CORNERS.map(@(c) [c[0], Picture(c[1])])
  return @(color) @() {
    watch = gamercardView
    size = FLEX
    children = corners.map(@(c) (gamercardView.get()?[field][c[0]] ?? false)
      ? { size = bonusCornerSize, vplace = ALIGN_BOTTOM, rendObj = ROBJ_IMAGE, image = c[1], color, flipX = true }
      : null)
  }
}




function gcButton(p) {
  let { id, action = null, onAction = null, content, tooltip = null, width = btnW, hasSeparator = false,
    bonusField = null, skipDirPadNav = false, badge = null } = p
  let stateW = p?.stateW ?? buttonW(id)
  let sf = Watched(0)
  let corners = bonusField == null ? null : mkBonusCorners(bonusField)
  let onElemState = tooltip == null ? @(s) sf.set(s) : withHint(sf, id, tooltip)
  let hideTooltip = tooltip == null ? null : tooltipDetach(sf, id)
  function onDetach() {
    hideTooltip?()
    sf.set(0)
  }
  return function() {
    let { isShown, isActive } = stateW.get()
    if (!isShown)
      return { watch = stateW }
    let flags = sf.get()
    return {
      watch = [stateW, sf]
      key = id
      size = [width, btnH]
      behavior = Behaviors.Button
      skipDirPadNav
      onElemState
      onDetach
      onClick = !isActive ? null : function() {
        playSound("click")
        if (onAction != null)
          onAction()
        else
          sendAction(action)
      }
      rendObj = ROBJ_SOLID
      
      color = !isActive ? INACTIVE_BG_COLOR
        : (flags & S_ACTIVE) != 0 ? cssColors.menuButtonColorPushed
        : (flags & S_HOVER) != 0 ? cssColors.menuButtonColorHover
        : 0
      children = [content(flags, isActive), corners?(cornerColor(flags, isActive)), hasSeparator ? separator : null,
        badge]
    }
  }
}


function imageButton(p) {
  let { image, saturateW = null } = p
  let pic = mkIconPicture(image, iconSize)
  return gcButton(p.__merge({
    content = function(sf, isActive) {
      let color = iconColor(sf, isActive)
      return @() {
        watch = saturateW
        size = FLEX
        halign = ALIGN_CENTER
        children = iconComp(pic, color, { picSaturate = (saturateW?.get() ?? true) ? 1.0 : 0.0 })
      }
    }
  }))
}


function mkFreeExpDiscount() {
  let hasDiscountW = Computed(@() gamercardView.get()?.freeExp.hasDiscount ?? false)
  let key = "gcFreeExpDiscount"
  let onHover = withHoverTooltip(key, @() { content = loc("discount/notification") })
  let mark = { key, size = markerSize, pos = [0, markerSize[1]], hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM,
    rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#discount_icon_up.svg", markerSize[0], markerSize[1]),
    color = cssColors.discountBGColor, behavior = Behaviors.Button, eventPassThrough = true, skipDirPadNav = true,
    onHover, onDetach = @() onHover(false) }
  return @() { watch = hasDiscountW, size = FLEX, children = hasDiscountW.get() ? mark : null }
}


function mkRewardsPopup() {
  let hasRewardsW = Computed(@() (gamercardView.get()?.buttons.gc_manual_unlocks_unseen.isShown ?? false)
    && gamercardCounters.get().hasUnseenRewards)
  let popup = {
    pos = [0, btnH + 2 * dpPx]
    hplace = ALIGN_CENTER
    rendObj = ROBJ_SOLID
    color = cssColors.frameBackgroundColor
    children = [
      {
        
        padding = const [1, 0, 0, 0]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          iconComp(mkIconPicture("#ui/gameuiskin#new_icon.svg", iconSize), 0xFFFFFFFF)
          mkText(loc("mainmenu/rewardsNotCollected"), fontNormal, cssColors.commonTextColor)
        ]
      }
      
      { size = FLEX, rendObj = ROBJ_FRAME, color = cssColors.frameBorderColor, borderWidth = dpPx }
      mkPopupMenuArrow(false)
    ]
  }
  return @() { watch = hasRewardsW, size = FLEX, children = hasRewardsW.get() ? popup : null }
}

function mkBackButton(onBack, skipDirPadNav) {
  let pic = mkIconPicture("#ui/gameuiskin#back.svg", iconSize)
  return gcButton({ id = "gc_nav_back", onAction = onBack, width = SIZE_TO_CONTENT, skipDirPadNav,
    stateW = Watched(const { isShown = true, isActive = true })
    content = @(sf, _) {
      size = FLEX_V
      flow = FLOW_HORIZONTAL
      gap = blockGap
      valign = ALIGN_CENTER
      padding = [0, textPad]
      children = [
        iconComp(pic, (sf & S_ACTIVE) != 0 ? cssColors.buttonFontColorPushed : 0xFFFFFFFF)
        mkText(loc("mainmenu/btnBack"), fontNormal,
          (sf & S_HOVER) != 0 ? cssColors.menuButtonTextColorHover : cssColors.menuButtonTextColor)
      ]
    }
  })
}


function mkQueueInfo() {
  let textW = Computed(@() gamercardCounters.get().queueText)
  let spinner = mkSpinner({ height = waitIconW })
  return @() {
    watch = textW
    pos = [-infoLeft, topBarH]
    hplace = ALIGN_RIGHT
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = textW.get() == "" ? null : [mkText(textW.get(), fontNormal, cssColors.activeTextColor), spinner]
  }
}


function newStateButton(p, images, isNewW, countW = null) {
  let [pic, newPic] = images.map(@(image) mkIconPicture(image, iconSize))
  let glow = { size = glowSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = Picture("ui/gameuiskin#mail_new_glow"),
    color = cssColors.textureGlowColor, animations = winkAnimations }
  return gcButton(p.__merge({
    content = function(sf, isActive) {
      let color = iconColor(sf, isActive)
      return @() {
        watch = [isNewW, countW]
        size = FLEX
        halign = ALIGN_CENTER
        children = [
          iconComp(isNewW.get() ? newPic : pic, isNewW.get() ? cssColors.textureGlowColor : color, bottomIconLayout)
          isNewW.get() ? glow : null
          countW?.get() ? cornerText(countW.get().tostring()) : null
        ]
      }
    }
  }))
}


function moneyButton(p) {
  let { image, field, hasBonus = false } = p
  let pic = mkIconPicture(image, iconSize)
  let textW = Computed(@() gamercardView.get()?[field].text ?? "")
  return gcButton(p.__merge({ hasSeparator = true, width = SIZE_TO_CONTENT, bonusField = hasBonus ? field : null,
    tooltip = @() gamercardView.get()?[field].tooltip
    content = function(sf, isActive) {
      let color = textColor(sf, isActive)
      let icon = iconComp(pic, iconColor(sf, isActive), { margin = moneyIconMargin })
      return @() {
        watch = textW
        size = FLEX_V
        flow = FLOW_HORIZONTAL
        gap = blockGap
        valign = ALIGN_CENTER
        padding = moneyPadding
        children = [icon, mkText(textW.get(), fontNormal, color, { minWidth = moneyTextMinW })]
      }
    }
  }))
}


let gcBtnLine = freeze({ size = [headerSepW, headerBtnH / 2], pos = [headerSepX, 0], hplace = ALIGN_RIGHT,
  vplace = ALIGN_CENTER, rendObj = ROBJ_SOLID, color = SEPARATOR_COLOR })
let chapterSeparator = freeze({ size = [dpPx, headerBtnH], pos = [dpPx, 0], hplace = ALIGN_RIGHT, rendObj = ROBJ_SOLID,
  color = cssColors.separatorBlockColor })


function balanceButton(id, action, image, valueField, sepLine, hasBonus = false) {
  let pic = mkIconPicture(image, iconSize)
  let textW = Computed(@() gamercardView.get()?[valueField].text ?? "")
  let isEnabled = Computed(@() gamercardView.get()?.buttons[id].isActive ?? false)
  let sf = Watched(0)
  let corners = hasBonus ? mkBonusCorners(valueField) : null
  function content(flags, isOn, color) {
    
    let iconTint = !isOn ? cssColors.menuButtonTextColorDisabled
      : (flags & S_ACTIVE) != 0 ? cssColors.menuButtonTextColorPushed
      : (flags & S_HOVER) != 0 ? cssColors.activeImageColor
      : 0xFFFFFFFF
    let icon = { size = iconSize, rendObj = ROBJ_IMAGE, image = pic, color = iconTint }
    return @() {
      watch = textW
      size = FLEX_V
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        icon
        
        { margin = [0, blockGap - dpPx, 0, dpPx], padding = const [1, 0, 0, 0], minWidth = moneyTextMinW,
          rendObj = ROBJ_TEXT, font = fontNormal, color, text = textW.get() }
      ]
    }
  }
  return {
    children = [
      button({ id, visualStyle = "noFrame", isEnabled, minWidth = 0, margin = 0, content, stateFlags = sf,
        tooltip = @() gamercardView.get()?[valueField].tooltip }, @() sendAction(action))
      corners == null ? null
        : @() { watch = [sf, isEnabled], size = [FLEX, headerBtnH], children = corners(cornerColor(sf.get(), isEnabled.get())) }
      sepLine
    ]
  }
}

let mkHeaderBalance = @(sepLine = gcBtnLine) {
  padding = headerBtnMargin
  gap = headerBtnMargin
  flow = FLOW_HORIZONTAL
  children = [
    balanceButton("gc_warpoints", "warpoints", "#ui/gameuiskin#shop_warpoints.svg", "balance", sepLine, true)
    balanceButton("gc_eagles", "eagles", "#ui/gameuiskin#shop_warpoints_premium.svg", "gold", sepLine)
  ]
}

function mkAvatar() {
  let avatarW = Computed(@() gamercardView.get()?.avatar)
  return @() mkAvatarImage(avatarW.get(), iconSize).__update({ watch = avatarW, vplace = ALIGN_CENTER })
}

function mkRankBlock() {
  let rankW = Computed(@() gamercardView.get()?.rank ?? "")
  let prestigeW = Computed(@() gamercardView.get()?.prestigeImage ?? "")
  let progressW = Computed(@() gamercardView.get()?.rankProgress)
  let progressSf = Watched(0)
  let onProgressState = withHint(progressSf, "gc_rankProgress", @() progressW.get()?.tooltip)
  let hideProgressHint = tooltipDetach(progressSf, "gc_rankProgress")
  let prestigePos = [0, roundPx((rankBlockH - iconSize) / 2.0)]
  
  return {
    size = [SIZE_TO_CONTENT, rankBlockH]
    vplace = ALIGN_TOP
    pos = [0, roundPx((btnH - rankBlockH) / 2.0)]
    children = [
      @() {
        watch = [rankW, prestigeW]
        size = [SIZE_TO_CONTENT, rankBlockH]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        hplace = ALIGN_CENTER
        children = [
          mkText(rankW.get(), fontNormal, cssColors.activeTextColor),
          prestigeW.get() == "" ? null
            : { size = iconSize, margin = [0, 0, 0, dpPx], vplace = ALIGN_TOP, pos = prestigePos,
                rendObj = ROBJ_IMAGE, image = Picture(pictureName(prestigeW.get())) }
        ]
      }
      @() {
        watch = progressW
        key = "gc_rankProgress"
        size = progressSize
        pos = [0, rankBlockH]
        
        behavior = Behaviors.Button
        eventPassThrough = true
        skipDirPadNav = true
        onElemState = onProgressState
        onDetach = hideProgressHint
        rendObj = (progressW.get()?.isShown ?? false) ? ROBJ_SOLID : null
        color = cssColors.cardProgressBGColor
        children = !(progressW.get()?.isShown ?? false) ? null : {
          size = [pw(progressW.get().value / 10.0), FLEX]
          rendObj = ROBJ_SOLID
          color = cssColors.cardProgressFGColor
        }
      }
    ]
  }
}

function mkProfileButton(skipDirPadNav) {
  let avatar = mkAvatar()
  let rankBlock = mkRankBlock()
  let nameW = Computed(@() gamercardView.get()?.name ?? "")
  return gcButton({ id = "gc_profile", action = "profile", width = SIZE_TO_CONTENT, skipDirPadNav,
    tooltip = @() gamercardView.get()?.profileTooltip, badge = mkRewardsPopup()
    content = function(sf, isActive) {
      let color = textColor(sf, isActive)
      return @() {
        watch = nameW
        size = FLEX_V
        flow = FLOW_HORIZONTAL
        gap = blockGap
        valign = ALIGN_CENTER
        padding = profilePadding
        children = [avatar, rankBlock, mkText(nameW.get(), fontNormal, color)]
      }
    }
  })
}

function mkClanButton(skipDirPadNav) {
  let alertIcon = iconComp(mkIconPicture("#ui/gameuiskin#new_icon.svg", alertSize), HOVER_COLOR, { size = alertSize })
  let clanTagW = Computed(@() gamercardView.get()?.clanTag ?? "")
  let hasAlertW = Computed(@() gamercardCounters.get().hasClanAlert)
  return gcButton({ id = "gc_clanTag", action = "clan", width = SIZE_TO_CONTENT, hasSeparator = true, skipDirPadNav,
    tooltip = @() loc("mainmenu/btnClanCard")
    content = function(sf, isActive) {
      
      let color = isActive ? textColor(sf, isActive) : TEXT_COLOR
      return @() {
        watch = [clanTagW, hasAlertW]
        size = FLEX_V
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          hasAlertW.get() ? alertIcon : null
          mkText(clanTagW.get(), fontNormal, color, { minWidth = btnH })
        ]
      }
    }
  })
}

function mkPremiumButton(skipDirPadNav) {
  let imageW = Computed(@() gamercardView.get()?.premium.image ?? "#ui/gameuiskin#sub_premium_noactive.svg")
  return gcButton({ id = "gc_PremiumAccount", action = "premium", hasSeparator = true, skipDirPadNav,
    tooltip = @() gamercardView.get()?.premium.tooltip
    content = function(sf, isActive) {
      let color = iconColor(sf, isActive)
      return @() {
        watch = imageW
        size = FLEX
        halign = ALIGN_CENTER
        children = iconComp(mkIconPicture(imageW.get(), iconSize), color)
      }
    }
  })
}

function mkLogoPlate() {
  let logoW = Computed(@() gamercardView.get()?.titleLogo ?? "")
  let plate = mkPlate(plateW, plateH, @(size) @() {
    watch = logoW
    size
    valign = ALIGN_BOTTOM
    children = { size = [logoPlateW, logoPlateH], rendObj = ROBJ_IMAGE, image = Picture(logoW.get()) }
  })
  return { size = [plateW, plateH], pos = [0, logoTop], children = plate }
}


function mkBarHalf(isLeft) {
  let lightPic = Picture("ui/gameuiskin#top_bar_light")
  return {
    size = FLEX
    clipChildren = true
    children = [].extend(commonBg({ image = "#ui/gameuiskin#top_bar", repeat = "expand", position = "1, 6, 1, 2" }), [{
      size = [logoPlateW, topBarH]
      pos = [isLeft ? logoPlateW / 2 : -logoPlateW / 2, 0]
      hplace = isLeft ? ALIGN_RIGHT : ALIGN_LEFT
      rendObj = ROBJ_IMAGE
      image = lightPic
      color = RED_LIGHT_COLOR
      flipY = true
    }])
  }
}

let mkShadeLine = @(pos) {
  pos
  size = [FLEX, shadeLineH]
  children = commonBg({ image = "#ui/gameuiskin#optionlist_background_top", repeat = "expand",
    bgcolor = SHADE_LINE_COLOR, position = shadeLinePos })
}

let gcHalfW = cssConst("topGcPanelWidth")

let mkHolder = @(children, isLeft) {
  pos = isLeft
          ? [roundPx(rwPx / 2.0 - toBattlePlaceW / 2.0) - gcHalfW, 0]
          : [roundPx(rwPx / 2.0 + toBattlePlaceW / 2.0), 0]
  size = [gcHalfW, gcH]
  halign = isLeft ? ALIGN_RIGHT : ALIGN_LEFT
  children = {
    size = isLeft ? [SIZE_TO_CONTENT, FLEX] : [pw(100), ph(100)]
    flow = FLOW_HORIZONTAL
    gap = btnGap
    padding = [0, isLeft ? btnGap + dpPx : 0, 0, btnGap]
    children
  }
}

let mkTitle = @(title) title == null ? null : @() {
  watch = title
  size = FLEX_H
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  font = fontSmall
  color = cssColors.activeTextColor
  text = title.get()
}

function mkGamercardTop(p = {}) {
  let { title = null, leftInfo = null, rightInfo = null, skipDirPadNav = false, onBack = null } = p
  let parts = [
    {
      pos = [bwVr, bhVr]
      size = [screenW - 2 * bwVr, shadeH]
      flow = FLOW_VERTICAL
      children = [{ size = [FLEX, shadeH - shadeLineH], rendObj = ROBJ_SOLID, color = SHADE_COLOR }, mkShadeLine(null)]
    }
    { size = [screenW, bhPx - bhVr], rendObj = ROBJ_SOLID, color = cssColors.gameModeColor }
    {
      pos = [bwVr, bhPx - darkLineH]
      size = [screenW - 2 * bwVr, topBarH - bhPx + darkLineH]
      flow = FLOW_HORIZONTAL
      children = [mkBarHalf(true), mkLogoPlate(), mkBarHalf(false)]
    }
    {
      pos = [infoLeft, topBarH + 2 * dpPx]
      size = [infoW, SIZE_TO_CONTENT]
      flow = FLOW_VERTICAL
      children = [mkTitle(title), leftInfo]
    }
    rightInfo == null ? null : { pos = [-bwPx, topBarH], hplace = ALIGN_RIGHT, children = rightInfo }
    mkQueueInfo()
    {
      pos = [bwPx, buttonsTop]
      size = [rwPx, gcH]
      children = [
        onBack == null || !useTouchscreen ? null
          
          : { pos = [roundPx((rwPx - screenW) / 2.0) + infoLeft + btnGap, 0], children = mkBackButton(onBack, skipDirPadNav) }
        mkHolder([mkClanButton(skipDirPadNav), mkProfileButton(skipDirPadNav)], true)
        mkHolder([
          moneyButton({ id = "gc_warpoints", action = "warpoints", image = "#ui/gameuiskin#shop_warpoints.svg", field = "balance",
            hasBonus = true, skipDirPadNav })
          moneyButton({ id = "gc_eagles", action = "eagles", image = "#ui/gameuiskin#shop_warpoints_premium.svg", field = "gold",
            skipDirPadNav })
          imageButton({ id = "gc_free_exp", action = "freeExp", image = "#ui/gameuiskin#convert_xp.svg", hasSeparator = true,
            bonusField = "freeExp", tooltip = @() gamercardView.get()?.freeExp.tooltip, skipDirPadNav,
            badge = mkFreeExpDiscount() })
          mkPremiumButton(skipDirPadNav)
          imageButton({ id = "gc_BattlePassProgress", action = "battlePass", image = "#ui/gameuiskin#item_type_bp.svg",
            tooltip = @() loc("battlePass/btn_buy"), saturateW = Computed(@() gamercardView.get()?.hasBattlePass ?? false),
            skipDirPadNav })
          { size = [flex(), ph(100)] }
          mkTopMenuSections(topMenuRightView, { separator, skipDirPadNav, gap = btnGap })
        ], false)
      ]
    }
  ]
  return {
    size = [screenW, topBarH]
    children = @() { watch = isShownW, size = FLEX, children = isShownW.get() ? parts : null }
  }
}

function mkContactsButton(skipDirPadNav) {
  let pic = mkIconPicture("#ui/gameuiskin#friends.svg", iconSize)
  let onlineW = Computed(@() gamercardView.get()?.friendsOnline ?? "")
  return gcButton({ id = "gc_contacts", action = "contacts", tooltip = @() gamercardView.get()?.contactsTooltip, skipDirPadNav,
    content = function(sf, isActive) {
      let icon = iconComp(pic, iconColor(sf, isActive), bottomIconLayout)
      return @() { watch = onlineW, size = FLEX, halign = ALIGN_CENTER, children = [icon, cornerText(onlineW.get())] }
    }
  })
}


let voipIcon = @(pic, size, color) { size, rendObj = ROBJ_IMAGE, image = pic, color }
let talkSeparator = freeze({ size = [dpPx, bottomPanelH - 6 * dpPx], vplace = ALIGN_CENTER, margin = [0, textPad],
  rendObj = ROBJ_SOLID, color = cssColors.black })



function mkClanTalkList() {
  let talkersW = Computed(@() squadWidgetView.get()?.clanTalkers)
  let idlePic = mkIconPicture("#ui/gameuiskin#voip_status.svg", idleIconSize[0], idleIconSize[1])
  let talkPic = mkIconPicture("#ui/gameuiskin#voip_status.svg", talkIconSize[0], talkIconSize[1])
  let idleKey = "gcClanTalkIdle"
  let onIdleHover = withHoverTooltip(idleKey, @() { content = loc("clan/voice_chat/widget") })
  let idle = {
    key = idleKey
    size = [FLEX, roundPx(bottomPanelH / 2.0)]
    pos = [0, roundPx(bottomPanelH / 4.0)]
    behavior = Behaviors.Button
    
    eventPassThrough = true
    skipDirPadNav = true
    onHover = onIdleHover
    onDetach = @() onIdleHover(false)
    flow = FLOW_HORIZONTAL
    children = [
      voipIcon(idlePic, idleIconSize, cssColors.voiceChatIconMuteColor)
      mkText("...", fontNormal, cssColors.activeTextColor, { margin = [0, 0, 0, blockGap] })
    ]
  }
  let mkTalker = @(name) {
    size = [FLEX, talkRowH]
    children = [
      voipIcon(talkPic, talkIconSize, cssColors.voiceChatIconActiveColor)
      mkText(name, fontSmall, cssColors.activeTextColor, { pos = [talkIconSize[0] + blockGap, 0] })
    ]
  }
  return function() {
    let talkers = talkersW.get()
    return talkers == null ? { watch = talkersW } : {
      watch = talkersW
      size = FLEX_V
      flow = FLOW_HORIZONTAL
      children = [
        talkSeparator
        {
          size = [talkListW, FLEX]
          children = talkers.len() == 0 ? idle : {
            size = FLEX_H
            vplace = ALIGN_BOTTOM
            flow = FLOW_VERTICAL
            children = talkers.slice(-TALK_ROWS).map(mkTalker)
          }
        }
        talkSeparator
      ]
    }
  }
}

function mkGamercardBottom(p = {}) {
  let { width = bottomGcW, navPlace = null, presetsPlace = null, isClanOnly = false,
    showVoiceChat = true, skipDirPadNav = false } = p
  let versionW = Computed(@() gamercardView.get()?.versionText ?? "")
  let stripX = roundPx((screenW - 2 * bwVr - width) / 2.0)
  let parts = [
    {
      pos = [bwVr, screenH - bottomPanelH - bhPx]
      size = [screenW - 2 * bwVr, bottomPanelH]
      rendObj = ROBJ_SOLID
      color = cssColors.bottomBarBackgroundColor
      children = [
        { pos = [0, bottomPanelH], size = [FLEX, bhPx], rendObj = ROBJ_SOLID, color = cssColors.gameModeColor }
        mkShadeLine([0, bottomPanelH])
        
        !showVoiceChat || isClanOnly ? null
          : { pos = [stripX, 0], size = [voiceChatW, 0], valign = ALIGN_BOTTOM, children = voiceChat }
        {
          pos = [stripX, 0]
          size = [width, FLEX]
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          children = [
            
            {
              size = [FLEX, gcH]
              vplace = ALIGN_TOP
              children = [{ size = FLEX, padding = [0, gcH, 0, 0], children = navPlace },
                presetsPlace == null ? null : { size = FLEX, children = presetsPlace }]
            }
            showVoiceChat && isClanOnly ? mkClanTalkList() : null
            {
              size = [SIZE_TO_CONTENT, gcH]
              pos = [0, roundPx(0.5 * (bottomPanelH - gcH))]
              vplace = ALIGN_TOP
              flow = FLOW_HORIZONTAL
              
              valign = ALIGN_TOP
              children = [
                mkSquadWidget(skipDirPadNav)
                newStateButton({ id = "gc_invites_btn", action = "invites", tooltip = @() loc("mainmenu/invites"),
                    skipDirPadNav },
                  ["#ui/gameuiskin#invites.svg", "#ui/gameuiskin#invites_new.svg"],
                  Computed(@() gamercardCounters.get().hasNewInvites))
                mkContactsButton(skipDirPadNav)
                newStateButton({ id = "gc_chat_btn", action = "chat", tooltip = @() gamercardCounters.get().chatTooltip,
                    skipDirPadNav },
                  ["#ui/gameuiskin#chat.svg", "#ui/gameuiskin#chat_new.svg"],
                  Computed(@() gamercardCounters.get().newChatCount > 0), Computed(@() gamercardCounters.get().newChatCount))
                newStateButton({ id = "gc_userlog_btn", action = "userlog", tooltip = @() gamercardView.get()?.userlog.tooltip,
                    skipDirPadNav },
                  ["#ui/gameuiskin#mail.svg", "#ui/gameuiskin#mail_new.svg"],
                  Computed(@() gamercardView.get()?.userlog.isNew ?? false))
              ]
            }
          ]
        }
      ]
    }
    @() {
      watch = versionW
      size = [screenW, SIZE_TO_CONTENT]
      halign = ALIGN_RIGHT
      children = mkText(versionW.get(), fontSmall, cssColors.commonTextColor, p?.versionTextStyle ?? {})
    }
  ]
  return {
    size = [screenW, screenH]
    
    children = [@() { watch = isShownW, size = FLEX, children = isShownW.get() ? parts : null }, dlDataStat]
  }
}

return freeze({
  mkGamercardTop
  mkGamercardBottom
  mkHeaderBalance
  chapterSeparator
})
