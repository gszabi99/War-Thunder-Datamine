from "%scripts/difficulty.nut" import get_difficulty_by_ediff
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/unit/unitInfoTexts.nut" import getUnitItemStatusText, getUnitRarity
from "%scripts/unit/unitBitStatus.nut" import getBitStatus
from "%scripts/unit/unitInfoView.nut" import decodeUnitInfoParams, getUnitInfoView, getUnitInfoTimersView
from "%scripts/viewUtils/objectTextUpdate.nut" import placePriceTextToButton
from "%scripts/unit/unitInfo.nut" import getUnitRealCost, getUnitCost, getPrevUnit
from "%scripts/slotbar/slotbarView.nut" import buildUnitSlot, fillUnitSlotTimers
from "%scripts/bonusModule.nut" import hideBonus
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/discounts/discountUtils.nut" import showAirDiscount
from "%scripts/unit/unitSupportPlane.nut" import hasSupportPlane, getUnitSupportPlaneData
from "%scripts/unit/unitInfoTooltips.nut" import fillTooltipsIds
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/modalInfo/modalInfo.nut" import isUseGamePad
from "string" import format
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let SecondsUpdater = require("%scripts/sqDagui/timer/secondsUpdater.nut")

const ROW_VALUE_IDS = {
  totalCrew = "total-crew"
  visibilityFactor = "aircraft-visibilityFactor-value"
  displacement = "ship-displacement-value"
  antiTorpedoProtection = "ship-antiTorpedoProtection-value"
  timedAwardHint = "timed_award_hint_text"
  currentGameModeFootnote = "current_game_mode_footnote_text"
}
const ROW_TITLE_IDS = {
  visibilityFactor = "aircraft-visibilityFactor-title"
  displacement = "ship-displacement-title"
  antiTorpedoProtection = "ship-antiTorpedoProtection-title"
  full_repair_time_crew = "aircraft-full_repair_time_label"
}

function fillProgressBar(obj, curExp, newExp, maxExp, isPaused = false) {
  if (!checkObj(obj) || !maxExp)
    return

  let guiScene = obj.getScene()
  if (!guiScene)
    return

  guiScene.replaceContent(obj, "%gui/countryExpItem.blk", this)

  local barObj = obj.findObject("expProgressOld")
  if (checkObj(barObj)) {
    barObj.show(true)
    barObj.setValue(1000.0 * curExp / maxExp)
    barObj.paused = isPaused ? "yes" : "no"
  }

  barObj = obj.findObject("expProgress")
  if (checkObj(barObj)) {
    barObj.show(true)
    barObj.setValue(1000.0 * newExp / maxExp)
    barObj.paused = isPaused ? "yes" : "no"
  }
}



function setReferenceMarker(obj, vMin, vMax, refer, modeName) {
  if (!checkObj(obj))
    return

  let refMarkerObj = obj.findObject("aircraft-reference-marker")
  if (checkObj(refMarkerObj)) {
    if (vMin == vMax || (modeName == "arcade")) {
      refMarkerObj.show(false)
      return
    }

    refMarkerObj.show(true)
    let left = min((refer - vMin) / (vMax - vMin), 1)
    refMarkerObj.left = format("%.3fpw - 0.5w)", left)
  }
}


function fillAirCharProgress(progressObj, vMin, vMax, cur) {
  if (!checkObj(progressObj))
    return
  if (vMin == vMax)
    return progressObj.show(false)
  else
    progressObj.show(true)
  let value = ((cur - vMin) / (vMax - vMin)) * 1000.0
  progressObj.setValue(value)
}

function fillAirInfoTimers(holderObj, air, timers, needShowExpiredMessage) {
  let { needShopInfo, showObtainInfo } = timers
  SecondsUpdater(holderObj, function(obj, _params) {
    let { isActive, condition, repairCost, rentTime, specialOfferTime, lockedCrewTime, promoText } =
      getUnitInfoTimersView(air, needShopInfo, needShowExpiredMessage, showObtainInfo)

    let hpTrObj = obj.findObject("aircraft-condition-tr")
    if (hpTrObj) {
      hpTrObj.show(condition != null)
      if (condition != null)
        hpTrObj.findObject("aircraft-condition").setValue(condition)
    }
    if (repairCost != null && obj.findObject("aircraft-repair_cost-tr")) {
      obj.findObject("aircraft-repair_cost-tr").show(repairCost.isShown)
      obj.findObject("aircraft-repair_cost").setValue(repairCost.text)
    }

    let rentObj = obj.findObject("unit_rent_time")
    if (checkObj(rentObj)) {
      let show = rentTime != null
      if (rentObj.isVisible() != show)
        rentObj.show(show)
      if (show && rentObj.getValue() != rentTime)
        rentObj.setValue(rentTime)
    }

    let discountObj = obj.findObject("special_offer_time")
    if (checkObj(rentObj)) {
      discountObj.show(specialOfferTime != null)
      if (specialOfferTime != null)
        discountObj.setValue(specialOfferTime)
    }

    let lockObj = showObjById("aircraft-lockedCrew", lockedCrewTime != null, obj)
    if (lockedCrewTime != null && lockObj)
      lockObj.findObject("time").setValue(lockedCrewTime)

    let promoObj = showObjById("aircraft-remainingTimeBuyInfo", promoText != null, obj)
    if (promoText != null && promoObj)
      promoObj.setValue(promoText)
    return !isActive
  })
}

function fillUnitInfo(unit, show, holderObj = null, handler = null, params = null) {
  handler = handler || handlersManager.getActiveRootHandler()
  if (!holderObj?.isValid()) {
    if (holderObj != null)
      return

    if (handler)
      holderObj = handler.scene.findObject("slot_info")
    if (!holderObj?.isValid())
      return
  }

  holderObj.show(show)
  if (!show || !unit)
    return

  let tableObj = holderObj.findObject("air_info_panel_table")
  if (tableObj?.isValid()) {
    let isShowProgress = isInArray(unit.esUnitType, [ ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER ])
    tableObj["showStatsProgress"] = isShowProgress ? "yes" : "no"
  }

  let decoded = decodeUnitInfoParams(unit, params)
  let { showShortestUnitInfo } = decoded
  let bitStatus = getBitStatus(unit, params)
  holderObj.shopStat = getUnitItemStatusText(bitStatus, false)
  holderObj.unitRarity = getUnitRarity(unit)

  let { inHangar = false } = params

  let getEdiffFunc = handler?.getCurrentEdiff
  let ediff = getEdiffFunc ? getEdiffFunc.call(handler) : getCurrentGameModeEdiff()
  let difficulty = get_difficulty_by_ediff(ediff)

  let view = getUnitInfoView(unit, decoded, ediff)

  local obj = holderObj.findObject("aircraft-name")
  if (obj?.isValid())
    obj.setValue(view.name)

  obj = holderObj.findObject("aircraft-type")
  if (obj?.isValid()) {
    obj.show(view.typeText != "")
    obj.setValue(view.typeText)
  }

  obj = holderObj.findObject("player_country_exp")
  if (obj?.isValid()) {
    let { research } = view
    obj.show(research != null)
    if (research != null) {
      let { total, isResearching, isSquadron, labelText, barCur, barNew } = research
      if (isSquadron)
        obj.isForSquadVehicle = "yes"
      fillProgressBar(obj, barCur, barNew, total, !isResearching)

      let labelObj = obj.findObject("exp")
      if (labelObj?.isValid())
        labelObj.setValue(labelText)
    }
  }

  obj = showObjById("aircraft-countryImg", !showShortestUnitInfo, holderObj)
  if (obj?.isValid() && !showShortestUnitInfo) {
    obj["background-image"] = view.countryIcon
    obj["tooltip"] = view.countryTooltip
  }

  if (view.image != null) {
    obj = holderObj.findObject("aircraft-image-nest")
    if (obj?.isValid() ?? false) {
      obj.findObject("aircraft-image")["background-image"] = view.image
      let countryImage = showObjById("country-image", !showShortestUnitInfo, obj)
      if (!showShortestUnitInfo)
        countryImage["background-image"] = view.flagImage
    }
  }

  if (showShortestUnitInfo)
    return

  showObjById("aircraft-country_and_level-tr", true, holderObj)
  showObjById("aircraft-tooltip-top_info", true, holderObj)
  showObjById("aircraft-tooltip-bottom_info", true, holderObj)

  let ageObj = holderObj.findObject("aircraft-age")
  if (ageObj?.isValid()) {
    let nameObj = ageObj.findObject("age_number")
    if (nameObj?.isValid())
      nameObj.setValue("".concat(loc("shop/age"), loc("ui/colon")))
    let yearsObj = ageObj.findObject("age_years")
    if (yearsObj?.isValid())
      yearsObj.setValue(view.ageText)
  }

  let { br } = view
  let brObj = showObjById("aircraft-battle_rating", br.isShown, holderObj)
  if (br.isShown) {
    brObj.findObject("aircraft-battle_rating-header")
      .setValue($"{loc("shop/battle_rating")}{loc("ui/colon")}")
    brObj.findObject("aircraft-battle_rating-value")
      .setValue(br.text)
  }

  let hasBattleRatingByTypes = br.byTypesText != ""
  let brByTypeObj = showObjById("aircraft-battle_rating-value_by_battle_types", hasBattleRatingByTypes, brObj)
  if (hasBattleRatingByTypes)
    brByTypeObj.setValue(br.byTypesText)

  foreach (id, row in view.rows) {
    holderObj.findObject(ROW_VALUE_IDS?[id] ?? $"aircraft-{id}")?.setValue(row.value)
    if ("title" in row)
      holderObj.findObject(ROW_TITLE_IDS[id])?.setValue(row.title)
    if ("topValue" in row) {
      holderObj.findObject($"aircraft-{id}-topValueDiv").show(row.topValue != null)
      if (row.topValue != null)
        holderObj.findObject($"aircraft-{id}-topValue").setValue(row.topValue)
    }
    if ("weaponmod" in row)
      holderObj.findObject($"aircraft-weaponmod-{id}")?.setValue(row.weaponmod)
    if ("progress" not in row)
      continue
    let { vMin, vMax, cur, refer } = row.progress
    let progressObj = holderObj.findObject($"aircraft-progress-{id}")
    setReferenceMarker(progressObj, vMin, vMax, refer, difficulty.crewSkillName)
    fillAirCharProgress(progressObj, vMin, vMax, cur)
    holderObj.findObject($"aircraft-{id}-wait")?.show(row.isWaiting)
  }
  let { showReferenceText } = view
  let refTextObj = holderObj.findObject("references_text")
  if (refTextObj?.isValid())
    refTextObj.show(showReferenceText)

  foreach (rowId, isShown in view.rowsShown)
    holderObj.findObject(rowId)?.show(isShown)

  let { canOpenUnitWindows } = view
  foreach (id, systemsView in { protection = view.protection, systems = view.systems }) {
    let trObj = systemsView == null ? null : holderObj.findObject($"aircraft-{id}-tr")
    if (!trObj?.isValid())
      continue
    let content = handyman.renderCached("%gui/unitInfo/unitSystems.tpl", systemsView)
    holderObj.getScene().replaceContentFromText(trObj.findObject($"aircraft-{id}"), content, content.len(), handler)

    if (!canOpenUnitWindows)
      showObjById("button-div", false, trObj)
    else
      trObj.findObject($"aircraft-{id}-btn")["unit"] = unit.name
  }

  let ammoTrObj = view.ammo == null ? null : holderObj.findObject("aircraft-ammo-tr")
  if (ammoTrObj?.isValid()) {
    let content = handyman.renderCached("%gui/unitInfo/unitBullets.tpl", view.ammo)
    holderObj.getScene().replaceContentFromText(ammoTrObj, content, content.len(), handler)
  }

  let engineTrObj = view.engine == null ? null : holderObj.findObject("aircraft-engine-tr")
  if (engineTrObj?.isValid()) {
    let content = handyman.renderCached("%gui/unitInfo/unitSystems.tpl", view.engine)
    holderObj.getScene().replaceContentFromText(engineTrObj.findObject("aircraft-engine"), content, content.len(), handler)
  }

  let { human } = view
  if (human != null) {
    foreach (objId, text in human.values)
      holderObj.findObject(objId).setValue(text)
    let iconsByObjId = {
      ["unit-weapon_mods"] = human.modsIcons,
      ["unit-squad_features_icons"] = human.squadIcons,
      ["unit-squad_armor"] = human.armorIcons,
    }
    foreach (objId, items in iconsByObjId) {
      let iconsObj = items == null ? null : holderObj.findObject(objId)
      if (iconsObj == null)
        continue
      let markup = handyman.renderCached("%gui/commonParts/imgFrame.tpl", { items })
      holderObj.getScene().replaceContentFromText(iconsObj, markup, markup.len(), handler)
    }
  }

  foreach (id, rewardView in view.rewardSources) {
    let formula = handyman.renderCached("%gui/debriefing/rewardSources.tpl", rewardView)
    holderObj.getScene().replaceContentFromText(holderObj.findObject($"aircraft-reward_{id}"), formula, formula.len(), handler)
  }

  let { repair } = view
  let fullRepairTd = holderObj.findObject("aircraft-full_repair_cost-td")
  if (repair != null && fullRepairTd) {
    local repairCostData = ""
    let discountsList = {}
    if (repair.isFree)
      repairCostData = format("textareaNoTab { smallFont:t='yes'; text:t='%s' }", repair.costText)
    else {
      let { modeName } = repair
      discountsList[modeName] <-$"{modeName}-discount"
      repairCostData = format("".concat("tdiv { ",
          "textareaNoTab {smallFont:t='yes' text:t='%s' }",
          "discount { id:t='%s'; text:t=''; pos:t='-1*@scrn_tgt/100.0, 0.5ph-0.55h'; position:t='relative'; rotation:t='8' }",
        "}\n"),
        repair.costText, discountsList[modeName])
    }
    holderObj.getScene().replaceContentFromText(fullRepairTd, repairCostData, repairCostData.len(), null)
    foreach (modeName, objName in discountsList)
      showAirDiscount(fullRepairTd.findObject(objName), unit.name, "repair", modeName)

    if (!repair.isFree)
      holderObj.findObject("aircraft-full_repair_time_crew-tr").tooltip = view.rows.full_repair_time_crew.title
    else
      hideBonus(holderObj.findObject("aircraft-full_repair_cost-discount"))
  }

  let priceObj = holderObj.findObject("aircraft_price")
  if(priceObj?.isValid())
    priceObj.findObject("aircraft_price_text_block").show(false)

  if (view.priceDiscount != null && priceObj?.isValid())
    placePriceTextToButton(holderObj, "aircraft_price", loc("events/air_can_buy"),
      getUnitCost(unit), 0, getUnitRealCost(unit), { textColor = "userlogColoredText" })

  let { prevUnitSlot } = view
  let unitNest = holderObj.findObject("prev_unit_nest")
  if (prevUnitSlot != null && unitNest?.isValid() && unitNest.findObject($"td_{prevUnitSlot}") == null) {
    let prevUnit = getPrevUnit(unit)
    let unitBlk = buildUnitSlot(prevUnit.name, prevUnit)
    holderObj.getScene().replaceContentFromText(unitNest, unitBlk, unitBlk.len(), handler)
    fillUnitSlotTimers(unitNest.findObject(prevUnit.name), prevUnit)
  }

  let usageRating = view.rows?.usageRating.rating
  if (usageRating != null)
    holderObj.findObject("aircraft-usageRating").overlayTextColor = $"usageRating{usageRating}"

  foreach (objId, weaponsView in { weaponsInfo = view.weaponsInfo, additionalWeaponsInfo = view.additionalWeaponsInfo }) {
    if (weaponsView == null)
      continue
    let weaponsInfoMarkup = handyman.renderCached("%gui/unitInfo/weaponsInfoMarkup.tpl", weaponsView)
    holderObj.getScene().replaceContentFromText(holderObj.findObject(objId), weaponsInfoMarkup, weaponsInfoMarkup.len(), handler)
  }

  let { secondaryWeapon } = view
  if (secondaryWeapon != null) {
    let secondaryWeaponDivObj = holderObj.findObject("secondaryWeapon-div")
    obj = showObjById("secondaryWeapon", true, secondaryWeaponDivObj)
    let secondaryWeaponInfoMarkup = handyman.renderCached("%gui/unitInfo/weaponryPreset.tpl", secondaryWeapon)
    holderObj.getScene().replaceContentFromText(obj, secondaryWeaponInfoMarkup, secondaryWeaponInfoMarkup.len(), handler)

    if (!canOpenUnitWindows)
      showObjById("button-div", false, secondaryWeaponDivObj)
    else {
      let btn = secondaryWeaponDivObj.findObject("aircraft-secondaryWeapon-btn")
      btn["unit"] = unit.name
    }
  }


  let hasUnitSupportPlane = hasSupportPlane(unit.name)
  let supportPlaneObj = showObjById("supportPlaneInfo", hasUnitSupportPlane, holderObj)
  if (hasUnitSupportPlane) {
    let { itemName, tooltipId, planesCount, isNotLink } = getUnitSupportPlaneData(unit.name)
    let supportPlaneInfoKeyObj = supportPlaneObj.findObject("supportPlaneInfo-key")
    supportPlaneInfoKeyObj.setValue(itemName)

    let tooltipLinkObj = supportPlaneObj.findObject("tooltipLink")
    tooltipLinkObj["isNotLink"] = isNotLink ? "yes" : "no"

    if (showConsoleButtons.get())
      tooltipLinkObj.tooltipId = tooltipId
    else {
      tooltipLinkObj.tooltip = "$tooltipObj"
      let supportPlaneInfoTooltipObj = tooltipLinkObj.findObject("supportPlaneInfo-tooltip")
      supportPlaneInfoTooltipObj.tooltipId = tooltipId
    }
    let supportPlaneInfoValueObj = supportPlaneObj.findObject("supportPlaneInfo-value")
    supportPlaneInfoValueObj.setValue($"{planesCount}{loc("measureUnits/pcs")}")
  }

  obj = holderObj.findObject("unit_rent_time")
  if (obj?.isValid())
    obj.show(false)

  if (view.timers != null)
    fillAirInfoTimers(holderObj, unit, view.timers, params?.needShowExpiredMessage ?? false)

  showObjById("topValueHint", view.hasTopValue, holderObj)
  foreach (id, _ in view.hiddenIds)
    holderObj.findObject(id)?.show(false)

  if (!inHangar)
    fillTooltipsIds(holderObj, unit)
}


function fillAirInfo(unit, show, holderObj = null, handler = null, params = null) {
  fillUnitInfo(unit, show, holderObj, handler, params)
  let { inHangar = false, showCloseHints = true } = params
  showObjById("closeAllWindowsInfo", showCloseHints && isUseGamePad() && !inHangar, holderObj)
  showObjById("closeAllWindowsInfoByMouse", showCloseHints && !isUseGamePad() && !inHangar, holderObj)
}


return {
  fillAirInfo
}
