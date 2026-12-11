from "%scripts/dagui_library.nut" import *
from "%scripts/slotbar/slotbarCrews.nut" import gatherVisibleCrewsConfig, calcSelectedCrewData, getForcedCountry as getForcedCountryImpl
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView, getSlotCrewHintData
from "%scripts/unit/unitInfoTexts.nut" import getUnitItemStatusText
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/countries/countriesCustomization.nut" import getCountryStyle, countryDisplayStyle
from "%scripts/slotbar/crewsList.nut" import isCrewListOverrided, getCrewsList, getCrewsListVersion
from "%scripts/slotbar/slotbarPresetsHelpers.nut" import getCurrentSlotbarPreset
from "%scripts/slotbar/playerCurUnit.nut" import setShowUnit
from "%scripts/crew/crew.nut" import getCrew, getCrewUnit
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%appGlobals/respawn/respawnSlotbarState.nut" import respawnSlotbar, setRespawnSlotbarFields, resetRespawnSlotbar
from "%sqstd/underscore.nut" import isEqual
from "gameplayBinding" import isInFlight

from "%scripts/slotbar/slotbarState.nut" import initSelectedCrews, selectCrew as selectSlotbarCrew


const SLOTBAR_DEFAULTS = {
  isCountryChoiceAllowed = true
  customCountry = null
  countriesToShow = null
  crewId = null
  curSlotCountryId = -1
  shouldSelectCrewRecruit = false
  needActionsWithEmptyCrews = true
  needCheckUnitUnlock = false
}

function getCrewHintText(crew, unit) {
  let { hasUnit, crewNumWithTitle, crewLevel, crewSpecializationLabel, crewSpecialization } = getSlotCrewHintData(crew, unit)
  return !hasUnit ? crewNumWithTitle
    : "\n".join([crewNumWithTitle, " ".concat(loc("crew/usedSkills/short"), crewLevel),
        " ".concat(crewSpecializationLabel, crewSpecialization)])
}

function mkSlot(crewData, p) {
  let { crew, unit, isSelectable, isUnlocked, status, idInCountry } = crewData
  let isLocalState = !isCrewListOverrided.get() && (crewData?.isLocalState ?? true)
  let isUnitOverrided = (crew?.isUnitOverrided ?? false) || isCrewListOverrided.get()
  return {
    idInCountry
    isSelectable
    crewHint = crew == null ? "" : getCrewHintText(crew, unit)
    view = getUnitSlotView(unit, p.__merge({
      crew
      crewId = crew?.id
      status = !isInFlight() && isUnitOverrided ? "mounted" : getUnitItemStatusText(status)
      unlocked = isUnlocked
      isSlotbarItem = true
      hasActions = false
      showBR = hasFeature("SlotbarShowBattleRating")
      isLocalState
      tooltipParams = {
        showLocalState = isLocalState
        needCrewModificators = true
        crewId = crew?.id
        hideRepairInfo = isUnitOverrided
        modalPreferredSide = "bottom"
      }
    }).__merge(p?.getCrewParams(crew) ?? {}))
  }
}


function sortByPreset(crews, country) {
  let crewInSlots = country == null ? null : getCurrentSlotbarPreset(country)?.crewInSlots
  return crewInSlots == null ? crews
    : (clone crews).sortby(@(c, idx) crewInSlots.indexof(c?.crew.id) ?? idx)
}

function applyMissionBlock(slots) {
  let hasMissionBlock = null != slots.findvalue(@(s) s.view?.extraInfoTop.hasExtraInfo ?? false)
  foreach (slot in slots)
    if (slot.view?.extraInfoTop != null)
      slot.view.extraInfoTop.hasExtraInfoBlockTop <- hasMissionBlock
  return hasMissionBlock
}


function getRespawnSlots(params) {
  let p = { ...SLOTBAR_DEFAULTS, ...params }
  let config = gatherVisibleCrewsConfig(p)
  let { country = null, crews = [] } = config.findvalue(@(c) c.isEnabled) ?? {}
  let crewsInRow = sortByPreset(crews, country)
  let slots = crewsInRow.map(@(crewData) mkSlot(crewData, p))
  return {
    slots
    crews = crewsInRow
    hasMissionBlock = applyMissionBlock(slots)
    selected = calcSelectedCrewData(p, config)
    countryIcon = country == null || getCountryStyle(country) == countryDisplayStyle.ONLY_NAME ? ""
      : getCountryIcon(p?.customViewCountryData[country].icon ?? country)
  }
}


let RespawnSlotbar = class {
  ownerWeak = null
  params = null
  singleCountry = null
  curSlotCountryId = -1
  curSlotIdInCountry = -1
  listVersion = -1
  crewsInRow = null

  constructor(owner, slotbarParams) {
    this.ownerWeak = owner.weakref()
    this.params = slotbarParams
    this.singleCountry = slotbarParams.singleCountry
    this.curSlotIdInCountry = slotbarParams?.curSlotIdInCountry ?? -1
    this.refresh()
  }

  getForcedCountry = @() getForcedCountryImpl({ ...SLOTBAR_DEFAULTS, ...this.params })
  getCurCrew = @() getCrew(this.curSlotCountryId, this.curSlotIdInCountry)
  getCurSlotUnit = @() getCrewUnit(this.getCurCrew())
  function getHangarFallbackUnitParams() {
    return {
      country = profileCountrySq.get()
      slotbarUnits = (getCrewsList()?[this.curSlotCountryId].crews ?? []).map(@(crew) getCrewUnit(crew))
        .filter(@(unit) unit != null)
    }
  }

  function setParams(slotbarParams) {
    this.params = slotbarParams
    this.singleCountry = slotbarParams.singleCountry
    this.curSlotIdInCountry = slotbarParams?.curSlotIdInCountry ?? this.curSlotIdInCountry
    this.refresh()
  }

  setShownId = @(id) setRespawnSlotbarFields({ selectedId = id })

  isCrewsListChanged = @() this.listVersion != getCrewsListVersion()

  function refresh() {
    this.listVersion = getCrewsListVersion()
    initSelectedCrews()
    let { slots, crews, hasMissionBlock, selected, countryIcon } = getRespawnSlots(this.params.__merge({
      curSlotCountryId = this.curSlotCountryId
      curSlotIdInCountry = this.curSlotIdInCountry
    }))
    this.crewsInRow = crews
    setRespawnSlotbarFields({ slots, hasMissionBlock, countryIcon })
    let countryId = selected?.idCountry ?? -1
    let id = selected?.idInCountry ?? -1
    if (id != respawnSlotbar.get().selectedId) {
      this.setShownId(id)
      this.applySelection(countryId, id, true)
    }
    if (selected != null && ((this.curSlotCountryId >= 0 && this.curSlotCountryId != countryId)
        || (this.curSlotIdInCountry >= 0 && this.curSlotIdInCountry != id))) {
      this.applySelection(countryId, id, false)
      return
    }
    this.curSlotCountryId = countryId
    this.curSlotIdInCountry = id
    selectSlotbarCrew(profileCountrySq.get(), id)
  }

  function applySelection(countryId, id, isOnFill) {
    if (this.curSlotCountryId == countryId && this.curSlotIdInCountry == id)
      return
    this.ownerWeak?.beforeSlotbarSelect(
      function() {
        this.curSlotCountryId = countryId
        this.curSlotIdInCountry = id
        if (!isOnFill)
          this.saveSelection()
        this.ownerWeak?.onChangeUnit()
      }.bindenv(this),
      (@() this.setShownId(this.curSlotIdInCountry)).bindenv(this),
      { countryId, crewIdInCountry = id })
  }

  function saveSelection() {
    let unit = this.getCurSlotUnit()
    if (unit == null)
      return
    setShowUnit(unit, this.getHangarFallbackUnitParams())
    selectSlotbarCrew(profileCountrySq.get(), this.curSlotIdInCountry, true)
  }

  function selectCrew(id) {
    if (id < 0 || id == this.curSlotIdInCountry || this.crewsInRow.findvalue(@(c) c.idInCountry == id) == null)
      return
    this.setShownId(id)
    this.applySelection(this.curSlotCountryId, id, false)
  }

  function fullUpdate() {
    let owner = this.ownerWeak
    owner?.beforeRefreshSlotbar()
    this.curSlotCountryId = -1
    this.curSlotIdInCountry = -1
    this.refresh()
    owner?.afterRefreshSlotbar()
  }

  
  function updateCrew(crew, params) {
    let idx = this.crewsInRow.findindex(@(c) c.idInCountry == crew.idInCountry)
    if (idx == null)
      return
    this.params = params
    let shown = respawnSlotbar.get().slots
    let slots = clone shown
    slots[idx] = mkSlot(this.crewsInRow[idx], { ...SLOTBAR_DEFAULTS, ...params })
    let hasMissionBlock = applyMissionBlock(slots)
    
    if (isEqual(slots[idx], shown[idx]))
      return
    setRespawnSlotbarFields({ slots, hasMissionBlock })
  }

  function getSlotsData(unitId = null) {
    let res = []
    foreach (crewData in this.crewsInRow) {
      let { crew, unit } = crewData
      if (crew != null && unit != null && (unitId == null || unit.name == unitId))
        res.append({ unit, crew })
    }
    return res
  }

  destroy = @() resetRespawnSlotbar()
}

return freeze({ RespawnSlotbar })
