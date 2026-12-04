from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/commonBg.nut" import mkPattern
from "%rGui/help/helpParts.nut" import at, mkCanvas, CAPTION, fontNormal, constColor

const WHITE = 0xFFFFFFFF
let BUBBLE = freeze({ font = fontNormal, color = WHITE })
let bubblePadding = [px("10@sf/@pf"), px("10@sf/@pf"), px("10@sf/@pf"), px("54@sf/@pf")]
let iconSize = px("40@sf/@pf")
let iconPos = [px("8@sf/@pf") - bubblePadding[3], 0]
let dotSize = px("11@sf/@pf")
let shadowOffset = px("1@helpLineShadowOffset")
let shadowColor = constColor("helpLineShadowColor")


function mkControllerPage(title, picture, aspect, hasShadows, items) {
  let lineW = hasShadows ? px("1@dp") : px("1*@sf/@pf_outdated")
  return function(parts, size) {
    let { text, image } = parts
    let rootH = aspect == null ? size[1] : (aspect * size[0] + 0.5).tointeger()
    let boxH = (rootH * (1 + 150.0 / 642) + 0.5).tointeger()
    let [x, y] = mkCanvas([(1.46 * boxH + 0.5).tointeger(), boxH], 1288, 880)
    let imgH = (0.38 * 840 / 642 * rootH + 0.5).tointeger()
    let bubbleBg = { rendObj = ROBJ_9RECT, color = WHITE, texOffs = px("10@dp"), screenOffs = px("10@dp"),
      image = Picture(pictureName("#ui/gameuiskin#controls_help_bubble.svg:32:32:K")) }
    let dotPic = Picture(pictureName("#ui/gameuiskin#controls_help_point.svg"))
    
    let shadowOf = @(rendObj, pic = null) !hasShadows ? null
      : { size = FLEX, pos = [shadowOffset, shadowOffset], rendObj, image = pic, color = shadowColor }
    let solid = @(lineSize) { size = lineSize, rendObj = ROBJ_SOLID, color = WHITE, children = shadowOf(ROBJ_SOLID) }
    
    let icon = @(id, rotate = null) { size = [0, FLEX], pos = iconPos, valign = ALIGN_CENTER,
      children = image(rotate == null ? "" : "#ui/gameuiskin#controls_help_arrow.svg", { id, size = iconSize, rotate }) }
    let builders = {
      hline = @(cx, cy, w, ax) at(x(cx), y(cy), solid([x(w), lineW]), ax, 0.5)
      vline = @(cx, cy, h, ay) at(x(cx), y(cy), solid([lineW, y(h)]), 0.5, ay)
      dot = @(cx, cy) at(x(cx), y(cy),
        { size = dotSize, rendObj = ROBJ_IMAGE, image = dotPic, color = WHITE, children = shadowOf(ROBJ_IMAGE, dotPic) }, 0.5, 0.5)
      bubble = @(id, imgId, cx, cy, ax, minW) at(x(cx), y(cy),
        text(BUBBLE, "", { id, minWidth = x(minW), padding = bubblePadding, children = icon(imgId) })?.__update(bubbleBg),
        ax, 0.5)
      group = @(cx, cy, ax, w, h, rows) at(x(cx), y(cy), bubbleBg.__merge({ size = [x(w), y(h)],
        children = rows.map(@(row, idx) at(0, y(h) * (2 * idx + 1) / 8,
          text(BUBBLE, "", { id = row[0], width = x(w), padding = bubblePadding,
            children = type(row[1]) == "string" ? icon(row[1]) : icon(null, row[1]) }), 0, 0.5))
      }), ax, 0.5)
    }
    let root = { size = [size[0], rootH], children = [
      mkPattern("#ui/gameuiskin#pattern_dark_diag_lines", [size[0], rootH])
      at(size[0] / 2, (25.0 / 642 * rootH + 0.5).tointeger(), text(CAPTION, title, { halign = ALIGN_CENTER }), 0.5)
      at(size[0] / 2, rootH / 2 + (20.0 / 642 * rootH + 0.5).tointeger(),
        image(picture, { size = [(imgH * 840.0 / 452 + 0.5).tointeger(), imgH] }), 0.5, 0.5)
      at(size[0] / 2, rootH / 2 + (5.0 / 642 * rootH + 0.5).tointeger(), {
        size = [x(1288), y(880)]
        children = items.map(@(item) builders[item[0]].acall([null].extend(item.slice(1))))
      }, 0.5, 0.5)
    ] }
    return at(size[0] / 2, size[1] / 2, root, 0.5, 0.5)
  }
}


function hotasPage(parts, size) {
  let rootH = (0.511 * size[0] + 0.5).tointeger()
  return at(size[0] / 2, size[1] / 2, { size = [size[0], rootH], children = [
    mkPattern("#ui/gameuiskin#pattern_dark_diag_lines", [size[0], rootH])
    at(size[0] / 2, rootH / 2, parts.image("", { id = "image", size = [(1.4 * rootH + 0.5).tointeger(), rootH] }), 0.5, 0.5)
  ] }, 0.5, 0.5)
}

let DIRPAD_ROWS = [["joy_dirpad_up", 0], ["joy_dirpad_left", 270], ["joy_dirpad_right", 90], ["joy_dirpad_down", 180]]
let ACTION_ROWS = [["joy_button_y", "ctrl_img_button_y"], ["joy_button_x", "ctrl_img_button_x"],
  ["joy_button_b", "ctrl_img_button_b"], ["joy_button_a", "ctrl_img_button_a"]]

let PS_TOP = [
  ["vline", 644, 200, 170, 0], ["dot", 644, 370],
  ["bubble", "joy_mouse", "ctrl_img_touchpad", 644, 200, 0.5, 290],
  ["bubble", "joy_button_back", "ctrl_img_button_back", 644, 260, 0.5, 290],
  ["vline", 428, 200, 95, 0], ["hline", 254, 200, 173, 0], ["dot", 428, 294],
  ["bubble", "joy_l_trigger", "ctrl_img_l_trigger", 394, 200, 1, 340],
  ["vline", 860, 200, 95, 0], ["hline", 1034, 200, 173, 1], ["dot", 860, 294],
  ["bubble", "joy_r_trigger", "ctrl_img_r_trigger", 894, 200, 0, 340],
  ["vline", 416, 260, 66, 0], ["hline", 254, 260, 161, 0], ["dot", 416, 328],
  ["bubble", "joy_l_shoulder", "ctrl_img_l_shoulder", 394, 260, 1, 340],
  ["vline", 872, 260, 66, 0], ["hline", 1034, 260, 161, 1], ["dot", 872, 328],
  ["bubble", "joy_r_shoulder", "ctrl_img_r_shoulder", 894, 260, 0, 340]
]
let PS_BOTTOM = [
  ["hline", 166, 504, 239, 0], ["dot", 405, 504], ["group", 299, 504, 1, 330, 170, DIRPAD_ROWS],
  ["hline", 1122, 504, 239, 1], ["dot", 883, 504], ["group", 989, 504, 0, 330, 170, ACTION_ROWS],
  ["vline", 534, 570, 154, 0], ["dot", 534, 570],
  ["bubble", "joy_axis_l", "ctrl_img_l_stick_4", 628, 674, 1, 470],
  ["bubble", "joy_l_stick_pressed", "ctrl_img_l_stick_pressed", 628, 734, 1, 470],
  ["vline", 754, 570, 154, 0], ["dot", 754, 570],
  ["bubble", "joy_axis_r", "ctrl_img_r_stick_4", 660, 674, 0, 470],
  ["bubble", "joy_r_stick_pressed", "ctrl_img_r_stick_pressed", 660, 734, 0, 470]
]

return freeze({
  hotas = hotasPage
  xboxOne = mkControllerPage("#controls/help/xbox_one_title", "#ui/images/controller/controller_xbox_one.ddsx", null, false, [
    ["hline", 330, 307, 150, 0], ["dot", 485, 307],
    ["bubble", "joy_l_trigger", "ctrl_img_l_trigger", 394, 307, 1, 340],
    ["hline", 958, 307, 150, 1], ["dot", 803, 307],
    ["bubble", "joy_r_trigger", "ctrl_img_r_trigger", 894, 307, 0, 340],
    ["hline", 254, 358, 202, 0], ["dot", 456, 358],
    ["bubble", "joy_l_shoulder", "ctrl_img_l_shoulder", 394, 358, 1, 340],
    ["hline", 998, 380, 165, 1], ["vline", 832, 358, 22, 0], ["dot", 832, 358],
    ["bubble", "joy_r_shoulder", "ctrl_img_r_shoulder", 894, 380, 0, 340],
    ["hline", 340, 250, 260, 0], ["vline", 600, 250, 204, 0], ["dot", 600, 454],
    ["bubble", "joy_btn_share", "ctrl_img_button_back", 394, 250, 1, 340],
    ["hline", 948, 250, 260, 1], ["vline", 688, 250, 204, 0], ["dot", 688, 454],
    ["bubble", "joy_button_start", "ctrl_img_button_start", 894, 250, 0, 340],
    ["vline", 568, 545, 105, 0], ["hline", 317, 650, 252, 0], ["dot", 568, 545],
    ["group", 374, 648, 1, 330, 170, DIRPAD_ROWS],
    ["hline", 1038, 475, 239, 1], ["dot", 798, 475],
    ["group", 964, 510, 0, 330, 170, ACTION_ROWS],
    ["hline", 226, 482, 239, 0], ["dot", 470, 482],
    ["bubble", "joy_axis_l", "ctrl_img_l_stick_4", 374, 484, 1, 370],
    ["bubble", "joy_l_stick_pressed", "ctrl_img_l_stick_pressed", 374, 530, 1, 370],
    ["vline", 718, 580, 100, 0], ["dot", 718, 580],
    ["bubble", "joy_axis_r", "ctrl_img_r_stick_4", 660, 674, 0, 470],
    ["bubble", "joy_r_stick_pressed", "ctrl_img_r_stick_pressed", 660, 718, 0, 470]
  ])
  dualshock = mkControllerPage("#controls/help/dualshock4_title", "#ui/images/controller/controller_dualshock4.ddsx", 0.511, false,
    [].extend(PS_TOP).append(
      ["hline", 227, 375, 252, 0], ["dot", 482, 375],
      ["bubble", "joy_btn_share", "ctrl_img_button_share", 344, 375, 1, 290],
      ["hline", 1061, 375, 252, 1], ["dot", 806, 375],
      ["bubble", "joy_button_start", "ctrl_img_button_start", 944, 375, 0, 290]
    ).extend(PS_BOTTOM))
  dualsense = mkControllerPage("#controls/help/dualsense_title", "#ui/images/controller/controller_dualsense.ddsx", 0.511, true,
    [].extend(PS_TOP).extend(PS_BOTTOM))
})
