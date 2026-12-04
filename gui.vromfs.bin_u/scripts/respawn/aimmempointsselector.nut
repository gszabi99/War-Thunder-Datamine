from "%scripts/weaponry/weaponryPresetsParams.nut" import getWeaponryByPresetInfo
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%scripts/respawn/weaponSelectorUtils.nut" import updateTierStats, preparePresetData
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener, removeEventListenersByEnv, broadcastEvent
from "%appGlobals/aimPointSelectorState.nut" import aimPointSelector, aimPointSelectorHovered
from "weaponSelector" import get_all_weapons, get_current_weapon_preset
from "aimingMemPoints" import get_aim_points_linked_weapons, get_secondary_cycles, get_aim_point_relative_pos, set_aim_slot_idx_for_bullet, can_use_aiming_points
from "unit" import is_player_unit_alive
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *
from "dagor.workcycle" import deferOnce, setInterval, clearTimer

const UPDATE_WEAPONS_DELAY = 0.5
const PLACE_UPDATE_SEC = 0.05


class MapAimPointWeaponSelector {
  updateWeaponsDelay = 0
  aimPointIdx = -1
  chosenPreset = null
  unit = null
  lastWeaponsData = null
  lastLinksData = null
  lastTierStats = null
  slotIdToTiersId = null
  weaponCycles = null
  weaponsToTiers = null
  slots = null
  slotViews = null
  slotByWeaponIdx = null
  isSlotsInited = false
  isOpened = false
  relPos = null
  placeTimer = null
  isActive = null

  constructor(isActive) {
    this.isActive = isActive
    this.slots = []
    this.slotViews = []
    this.relPos = [0, 0]
    let onPlaceTimer = Callback(@() this.onPlaceTimer(), this)
    this.placeTimer = @() onPlaceTimer()

    add_event_listener("aim_point_right_click", this.onRightClickOnPoint, this)
    add_event_listener("select_aim_map_point", this.onSelectAimPoint, this)
    add_event_listener("aim_mem_point_start_drag", this.onStartDragAimPoint, this)
    add_event_listener("aim_mem_point_stop_drag", this.onStopDragAimPoint, this)
    add_event_listener("aim_point_selector_slot_click", this.onSlotClick, this)
  }

  publish = @() aimPointSelector.set({ isOpened = this.isOpened, relPos = this.relPos, slots = this.slotViews })
  isViewValid = @() true
  isPointerOnView = @() aimPointSelectorHovered.get()

  function selectUnit(unit) {
    if (this.unit?.name == unit.name)
      return
    this.clear()
    this.unit = unit
    if (!can_use_aiming_points()) {
      this.hide()
      return
    }
    let presetName = get_current_weapon_preset()?.presetName ?? ""
    this.selectPresetByName(presetName)
  }

  function selectPresetByName(presetName) {
    if (this.chosenPreset?.name == presetName)
      return
    let allPresets = getWeaponryByPresetInfo(this.unit, null, false).presets
    let chosenPresetIdx = allPresets.findindex(@(w) w.name == presetName) ?? 0
    let preset = clone allPresets[chosenPresetIdx]
    this.selectPreset(preset)
  }

  function selectPreset(preset) {
    this.chosenPreset = preset
    let preparedData = preparePresetData(preset, this.unit)
    this.slotIdToTiersId = preparedData.slotIdToTiersId

    this.slots = []
    let slotIdByBulletName = {}
    foreach (tier in preset.tiersView) {
      let bullet = tier?.weaponry.name
      if (!bullet)
        continue
      if (slotIdByBulletName?[bullet] == null) {
        slotIdByBulletName[bullet] <- this.slots.len()
        this.slots.append({
          img = tier?.img, bulletsAvailable = 0, links = {}, cycle = -1, tiers = []
        })
      }
      this.slots[slotIdByBulletName[bullet]].tiers.append(tier.tierId)
    }

    this.isSlotsInited = false
    this.weaponCycles = get_secondary_cycles()?.cycles
    this.updateSlotViews()
  }

  function updateCurrentWeaponsData(data) {
    let presetName = get_current_weapon_preset()?.presetName ?? ""
    if (this.chosenPreset?.name != presetName)
      this.selectPresetByName(presetName)
    this.lastWeaponsData = data
    let updateData = updateTierStats(data, this.slotIdToTiersId)
    this.lastTierStats = updateData.lastTiersStats
    this.weaponsToTiers = updateData.weaponsToTiers
  }

  function updateSlotViews() {
    let { aimPointIdx } = this
    this.slotViews = this.slots.map(@(slot, slotId) {
      slotId
      img = slot.img
      isEnabled = slot.links.len() > 0
      linked = slot.links.filter(@(a) a == aimPointIdx).len()
      free = slot.bulletsAvailable - slot.links.filter(@(a) a != -1).len()
      total = slot.bulletsAvailable
    })
    this.publish()
  }

  function updateCurrentLinks(linksData) {
    this.lastLinksData = linksData
    let linksCycles = this.lastLinksData.cycles

    for (local i = 0; i < linksCycles.len(); i++) {
      let linksCycle = linksCycles[i]
      let weaponIdxByBullet = this.weaponCycles[i]?.bulletsToWeapons
      if (weaponIdxByBullet == null)
        continue
      for (local j = 0; j < linksCycle.bullets.len(); j++) {
        let weaponIdx = weaponIdxByBullet[j]
        let aimPointId = linksCycle.bullets[j]

        let slotId = this.slotByWeaponIdx[weaponIdx]
        let slot = this.slots[slotId]
        slot.links[j] <- aimPointId
      }
    }
  }

  function getFreeBulletsForSlot(slotId) {
    let freeBullets = []
    let slot = this.slots[slotId]
    foreach (bulletIdx, aimPoint in slot.links)
      if (aimPoint < 0)
        freeBullets.append(bulletIdx)

    return freeBullets.sort()
  }

  function getLinkedToPointBullets(slotId, targetAimPoint) {
    let linkedBullets = []
    let slot = this.slots[slotId]
    foreach (bulletIdx, aimPoint in slot.links)
      if (aimPoint == targetAimPoint)
        linkedBullets.append(bulletIdx)

    return linkedBullets.sort()
  }

  function getCycleIdxByWeaponIdx(weaponIdx) {
    if (!this.weaponCycles)
      return -1
    let cyclesCount = this.weaponCycles.len()
    for (local i = 0; i < cyclesCount; i++) {
      let cycle = this.weaponCycles[i]
      if (cycle && cycle.bulletsToWeapons.contains(weaponIdx))
        return i
    }
    return -1
  }

  function initSlotsData() {
    if (this.lastTierStats == null)
      return

    this.isSlotsInited = true
    let slotByWeaponIdx = {}
    let tiersToSlots = {}
    foreach (slotId, slot in this.slots)
      foreach (tier in slot.tiers)
        tiersToSlots[tier] <- slotId

    foreach (weaponIdx, tierId in this.weaponsToTiers) {
      let slotId = tiersToSlots?[tierId]
      let slot = this.slots?[slotId]
      if (slot == null)
        continue
      slotByWeaponIdx[weaponIdx] <- slotId
      if (slot.cycle == -1)
        slot.cycle = this.getCycleIdxByWeaponIdx(weaponIdx)
    }
    this.slotByWeaponIdx = slotByWeaponIdx
  }

  function updateDataByTimer() {
    if (!this.isViewValid()) {
      this.destroy()
      return
    }
    if (!this.isOpened)
      return

    let curUnit = getPlayerCurUnit()
    if (!curUnit || !is_player_unit_alive()) {
      this.hide()
      return
    }
    if (this.unit?.name != curUnit.name)
      this.selectUnit(curUnit)

    let data = get_all_weapons()
    if (data == null)
      return

    let isWeaponsDataChanged = this.isWeaponsDataChanged(this.lastWeaponsData, data)
    if (isWeaponsDataChanged)
      this.updateCurrentWeaponsData(data)

    if (!this.isSlotsInited)
      this.initSlotsData()

    let linksData = get_aim_points_linked_weapons()
    if (linksData == null)
      return
    let isLinksDataChanged = this.isLinksDataChanged(this.lastLinksData, linksData)
    if (isLinksDataChanged)
      this.updateCurrentLinks(linksData)

    if (isWeaponsDataChanged || isLinksDataChanged)
      this.updateWeaponsCount()

  }

  function updateWeaponsCount() {
    foreach (slot in this.slots)
      slot.bulletsAvailable = 0

    foreach (stat in this.lastTierStats) {
      let slotIdx = this.slotByWeaponIdx[stat.weaponIdx]
      let slot = this.slots[slotIdx]
      slot.bulletsAvailable += stat.count
    }
    this.updateSlotViews()
  }

  function hide() {
    this.isOpened = false
    clearTimer(this.placeTimer)
    this.publish()
  }

  function close() {
    this.hide()
    this.aimPointIdx = -1
  }

  function clear() {
    this.chosenPreset = null
    this.unit = null
    this.lastWeaponsData = null
    this.slotIdToTiersId = null
    this.aimPointIdx = -1
    this.lastLinksData = null
    this.weaponCycles = null
    this.isSlotsInited = false
  }

  function show() {
    if (!this.isViewValid())
      return
    this.isOpened = true
    clearTimer(this.placeTimer)
    setInterval(PLACE_UPDATE_SEC, this.placeTimer)
    this.publish()
  }

  function onRightClickOnPoint(params) {
    if (!this.isViewValid()) {
      this.destroy()
      return
    }
    if (!this.canBeShowed())
      return

    if (!this.isOpened) {
      this.show()
    } else {
      if (this.aimPointIdx == params.idx) {
        this.hide()
        return
      }
      if (this.isPointerOnView())
        return
    }

    let unit = getPlayerCurUnit()
    this.selectUnit(unit)
    this.aimPointIdx = params.idx
    this.setRelativePosition(params.x, params.y)

    if (this.isSlotsInited)
      this.updateSlotViews()
  }

  function onSelectAimPoint(params) {
    if (this.aimPointIdx == params.idx)
      return
    if (this.isOpened && this.isPointerOnView())
      return
    this.close()
  }

  function onStartDragAimPoint(_params) {
    if (this.isOpened)
      this.hide()
  }

  function onStopDragAimPoint(params) {
    if (this.aimPointIdx == params.idx) {
      this.show()
      this.setRelativePosition(params.x, params.y)
    }
  }

  function destroy() {
    this.hide()
    this.clear()
    removeEventListenersByEnv("aim_point_right_click", this)
    removeEventListenersByEnv("select_aim_map_point", this)
    removeEventListenersByEnv("aim_mem_point_start_drag", this)
    removeEventListenersByEnv("aim_mem_point_stop_drag", this)
    removeEventListenersByEnv("aim_point_selector_slot_click", this)
  }

  function onPlaceTimer() {
    if (!this.isActive()) {
      this.hide()
      return
    }
    this.updateWeaponsDelay -= PLACE_UPDATE_SEC
    if (this.aimPointIdx >= 0) {
      let newPos = get_aim_point_relative_pos(this.aimPointIdx)
      if (newPos)
        this.setRelativePosition(newPos.x, newPos.y)
      else {
        this.hide()
        return
      }
    }

    if (this.updateWeaponsDelay > 0)
      return
    this.updateWeaponsDelay = UPDATE_WEAPONS_DELAY
    this.updateDataByTimer()
  }

  onSlotClick = @(p) !this.isOpened || !this.isActive() ? null
    : p.isAdd ? this.linkBullet(p.slotId)
    : this.unlinkBullet(p.slotId)

  function linkBullet(slotId) {
    let freeBullets = this.getFreeBulletsForSlot(slotId)
    if (freeBullets.len() == 0)
      return
    let cycleIdx = this.slots[slotId].cycle
    set_aim_slot_idx_for_bullet(freeBullets[0], cycleIdx, this.aimPointIdx)
    let cb = Callback(@() this.updateDataByTimer(), this)
    deferOnce(@() cb())
  }

  function unlinkBullet(slotId) {
    let linkedBullets = this.getLinkedToPointBullets(slotId, this.aimPointIdx)
    let linkedCount = linkedBullets.len()
    if (linkedCount == 0)
      return
    set_aim_slot_idx_for_bullet(linkedBullets[linkedCount-1], this.slots[slotId].cycle, -1)
    let cb = Callback(@() this.updateDataByTimer(), this)
    deferOnce(@() cb())
  }

  function isWeaponsDataChanged(old, current) {
    let newCount = current.weapons.len()
    if (old?.weapons.len() != newCount)
      return true
    if (old?.nextWeapon != current?.nextWeapon)
      return true
    foreach (idx, val in old.weapons)
      if (current.weapons[idx] != val)
        return true
    foreach (idx, val in old.selected)
      if (current.selected?[idx] != val)
        return true
    return false
  }

  function isLinksDataChanged(oldData, newData) {
    if (oldData?.cycles.len() != newData?.cycles.len())
      return true
    for (local i = 0; i < newData.cycles.len(); i++) {
      let newCycle = newData.cycles[i]
      let oldCycle = oldData.cycles[i]
      if (oldCycle.bullets.len() != newCycle.bullets.len())
        return true
      for (local j = 0; j < newCycle.bullets.len(); j++) {
        if (newCycle.bullets[j] != oldCycle.bullets[j])
          return true
      }
    }
    return false
  }

  function setRelativePosition(relativeX, relativeY) {
    if (this.relPos[0] == relativeX && this.relPos[1] == relativeY)
      return
    this.relPos = [relativeX, relativeY]
    this.publish()
  }

  function canBeShowed() {
    if (!this.isActive() || !can_use_aiming_points())
      return false
    let unit = getPlayerCurUnit()
    if (unit == null || !is_player_unit_alive())
      return false
    return true
  }
}

function onRightClickAimPoint(params) {
  broadcastEvent("aim_point_right_click", params)
}

function onSelectAimMapPoint(params) {
  broadcastEvent("select_aim_map_point", params)
}

function onAimMemPointStartDrag(params) {
  broadcastEvent("aim_mem_point_start_drag", params)
}

function onAimMemPointStopDrag(params) {
  broadcastEvent("aim_mem_point_stop_drag", params)
}

eventbus_subscribe("aim_mem_point_right_click", onRightClickAimPoint)
eventbus_subscribe("select_aim_map_point", onSelectAimMapPoint)
eventbus_subscribe("aim_mem_point_stop_drag", onAimMemPointStopDrag)
eventbus_subscribe("aim_mem_point_start_drag", onAimMemPointStartDrag)
eventbus_subscribe("aimPointSelector.slotClick", @(p) broadcastEvent("aim_point_selector_slot_click", p))


return freeze({
  MapAimPointWeaponSelector
})
