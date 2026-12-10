


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, fitTextArea, mkIconPicture
from "%rGui/components/tooltip.nut" import hoverHint
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/components/unseenIcon.nut" import mkUnseenIcon
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/userAvatar.nut" import mkAvatar
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let fontBigBold = fontsState.get("bigBold")
let px2 = px("2@sf/@pf")
let avatarSize = cssConst("avatarButtonSize")
let progressColumnW = px("308@sf/@pf")
let prestigeBoxSize = px("42@sf/@pf")
let prestigeIconSize = px("1.1@dIco")
let separatorMargin = px("14@sf/@pf")
let nameColumnW = prestigeBoxSize + px2 + 2 * separatorMargin + progressColumnW
let headerBgH = cssConst("maxAccountHeaderHeight")


let editIcon = "!#ui/images/profile/ic_change.svg"
let [editBigSize, editShadowBigSize, editSize, px4, px5] = [32, 34, 24, 4, 5].map(@(v) px($"{v}@sf/@pf"))
let dpPx = cssConst("dp")
let hintH = cssConst("buttonIconHeight")
let titleBtnMinW = roundPx(0.5 * cssConst("buttonWidth"))
let titlePadW = cssConst("buttonTextPadding")
let avatarBgBySf = freeze({ [0] = "ui/gameuiskin#header_button_", [S_HOVER] = "ui/gameuiskin#header_button_hover",
  [S_ACTIVE] = "ui/gameuiskin#header_button_active" })


let mkEditMark = @(size, shadowSize, pos, shadowPos) [
  { size = shadowSize, pos = shadowPos, rendObj = ROBJ_IMAGE, color = 0xFF000000,
    image = mkIconPicture(editIcon, shadowSize) }
  { size, pos, rendObj = ROBJ_IMAGE, image = mkIconPicture(editIcon, size) }
]

function mkAvatarBox(header) {
  let { avatar, frame = null, framesCount = null } = header
  return {
    size = avatarSize
    rendObj = ROBJ_IMAGE
    image = Picture("ui/gameuiskin#header_button_")
    children = mkAvatar(avatarSize, avatar?.image, frame, framesCount)
  }
}

function mkAvatarButton(header, onClick) {
  let { avatar, frame = null, framesCount = null, isEditMode = false, unseenAvatars = 0 } = header
  let focusFrame = mkFocusFrame()
  let hotkeys = [["^J:X"]]
  let pictures = avatarBgBySf.map(@(path) Picture(path))
  let avatarComp = mkAvatar(avatarSize, avatar?.image, frame, framesCount)
  let editMark = !isEditMode ? null
    : mkEditMark(editBigSize, editShadowBigSize, [avatarSize - editBigSize - px5, px5],
        [avatarSize - editShadowBigSize - px4, px4])
  let unseen = mkUnseenIcon(unseenAvatars, { pos = [4 * dpPx, 4 * dpPx] })
  return watchElemState(function(s) {
    let frameColor = (s & S_ACTIVE) != 0 ? cssColors.buttonBorderColorPushed
      : (s & S_HOVER) != 0 ? cssColors.buttonBorderColorHover
      : null
    return {
      watch = showConsoleButtons
      key = "profileAvatarButton"
      size = avatarSize
      behavior = Behaviors.Button
      onClick
      hotkeys
      sound = const { click = "click" }
      rendObj = ROBJ_IMAGE
      image = pictures[(s & S_ACTIVE) != 0 ? S_ACTIVE : s & S_HOVER]
      children = [
        avatarComp
        ...editMark
        showConsoleButtons.get()
          ? mkImageCompByDargKey("J:X", s, { height = hintH, hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM,
              pos = [-4 * dpPx, -4 * dpPx] })
          : null
        unseen
        showConsoleButtons.get() && (s & S_HOVER) != 0 ? focusFrame : null
        frameColor == null ? null
          : { size = avatarSize + 2 * dpPx, pos = [-dpPx, -dpPx], rendObj = ROBJ_FRAME,
              borderWidth = dpPx, color = frameColor }
      ]
    }
  })
}

function mkTitleButton(header, onClick) {
  let { title = "", isEditMode = false, unseenTitles = 0 } = header
  let label = mkText(title, fontNormal, cssColors.activeTextColor, const { vplace = ALIGN_CENTER })
  let titleBtn = button({ id = "profileTitleButton", content = @(_, __, ___) label, visualStyle = "noBgr", hotkey = "J:Y",
    minWidth = titleBtnMinW, margin = 0, hasFocusFrame = true, contentLeft = true }, onClick)
  return {
    margin = [px4, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      @() {
        watch = showConsoleButtons
        transform = { translate = [showConsoleButtons.get() ? 0 : -titlePadW, 0] }
        children = titleBtn
      }
      {
        vplace = ALIGN_CENTER
        pos = [0, -px2]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          mkUnseenIcon(unseenTitles, { margin = cssConst("blockInterval") })
          isEditMode ? { size = editSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, behavior = Behaviors.Button,
            onClick, skipDirPadNav = true, image = mkIconPicture(editIcon, editSize) } : null
        ]
      }
    ]
  }
}

function mkProgress(header) {
  let { prestige = 0, prestigeTitle = "", rank = 0, rankProgress = 0.0, rankTooltip = "" } = header
  return {
    vplace = ALIGN_BOTTOM
    pos = [0, -px("11@sf/@pf")]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      {
        size = prestigeBoxSize
        children = {
          size = prestigeIconSize
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          rendObj = ROBJ_IMAGE
          image = Picture($"ui/gameuiskin#prestige{prestige}")
        }
      }
      { size = [px2, prestigeBoxSize], margin = [0, separatorMargin], rendObj = ROBJ_SOLID, color = 0xFF6F767D }
      {
        size = [progressColumnW, SIZE_TO_CONTENT]
        flow = FLOW_VERTICAL
        children = [
          {
            size = FLEX_H
            padding = [0, 0, px("8@sf/@pf"), 0]
            children = [
              mkText(prestigeTitle, fontSmall, cssColors.activeTextColor, { pos = [px2, 0] })
              {
                hplace = ALIGN_RIGHT
                pos = [-px2, 0]
                flow = FLOW_HORIZONTAL
                gap = px2
                children = [
                  mkText(loc("mainmenu/rank"), fontSmall, cssColors.activeTextColor)
                  mkText($"{rank}", fontSmall, cssColors.activeTextColor, { margin = [0, px2, 0, 0] })
                ]
              }
            ]
          }
          {
            size = [FLEX, cssConst("progressHeight")]
            rendObj = ROBJ_SOLID
            color = cssColors.cardProgressBGColor
            ...hoverHint("userCardRankProgress", rankTooltip)
            children = { size = [pw(100.0 * rankProgress), FLEX], rendObj = ROBJ_SOLID,
              color = cssColors.cardProgressFGColor }
          }
        ]
      }
    ]
  }
}

function mkNameColumn(header, onTitle) {
  let { name, clanTag = "", clanName = "", title = "", steamName = "" } = header
  return {
    size = [nameColumnW, avatarSize]
    margin = [0, 0, 0, px("23@sf/@pf")]
    children = [
      {
        size = FLEX_H
        flow = FLOW_VERTICAL
        children = [
          {
            flow = FLOW_HORIZONTAL
            valign = ALIGN_BOTTOM
            children = [
              clanTag == "" ? null : fitTextArea(clanTag, fontMedium, cssColors.activeTextColor,
                { fontSize = px("38@sf/@pf"), ...hoverHint("userCardClanTag", clanName, [Behaviors.TextArea, Behaviors.Button]) })
                .__update({ margin = [0, cssConst("blockInterval"), 0, 0] })
              fitTextArea(psnIconToEmbed(name), fontBigBold, cssColors.activeTextColor,
                name.contains(PSN_ICON) ? { embed = mkPsnIconEmbed(fontBigBold) } : {})
            ]
          }
          onTitle != null ? mkTitleButton(header, onTitle)
          : title == "" ? null : {
            size = [SIZE_TO_CONTENT, cssConst("buttonHeight")]
            margin = [px("4@sf/@pf"), 0, 0, 0]
            valign = ALIGN_CENTER
            children = fitTextArea(title, fontNormal, cssColors.commonTextColor)
          }
          steamName == "" ? null : fitTextArea(steamName, fontSmall, cssColors.commonTextColor)
        ]
      }
      mkProgress(header)
    ]
  }
}

let mkProfileHeader = @(header, actions = null) {
  hplace = ALIGN_CENTER
  padding = [cssConst("profileHeaderTopPadding"), cssConst("profileHeaderPadding"),
    cssConst("profileHeaderBottomPadding"), cssConst("profileHeaderPadding")]
  flow = FLOW_HORIZONTAL
  children = [
    actions?.onAvatar == null
      ? mkAvatarBox(header)
      : mkAvatarButton(header, actions.onAvatar)
    mkNameColumn(header, actions?.onTitle)
  ]
}

let minHeaderBgH = cssConst("minAccountHeaderHeight")


let mkProfileHeaderBg = @(header, hasHeader) [
  {
    size = [sw(100), hasHeader ? headerBgH : minHeaderBgH]
    clipChildren = true
    children = {
      size = [sw(200), headerBgH]
      hplace = ALIGN_CENTER
      rendObj = ROBJ_IMAGE
      keepAspect = KEEP_ASPECT_FIT
      image = header.background == null ? null : Picture(header.background)
    }
  }
  {
    size = [sw(100), px("200@sf/@pf")]
    rendObj = ROBJ_IMAGE
    image = mkIconPicture("#ui/gameuiskin#wnd_gradient@@ss.svg", 4, 32)
    color = 0x402F4453
    transform = const { rotate = 180 }
  }
]

let profileHeaderBoxH = cssConst("profileHeaderTopPadding") + avatarSize + cssConst("profileHeaderBottomPadding")

return freeze({ mkProfileHeader, mkProfileHeaderBg, headerBgH, profileHeaderBoxH })
