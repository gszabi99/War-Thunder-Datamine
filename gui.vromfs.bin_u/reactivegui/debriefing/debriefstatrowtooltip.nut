from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import fitTextArea, mkIconPicture
from "math" import ceil
import "regexp2" as regexp2
import "%rGui/components/rewardSources.nut" as mkRewardSources
import "%rGui/components/userLogRewardTooltip.nut" as mkUserLogRewardTooltip
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const VALUE_COLUMNS = ["info", "time", "value", "reward"]
let font = fontsState.get("normal")
let smallFont = fontsState.get("small")
let cellPad = cssConst("tablePad")
let iconSize = cssConst("sIco")
let nameMinW = px("0.25@sf")
let valueMinW = px("0.10@sf")
let bonusPos = [cellPad + px("0.03@sf"), 0]
let bonusW = px("0.07@sf")
let commentMaxW = px("0.65@sf")
let markupTag = regexp2("<[^>]*>")
let textStyle = freeze({ font })
let textWidth = @(text) ceil(calc_str_box(markupTag.replace("", text), textStyle)[0]).tointeger()
let rowText = @(text) fitTextArea(text, font, cssColors.activeTextColor)
let bonusText = @(text, color = cssColors.commonTextColor) fitTextArea(text.tostring(), smallFont, color)

function mkStatRowTable(rows) {
  let widths = array(VALUE_COLUMNS.len() + 1, 0)
  widths[0] = nameMinW
  let cells = rows.map(function(row) {
    widths[0] = max(widths[0], textWidth(row.name))
    let valueCells = VALUE_COLUMNS.map(function(col, i) {
      let text = row?[col] ?? ""
      if (text == "")
        return null
      let image = row?[$"{col}_image"]
      widths[i + 1] = max(widths[i + 1], max(valueMinW, textWidth(text)) + (image == null ? 0 : iconSize))
      return { flow = FLOW_HORIZONTAL, children = [
        rowText(text)
        image == null ? null
          : { size = iconSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = mkIconPicture(image, iconSize) }
      ] }
    })
    return [rowText(row.name)].extend(valueCells)
  })
  let children = []
  foreach (r, row in rows) {
    children.append({ flow = FLOW_HORIZONTAL, children = cells[r].map(@(cell, i) {
      size = [widths[i] + 2 * cellPad, SIZE_TO_CONTENT], padding = [0, cellPad], halign = i == 0 ? null : ALIGN_RIGHT,
      children = cell }) })
    foreach (bonus in row?.bonuses ?? [])
      children.append({ size = [bonusW, SIZE_TO_CONTENT], pos = bonusPos, flow = FLOW_HORIZONTAL,
        children = mkRewardSources(bonus, bonusText) })
  }
  return { flow = FLOW_VERTICAL, children }
}

function mkStatRowTooltip(view) {
  let { rows = null, tooltipComment = null, commentMaxWidth = null } = view
  let comment = (tooltipComment ?? "") == "" ? null : fitTextArea(tooltipComment, smallFont, cssColors.fadedTextColor,
    { maxWidth = commentMaxWidth == null ? commentMaxW : px(commentMaxWidth) })
  return { flow = FLOW_VERTICAL, children = [mkStatRowTable(rows ?? []), comment] }
}

let mkDebriefStatRowTooltip = @(view) view?.battleReward != null ? mkUserLogRewardTooltip(view.battleReward)
  : mkStatRowTooltip(view.statRow)

return mkDebriefStatRowTooltip
