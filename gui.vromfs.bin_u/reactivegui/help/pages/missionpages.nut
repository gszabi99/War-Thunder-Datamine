from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT
import "%appGlobals/style/cssColors.nut" as cssColors

const WHITE = 0xFFFFFFFF
let dotSize = px("5@dp")
let thinLine = px("1*@sf/@pf_outdated")
let lw = px("1*@sf/@pf")

let INF_CONFRONTATION_HINT = freeze(HINT.__merge({ fillColor = cssColors.shadeBackgroundColor2 }))

let dot = @(pos) { pos, size = dotSize, rendObj = ROBJ_SOLID, color = WHITE }
let line = @(pos, size, dotPos = null) { pos, size, rendObj = ROBJ_SOLID, color = WHITE,
  children = dotPos == null ? null : dot(dotPos) }
let hLine = @(x, y, len, dotX = null) line([x, y], [len, thinLine], dotX == null ? null : [dotX, (thinLine - dotSize) / 2])
let vLine = @(x, y, len, dotY = null) line([x, y], [thinLine, len], dotY == null ? null : [(thinLine - dotSize) / 2, dotY])

let lineToZone = @(x, len, rows) @(hw, hh) [
  line([hw, hh / 2], [x(len), lw])
  line([hw + x(len - 1), hh / 2 - rows * hh], [lw, rows * hh], [(lw - dotSize) / 2, 0])
]
let lineToZoneLeft = @(x, y, hintX, hintY, lineX, bottom) function(_, hh) {
  let left = x(lineX) - x(hintX)
  let down = y(bottom) - y(hintY) - hh / 2
  return [
    line([left, hh / 2 - lw], [-left, lw])
    line([left, hh / 2], [lw, down], [(lw - dotSize) / 2, down])
  ]
}
let lineToLeft = @(x, len) @(_, hh) [line([-x(len), hh / 2 - lw], [x(len), lw], [0, (lw - dotSize) / 2])]


function mkHint(text, value, width, mkLines = null, id = null) {
  let hint = text(HINT, value, { id, width })
  if (hint == null || mkLines == null)
    return hint
  let [w, h] = calc_comp_size(hint)
  return { size = [w, h], children = [hint].extend(mkLines(w, h)) }
}


function mkSlidePage(picture, mkHints) {
  return function(parts, size) {
    let { text } = parts
    let slide = [size[0], (0.511 * size[0] + 0.5).tointeger()]
    let [w, h] = slide
    let hint = @(x, y, ax, ay, value, width = 0.2, mkLines = null, id = null)
      at((x * w + 0.5).tointeger(), (y * h + 0.5).tointeger(), mkHint(text, value, (width * w + 0.5).tointeger(), mkLines, id), ax, ay)
    return at(size[0] / 2, size[1] / 2, parts.image(picture, { size = slide, children = mkHints(hint, w, h) }), 0.5, 0.5)
  }
}

let ticketsAndZones = @(hint, w, h, zonesLineW) [
  hint(0.05, 0.08, 0, 1, "#hints/tutorial_newbie/capture/tickets", 0.2,
    @(hw, hh) [hLine(hw, hh - (0.0075 * w).tointeger(), (0.06 * w).tointeger(), (0.06 * w).tointeger())])
  hint(0.05, 0.095, 0, 0, "#hints/tutorial_newbie/capture/zones", 0.2,
    @(hw, _) [hLine(hw, (0.0075 * h).tointeger(), (zonesLineW * w).tointeger(), (zonesLineW * w).tointeger())])
]
let teamLose = @(hint, w) hint(0.95, 0.57, 1, 1, "#hints/tutorial_newbie/capture/team_lose", 0.2,
  @(hw, hh) [vLine(hw / 2 + (0.024 * w).tointeger(), hh, (0.035 * w).tointeger(), (0.035 * w).tointeger())])

let airDomination = mkSlidePage("ui/images/missions_tutorial/tutorial_slide_air_domination?P1", @(hint, w, h) [].extend(
  ticketsAndZones(hint, w, h, 0.23), [
    hint(0.5, 0.395, 0.5, 0, "#hints/tutorial_newbie/ground_capture/zone_mark", 0.2,
      @(hw, _) [vLine(hw / 2, -(0.035 * w).tointeger(), (0.035 * w).tointeger(), -dotSize / 2)])
    hint(0.5, 0.465, 0.5, 0.5, "#hints/tutorial_newbie/ground_capture/zone_border", 0.2, function(hw, hh) {
      let x = hw + (0.035 * w).tointeger()
      let top = hh / 2 - (0.15 * w).tointeger()
      return [
        hLine(hw, hh / 2, (0.035 * w).tointeger())
        vLine(x, top, (0.15 * w).tointeger())
        hLine(x, top, (0.265 * w).tointeger(), (0.265 * w).tointeger())
      ]
    })
    hint(0.5, 0.57, 0.5, 0.5, "#hints/tutorial_newbie/air_domination/air_capture_zone", 0.2, null, "air_capture_zone_desc")
    hint(0.5, 0.66, 0.5, 0, "#hints/tutorial_newbie/air_domination/presence_mark", 0.2,
      @(hw, _) [hLine(hw, (0.02 * h).tointeger(), (0.21 * w).tointeger(), (0.21 * w).tointeger())])
    hint(0.5, 0.8, 0.5, 0.5, "#hints/tutorial_newbie/air_domination/step1")
    hint(0.5, 0.9, 0.5, 0.5, "#hints/tutorial_newbie/air_domination/step2")
    hint(0.95, 0.35, 1, 0.5, "#hints/tutorial_newbie/capture/strategy_a")
    hint(0.95, 0.45, 1, 0.5, "#hints/tutorial_newbie/capture/strategy_b")
    teamLose(hint, w)
  ]))

let airfieldCapture = mkSlidePage("ui/images/missions_tutorial/tutorial_slide_airfield_capture?P1", @(hint, w, h) [].extend(
  ticketsAndZones(hint, w, h, 0.21), [
    hint(0.5, 0.355, 0.5, 0.5, "#hints/tutorial_newbie/airfield_capture/airfield", 0.2,
      @(hw, hh) [hLine(hw, hh / 2, (0.035 * w).tointeger(), (0.035 * w).tointeger())])
    hint(0.5, 0.76, 0.5, 0.5, "#hints/tutorial_newbie/airfield_capture/step1")
    hint(0.95, 0.3, 1, 0.5, "#hints/tutorial_newbie/capture/strategy_a")
    hint(0.95, 0.425, 1, 0.5, "#hints/tutorial_newbie/capture/strategy_b")
    teamLose(hint, w)
  ]))

let groundStrike = mkSlidePage("ui/images/missions_tutorial/tutorial_slide_ground_strike_complete?P1", function(hint, w, h) {
  let down = @(x, len) @(_, hh) [vLine(x, hh, (len * h).tointeger(), (len * h).tointeger())]
  return [
    hint(0.07, 0.095, 0, 1, "#hints/tutorial_newbie/capture/tickets", 0.25, @(hw, hh) [
      vLine((0.1 * hw).tointeger(), hh, (0.03 * h).tointeger(), (0.03 * h).tointeger())
      vLine((0.575 * hw).tointeger(), hh, (0.03 * h).tointeger(), (0.03 * h).tointeger())
    ])
    hint(0.07, 0.225, 0, 0.5, "#hints/tutorial_newbie/ground_strike/step1", 0.25)
    hint(0.07, 0.4, 0, 1, "#hints/tutorial_newbie/ground_strike/step2", 0.25, down((0.035 * w).tointeger(), 0.095))
    hint(0.07, 0.8, 0, 1, "#hints/tutorial_newbie/ground_strike/units_counters", 0.25, down((0.01 * w).tointeger(), 0.11))
    hint(0.523, 0.15, 0.5, 1, "#hints/tutorial_newbie/ground_strike/base_mark", 0.2, down((0.11 * w).tointeger(), 0.0325))
    hint(0.523, 0.75, 0.5, 0.5, "#hints/tutorial_newbie/ground_strike/step3")
    hint(0.523, 0.9, 0.5, 0.5, "#hints/tutorial_newbie/ground_strike/step4")
    hint(0.8275, 0.15, 0.5, 1, "#hints/tutorial_newbie/ground_strike/airfield_mark", 0.25, down((0.03 * w).tointeger(), 0.11))
    hint(0.8275, 0.75, 0.5, 0.5, "#hints/tutorial_newbie/ground_strike/step5", 0.25)
    hint(0.8275, 0.9, 0.5, 0.5, "#hints/tutorial_newbie/ground_strike/step6", 0.25)
  ]
})

let groundCapture = mkSlidePage("ui/images/missions_tutorial/tutorial_slide_ground_capture?P1", @(hint, w, h) [
  hint(0.05, 0.32, 0, 1, "#hints/tutorial_newbie/capture/strategy_a")
  hint(0.05, 0.42, 0, 1, "#hints/tutorial_newbie/capture/strategy_b")
  hint(0.05, 0.52, 0, 1, "#hints/tutorial_newbie/capture/team_lose")
  hint(0.53, 0.37, 0.5, 0, "#hints/tutorial_newbie/ground_capture/zone_mark", 0.23,
    @(_, _) [vLine((0.022 * w).tointeger(), -(0.025 * w).tointeger(), (0.025 * w).tointeger(), -dotSize / 2)])
  hint(0.46, 0.44, 0.5, 0, "#hints/tutorial_newbie/ground_capture/zone_border", 0.2,
    @(_, _) [vLine((0.015 * w).tointeger(), -(0.0215 * w).tointeger(), (0.0215 * w).tointeger(), -dotSize / 2)])
  hint(0.49, 0.51, 0.5, 0, "#hints/tutorial_newbie/ground_capture/step1", 0.14)
  hint(0.95, 0.0875, 1, 1, "#hints/tutorial_newbie/capture/tickets", 0.2,
    @(_, hh) [hLine(-(0.03 * w).tointeger(), hh - (0.01 * h).tointeger(), (0.03 * w).tointeger(), 0)])
  hint(0.95, 0.1025, 1, 0, "#hints/tutorial_newbie/capture/zones", 0.2,
    @(_, _) [hLine(-(0.205 * w).tointeger(), (0.015 * h).tointeger(), (0.205 * w).tointeger(), 0)])
])

function groundExtraction(parts, size) {
  let { text, image } = parts
  let [area] = mkPageCanvas(size)
  let [w, h] = area
  let hint = @(x, y, ay, value) at((x * w + 0.5).tointeger(), (y * h + 0.5).tointeger(),
    mkHint(text, value, (0.14 * w + 0.5).tointeger()), 0, ay)
  return image("#ui/slides/events/md_briefing_1760?P1", { id = "help_background_image", size = area, children = [
    hint(0.04, 0.11, 1, "#hints/tutorial_extraction/loot/stage_1")
    hint(0.205, 0.11, 1, "#hints/tutorial_extraction/loot/stage_2")
    hint(0.37, 0.11, 1, "#hints/tutorial_extraction/loot/stage_3")
    hint(0.53, 0.11, 1, "#hints/tutorial_extraction/loot/stage_4")
    hint(0.695, 0.11, 1, "#hints/tutorial_extraction/loot/stage_5")
    hint(0.08, 0.88, 0, "#hints/tutorial_extraction/rage/stage_1")
    hint(0.245, 0.88, 0, "#hints/tutorial_extraction/rage/stage_2")
    hint(0.41, 0.88, 0, "#hints/tutorial_extraction/rage/stage_3")
    hint(0.575, 0.88, 0, "#hints/tutorial_extraction/rage/stage_4")
    hint(0.74, 0.88, 0, "#hints/tutorial_extraction/rage/stage_5")
  ] })
}

function navalDomination(parts, size) {
  let { text, image } = parts
  let [area, x, y] = mkPageCanvas(size)
  let column = @(width, items) { flow = FLOW_VERTICAL, children = items.map(@(item) mkHint(text, item[0], x(width), item?[1])) }
  let tickets = column(365, [["#hints/tutorial_newbie/capture/tickets", lineToLeft(x, 90)],
    ["#hints/tutorial_newbie/capture/team_lose"]])
  return image("!ui/images/missions_tutorial/tutorial_slide_naval_capture?P1", {
    id = "help_background_image",
    size = area,
    children = [
      at(x(60), y(115), column(395, [
        ["#hints/tutorial_newbie/naval/number_of_capture_zones"],
        ["#hints/tutorial_newbie/naval/captured_by_enemy", lineToZone(x, 383, 1)],
        ["#hints/tutorial_newbie/naval/captured_by_you", lineToZone(x, 426, 2)],
        ["#hints/tutorial_newbie/naval/neutral_zone", lineToZone(x, 469, 3)]
      ]))
      at(x(60), y(290), column(395, [["#hints/tutorial_newbie/capture/strategy_a"], ["#hints/tutorial_newbie/capture/strategy_b"]]))
      at(x(1344), y(69) - calc_comp_size(tickets)[1] / 4, tickets)
      at(x(1344), y(222), mkHint(text, "#hints/tutorial_newbie/naval/zone_mark", x(200), lineToLeft(x, 110)), 0, 0.5)
      at(x(1344), y(290), mkHint(text, "#hints/tutorial_newbie/naval/enter_inside_buoed_area", x(365), @(_, hh) [
        line([-x(150), hh / 2 - lw], [x(150), lw])
        line([-lw - x(149), hh / 2], [lw, y(170)], [-dotSize / 2, y(170)])
      ]))
      at(x(1344), y(415), mkHint(text, "#hints/tutorial_newbie/naval/zone_marks_by_buoys", x(365)))
    ] })
}

let infCounterattack = mkSlidePage("ui/images/missions_tutorial/tutorial_inf_counterattack?P1",
  @(hint, _w, _h) [
    hint(0.05, 0.32, 0, 1, "#hints/inf_counterattack/stage_1_desc")
    hint(0.55, 0.32, 0, 1, "#hints/inf_counterattack/stage_2_desc")
    hint(0.3, 0.82, 0, 1, "#hints/inf_counterattack/attackers_victory_desc", 0.4)
    hint(0.3, 0.91, 0, 1, "#hints/inf_counterattack/defense_victory_desc", 0.4)
  ])

function infConfrontation(parts, size) {
  let { image } = parts
  let text = @(_, value, opts) parts.text(INF_CONFRONTATION_HINT, value, opts)
  let [area, x, y] = mkPageCanvas(size)
  let column = @(items) { flow = FLOW_VERTICAL, children = items.map(@(value) mkHint(text, value, x(470))) }
  return image("!ui/images/missions_tutorial/tutorial_inf_confrontation?P1", {
    id = "help_background_image",
    size = area,
    children = [

      at(x(60), y(75), mkHint(text, "#hints/inf_confrontation/stage_header_desc", x(470)))
      at(x(60), y(200), column([
        "#hints/inf_confrontation/stage_action_1_desc",
        "#hints/inf_confrontation/stage_action_2_desc",
        "#hints/inf_confrontation/stage_action_3_desc"
      ]))
      at(x(60), y(370), mkHint(text, "#hints/inf_confrontation/stage_winner_desc", x(470)))


      at(x(1230), y(75), mkHint(text, "#hints/inf_confrontation/stage_winner_note_2", x(470),
        lineToLeft(x, 230)))

      at(x(1230), y(215), column([
        "#hints/inf_confrontation/stage_note_1_desc",
        "#hints/inf_confrontation/stage_note_2_desc",
        "#hints/inf_confrontation/stage_note_3_desc"
      ]))


      at(x(110), y(580), mkHint(text, "#hints/inf_confrontation/map_note_1", x(200),
        lineToZoneLeft(x, y, 110, 580, 65, 690)))
      at(x(260), y(730), mkHint(text, "#hints/inf_confrontation/map_note_2", x(180),
        lineToLeft(x, 90)))

      at(x(840), y(560), mkHint(text, "#hints/inf_confrontation/capzone_note_1", x(300),
        lineToLeft(x, 70)), 1)

      at(x(840), y(730), mkHint(text, "#hints/inf_confrontation/capzone_note_2", x(330)), 1)
      at(x(840), y(800), mkHint(text, "#hints/inf_confrontation/capzone_note_3", x(250)), 1)


      at(x(975), y(550), mkHint(text, "#hints/inf_confrontation/vehicle_note_1", x(440)))
      at(x(1300), y(800), mkHint(text, "#hints/inf_confrontation/vehicle_note_2", x(400)))
    ]
  })
}


return freeze({
  airDomination
  airfieldCapture
  groundStrike
  groundCapture
  groundExtraction
  navalDomination
  infCounterattack
  infConfrontation
})
