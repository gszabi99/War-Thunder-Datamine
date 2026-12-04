

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, fitTextArea, pictureName, mkIconPicture
from "%rGui/components/tooltip.nut" import hoverHint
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

function mkAvatar(header) {
  let { avatar, frame = null } = header
  return {
    size = avatarSize
    rendObj = ROBJ_IMAGE
    image = Picture("ui/gameuiskin#header_button_")
    children = [
      avatar == null ? null : {
        size = FLEX
        rendObj = ROBJ_IMAGE
        keepAspect = KEEP_ASPECT_NONE
        image = Picture(pictureName(avatar.image))
      }
      frame == null ? null : {
        size = (1.2 * avatarSize).tointeger()
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        keepAspect = KEEP_ASPECT_FIT
        image = Picture(pictureName(frame))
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

function mkNameColumn(header) {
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
              fitTextArea(name, fontBigBold, cssColors.activeTextColor)
            ]
          }
          title == "" ? null : {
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

let mkProfileHeader = @(header) {
  hplace = ALIGN_CENTER
  padding = [cssConst("profileHeaderTopPadding"), cssConst("profileHeaderPadding"),
    cssConst("profileHeaderBottomPadding"), cssConst("profileHeaderPadding")]
  flow = FLOW_HORIZONTAL
  children = [
    mkAvatar(header)
    mkNameColumn(header)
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
      image = Picture(header.background)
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
