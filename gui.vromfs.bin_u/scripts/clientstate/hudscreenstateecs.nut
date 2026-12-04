import "%sqstd/ecs.nut" as ecs

let hudScreenStateQuery = ecs.SqQuery("hudScreenStateQuery", {
  comps_rw = [["in_tactical_map", ecs.TYPE_BOOL], ["in_mp_stat_screen", ecs.TYPE_BOOL]]
  comps_rq = ["hud"]
})

function setHudScreenState(compName, value) {
  local isFound = false
  hudScreenStateQuery(function(_, comp) {
    comp[compName] = value
    isFound = true
  })
  if (!isFound && value)
    ecs.g_entity_mgr.createEntitySync("hud_screen_state", { [compName] = value })
}

return freeze({ setHudScreenState })
