import "%sqstd/ecs.nut" as ecs

let bgModelNameQuery = ecs.SqQuery("expoBgModelNameQuery", {
  comps_ro = [["background_model__unitName", ecs.TYPE_STRING, ""]]
})


let unitClassNameQuery = ecs.SqQuery("expoUnitClassNameQuery", {
  comps_ro = [["unit__className", ecs.TYPE_STRING, ""]]
})

let tracerQuery = ecs.SqQuery("expoTracerQuery", {
  comps_rq = ["expo_model_tracer__outlineModel"]
})

let shellQuery = ecs.SqQuery("expoShellQuery", {
  comps_rq = ["demonstrated_shell"]
  comps_ro = [
    ["demonstrated_shell__unitName", ecs.TYPE_STRING, ""],
    ["demonstrated_shell__blk", ecs.TYPE_STRING, ""],
    ["demonstrated_shell__bulletType", ecs.TYPE_STRING, ""],
    ["demonstrated_shell__bullets", ecs.TYPE_INT, 0],
  ]
})

function getTracedUnitName(eid) {
  if (eid == ecs.INVALID_ENTITY_ID)
    return ""
  let bgName = bgModelNameQuery(eid, @(_, comp) comp.background_model__unitName) ?? ""
  if (bgName != "")
    return bgName
  return unitClassNameQuery(eid, @(_, comp) comp.unit__className) ?? ""
}

function getTracedShellInfo(eid) {
  if (eid == ecs.INVALID_ENTITY_ID)
    return null
  return shellQuery(eid, @(_, comp) {
    unitName = comp.demonstrated_shell__unitName
    bulletNameOrWeaponBlk = comp.demonstrated_shell__blk
    bulletType = comp.demonstrated_shell__bulletType
    bullets = comp.demonstrated_shell__bullets
  })
}

function isExpoActive() {
  local active = false
  tracerQuery.perform(@(_eid, _comp) active = true)
  return active
}

return freeze({
  getTracedUnitName
  getTracedShellInfo
  isExpoActive
})
