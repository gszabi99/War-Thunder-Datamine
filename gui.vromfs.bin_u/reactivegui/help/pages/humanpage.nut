from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, CAPTION, HINT, borderWidth

let frameGroup = @(children, opts = {}) { flow = FLOW_VERTICAL, gap = -borderWidth, children }.__merge(opts)
let cellPadding = [px("4*@sf/@pf_outdated"), px("8*@sf/@pf_outdated")]
let keyCellPadding = [cellPadding[0], cellPadding[1], cellPadding[0], px("3*@sf/@pf_outdated")]
let firstBlockWidth = px("420*@sf/@pf")
let secondBlockWidth = px("360*@sf/@pf")
let CAPTION_FRAMED = HINT.__merge(CAPTION).__merge({ padding = cellPadding })

return function(parts, size) {
  let { text, image } = parts
  let keyFrame = @(keys, value, opts) parts.keyFrame(keys, value, { padding = keyCellPadding }.__merge(opts))
  let [area, x, y] = mkPageCanvas(size)
  return image("", { id = "help_background_image", size = area, children = [
      at(x(400), y(40), { size = [firstBlockWidth, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION_FRAMED,"#controls/help/human_control", { width = firstBlockWidth })
        { size = [SIZE_TO_CONTENT, px("2@blockInterval")] }
        frameGroup([
          keyFrame(["{{human_walk=max}}", "{{human_strafe=min}}", "{{human_walk=min}}", "{{human_strafe=max}}"], "#controls/help/human_move", { width = firstBlockWidth, isKeyGroup = true })
          keyFrame("{{ID_HUMAN_SPRINT}}", "#hotkeys/ID_HUMAN_SPRINT", { width = firstBlockWidth })
        ])
        { size = [SIZE_TO_CONTENT, px("2@blockInterval")] }
        frameGroup([
          keyFrame("{{ID_HUMAN_SHOOT}}", "#hotkeys/ID_HUMAN_SHOOT", { width = firstBlockWidth })
          keyFrame("{{ID_HUMAN_AIM}}", "#controls/help/human_aim", { width = firstBlockWidth })
        ])
        { size = [SIZE_TO_CONTENT, px("2@blockInterval")] }
        frameGroup([
          keyFrame("{{ID_HUMAN_CROUCH}}", "#hotkeys/ID_HUMAN_CROUCH", { width = firstBlockWidth })
          keyFrame("{{ID_HUMAN_CRAWL}}", "#hotkeys/ID_HUMAN_CRAWL", { width = firstBlockWidth })
          keyFrame("{{ID_HUMAN_RELOAD}}", "#hotkeys/ID_HUMAN_RELOAD", { width = firstBlockWidth })
          keyFrame("{{ID_HUMAN_WEAPON_MENU}}", "#hotkeys/ID_HUMAN_WEAPON_MENU", { width = firstBlockWidth })
        ])
      ] })
      at(x(1680), y(60), frameGroup([
        keyFrame("{{ID_HUMAN_MAIN_WEAPON}}", "#hotkeys/ID_HUMAN_MAIN_WEAPON", { width = secondBlockWidth })
        keyFrame("{{ID_HUMAN_PISTOL}}", "#hotkeys/ID_HUMAN_PISTOL", { width = secondBlockWidth })
        keyFrame("{{ID_HUMAN_SPECIAL_1}}", "#hotkeys/ID_HUMAN_SPECIAL_1", { width = secondBlockWidth })
        keyFrame("{{ID_HUMAN_USE_MEDKIT}}", "#hotkeys/ID_HUMAN_USE_MEDKIT", { width = secondBlockWidth })
        keyFrame("{{ID_HUMAN_MELEE}}", "#hotkeys/ID_HUMAN_MELEE", { width = secondBlockWidth })
        keyFrame("{{ID_HUMAN_THROW}}", "#hotkeys/ID_HUMAN_THROW", { width = secondBlockWidth })
      ], { size = [secondBlockWidth, SIZE_TO_CONTENT] }), 1, 0)
      at(x(30), y(470), { size = [firstBlockWidth, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION_FRAMED,"#controls/ID_HUMAN_UAV", { width = firstBlockWidth })
        { size = [SIZE_TO_CONTENT, px("2@blockInterval")] }
        frameGroup([
          keyFrame("{{ID_CONTROL_MODE_HUMAN_UAV}}", "#hotkeys/ID_CONTROL_MODE_HUMAN_UAV", { width = firstBlockWidth })
          keyFrame("{{ID_TOGGLE_VIEW_HUMAN_UAV}}", "#hotkeys/ID_TOGGLE_VIEW_HUMAN_UAV", { width = firstBlockWidth })
          keyFrame("{{human_uav_throttle=max_hold}}", "#controls/help/human_uav_up", { width = firstBlockWidth })
          keyFrame("{{human_uav_throttle=min_hold}}", "#controls/help/human_uav_down", { width = firstBlockWidth })
          keyFrame(["{{human_uav_roll=min_hold}}", "{{human_uav_roll=max_hold}}"], "#controls/human_uav_roll", { width = firstBlockWidth, isKeyGroup = true })
          keyFrame(["{{human_uav_pitch=min_hold}}", "{{human_uav_pitch=max_hold}}"], "#controls/human_uav_pitch", { width = firstBlockWidth, isKeyGroup = true })
          keyFrame(["{{human_uav_yaw=min_hold}}", "{{human_uav_yaw=max_hold}}"], "#controls/human_uav_yaw", { width = firstBlockWidth, isKeyGroup = true })
        ])
      ] })
      at(x(1100), y(470), { size = [secondBlockWidth, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION_FRAMED,"#controls/help/human_manpads", { width = secondBlockWidth })
        { size = [SIZE_TO_CONTENT, px("2@blockInterval")] }
        frameGroup([
          keyFrame("{{ID_HUMAN_AIM}}", "#controls/help/human_manpads_lock", { width = secondBlockWidth })
          keyFrame("{{ID_HUMAN_SHOOT}}", "#controls/help/human_manpads_launch", { width = secondBlockWidth })
        ])
      ] })
    ] })
}
