import "%rGui/style/teamColors.nut" as teamColors
from "%rGui/hud/hudMessageStack.nut" import mkHudMessageStack, mkLineStyle
from "%appGlobals/hud/hudMessageStacks.nut" import raceStanding, raceTimeMessages
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade, hudTextShade, mkWinkAnim
from "%rGui/globals/ui_library.nut" import *

let font = Fonts.tiny_text_hud
let columnWidth = shHud(100)
let timeWidth = shHud(10)
let placeWidth = shHud(5)
let rowLeft = columnWidth / 2 - (timeWidth + placeWidth) * 3 / 4
let rowSize = freeze([columnWidth - rowLeft, SIZE_TO_CONTENT])
let rowPos = freeze([rowLeft, 0])
let standingSize = freeze([columnWidth, SIZE_TO_CONTENT])
let timeCell = freeze({ size = [timeWidth, SIZE_TO_CONTENT], halign = ALIGN_RIGHT })
let placeCell = freeze({ size = [placeWidth, SIZE_TO_CONTENT], halign = ALIGN_CENTER })

let textFx = freeze({ ...hudHeaderShade, fontFxColor = 0x80000000 })
let timeMessageFx = freeze({ ...hudTextShade, fontFxOffsX = 0, fontFxOffsY = 0 })
let linePadding = const [1, 0]
let statusCell = freeze({ hplace = ALIGN_CENTER, padding = linePadding })

let mkText = @(text, color, ovr = const {}) {
  rendObj = ROBJ_TEXT
  text
  font
  color
  ...textFx
  ...ovr
}

let timeEntries = raceTimeMessages.entries
let hasTimeMessage = Computed(@() timeEntries.get().findvalue(@(e) !e.isFading) != null)


let timeWink = freeze(mkWinkAnim(1.5, 100.0 / 255))


let mkPlayerTime = @(text, color) @() {
  watch = hasTimeMessage
  children = mkText(text, color, { key = hasTimeMessage.get(), animations = hasTimeMessage.get() ? timeWink : null })
  ...timeCell
}

let timeMessageStack = mkHudMessageStack(raceTimeMessages,
  @(entry) mkText(entry.text, 0xFFFFFFFF, timeMessageFx), mkLineStyle(raceTimeMessages, null))

let timeMessages = freeze({
  size = FLEX_H
  padding = [0, 0, 0, shHud(2)]
  children = timeMessageStack
})

function mkRow(row, colors) {
  let { id, time, place, name } = row
  let isPlayerRow = id == "player"
  let color = isPlayerRow ? colors.hudColorHero
    : id == "leader" ? colors.userlogColoredText
    : colors.silver
  return {
    key = id
    size = rowSize
    pos = rowPos
    padding = linePadding
    flow = FLOW_HORIZONTAL
    children = [
      isPlayerRow ? mkPlayerTime(time, color) : mkText(time, color, timeCell),
      mkText(place, color, placeCell),
      mkText(name, color),
      isPlayerRow ? timeMessages : null
    ]
  }
}

let mkLines = @(state, colors) state == null ? null
  : [mkText(state.status, 0xFFFFFFFF, statusCell)].extend(state.rows.map(@(row) mkRow(row, colors)))

let standing = @() {
  watch = [raceStanding, teamColors]
  size = standingSize
  hplace = ALIGN_CENTER
  flow = FLOW_VERTICAL
  children = mkLines(raceStanding.get(), teamColors.get())
}

return freeze({
  size = FLEX
  padding = [shHud(5), 0, 0, 0]
  children = standing
})
