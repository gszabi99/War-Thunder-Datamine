import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
from "%appGlobals/hud/topCenterState.nut" import killerCard
from "%appGlobals/style/cssColors.nut" import commonTextColor, activeTextColor
from "%rGui/components/text.nut" import pictureName
from "%rGui/dagui/units.nut" import cssConst, px
from "string" import format
from "%rGui/globals/ui_library.nut" import *


let cardPx = @(value) px($"{value}/720@shHud")
let dpPx = cssConst("dp")


const PROFILE_BG_ASPECT = 7
const PROFILE_BG_SCALE = 1.05
const frameColor = 0xFF666666

let captionFontSize = cardPx(11)
let nameFontSize = cardPx(16)
let infoFontSize = cardPx(12)
let smallFontSize = cardPx(9)
let profileHeight = cardPx(70)
let unitBlockHeight = cardPx(87)
let avatarSize = cardPx(56)
let shellIconSize = cardPx(20)
let xrayDollSize = freeze([cardPx(36), cardPx(68)])


let mkText = @(text, fontSize, color = commonTextColor, ovr = const {}) {
  padding = const [1, 0]
  children = {
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text
    font = Fonts.small_text
    fontSize
    color
    colorTable = cssColorTable
    ...ovr
  }
}

let mkCaption = @(text) {
  size = [FLEX, cardPx(21)]
  padding = cardPx(5)
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  gap = cardPx(5)
  children = [
    { rendObj = ROBJ_IMAGE, size = cardPx(16), image = Picture("!ui/gameuiskin#skull_round.avif") }
    mkText(text, captionFontSize, activeTextColor)
  ]
}

let mkAvatar = @(pilotIcon, frameImagePath) {
  size = avatarSize
  margin = [0, 0, 0, cardPx(7)]
  children = [
    { rendObj = ROBJ_IMAGE, size = FLEX, image = Picture(pictureName(pilotIcon)) },
    frameImagePath == null ? null : {
      rendObj = ROBJ_IMAGE
      size = [pw(120), ph(120)]
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      keepAspect = KEEP_ASPECT_FIT
      image = Picture(pictureName(frameImagePath))
    }
  ]
}

let mkXrayDoll = @(layers) {
  size = [cardPx(90), SIZE_TO_CONTENT]
  hplace = ALIGN_RIGHT
  vplace = ALIGN_CENTER
  pos = [-cardPx(3), 0]
  children = {
    size = xrayDollSize
    hplace = ALIGN_CENTER
    children = layers.map(@(layer) {
      rendObj = ROBJ_IMAGE
      size = FLEX
      image = Picture($"{layer.xrayImage.slice(0, -2)}:{xrayDollSize[0]}:{xrayDollSize[1]}:P")
      color = cssColorToInt(layer.xrayColor)
    })
  }
}


let profileFrame = freeze({ rendObj = ROBJ_FRAME, size = FLEX, color = frameColor, borderWidth = dpPx })

function mkProfile(card) {
  let { headerBackground, pilotIcon, frameImagePath, framesCount, clanTag, name, title,
    needShowXrayDoll, xrayBodyArmor } = card
  
  let staticFrame = framesCount == null ? frameImagePath : format(frameImagePath, 0)
  let bgHeight = profileHeight * PROFILE_BG_SCALE
  return {
    size = [FLEX, profileHeight]
    clipChildren = true
    children = [
      {
        rendObj = ROBJ_IMAGE
        size = [bgHeight * PROFILE_BG_ASPECT, bgHeight]
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        keepAspect = KEEP_ASPECT_FIT
        image = Picture($"!ui/images/profile_headers/{headerBackground}")
      }
      {
        minWidth = cardPx(174)
        vplace = ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          mkAvatar(pilotIcon, staticFrame)
          {
            margin = [0, 0, 0, cardPx(12)]
            flow = FLOW_VERTICAL
            children = [
              {
                flow = FLOW_HORIZONTAL
                gap = cardPx(5)
                children = [
                  clanTag == "" ? null : mkText(clanTag, nameFontSize)
                  mkText(name, nameFontSize, activeTextColor, { font = Fonts.small_accented_text })
                ]
              }
              mkText(title, smallFontSize, activeTextColor)
            ]
          }
        ]
      }
      needShowXrayDoll ? mkXrayDoll(xrayBodyArmor) : null
      profileFrame
    ]
  }
}


let mkShellInfo = @(shellHeader, shellNameLoc, shellIconLayers) {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    mkText($"{shellHeader}{loc("ui/colon")}", infoFontSize, commonTextColor, { margin = [0, cardPx(3), 0, 0] })
    shellIconLayers.len() == 0 ? null : {
      size = shellIconSize
      margin = [0, cardPx(2), 0, 0]
      children = shellIconLayers.map(@(layer) {
        rendObj = ROBJ_IMAGE
        size = FLEX
        keepAspect = KEEP_ASPECT_FIT
        image = Picture(pictureName(layer.layeredIconSrc))
      })
    }
    mkText(shellNameLoc, infoFontSize, activeTextColor)
  ]
}

let separator = freeze({
  rendObj = ROBJ_SOLID
  size = [FLEX, dpPx]
  margin = [cardPx(4.5), 0]
  color = frameColor
})

let mkHits = @(offenderHits) {
  minWidth = cardPx(90)
  padding = [0, cardPx(3), 0, 0]
  flow = FLOW_VERTICAL
  children = [mkText($"{loc("hits/area/header")}{loc("ui/colon")}", infoFontSize, activeTextColor)]
    .extend(offenderHits.map(@(hit) {
      flow = FLOW_HORIZONTAL
      gap = cardPx(2)
      children = [
        mkText($"{hit.areaLocId} {loc("ui/ndash")} ", smallFontSize)
        mkText(hit.hitsNum.tostring(), smallFontSize, activeTextColor)
      ]
    }))
}

function mkUnitBlock(card) {
  let { unitImg, countryFlagImg, murderWeapon, unitTypeText, rankAndbattleRatingText, hasShellInfo,
    shellHeader, shellNameLoc, shellIconLayers, hasKillerHitsInfo, offenderHits } = card
  return {
    size = [SIZE_TO_CONTENT, unitBlockHeight]
    minWidth = cardPx(320)
    flow = FLOW_HORIZONTAL
    children = [
      {
        size = [2 * unitBlockHeight, FLEX]
        children = [
          countryFlagImg == "" ? null : {
            rendObj = ROBJ_IMAGE
            size = [pw(40), ph(40)]
            pos = [cardPx(3), cardPx(3)]
            keepAspect = KEEP_ASPECT_FIT
            image = Picture(pictureName(countryFlagImg))
          }
          {
            size = FLEX
            margin = [cardPx(3), 0, cardPx(3), cardPx(3)]
            children = { rendObj = ROBJ_IMAGE, size = FLEX, keepAspect = KEEP_ASPECT_FIT, image = Picture(pictureName(unitImg)) }
          }
        ]
      }
      {
        vplace = ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        children = [
          {
            margin = [0, 0, 0, cardPx(15)]
            padding = [0, cardPx(15), 0, 0]
            flow = FLOW_VERTICAL
            children = [
              mkText(murderWeapon, infoFontSize, activeTextColor)
              mkText(unitTypeText, infoFontSize)
              mkText(rankAndbattleRatingText, infoFontSize)
              hasShellInfo ? separator : null
              hasShellInfo ? mkShellInfo(shellHeader, shellNameLoc, shellIconLayers) : null
            ]
          }
          hasKillerHitsInfo ? mkHits(offenderHits) : null
        ]
      }
    ]
  }
}

let mkCard = @(card) {
  rendObj = ROBJ_BOX
  fillColor = 0xBB0A171F
  borderColor = frameColor
  borderWidth = dpPx
  hplace = ALIGN_CENTER
  flow = FLOW_VERTICAL
  children = [mkCaption(card.cardCaption), mkProfile(card), mkUnitBlock(card)]
}

return @() {
  watch = killerCard
  size = FLEX_H
  children = killerCard.get() == null ? null : mkCard(killerCard.get())
}
