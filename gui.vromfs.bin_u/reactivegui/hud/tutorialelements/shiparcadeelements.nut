import "%rGui/style/cssColor.nut" as cssColor
from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import tutPx, center, hudText, mediumText, skinImage,
  underlay, placed, hint
from "%rGui/globals/ui_library.nut" import *

let activeColor = cssColor("activeTextColor")
let gap = tutPx(5)
let gamepadSized = freeze({ place = "hudGamepadSized" })
let hintGapLeft = [0, 0, 0, gap]
let sideGaps = [0, gap]
let spaced = @(margin, comp) { margin, children = comp }

let title = @(locId, ovr = {}) mediumText($"missions/tutorial_ship_action/{locId}", { color = activeColor }.__update(ovr))
let greyTitle = @(locId) title(locId, { color = cssColor("commonTextColor") })
let icon = @(name, w, h, ovr = {}) skinImage(name, [tutPx(w), tutPx(h)], ovr)
let row = @(children, ovr = {}) { flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children }.__update(ovr)
let column = @(children, ovr = {}) { flow = FLOW_VERTICAL, halign = ALIGN_CENTER, children }.__update(ovr)


let cardBackground = @() {
  rendObj = ROBJ_IMAGE
  size = [shHud(39), shHud(22)]
  image = Picture("!ui/gameuiskin/ship_tutorial_background.avif")
  color = 0xB2B2B2B2
}

let card = @(id, atY, content, offset = null) {
  id
  content = @() placed({
    children = [
      underlay(cardBackground())
      content()
    ]
  }, [0.5, atY], [0.5, 0], offset)
}

let textCard = @(id, locId, below) card(id, 0.15, @() column([title(locId), below()]))

let iconCard = @(id, iconName, locId, shortcut, atY = 0.125) card(id, atY, @() column([
  icon(iconName, 50, 50, { margin = [0, 0, gap, 0] })
  row([title(locId), spaced(hintGapLeft, hint(shortcut))])
]))

let rotationArrows = @(shortcut) row([
  icon("ship_tutorial_direction_clockwise.svg", 70, 60)
  spaced(sideGaps, hint(shortcut))
  icon("ship_tutorial_direction_counterclockwise.svg", 70, 60)
], { valign = ALIGN_BOTTOM, transform = { translate = [0, -gap] } })

let movementButtons = @() row([
  column([
    title("full_forward")
    title("full_back", { margin = [gap, 0, 0, 0] })
  ], { halign = ALIGN_RIGHT })
  column([
    column([icon("ship_tutorial_direction_up.svg", 30, 30), hint("{{ship_main_engine=max}}", gamepadSized)])
    column([hint("{{ship_main_engine=min}}", gamepadSized), icon("ship_tutorial_direction_down.svg", 30, 30)],
      { margin = [gap, 0, 0, 0] })
  ], { margin = [0, 0, 0, gap] })
  row([hint("{{ID_SHIP_FULL_STOP}}"), title("stop", { margin = hintGapLeft })], { margin = hintGapLeft, valign = ALIGN_TOP })
])

let steeringArrows = @() column([
  title("steering", { margin = [0, 0, gap, 0] })
  row([
    icon("ship_tutorial_direction_left.svg", 30, 30)
    hint("{{ship_steering=max}}")
    spaced(hintGapLeft, hint("{{ship_steering=min}}"))
    icon("ship_tutorial_direction_right.svg", 30, 30)
  ])
])

return [
  card("hud_tutorial_movement_info_button", 0.15, movementButtons, [tutPx(15), 0])
  card("hud_tutorial_steering_info_arrow", 0.15, steeringArrows)
  textCard("hud_tutorial_turn_info_arrow", "turn", @() rotationArrows("{{ship_mouse_aim_x}}"))
  textCard("hud_tutorial_camera_turn_info_arrow", "camera_turn", @() rotationArrows("{{camx+camy}}"))
  card("hud_tutorial_objective", 0.15, @() spaced(sideGaps, hint("missions/tutorial_ship_action/objective")))
  iconCard("hud_tutorial_binocular_info", "ship_tutorial_binoculars.svg", "binocular", "{{ID_TOGGLE_VIEW_SHIP}}", 0.15)
  iconCard("hud_tutorial_binocular_zoom_info", "ship_tutorial_binoculars.svg", "binocular_zoom", "{{ID_ZOOM_TOGGLE}}", 0.15)
  textCard("hud_tutorial_lock_target_info", "aim_target", @() hint("{{ID_LOCK_TARGET}}"))
  textCard("hud_tutorial_aim_info", "aim", @() icon("ship_tutorial_aiming.svg", 116, 40))
  textCard("hud_tutorial_fire_info", "fire", @() hint("{{ID_SHIP_WEAPON_ALL}}"))
  textCard("hud_tutorial_weak_point_info", "weak_point", @() icon("ship_tutorial_targeting.svg", 116, 40))
  card("hud_tutorial_defence_info", 0.125, @() column([
    greyTitle("defence")
    hudText("missions/tutorial_ship_action/defence_move",
      { color = cssColor("unlockHeaderColor") }.__update(center))
    icon("ship_tutorial_defence.svg", 160, 100)
  ]))
  card("hud_tutorial_maneuver_info", 0.125, @() column([greyTitle("maneuver"), icon("ship_tutorial_maneuver.svg", 200, 60)]))
  iconCard("hud_tutorial_repair_info", "icon_repair_in_progress.svg", "repair", "{{ID_SHIP_ACTION_BAR_ITEM_11}}")
  iconCard("hud_tutorial_extinguish_info", "dmg_ship_fire.svg", "extinguish", "{{ID_SHIP_ACTION_BAR_ITEM_6}}")
  iconCard("hud_tutorial_hole_info", "unwatering_in_progress.svg", "hole", "{{ID_REPAIR_BREACHES}}")
  card("hud_tutorial_smokescreen_info", 0.125, @() column([
    greyTitle("smoke")
    icon("ship_tutorial_smokescreen.avif", 160, 80)
  ]))
  iconCard("hud_tutorial_torpedo_sight_info", "torpedo_sight.avif", "torpedo_sight", "{{ID_SHIP_TORPEDO_SIGHT}}")
  card("hud_tutorial_torpedo_fire_info", 0.125, @() column([
    icon("ship_tutorial_torpedo_sight.svg", 160, 80)
    row([greyTitle("torpedo_fire"), spaced(hintGapLeft, hint("{{ID_SHIP_WEAPON_TORPEDOES}}"))])
  ]))
]
