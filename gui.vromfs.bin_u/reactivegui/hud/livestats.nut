import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/fontsState.nut" as fontsState
from "%appGlobals/hud/hudLiveStatsState.nut" import liveStatsView
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/layeredIcon.nut" import mkLayeredIcon
from "%rGui/style/screenState.nut" import rw
from "%rGui/globals/ui_library.nut" import *
from "%rGui/style/hudTextStyle.nut" import hudTextShade, liveStatsShade

const PATTERN_TILE = 32
const LABEL_COLOR = 0x80808080
const ICON_INDENT = 9

const plateSize = [shHud(120 / 7.2), shHud(48 / 7.2)]
const plateGap = shHud(8 / 7.2)
const iconBoxSize = plateSize[1] - 12
const valueEndPad = shHud(12 / 7.2)
const streakSize = shHud(6)
const rowsIndent = shHud(32 / 7.2)
const textGap = shHud(4 / 7.2)
const panelSize = [shHud(85), SIZE_TO_CONTENT]
const panelPos = [0, -shHud(3.2)]
const panelPadding = shHud(12 / 7.2)
const titlePadding = [1, 0, textGap, 0]
const labelMargin = [shHud(6 / 7.2), 0, 0, 0]
const unitsMargin = [shHud(10 / 7.2), 0, 0, 0]
let streakGap = scrn_tgt(0.01)
let streakRowPadding = freeze([streakGap, 0, streakGap + textGap, 0])
let fontNormal = fontsState.get("normal")
let fontBigBold = fontsState.get("bigBold")

let mkIcon = @(icon) {
  size = iconBoxSize
  pos = const [ICON_INDENT, 0]
  vplace = ALIGN_CENTER
  children = {
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    rendObj = ROBJ_TEXT
    text = icon
    font = fontBigBold
    color = 0xFFFFFFFF
    ...liveStatsShade
  }
}

let mkValue = @(text, hasIcon) {
  size = hasIcon ? [plateSize[0] - ICON_INDENT - iconBoxSize - valueEndPad, FLEX] : FLEX
  pos = [hasIcon ? ICON_INDENT + iconBoxSize : 0, 0]
  children = {
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    rendObj = ROBJ_TEXT
    text
    font = Fonts.medium_text_hud
    color = 0xFFFFFFFF
    ...liveStatsShade
  }
}

let mkPlate = @(plate) {
  padding = const [0, plateGap]
  flow = FLOW_VERTICAL
  children = [
    {
      size = plateSize
      children = [].extend(
        commonBg(const {
          image = "#ui/gameuiskin#ribbonbar_bg"
          repeat = "expand"
          position = "4"
        }),
        [plate.icon == null ? null : mkIcon(plate.icon)],
        commonBg(const {
          image = "#ui/gameuiskin#pattern_bright_texture"
          repeat = "repeat"
          position = "4"
          tile = PATTERN_TILE
          size = plateSize
        }),
        [mkValue(plate.text, plate.icon != null)]
      )
    }
    plate.label == "" ? null : {
      size = [plateSize[0], SIZE_TO_CONTENT]
      margin = labelMargin
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      halign = ALIGN_CENTER
      text = plate.label
      font = Fonts.tiny_text_hud
      lineSpacing = 2
      parSpacing = 2
      color = LABEL_COLOR
      ...hudTextShade
    }
  ]
}

let mkStreak = @(streak) {
  children = [
    mkLayeredIcon(streak.layers, streakSize)
    streak.amount <= 1 ? null : {
      hplace = ALIGN_RIGHT
      vplace = ALIGN_BOTTOM
      pos = [0, (0.2 * streakSize).tointeger()]
      rendObj = ROBJ_IMAGE
      image = Picture("ui/gameuiskin#window_body_shadow")
      children = {
        rendObj = ROBJ_TEXT
        text = $"x{streak.amount}"
        font = Fonts.medium_text_hud
        color = cssColors.userlogColoredText
      }
    }
  ]
}

function mkTitle(view) {
  let { title, place, isFinal } = view
  if (title == "")
    return null
  let font = isFinal ? Fonts.medium_text_hud : fontNormal
  return {
    hplace = ALIGN_CENTER
    padding = titlePadding
    flow = FLOW_HORIZONTAL
    children = [
      { rendObj = ROBJ_TEXT, text = title, font, color = cssColors.activeTextColor }
      place == null ? null : { rendObj = ROBJ_TEXT, text = $"{place}", font, color = cssColors.userlogColoredText }
    ]
  }
}

let mkRows = @(items, width, hGap = 0, ovr = {})
  wrap(items, { width, hGap, vGap = hGap, halign = ALIGN_CENTER, hplace = ALIGN_CENTER }).__update(ovr)

function liveStats() {
  let view = liveStatsView.get()
  let res = { watch = [liveStatsView, rw] }
  if (view == null)
    return res
  let rowsWidth = rw.get() - rowsIndent
  let panelBg = commonBg( 
    const { image = "!#ui/gameuiskin#live_stats_bg", repeat = "expand", position = "0, 2, 0, 0" })
  return res.__update({
    key = "liveStats"
    size = panelSize
    hplace = ALIGN_CENTER
    vplace = ALIGN_BOTTOM
    pos = panelPos
    children = [].extend(panelBg, [{
      size = FLEX_H
      padding = panelPadding
      flow = FLOW_VERTICAL
      children = [
        mkTitle(view)
        view.streaks.len() == 0 ? null
          : mkRows(view.streaks.map(mkStreak), rowsWidth, streakGap, { padding = streakRowPadding })
        mkRows(view.plates.map(mkPlate), rowsWidth)
        view.units == null ? null : {
          hplace = ALIGN_CENTER
          margin = unitsMargin
          rendObj = ROBJ_TEXT
          text = view.units
          font = fontNormal
          color = cssColors.commonTextColor
        }
      ]
    }])
  })
}

return freeze({
  size = FLEX
  children = liveStats
})
