from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/matchingRooms/fillCountriesList.nut" import fillCountriesList
from "%scripts/matchingRooms/sessionInfoData.nut" import getSessionInfoData
from "%scripts/dagui_library.nut" import *

function createInfoRows(scene, rows) {
  let rowsObj = scene.findObject("session_info_rows")
  if (!rowsObj?.isValid() || rowsObj.childrenCount() > 0)
    return

  let markup = handyman.renderCached("%gui/mpLobby/sessionInfoRows.tpl", { rows })
  scene.getScene().replaceContentFromText(rowsObj, markup, markup.len(), null)
}

function clearInfo(scene) {
  showObjById("session_info_list", false, scene)
  showObjById("session_vehicles", false, scene)
}

function fillInfoRow(scene, row) {
  let obj = scene.findObject(row.id)
  if (!obj?.isValid())
    return

  obj.show(row.value != null)
  if (row.value != null) {
    obj.findObject("title").setValue(row.title)
    obj.findObject("value").setValue(row.value)
  }
  if ("tooltip" in row)
    obj.tooltip = row.tooltip
}

function fillSessionVehicles(scene, vehicles) {
  let blockObj = scene.findObject("session_vehicles")
  if (!blockObj?.isValid())
    return

  blockObj.show(vehicles != null)
  if (vehicles == null)
    return

  let guiScene = scene.getScene()
  foreach (teamId in ["A", "B"]) {
    let teamObj = blockObj.findObject($"session_vehicles_{teamId}")
    let idx = vehicles.findindex(@(v) v.teamId == teamId)
    teamObj.show(idx != null)
    if (idx == null)
      continue

    teamObj.hasSeparator = idx > 0 ? "yes" : "no"
    let markup = handyman.renderCached("%gui/mpLobby/sessionTeamVehicles.tpl", vehicles[idx])
    guiScene.replaceContentFromText(teamObj, markup, markup.len(), null)
  }
}

return function(scene, sessionInfo) {
  if (!checkObj(scene))
    return

  if (!sessionInfo)
    return clearInfo(scene)

  showObjById("session_info_list", true, scene)
  let { teamsCountries, rows, slotbarOverride, vehicles } = getSessionInfoData(sessionInfo)
  createInfoRows(scene, rows)

  let [countriesA, countriesB] = teamsCountries
  let cObj1 = scene.findObject("countries1")
  let cObj2 = scene.findObject("countries2")
  if (checkObj(cObj1)) {
    cObj1.show(true)
    fillCountriesList(cObj1, countriesA)
    cObj2.show(countriesB != null)
    if (countriesB != null)
      fillCountriesList(cObj2, countriesB)
  }
  let vsObj = scene.findObject("vsText")
  if (checkObj(vsObj))
    vsObj.show(countriesB != null)

  foreach (row in rows)
    fillInfoRow(scene, row)

  let slObj = scene.findObject("slotbar_override")
  if (checkObj(slObj))
    slObj.setValue(slotbarOverride)

  fillSessionVehicles(scene, vehicles)
}
