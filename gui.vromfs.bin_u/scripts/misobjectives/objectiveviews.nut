from "%scripts/dagui_library.nut" import *
from "%scripts/misObjectives/objectiveStatus.nut" import getObjectiveStatusByCode
from "guiMission" import get_objectives_list, OBJECTIVE_TYPE_PRIMARY, OBJECTIVE_TYPE_SECONDARY


function getObjectiveViews() {
  let res = get_objectives_list()
    .filter(@(o) o.status > 0 && (o.type == OBJECTIVE_TYPE_PRIMARY || o.type == OBJECTIVE_TYPE_SECONDARY))
    .map(@(o) { type = o.type, id = o.id, isPrimary = o.type == OBJECTIVE_TYPE_PRIMARY,
      image = getObjectiveStatusByCode(o.status).missionObjImg,
      text = (o?.mapSquare ?? "") == "" ? loc(o.text) : "".concat(loc(o.text), "  ", o.mapSquare) })
  return res.sort(@(a, b) a.type <=> b.type || a.id <=> b.id)
}

return freeze({ getObjectiveViews })
