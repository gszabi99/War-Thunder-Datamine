from "%rGui/globals/ui_library.nut" import *
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT

return function(parts, size) {
  let { text, keyFrame, image, point } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("#ui/images/help/country_us_fighter_anti_radioloc_missile.avif?P1", { id = "help_background_image", size = area, children = [
      at(x(845), y(415), point("arm_target_indicator_point"))
      at(x(950), y(350), text(HINT, "#controls/help/arm/target_indicator_label", { id = "arm_target_indicator_Label", maxWidth = x(250) }))
      at(x(115), y(330), point("arm_rwr_indicator_point"))
      at(x(200), y(200), text(HINT, "#controls/help/arm/rwr_indicator_label", { id = "arm_rwr_indicator_Label", maxWidth = x(250) }))
      at(x(1735), y(25), text(HINT, "#controls/help/arm/indicators_description_label", { id = "arm_indicators_description_Label", width = x(250) }), 1, 0)
      at(x(25), y(875), { size = [x(380), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/arm/arm_controls_header_label", { width = x(380) })
        keyFrame("{{ID_AGM_LOCK}}", "#hotkeys/ID_AGM_LOCK", { width = x(380), keepFlow = true })
        keyFrame("{{ID_SWITCH_SHOOTING_CYCLE_SECONDARY}}", "#hotkeys/ID_SWITCH_SHOOTING_CYCLE_SECONDARY", { width = x(380), keepFlow = true })
        keyFrame("{{ID_OPEN_VISUAL_WEAPON_SELECTOR}}", "#hotkeys/ID_OPEN_VISUAL_WEAPON_SELECTOR", { width = x(380), keepFlow = true })
        keyFrame("{{ID_AGM}}", "#hotkeys/ID_AGM", { width = x(380), keepFlow = true })
        keyFrame("{{ID_FIRE_SECONDARY}}", "#hotkeys/ID_FIRE_SECONDARY", { width = x(380), keepFlow = true })
      ] }, 0, 1)
    ] })
}
