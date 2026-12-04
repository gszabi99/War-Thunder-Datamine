



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let font = fontsState.get("normal")
let rowH = cssConst("baseTrHeight")
let tablePad = cssConst("tablePad")
let textColor = cssColor("activeTextColor")
let textY = roundPx((rowH - calc_str_box("A", { font })[1] - 2) / 2.0)
let icons = {
  bombers = ["objective_bomber.svg", 36, 36], fighters = ["objective_fighter.svg", 36, 36]
  infantry = ["objective_troops", 45, 25], tanks = ["objective_tank.svg", 36, 36]
  artillery = ["objective_aa", 45, 25], ships = ["objective_destroyer.svg", 50, 36]
}
let statIcon = @(id) $"#ui/gameuiskin#{icons[id][0]}"


let cell = @(text, width, halign = null) { size = [width, rowH], padding = [0, tablePad], halign,
  children = mkText(text, font, textColor, { padding = [1, 0], pos = [0, textY] }) }

function iconCell(id, width) {
  let [name = null, w = 0, h = 0] = icons?[id]
  let [iw, ih] = [px($"{w}*@sf/@pf"), px($"{h}*@sf/@pf")]
  return { size = [width, rowH], children = name == null ? null : { size = [iw, ih], rendObj = ROBJ_IMAGE,
    pos = [roundPx((width - iw) / 2.0), roundPx((rowH - ih) / 2.0)], keepAspect = KEEP_ASPECT_FIT,
    color = cssColor("controlColor"), image = mkIconPicture(statIcon(id), iw, ih) } }
}

function mkStatsTable(rows, widths, valuesW, ovr = {}) {
  let [iconW, labelW, yoursW, enemyW] = widths
  let heads = rows.map(@(r) [iconCell(r[0], iconW), cell(loc(r[1]), labelW)])
  let header = { flow = FLOW_HORIZONTAL, children = [{ size = [iconW + labelW, rowH] },
    cell(loc("multiplayer/yours"), yoursW, ALIGN_RIGHT), cell(loc("multiplayer/enemy"), enemyW, ALIGN_RIGHT)] }
  return @() ovr.__merge({ watch = valuesW, flow = FLOW_VERTICAL, children = [header].extend(rows.map(function(r, i) {
    let [yours, enemy] = valuesW.get()?[r[0]] ?? const ["0", "0"]
    return { flow = FLOW_HORIZONTAL,
      children = (clone heads[i]).append(cell(yours, yoursW, ALIGN_RIGHT), cell(enemy, enemyW, ALIGN_RIGHT)) }
  })) })
}

return freeze({ mkStatsTable, statIcon })
