from "%scripts/dagui_library.nut" import *
from "%scripts/unit/unitStatus.nut" import isRequireUnlockForUnit
from "%scripts/unit/unitInfoTexts.nut" import getUnitItemStatusText
from "%scripts/unlocks/unlocksViewModule.nut" import getUnitRequireUnlockShortText
from "%scripts/slotbar/crewsList.nut" import isCrewListOverrided
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/firstChoice/firstChoice.nut" import isCountryAvailable
from "%scripts/bonusModule.nut" import getBonus
from "%scripts/countries/countriesCustomization.nut" import getCountryOverride, isCountryOverrided
from "%scripts/invalid_user_id.nut" import INVALID_USER_ID
from "%scripts/dagui_natives.nut" import shop_get_first_win_wp_rate, is_first_win_reward_earned, shop_get_first_win_xp_rate
from "gameplayBinding" import isInFlight
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/crew/crew.nut" import isCrewNeedUnseenIcon, gui_modal_crew
from "%scripts/crew/crewWndHandler.nut" import CrewHandler, CrewWndModal
from "%scripts/sqDagui/framework/baseGuiHandlerManager.nut" import isHandlerInScene

function getSlotbarSlotParams(slotbar, countryData, crewData, slotObjId) {
  let crew = crewData.crew
  if (!crew)
    return {
      slotObjId
      unit = null
      emptyText = "#shop/recruitCrew"
      crewImage = $"#ui/gameuiskin#slotbar_crew_recruit_{countryData.country.slice(8)}"
      isCrewRecruit = true
      emptyCost = crewData.cost
      isSlotbarItem = true
      selectOnHover = slotbar.selectOnHover
      slotbarWidgetHandler = slotbar
    }

  let isVisualDisabled = crewData?.isVisualDisabled ?? false
  let isLocalState = !isCrewListOverrided.get() && (crewData?.isLocalState ?? true)
  let isUnitOverrided = (crew?.isUnitOverrided ?? false) || isCrewListOverrided.get()
  return {
    slotObjId
    unit = crewData.unit
    emptyText      = isVisualDisabled ? "" : slotbar.emptyText,
    crewImage      = $"#ui/gameuiskin#slotbar_crew_free_{countryData.country.slice(8)}"
    status         = !isInFlight() && isUnitOverrided ? "mounted"
      : getUnitItemStatusText(crewData.status),
    hasActions     = slotbar.hasActions && !isCrewListOverrided.get()
    toBattle       = slotbar.toBattle
    crewId         = crew.id
    crew
    isSlotbarItem  = true
    showBR         = hasFeature("SlotbarShowBattleRating")
    getEdiffFunc   = slotbar.getCurrentEdiff.bindenv(slotbar)
    hasExtraInfoBlock = slotbar.hasExtraInfoBlock
    hasExtraInfoBlockTop = slotbar.hasExtraInfoBlockTop
    showAdditionExtraInfo = slotbar.showAdditionExtraInfo
    haveRespawnCost = slotbar.haveRespawnCost
    haveSpawnDelay = slotbar.haveSpawnDelay
    totalSpawnScore = slotbar.totalSpawnScore
    sessionWpBalance = slotbar.sessionWpBalance
    unlocked = crewData.isUnlocked
    tooltipParams = {
      showLocalState = isLocalState
      needCrewModificators = true
      needShopInfo = slotbar.needCheckUnitUnlock && !isUnitOverrided
      crewId = crew?.id
      hideRepairInfo = isUnitOverrided
      modalPreferredSide = slotbar.modalTooltipPreferredSide
      canOpenOtherWindows = slotbar.canOpenOtherWindows
    }
    missionRules = slotbar.missionRules
    forceCrewInfoUnit = slotbar.unitForSpecType
    isLocalState = isLocalState
    bottomLineText = slotbar.needCheckUnitUnlock && isRequireUnlockForUnit(crewData.unit)
      ? getUnitRequireUnlockShortText(crewData.unit)
      : null
    selectOnHover = slotbar.selectOnHover
    needDnD = slotbar.draggableSlots && !isCrewListOverrided.get()
    showCrewUnseenIcon = slotbar.showCrewUnseenIcon
    showCrewInfoTranslucent = slotbar.showCrewInfoTranslucent
    slotbarWidgetHandler = slotbar
  }.__update(slotbar.getCrewDataParams(crewData))
}

function getSlotbarCountryView(countryData, customViewCountryData) {
  let { country, isEnabled } = countryData
  let isUnlocked = isCountryAvailable(country)
  return {
    countryIdx = countryData.id
    country = customViewCountryData?[country].locId ?? country
    countryFull = customViewCountryData?[country].locId ?? getCountryOverride(country)
    tooltipText = !isUnlocked ? loc("mainmenu/countryLocked/tooltip")
      : isCountryOverrided(country) ? loc(country)
      : ""
    countryIcon = getCountryIcon(customViewCountryData?[country].icon ?? country)
    bonusData = is_first_win_reward_earned(country, INVALID_USER_ID) ? null
      : getBonus(shop_get_first_win_xp_rate(country), shop_get_first_win_wp_rate(country), "item")
    isEnabled = isEnabled && isUnlocked
  }
}

let hasCrewModalWndInScene = @() isHandlerInScene(CrewWndModal) || isHandlerInScene(CrewHandler)

function getSlotCrewActions(crew, unit, onSwap, onOpenCrewWnd) {
  let isShowDragAndDropIcon = !showConsoleButtons.get()
  let actions = [{
    actionName   = "swap"
    action       = onSwap
    text         = loc("slotbar/swapCrewButton")
    icon         = "#ui/gameuiskin#slot_change_aircraft.svg"
    isShowDragAndDropIcon
    dragAndDropIconHint = isShowDragAndDropIcon ? loc("slotbar/dragCrewHint") : null
    iconRotation = 90
  }]
  if (!hasCrewModalWndInScene())
    actions.append({
      actionName   = "openCrewWnd"
      action       = onOpenCrewWnd
      text         = loc("slotInfoPanel/crewButton")
      icon         = "#ui/gameuiskin#slot_crew.svg"
      haveWarning  = isCrewNeedUnseenIcon(crew, unit)
    })
  return actions
}

function openSlotCrewWindow(crew, selectCrew) {
  if (crew.isEmpty)
    return showInfoMsgBox(loc("msgBox/unitNecessaryForSlot"), "no_unit_in_slot", true)
  if (hasCrewModalWndInScene())
    return selectCrew(crew.idInCountry)
  gui_modal_crew({ countryId = crew.idCountry, idInCountry = crew.idInCountry })
}

return freeze({
  getSlotbarSlotParams
  getSlotbarCountryView
  getSlotCrewActions
  openSlotCrewWindow
})
