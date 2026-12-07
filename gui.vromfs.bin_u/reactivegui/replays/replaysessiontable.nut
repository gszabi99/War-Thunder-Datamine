
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import hoverHint
from "%rGui/components/commonBg.nut" import toColor
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let iconFont = fontsState.get("medium")
let [rowH, cellPad, nameW, iconSize, iconBoxSize, dpPx] = ["baseTrHeight", "tablePad", "nameWidth", "tableIcoSize",
  "mIco", "dp"].map(cssConst)
let spectatorColor = toColor(cssColors.spectatorColor)
let evenRowColor = toColor(cssColors.evenTrColor)
let iconBox = freeze({ size = iconBoxSize, padding = [0, 0, 0, 1], halign = ALIGN_CENTER, valign = ALIGN_CENTER })
let iconFx = freeze({ fontFx = FFT_SHADOW, fontFxColor = 0x80000000, fontFxFactor = min(64, 24 * dpPx),
  fontFxOffsX = 0, fontFxOffsY = 0 })
let [cellTextLeft, cellTextCenter] = [ALIGN_LEFT, ALIGN_CENTER]
  .map(@(halign) freeze({ size = FLEX_H, halign, textOverflow = TOVERFLOW_ELLIPSIS }))

function mkHeaderCell(col, key, width, textColor) {
  let { icon = "", image = "", tooltip = "" } = col
  return {
    key
    size = [width, rowH]
    ...hoverHint(key, tooltip)
    padding = image == "" && icon == "" ? [1, 0, 0, 0] : [1, 0, 0, 1]
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = image != "" ? { size = iconSize, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
        image = mkIconPicture(image, iconSize) }
      : icon != "" ? { ...iconBox, children = mkText(icon, iconFont, cssColors.controlColor, iconFx) }
      : mkText(tooltip, fontNormal, textColor, { ...cellTextCenter, vplace = ALIGN_TOP })
  }
}

function mkCellText(text, color, isName) {
  if (!text.contains(PSN_ICON))
    return mkText(text, fontNormal, color, isName ? cellTextLeft : cellTextCenter)
  return { size = FLEX_H, rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, preformatted = FMT_NO_WRAP,
    textOverflow = TOVERFLOW_ELLIPSIS, font = fontNormal, color, text = psnIconToEmbed(text),
    embed = mkPsnIconEmbed(fontNormal) }
}

let mkCell = @(id, text, width, color) {
  size = [width, rowH]
  padding = [0, cellPad]
  valign = ALIGN_CENTER
  children = text == "" ? null : mkCellText(text, color, id == "name")
}

function mkReplaySessionTable(table, width, colors) {
  let { key, side = null, columns, rows } = table
  let fixedWidths = columns.map(@(c) c.id == "team" ? rowH + cellPad : c.id == "name" ? nameW + cellPad : null)
  let sharedCount = fixedWidths.filter(@(w) w == null).len()
  let sharedW = ((width - fixedWidths.reduce(@(sum, w) sum + (w ?? 0), 0)) / max(1, sharedCount)).tointeger()
  let widths = fixedWidths.map(@(w) w ?? sharedW)
  let baseColor = side == "blue" ? colors.teamBlueColor : side == "red" ? colors.teamRedColor : cssColors.activeTextColor
  let markColors = { main = colors.hudColorHero, squad = colors.squadColor, spectator = spectatorColor }
  return {
    size = [width, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [{ size = [flex(), rowH], flow = FLOW_HORIZONTAL,
        children = columns.map(@(c, idx) mkHeaderCell(c, $"{key}_hdr_{c.id}", widths[idx], baseColor)) }]
      .extend(rows.map(function(row, idx) {
        let color = markColors?[row.mark] ?? baseColor
        return { size = [flex(), rowH], flow = FLOW_HORIZONTAL, rendObj = ROBJ_SOLID,
          color = idx % 2 == 0 ? evenRowColor : 0,
          children = row.cells.map(@(text, n) mkCell(columns[n].id, text, widths[n], color)) }
      }))
  }
}

return mkReplaySessionTable
