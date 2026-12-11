import "DataBlock" as DataBlock
from "%rGui/planeState/planeToolsState.nut" import BlkFileName
from "%rGui/planeCockpit/instrumentsPage/hsd.nut" import hsdSettingsUpd
from "%rGui/planeCockpit/instrumentsPage/digitalDevices.nut" import devicesSettingUpd
from "%rGui/planeRwr.nut" import rwrSettingUpd
from "%rGui/radar.nut" import radarSettingsUpd
from "%rGui/tws.nut" import mfdRwrSettingsUpd
from "%rGui/planeIls.nut" import ilsSettingsUpd
from "%rGui/planeHmd.nut" import hmdSettingsUpd
from "%rGui/planeMfdCamera.nut" import mfdCameraSettingUpd
from "%rGui/planeCockpit/customPageBuilder.nut" import customPageSettingsUpd
from "%rGui/globalState.nut" import isInFlight
from "%rGui/hudState.nut" import unitType
from "%rGui/hudUnitType.nut" import isAirUnitType
from "blkLoad" import tryLoadBlk
from "%rGui/globals/ui_library.nut" import *



function loadPageList(page_list_blk, blks_to_set, custom_pages_blks) {
  if (page_list_blk == null)
    return
  for (local j = 0; j < page_list_blk.blockCount(); ++j) {
    let pageBlk = page_list_blk.getBlock(j)
    let typeStr = pageBlk.getStr("type", "")
    if (typeStr == "custom" || pageBlk.getStr("pageName", "") != "")
      custom_pages_blks.append(pageBlk)
    if (typeStr != "custom")
      blks_to_set[typeStr] <- pageBlk
  }
}

function gatherPageBlksToUpdateSettings(mfdBlk) {
  let blksToSet = {}
  let customPagesBlks = []
  for (local i = 0; i < mfdBlk.blockCount(); ++i) {
    let displayBlk = mfdBlk.getBlock(i)
    let pageListBlk = displayBlk.getBlockName() == "mfdScreenManager"
      ? displayBlk.getBlockByName("pages")
      : displayBlk
    loadPageList(pageListBlk, blksToSet, customPagesBlks)
  }
  return { blksToSet, customPagesBlks }
}

function updateSettings(blk_name) {
  if (blk_name == "")
    return
  let blk = DataBlock()
  let fileName = $"gamedata/flightModels/{blk_name}.blk"
  if (!tryLoadBlk(blk, fileName))
    return

  ilsSettingsUpd(blk)
  hmdSettingsUpd(blk)
  mfdCameraSettingUpd(blk)
  let cockpitBlk = blk.getBlockByName("cockpit")
  if (!cockpitBlk)
    return
  let devicesBlk = cockpitBlk.getBlockByName("digitalDevices")
  if (devicesBlk)
    devicesSettingUpd(devicesBlk)
  let mfdBlk = cockpitBlk.getBlockByName("multifunctionDisplays")
  if (!mfdBlk)
    return

  rwrSettingUpd(mfdBlk, blk.getStr("rwrIndicator", ""))

  let { blksToSet, customPagesBlks } = gatherPageBlksToUpdateSettings(mfdBlk)
  foreach(typeStr, pageBlk in blksToSet) {
    if (typeStr == "hsd")
      hsdSettingsUpd(pageBlk)
    else if (typeStr == "radar" || typeStr == "radar_b_round")
      radarSettingsUpd(pageBlk, blk.getBool("chinaLang", false))
    else if (typeStr == "rwr")
      mfdRwrSettingsUpd(pageBlk)
  }
  let isChina = blk.getBool("chinaLang", false)
  let isMetricMfd = blk.getBool("isMetricMfd", false)
  foreach(pageBlk in customPagesBlks) {
    if (isChina && !pageBlk.paramExists("chinaLang"))
      pageBlk.setBool("chinaLang", true)
    if (isMetricMfd && !pageBlk.paramExists("isMetricUnits"))
      pageBlk.setBool("isMetricUnits", true)
    customPageSettingsUpd(pageBlk)
  }
}
let unitBlkNameInFlight = keepref(Computed(@() isInFlight.get() && isAirUnitType(unitType.get()) ? BlkFileName.get() : ""))
unitBlkNameInFlight.subscribe(updateSettings)
