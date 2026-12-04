from "%scripts/dagui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_unsubscribe
import "%sqStdLibs/helpers/callback.nut" as callback
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler
from "%scripts/slotbar/slotbarCrews.nut" import gatherVisibleCrewsConfig, calcSelectedCrewData
from "%scripts/slotbar/slotbarWidgetView.nut" import getSlotbarSlotParams, getSlotbarCountryView
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView, getSlotObjId
from "%scripts/slotbar/crewsList.nut" import getCrewsList, getCrewsListVersion, isCrewListOverrided
from "%scripts/slotbar/slotbarState.nut" import initSelectedCrews, selectCrew as selectSlotbarCrew
from "%scripts/slotbar/slotbarStateData.nut" import getSelectedCrews, isCountrySlotbarHasUnits
from "%scripts/unit/unitContextMenu.nut" import getUnitActions
from "%scripts/slotbar/playerCurUnit.nut" import setShowUnit
from "%scripts/slotbar/slotbarPresetsHelpers.nut" import getCurrentSlotbarPreset
from "%scripts/slotbar/slotbarPresets.nut" import setCurrentGameModeByPreset
from "%scripts/slotbar/slotbarOverride.nut" import selectCountryForCurrentOverrideSlotbar
from "%scripts/user/playerCountry.nut" import switchProfileCountry, profileCountrySq
from "%scripts/firstChoice/firstChoice.nut" import getUnlockedCountries, isCountryAvailable
from "%scripts/crew/crew.nut" import getCrew, getCrewUnit, updateCrewSkillsAvailable
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/weaponry/weaponryActions.nut" import open_weapons_for_unit
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%scripts/slotbar/slotbarAutoRefill.nut" import setSlotbarAutoRefill
from "%scripts/dagui_natives.nut" import get_auto_refill
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%scripts/matchingRooms/sessionLobbyState.nut" import hasSessionInLobby
from "%scripts/shop/shopCountriesList.nut" import getShopVisibleCountries
from "%appGlobals/slotbar/mainSlotbarState.nut" import getMainSlotbarModel, MAIN_SLOTBAR_ACTION
from "%sqstd/underscore.nut" import isEqual
from "gameplayBinding" import isInFlight


const DEFAULTS = {
  singleCountry = null
  crewId = null
  shouldSelectCrewRecruit = false
  isCountryChoiceAllowed = true
  customCountry = null
  hasActions = true
  emptyText = "#shop/chooseAircraft"
  checkRespawnBases = false
  showAdditionExtraInfo = false
  showCrewUnseenIcon = true
  showCrewInfoTranslucent = false
  countriesToShow = null
  selectOnHover = false
  draggableSlots = true
  toBattle = false
  haveRespawnCost = false
  haveSpawnDelay = false
  totalSpawnScore = -1
  sessionWpBalance = 0
  needActionsWithEmptyCrews = true
  needCheckUnitUnlock = false
  customViewCountryData = null
  missionRules = null
  unitForSpecType = null
  showTopPanel = true
  showRepairBox = true
  showAlwaysFullSlotbar = false
  slotbarActions = null
  onSlotActivate = null
  onChangeAircraft = null
  beforeSlotbarSelect = null
  afterSlotbarSelect = null
  onSlotDblClick = null
  onCountryChanged = null
  beforeFullUpdate = null
  afterFullUpdate = null
  getLockedCountryData = null
}

const OWNER_CALLBACKS = ["beforeSlotbarSelect", "afterSlotbarSelect", "onSlotDblClick", "onSlotActivate",
  "onChangeAircraft", "onCountryChanged", "beforeFullUpdate", "afterFullUpdate", "getLockedCountryData"]


let MainSlotbarModel = class {
  key = ""
  ownerWeak = null
  p = null
  model = null
  curSlotCountryId = -1
  curSlotIdInCountry = -1
  config = null
  listVersion = -1
  isInit = false
  isAlive = true
  actionHandler = null
  slotActionFuncs = null
  selectionSeq = 0

  constructor(owner, key, params) {
    this.key = key
    this.ownerWeak = owner.weakref()
    this.model = getMainSlotbarModel(key)
    let self = this
    
    this.actionHandler = @(msg) msg?.owner == key && self.isAlive ? self.onAction(msg) : null
    eventbus_subscribe(MAIN_SLOTBAR_ACTION, this.actionHandler)
    subscribe_handler(this)
    this.setParams(params)
  }

  isValid = @() this.isAlive && this.ownerWeak != null

  function destroy() {
    this.isAlive = false
    eventbus_unsubscribe(MAIN_SLOTBAR_ACTION, this.actionHandler)
    this.slotActionFuncs = null
    this.model.reset()
  }

  function setParams(params) {
    let isSingle = params?.singleCountry != null
    let self = this
    let p = DEFAULTS.__merge(params).__update({
      showNewSlot = params?.showNewSlot ?? !isSingle
      showEmptySlot = params?.showEmptySlot ?? !isSingle
      hasExtraInfoBlock = params?.hasExtraInfoBlock ?? !isSingle
      hasExtraInfoBlockTop = params?.hasExtraInfoBlockTop ?? !isSingle
      shouldSelectAvailableUnit = params?.shouldSelectAvailableUnit ?? isInFlight()
      needPresetsPanel = params?.needPresetsPanel ?? (!isSingle && (params?.isCountryChoiceAllowed ?? true))
      shouldCheckQueue = params?.shouldCheckQueue ?? !isInFlight()
      modalTooltipPreferredSide = params?.modalPreferredSide
      canOpenOtherWindows = params?.canOpenOtherWindows
      getCurrentEdiff = @() self.getCurrentEdiff()
      getCrewDataParams = @(_crewData) {}
    })
    foreach (name in OWNER_CALLBACKS)
      if (p[name] != null)
        p[name] = callback.make(p[name], this.ownerWeak)
    this.p = p
    this.setChanged("hasPresetsPanel", p.needPresetsPanel)
    this.curSlotCountryId = params?.curSlotCountryId ?? this.curSlotCountryId
    this.curSlotIdInCountry = params?.curSlotIdInCountry ?? this.curSlotIdInCountry
    this.refresh()
  }

  rulesParams = @() this.p.__merge({
    curSlotCountryId = this.curSlotCountryId
    curSlotIdInCountry = this.curSlotIdInCountry
  })

  getCurCrew = @() getCrew(this.curSlotCountryId, this.curSlotIdInCountry)
  getCurSlotUnit = @() getCrewUnit(this.getCurCrew())
  getCurrentEdiff = @() this.ownerWeak?.getCurrentEdiff?() ?? getCurrentGameModeEdiff()
  getSlotbarActions = @() this.p.slotbarActions ?? this.ownerWeak?.getSlotbarActions?()

  function getHangarFallbackUnitParams() {
    return {
      country = profileCountrySq.get()
      slotbarUnits = (getCrewsList()?[this.curSlotCountryId].crews ?? []).map(@(crew) getCrewUnit(crew))
        .filter(@(unit) unit != null)
    }
  }

  function refresh() {
    if (!hasFullLoginState.get() || getCrewsList().len() == 0)
      return this.closeSlotActions()
    this.isInit = true
    this.listVersion = getCrewsListVersion()
    initSelectedCrews()
    updateCrewSkillsAvailable()
    let params = this.rulesParams()
    this.config = gatherVisibleCrewsConfig(params)
    let selected = calcSelectedCrewData(params, this.config)
    let { customViewCountryData, showAlwaysFullSlotbar, showTopPanel, singleCountry, showRepairBox } = this.p
    this.setChanged("countries", this.config.map(@(c) getSlotbarCountryView(c, customViewCountryData)))
    this.setChanged("hasTopBar", (this.config.len() > 1 || showAlwaysFullSlotbar) && showTopPanel && singleCountry == null)
    this.setChanged("showRepairBox", showRepairBox)
    this.publishAutoRefill()
    let countryData = this.config.findvalue(@(c) c.id == selected?.idCountry) ?? this.config?[0]
    if (countryData != null)
      this.showCountry(countryData, selected)
    else
      this.closeSlotActions()
    this.isInit = false
    
    selectSlotbarCrew(profileCountrySq.get(), this.curSlotIdInCountry)
    if (this.p.singleCountry == null)
      setShowUnit(this.getCurSlotUnit(), this.getHangarFallbackUnitParams())
    this.p.crewId = null
  }

  
  function getRowCrews(countryData) {
    let crewInSlots = getCurrentSlotbarPreset(countryData.country)?.crewInSlots
    return crewInSlots == null ? countryData.crews
      : (clone countryData.crews).sortby(@(c, idx) crewInSlots.indexof(c?.crew.id) ?? idx)
  }

  function publishRow(countryData) {
    this.closeSlotActions()
    let { setField, setItem, items, screen } = this.model
    let slots = []
    foreach (crewData in this.getRowCrews(countryData)) {
      let { idInCountry, crew = null } = crewData
      let params = getSlotbarSlotParams(this.p, countryData, crewData, getSlotObjId(countryData.id, idInCountry))
      let view = getUnitSlotView(crewData.unit, params)
      slots.append({ idInCountry, crewId = crew?.id ?? -1 })
      if (!isEqual(items.get()?[idInCountry].view, view))
        setItem(idInCountry, "view", view)
    }
    if (screen.get().countryIdx != countryData.id)
      setField("countryIdx", countryData.id)
    if (!isEqual(slots, screen.get().slots))
      setField("slots", slots)
  }

  function showCountry(countryData, selected) {
    this.publishRow(countryData)
    
    let savedId = getSelectedCrews(countryData.country)
    let { crews } = countryData
    let id = selected?.idCountry == countryData.id ? selected.idInCountry
      : (crews.findvalue(@(c) c.idInCountry == savedId) ?? crews.findvalue(@(c) c.isSelectable) ?? crews?[0])?.idInCountry ?? -1
    if (this.p.singleCountry == null && this.isCountryUnlocked(countryData.id)) {
      switchProfileCountry(countryData.country)
      if (isCrewListOverrided.get() && !this.isInit)
        selectCountryForCurrentOverrideSlotbar(countryData.country)
    }
    this.selectSlot(countryData.id, id)
    this.ownerWeak?.presetsListWeak?.update()
    this.p.onCountryChanged?()
  }

  function isCountryUnlocked(countryId) {
    let country = getCrewsList()?[countryId].country
    return country == null || this.curSlotCountryId < 0 || this.curSlotCountryId == countryId
      || isCountryAvailable(country) || getUnlockedCountries().len() == 0
  }

  
  function selectCountry(countryId) {
    let countryData = this.config?.findvalue(@(c) c.id == countryId)
    if (countryData == null || countryId == this.model.screen.get().countryIdx)
      return
    let lockedCountryData = this.p.getLockedCountryData?()
    if (lockedCountryData != null && !lockedCountryData.availableCountries.contains(countryData.country)) {
      showInfoMsgBox(lockedCountryData.reasonText)
      return
    }
    if (!this.isCountryUnlocked(countryId)) {
      showInfoMsgBox(loc("mainmenu/countryLocked/tooltip"))
      return
    }
    
    let self = this
    let seq = ++this.selectionSeq
    function switchCountry() {
      if (!self.isValid() || self.selectionSeq != seq)
        return
      self.showCountry(countryData, null)
      setCurrentGameModeByPreset(countryData.country)
    }
    if (this.p.shouldCheckQueue)
      this.ownerWeak?.checkedCrewAirChange(switchCountry)
    else
      switchCountry()
  }

  function setShownId(id) {
    if (this.model.screen.get().selectedId != id) {
      this.closeSlotActions()
      this.model.setField("selectedId", id)
    }
  }

  
  function selectSlot(countryId, id, onApplied = null) {
    let seq = ++this.selectionSeq
    this.setShownId(id)
    if (countryId == this.curSlotCountryId && id == this.curSlotIdInCountry)
      return onApplied?()
    let self = this
    let isCurrent = @() self.isValid() && self.selectionSeq == seq
      && self.model.screen.get().countryIdx == countryId
    let prevCountryId = this.curSlotCountryId
    function restore() {
      if (!isCurrent())
        return
      let prevCountry = self.config?.findvalue(@(c) c.id == prevCountryId)
      if (prevCountryId == countryId || prevCountry == null)
        self.setShownId(self.curSlotIdInCountry)
      else
        self.showCountry(prevCountry, null)
    }
    function apply() {
      if (!isCurrent())
        return
      self.applySelection(countryId, id)
      if (onApplied != null && isCurrent() && self.curSlotCountryId == countryId && self.curSlotIdInCountry == id)
        onApplied()
    }
    let ask = @() !isCurrent() ? null : self.p.beforeSlotbarSelect == null ? apply()
      : self.p.beforeSlotbarSelect(apply, restore, { countryId, crewIdInCountry = id })
    if (this.isInit || !this.p.shouldCheckQueue)
      ask()
    else
      this.ownerWeak?.checkedAirChange(ask, restore)
  }

  function applySelection(countryId, id) {
    this.curSlotCountryId = countryId
    this.curSlotIdInCountry = id
    this.setShownId(id)
    let unit = this.isInit ? null : this.getCurSlotUnit()
    if (unit != null) {
      setShowUnit(unit, this.getHangarFallbackUnitParams())
      selectSlotbarCrew(profileCountrySq.get(), id, true)
    }
    this.p.afterSlotbarSelect?()
  }

  selectCrew = @(id, onApplied = null) this.selectSlot(this.model.screen.get().countryIdx, id, onApplied)

  function onSlotDblClick() {
    let crew = this.getCurCrew()
    if (this.p.onSlotDblClick != null)
      return this.p.onSlotDblClick(crew)
    let unit = getCrewUnit(crew)
    if (unit != null && !isCrewListOverrided.get())
      open_weapons_for_unit(unit, { curEdiff = this.getCurrentEdiff() })
  }

  
  function onSlotActivate() {
    let crew = this.getCurCrew()
    if (this.p.onSlotActivate != null)
      return this.p.onSlotActivate(crew)
    if (!this.p.hasActions || isCrewListOverrided.get() || !isCountrySlotbarHasUnits(profileCountrySq.get()))
      return
    let owner = this.ownerWeak
    let self = this
    let seq = this.selectionSeq
    let onChangeAircraft = this.p.onChangeAircraft == null ? null
      : @(selectedCrew) self.isValid() && self.selectionSeq == seq
        && self.curSlotCountryId == selectedCrew.idCountry && self.curSlotIdInCountry == selectedCrew.idInCountry
        && self.model.screen.get().countryIdx == selectedCrew.idCountry ? self.p.onChangeAircraft?(selectedCrew) : null
    let actions = getUnitActions({ unitObj = null, unit = getCrewUnit(crew), crew,
      actionsNames = this.getSlotbarActions() ?? [], curEdiff = this.getCurrentEdiff(),
      shouldCheckCrewsReady = owner?.shouldCheckCrewsReady ?? false
    }.__update(owner?.getParamsForActionsList() ?? {}, { slotbar = null, onChangeAircraft })).filter(@(a) a.show)
    if (actions.len() == 0)
      return
    this.slotActionFuncs = {}
    foreach (a in actions)
      this.slotActionFuncs[a.actionName] <- a.action
    this.setChanged("actions", { id = this.curSlotIdInCountry, seq,
      items = actions.map(@(a) {
        actionName = a.actionName, text = a.text, icon = a.icon, iconRotation = a.iconRotation,
        disabled = a.disabled, isLink = a.isLink,
        isWarning = a.isWarning, isObjective = a.isObjective, haveWarning = a.haveWarning,
        haveDiscount = a.haveDiscount, dragHint = a.dragAndDropIconHint }) })
  }

  function closeSlotActions() {
    this.slotActionFuncs = null
    this.setChanged("actions", null)
  }

  function pickSlotAction(actionName, seq) {
    let { actions } = this.model.screen.get()
    if (actions == null || actions.seq != seq)
      return
    let func = this.slotActionFuncs?[actionName]
    this.closeSlotActions()
    func?()
  }

  function fullUpdate() {
    this.p.beforeFullUpdate?()
    this.curSlotCountryId = -1
    this.curSlotIdInCountry = -1
    this.refresh()
    this.p.afterFullUpdate?()
  }

  function updateRow() {
    let countryId = this.model.screen.get().countryIdx
    let countryData = gatherVisibleCrewsConfig(this.rulesParams(), countryId)?[0]
    if (countryData == null)
      return
    
    let idx = this.config?.findindex(@(c) c.id == countryId)
    if (idx != null)
      this.config[idx] = countryData
    this.publishRow(countryData)
  }

  
  function stepCountry(way) {
    let { countries, countryIdx } = this.model.screen.get()
    let enabled = countries.filter(@(c) c.isEnabled)
    let idx = enabled.findindex(@(c) c.countryIdx == countryIdx)
    let next = idx == null ? null : enabled?[idx + way]
    if (next != null)
      this.selectCountry(next.countryIdx)
  }

  function onAction(msg) {
    let { action, id = -1, countryId = -1, way = 0, tooltipId = "", rect = null } = msg
    let owner = this.ownerWeak
    if (action == "select")
      this.selectCrew(id)
    else if (action == "country")
      this.selectCountry(countryId)
    else if (action == "countryStep")
      this.stepCountry(way)
    
    else if (action == "dblClick" && id == this.curSlotIdInCountry)
      this.onSlotDblClick()
    else if (action == "activate")
      this.selectCrew(id, this.onSlotActivate.bindenv(this))
    else if (action == "slotAction")
      this.pickSlotAction(msg?.actionName, msg?.seq)
    else if (action == "closeActions" && msg?.seq == this.model.screen.get().actions?.seq)
      this.closeSlotActions()
    else if (action == "tooltip" && owner != null) {
      if (rect != null && tooltipId != "")
        showDargTooltip(owner, tooltipId, rect)
      else
        hideDargTooltip(owner)
    }
    else if (action == "autoRefill")
      setSlotbarAutoRefill(msg.mode, msg.value)
    else if (action == "customizeCountries")
      this.ownerWeak?.onShowCountriesCustomizationWnd(null)
  }

  publishAutoRefill = @() this.setChanged("autoRefill", [get_auto_refill(0), get_auto_refill(1)])
  setChanged = @(field, value) isEqual(this.model.screen.get()[field], value) ? null : this.model.setField(field, value)
  onEventAutorefillChanged = @(_p) this.publishAutoRefill()

  function onEventCrewsListChanged(_p) {
    if (getCrewsListVersion() != this.listVersion)
      this.fullUpdate()
  }

  onEventSlotbarPresetChangedWithoutProfileUpdate = @(_p) this.fullUpdate()
  onEventCrewsOrderChanged = @(_p) this.fullUpdate()
  onEventCrewSkillsChanged = @(_p) this.updateRow()
  onEventQualificationIncreased = @(_p) this.updateRow()
  onEventUnitRepaired = @(_p) this.updateRow()
  onEventUniversalSpareActivated = @(_p) this.updateRow()
  onEventSparePurchased = @(_p) this.updateRow()
  onEventAllModificationsPurchased = @(_p) this.updateRow()
  onEventUnitMrankSelectionChanged = @(_p) this.updateRow()
  onEventUnitWeaponChanged = @(_p) this.updateRow()
  onEventUnitBulletsChanged = @(_p) this.updateRow()
  onEventCountryAppearanceChanged = @(_p) this.refresh()
  onEventProfileUpdated = @(_p) this.p.needCheckUnitUnlock ? this.updateRow() : null

  function onEventLobbyIsInRoomChanged(p) {
    if (p.wasSessionInLobby != hasSessionInLobby())
      this.fullUpdate()
  }

  function onEventVisibleCountriesCacheInvalidate(_p) {
    if ((this.config?.len() ?? 0) != getShopVisibleCountries().len())
      this.fullUpdate()
  }
}

return freeze({ MainSlotbarModel })
