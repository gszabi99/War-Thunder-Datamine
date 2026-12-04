from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "%rGui/components/commonBg.nut" import commonBg, toColor
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
from "%rGui/components/text.nut" import pictureName
from "%appGlobals/loading/loadingBriefState.nut" import loadingBrief
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu
from "math" import floor
import "%rGui/hints/hints.nut" as getHintContent
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/teamColors.nut" as teamColors
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom



let field = @(name) Computed(@() loadingBrief.get()[name])
let titleW = field("title")
let helpText = field("helpText")
let info = field("info")
let isInfoShown = field("isInfoShown")
let subtitles = field("subtitles")
let isSubtitlesShown = field("isSubtitlesShown")
let objectives = field("objectives")
let isLoadAnimShown = field("isLoadAnimShown")
let slideImage = field("slideImage")
let slideRotation = field("slideRotation")
let hasProjectorGlow = field("hasProjectorGlow")
let hasSmallGlow = field("hasSmallGlow")
let isMapShown = field("isMapShown")
let flagImage = field("flagImage")
let mapBgColor = field("mapBgColor")
let hasHelpButton = field("hasHelpButton")
let isSelectShown = field("isSelectShown")

let sendAction = @(action) eventbus_send("loadingBrief.action", { action })

let bw = px("1@bw")
let bh = px("1@bh")
let rw = px("1@rw")
let rh = px("1@rh")
let bgW = px("1@briefingBackgroundWidth")
let screenW = px("1@briefingScreenWidth")
let sidePadW = px("@briefingScreenWPad")
let mapW = px("1@briefingMapWidth")
let mapH = px("0.65@rh")
let mapLeft = px("1@briefingMapLeftPos")
let bgPos = freeze([(sw(100) - screenW) / 2, (sh(100) - rh) / 2])
let shadowH = px("0.2@rh")
let shadeW = px("0.4@briefingScreenWidth")
let shadeH = px("0.64@rh+1")
let glowH = px("0.64@rh+2")
let bandH = px("1@bh -1@bhInVr + 0.18@rh")
let bandW = px("1@swOrRwInVr")
let bandX = px("1@bwInVr")
let bandY = px("1@bhInVr")
let lineH = px("1@dp")
let mapSide = min(0.95 * mapW, 0.95 * mapH)
let objectivesSize = freeze([px("1@briefingScreenWidth - 1@briefingMissionTextLeftPos - 0.13@rh"), SIZE_TO_CONTENT])
let objectivesMaxH = rh - px("0.52@rh")
let objectivesPos = freeze([px("1@briefingMissionTextLeftPos"), px("0.35@rh")])
let flagPos = freeze([px("-2*sw/sh"), px("0.18@rh")])
let flagSize = freeze([px("0.32@rh"), px("0.64@rh")])
let glowShadeW = px("sw/sh*5%sw")
let infoPos = freeze([bw + px("2*@sf/@pf_outdated"), bh + 0.83 * rh])
let infoSize = freeze([px("@rw-30%sh"), SIZE_TO_CONTENT])
let loadAnimPos = freeze([sw(100) - bw - rw, bh + 0.83 * rh])
let loadAnimSize = freeze([rw, SIZE_TO_CONTENT])
let spinnerPlaceSize = freeze([px("48*@sf/@pf_outdated"), SIZE_TO_CONTENT])
let spinnerH = px("@waitIconWidth")
let bigBoldFont = fontsState.get("bigBold")

let normalFont = fontsState.get("normal")
let tipStyle = freeze({ font = normalFont, color = cssColors.activeTextColor, place = "loadingHint",
  wrapWidth = px("@rw-30%sh"), imageSize = px("1@cIco"), smallImageSize = px("1@cIco"),
  showShortcutsNameIfNotAssign = true, rowValign = ALIGN_TOP, halign = ALIGN_LEFT })


let projectorEasing = @(t) t * 80 - floor(t * 80)
let glowAnim = freeze([{ prop = AnimProp.opacity, from = 0, to = 40.0 / 255, duration = 4, play = true,
  easing = projectorEasing }])

let mkImage = @(image, pos, size, ovr = {}) { rendObj = ROBJ_IMAGE, image = Picture(image), pos, size }.__update(ovr)
let black = freeze({ rendObj = ROBJ_SOLID, color = 0xFF000000 })
let whiteText = freeze({
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  
  lineSpacing = 2
  parSpacing = 2
  margin = const [1, 0]
  font = normalFont
  color = 0xFFFFFFFF
})

let textColorTable = Computed(@() { ...cssColors, ...teamColors.get() })

function slidePlace() {
  let image = slideImage.get()
  return {
    watch = [slideImage, slideRotation]
    key = "briefingSlidePlace"
    pos = [bw, bh]
    size = [rw, rh]
    transform = { rotate = slideRotation.get() }
    children = image == "" ? null : {
      rendObj = ROBJ_IMAGE
      image = Picture($"ui/slides/{image}?P1")
      size = [1.86 * rh, 0.8 * rh]
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
    }
  }
}

let sideBars = [
  black.__merge({ size = [sidePadW, rh], pos = [0, (sh(100) - rh) / 2] })
  black.__merge({ size = [sidePadW, rh], pos = [sw(100) - sidePadW, (sh(100) - rh) / 2] })
]

let tacticalMap = {
  size = FLEX
  rendObj = ROBJ_TACTICAL_MAP
  behavior = TacticalMap
  mapMenu = MapForMenu.HUD
}

let mapColorPlace = @() {
  watch = mapBgColor
  size = mapSide
  rendObj = ROBJ_SOLID
  color = toColor(mapBgColor.get())
  children = tacticalMap
}

let mkMapPlace = @() mkImage("ui/map_back.ddsx", [mapLeft, (rh - mapH) / 2], [mapW, mapH],
  { halign = ALIGN_CENTER, valign = ALIGN_CENTER, children = mapColorPlace })

let objectivesText = @() {
  watch = [objectives, textColorTable]
  key = "briefingObjectives"
  pos = objectivesPos
  maxHeight = objectivesMaxH
  size = objectivesSize
  text = objectives.get()
  colorTable = textColorTable.get()
}.__update(whiteText)

let flagPlace = @() {
  watch = flagImage
  children = flagImage.get() == "" ? null
    : mkImage(pictureName(flagImage.get()), flagPos, flagSize)
}

let mkMapBackground = @() {
  pos = bgPos
  size = [bgW, rh]
  clipChildren = true
  children = [
    mkImage("ui/campaign_back.ddsx", [0, 0], [bgW, rh])
    mkMapPlace()
    mkImage("ui/decor2.ddsx", [mapLeft + mapW + 0.02 * screenW, px("0.18@rh")], [px("0.3@rh"), px("0.15@rh")])
    mkImage("ui/decor3.ddsx", [screenW - 0.9 * px("0.25@rh"), px("0.18@rh")], [px("0.25@rh"), px("0.64@rh")])
    flagPlace
    objectivesText
    {
      key = "briefingSlideScreen"
      children = commonBg({ image = "ui/slidescreen.ddsx", repeat = "expand", position = "20,0,20,50" })
      pos = [0.02 * sw(100), 0]
      size = [0.96 * rw, rh]
      transform = { translate = [0, -sh(100)] }
      animations = [{ prop = AnimProp.translate, from = [0, 0], to = [0, -sh(100)], duration = 2, play = true }]
    }
    mkImage("ui/gameuiskin#optionlist_background_top", [(bgW - rw) / 2, 0.1 * rh], [rw, shadowH])
    mkImage("ui/gameuiskin#optionlist_background_top", [(bgW - rw) / 2, 0.9 * rh - shadowH], [rw, shadowH],
      { transform = const { rotate = 180 } })
    mkImage("ui/shadeside.ddsx", [-px("0.25@rh"), (rh - shadeH) / 2 + 1], [shadeW, shadeH],
      { transform = const { rotate = 180 } })
    mkImage("ui/shadeside.ddsx", [screenW + px("0.25@rh") - shadeW, (rh - shadeH) / 2 + 1], [shadeW, shadeH])
  ]
}

let darkScreen = {
  key = "briefingDarkScreen"
  size = const [sw(100), sh(100)]
  rendObj = ROBJ_SOLID
  color = 0xFF000000
  opacity = 0
  animations = const [{ prop = AnimProp.opacity, from = 1, to = 0, duration = 1, play = true, easing = InQuad }]
}

let mapBackground = @() {
  watch = isMapShown
  size = const [sw(100), sh(100)]
  children = isMapShown.get() ? [mkMapBackground(), darkScreen] : null 
}


let mkGlowImage = @(color) @() {
  size = FLEX
  rendObj = ROBJ_IMAGE
  image = Picture("ui/briefingglow.ddsx")
  color
  opacity = 39.0 / 255
  animations = glowAnim
}

let glowShades = @() {
  size = FLEX
  children = [
    mkImage("ui/gameuiskin#optionlist_background_top", [0, 0], [rw, shadowH])
    mkImage("ui/gameuiskin#optionlist_background_down", [0, glowH - shadowH + 3], [rw, shadowH])
    mkImage("ui/shadeside.ddsx", [sw(100) - glowShadeW - (sw(100) - rw) / 2, (glowH - sh(64)) / 2],
      [glowShadeW, sh(64)])
    mkImage("ui/shadeside.ddsx", [-(sw(100) - rw) / 2, (glowH - sh(64)) / 2], [glowShadeW, sh(64)],
      { transform = const { rotate = 180 } })
  ]
}

let projectorGlowChildren = freeze([mkGlowImage(0xFFFFFFFF), glowShades])
let glowPos = freeze([(sw(100) - rw) / 2, (sh(100) - glowH) / 2])
let glowSize = freeze([rw, glowH])

let projectorGlow = @() {
  watch = hasProjectorGlow
  pos = glowPos
  size = glowSize
  opacity = hasProjectorGlow.get() ? 1 : 0
  children = projectorGlowChildren
}

let smallGlowImage = mkGlowImage(0x88888888)

let smallGlowPlace = @() {
  watch = hasSmallGlow
  pos = glowPos
  size = glowSize
  children = hasSmallGlow.get() ? smallGlowImage : null
}

let mkBand = @(y, lineY) black.__merge({
  pos = [bandX, y]
  size = [bandW, bandH]
  children = { pos = [0, lineY], size = [FLEX, lineH], rendObj = ROBJ_SOLID, color = cssColors.commonMenuButtonColor }
})

let bands = [mkBand(bandY, bandH - lineH), mkBand(sh(100) - bandH - bandY, 0)]


let fadeIn = freeze([{ prop = AnimProp.opacity, duration = 0.3, easing = InQuad }])
let fadeOut = freeze([{ prop = AnimProp.opacity, duration = 0.5, easing = OutQuad }])

let infoLine = @() {
  watch = [info, isInfoShown]
  key = "briefingInfo"
  pos = infoPos
  size = infoSize
  opacity = isInfoShown.get() ? 1 : 0
  transitions = isInfoShown.get() ? fadeIn : fadeOut
  children = info.get() == "" ? null : getHintContent(info.get(), tipStyle)
}

let subtitlesText = @() {
  watch = [subtitles, isSubtitlesShown, textColorTable]
  key = "briefingSubtitles"
  hplace = ALIGN_CENTER
  vplace = ALIGN_BOTTOM
  pos = [0, -bh - 0.2 * rh]
  size = [sw(100) - 4 * bw, SIZE_TO_CONTENT]
  halign = ALIGN_CENTER
  opacity = isSubtitlesShown.get() ? 1 : 0
  transitions = isSubtitlesShown.get() ? fadeIn : fadeOut
  text = subtitles.get()
  colorTable = textColorTable.get()
}.__update(whiteText)

let helpLine = @() {
  watch = helpText
  pos = [sw(100) - bw - rw, bh + 0.17 * rh]
  size = [rw, 0]
  children = {
    vplace = ALIGN_BOTTOM
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_RIGHT
    font = normalFont
    color = cssColors.helpF1Color
    text = helpText.get()
  }
}

let mkLoadAnimRow = @() [
  { size = spinnerPlaceSize, children = mkSpinner({ height = spinnerH }) }
  { rendObj = ROBJ_TEXT, font = bigBoldFont, color = cssColors.mainTitleTextColor, text = loc("loading") }
]

let loadAnim = @() {
  watch = isLoadAnimShown
  pos = loadAnimPos
  size = loadAnimSize
  halign = ALIGN_RIGHT
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = isLoadAnimShown.get() ? mkLoadAnimRow() : null 
}

let helpBtnText = Computed(@() showConsoleButtons.get() ? loc("flightmenu/btnControlsHelp")
  : "".concat(loc("flightmenu/btnControlsHelp"), loc("ui/parentheses/space", { text = "F1" })))
let onHelp = @() sendAction("help")
let helpButtonHotkeys = freeze([["^F1", onHelp]])
let btnMargin = cssConst("buttonMargin")
let helpButtonPos = freeze([bw + btnMargin, px("1@bh + 0.17@rh") + btnMargin])
let mkHelpButton = @() { vplace = ALIGN_BOTTOM,
  children = button({ id = "btn_help", text = helpBtnText, hotkey = "J:Y", margin = 0 }, onHelp) }


let helpButton = @() {
  watch = hasHelpButton
  pos = helpButtonPos
  size = const [SIZE_TO_CONTENT, 0]
  hotkeys = hasHelpButton.get() ? helpButtonHotkeys : null
  children = hasHelpButton.get() ? mkHelpButton() : null 
}

let selectText = Watched(loc("hints/cutsc_skip"))
let isSelectActive = Watched(true)
let selectPos = freeze([(sw(100) - rw) / 2, sh(100) - bh - 0.15 * rh])
let selectSize = freeze([rw, px("2*@buttonHeight + 4*@sf/@pf_outdated")])
let mkSelectButton = @() { key = "btn_select", hplace = ALIGN_RIGHT, children = mkBattleButton({ text = selectText,
  isActive = isSelectActive, height = cssConst("navBarBattleButtonHeight"),
  minWidth = cssConst("navBarBattleButtonMinWidth"), onClick = @() sendAction("apply") }) }

let selectButton = @() {
  watch = isSelectShown
  pos = selectPos
  size = selectSize
  children = isSelectShown.get() ? mkSelectButton() : null 
}

let loadingBriefScreen = {
  key = "loadingBrief"
  size = const [sw(100), sh(100)]
  rendObj = ROBJ_SOLID
  color = 0xFF000000
  children = [
    slidePlace
    ...sideBars
    mapBackground
    projectorGlow
    smallGlowPlace
    ...bands
    infoLine
    subtitlesText
    helpLine
    loadAnim
    @() mkGamercardTop({ title = titleW })
    @() mkGamercardBottom()
    helpButton
    selectButton
  ]
}

return loadingBriefScreen
