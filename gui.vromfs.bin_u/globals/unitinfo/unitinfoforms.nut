
const HIDDEN_IN_HANGAR = {
  ["aircraft-addInfo"] = true, ["aircraft-type"] = true, ["aircraft-image-nest"] = true, ["aircraft-spare-tr"] = true,
  ["aircraft-free_repairs-tr"] = true, ["aircraft-repair_cost_per_min-tr"] = true, ["aircraft-max_repair_cost-tr"] = true,
  ["aircraft-full_repair_time_crew-tr"] = true, current_game_mode_footnote_text = true, topValueHint = true
}
const HIDDEN_IN_MODAL = {
  ["aircraft-progress-maxSpeed"] = true, ["aircraft-progress-climbSpeed"] = true, ["aircraft-progress-turnTime"] = true,
  ["aircraft-wingPlaneStrengthVne-tr"] = true, ["aircraft-wingPlaneStrengthMne-tr"] = true,
  ["aircraft-gearDestructionIndSpeed-tr"] = true, ["aircraft-flapsDestructionIndSpeed-tr"] = true
}

return freeze({ HIDDEN_IN_HANGAR, HIDDEN_IN_MODAL })
