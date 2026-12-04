from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "math" import min
from "%rGui/components/text.nut" import pictureName
from "%rGui/help/helpParts.nut" import fontTiny, fontNormal
import "%rGui/components/scrollBox.nut" as scrollBox
import "%appGlobals/style/cssColors.nut" as cssColors

let SHORTCUTS = freeze({ font = fontTiny, color = cssColors.commonTextColor })

return function(parts, size) {
  let { kbKey, text, dataOf } = parts
  let kbh = px("@kbh")
  let pad = px("@kbPad")
  let halfKey = px("0.5@kbh")
  let key = @(id, label = null, w = kbh, font = fontNormal) kbKey(id, label ?? id, { size = [w, kbh], font })
  let small = @(id, label, w = kbh) key(id, label, w, fontTiny)
  let tall = @(id, label, font = fontNormal) kbKey(id, label, { size = [kbh, 2 * kbh + pad], font, pos = [0, -kbh - pad] })
  let shifted = @(dx, k) k.__merge({ margin = [pad, pad, pad, pad + dx] })
  let chars = @(list) list.map(@(c) key(c))
  
  let moved = @(dx, keys) keys.map(@(k) k.__merge({ transform = { translate = [dx, 0] } }))
  let row = @(children) { size = [SIZE_TO_CONTENT, kbh + pad], flow = FLOW_HORIZONTAL, children }

  let keyboard = {
    rendObj = ROBJ_9RECT
    image = Picture(pictureName("#ui/gameuiskin#button00"))
    texOffs = px("4")
    screenOffs = px("4")
    padding = [px("0.5@kbPad"), 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      { margin = [0, 0, px("1*@scrn_tgt/100.0"), 0], flow = FLOW_HORIZONTAL, children = [
        key("Esc", "#key/Esc"),
        shifted(px("0.5@kbh+1@kbPad"), key("F1")), key("F2"), key("F3"), key("F4"),
        shifted(halfKey, key("F5")), key("F6"), key("F7"), key("F8"),
        shifted(halfKey, key("F9")), key("F10"), key("F11"), key("F12"),
        shifted(halfKey, small("Prnt_Scrn", "#key/Prnt_Scrn/short")), small("Scroll_Lock", "#key/Scroll_Lock/short"),
        small("Break", "#key/Break")
      ] }
      { flow = FLOW_HORIZONTAL, children = [
        { flow = FLOW_VERTICAL, children = [
          row(chars(const ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]).append(
            small("Backspace", "#key/Backspace/short", px("1.5@kbh")))
            .extend(moved(halfKey, [key("Insert", "#key/Insert/short"), small("Home", "#key/Home"), small("Page_Up", "#key/Page_Up/short")])))
          row([small("Tab", "#key/Tab", px("1.5@kbh"))].extend(chars(const ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]", "\\"]))
            .extend(moved(halfKey, [small("Delete", "#key/Delete/short"), small("End", "#key/End"), small("Page_Down", "#key/Page_Down/short")])))
          row([small("Caps_Lock", "#key/Caps_Lock/short", px("1.75@kbh"))].extend(chars(const ["A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'"]))
            .append(key("Enter", "#key/Enter", px("1.75@kbh+1@kbPad"))))
          row([small("Shift", "#key/Shift", px("2@kbh"))].extend(chars(const ["Z", "X", "C", "V", "B", "N", "M", ",", ".", "/"]))
            .append(small("Right_Shift", "#key/Shift", px("2.5@kbh+2@kbPad")), shifted(px("1.5@kbh+1@kbPad"), small("Up", "#key/Up"))))
          row([
            small("Ctrl", "#key/Ctrl", px("1.5@kbh")), small("Alt", "#key/Alt", px("1.25@kbh")),
            key("Space", "#key/Space", px("9@kbh+9@kbPad")),
            small("Right_Alt", "#key/Alt", px("1.25@kbh")), small("Right_Ctrl", "#key/Ctrl", px("1.5@kbh"))
          ].extend(moved(halfKey, [small("Left", "#key/Left"), small("Down", "#key/Down"), small("Right", "#key/Right")])))
            .__update({ margin = [0, 0, pad, 0] })
        ] }
        { margin = [0, 0, 0, kbh], flow = FLOW_VERTICAL, children = [
          row([small("Num_Lock", "#key/Num_Lock/short"), key("Num_bar", "/"), key("Num_star", "*"), key("Num_minus", "-")])
          row([key("Num_7", "7"), key("Num_8", "8"), key("Num_9", "9")])
          row([key("Num_4", "4"), key("Num_5", "5"), key("Num_6", "6"), tall("Num_plus", "+")])
          row([key("Num_1", "1"), key("Num_2", "2"), key("Num_3", "3")])
          row([key("Num_0", "0", px("2@kbh+1@kbPad")), small("Num_Del", "#key/Delete/short"), tall("Num_Enter", "#key/Enter", fontTiny)])
        ] }
      ] }
    ]
  }

  let framePadding = px("@framePadding")
  let keyboardSize = calc_comp_size(keyboard)
  let mouseBoxW = size[0] - 2 * framePadding - keyboardSize[0]
  let mouseBoxH = px("6@kbh+5@kbPad+1*@scrn_tgt/100.0")
  let mouseH = min(mouseBoxH, (mouseBoxW * 205.0 / 134 + 0.5).tointeger())
  let mouseW = (mouseH * 134.0 / 205 + 0.5).tointeger()
  let m = @(v) (v * mouseH / 205.0 + 0.5).tointeger()
  let mouseKey = @(id, label, w, h, x, y, font = fontNormal) kbKey(id, label,
    { size = [m(w), m(h)], pos = [x, y], font, mouseImage = $"#ui/images/controls/mouse_{id.slice(0, 1).tolower()}b" })
  let mouse = {
    size = [mouseBoxW, mouseBoxH]
    pos = [0, 2 * pad]
    children = {
      size = [mouseW, mouseH]
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      rendObj = ROBJ_9RECT
      image = Picture(pictureName("#ui/images/controls/mouse"))
      texOffs = px("4")
      screenOffs = px("4")
      color = cssColors.mousekeyActiveBgColor
      children = [
        mouseKey("LMB", "#key/LMB", 65, 69, mouseW / 2 - m(65) - m(2), 0)
        mouseKey("RMB", "#key/RMB", 65, 69, mouseW / 2 + m(2), 0)
        mouseKey("MMB", "#key/MMB", 24, 57, mouseW / 2 - m(24) / 2, m(90) - m(57), fontTiny)
      ]
    }
  }

  let columns = dataOf("full_shortcuts_texts")?.columns ?? []
  let textsW = size[0] - 2 * framePadding
  let textsH = size[1] - 2 * framePadding - keyboardSize[1] - px("5")
  let mkTexts = @(w) { size = [w, SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL,
    children = columns.map(@(t) text(SHORTCUTS, t, { width = w / columns.len() })) }
  let texts = mkTexts(textsW)
  let fitsH = calc_comp_size(texts)[1] <= textsH
  
  let scrollH = fitsH ? 0 : calc_comp_size(mkTexts(textsW - cssConst("scrollBarSize")))[1]
  return {
    size
    padding = framePadding
    flow = FLOW_VERTICAL
    gap = px("5")
    children = [
      { flow = FLOW_HORIZONTAL, children = [keyboard, mouse] }
      fitsH ? texts : scrollBox({ size = [textsW, textsH], contentHeight = Watched(scrollH) }, @(w, _, _) mkTexts(w))
    ]
  }
}
