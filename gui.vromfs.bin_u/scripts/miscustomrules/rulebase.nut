import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/teams.nut" import g_team
from "%scripts/weaponry/weaponryInfo.nut" import get_weapon_icons_text
from "%scripts/weaponry/ammoInfo.nut" import AMMO, getAmmoCost
from "%scripts/matchingRooms/matchingGameModesUtils.nut" import isGameModeVersus
from "%scripts/user/profileStates.nut" import userIdInt64
from "%scripts/respawn/respawnState.nut" import isCrewAvailableInSession
from "%scripts/misCustomRules/missionCustomState.nut" import registerMissionRules
from "%scripts/crew/crew.nut" import getCrewUnit
from "%scripts/missions/missionsUtils.nut" import isMissionExtrByName
from "%scripts/slotbar/crewsList.nut" import getCrewsList, getCrewsListByCountry
from "%scripts/events/eventInfo.nut" import getEventEconomicName
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomEvent
from "%scripts/unit/randomUnitsForceWeapon.nut" import getRandomUnitsForceWeapon
from "%appGlobals/ranks_common_shared.nut" import get_team_name_by_mp_team
from "%appGlobals/missions/respawnCountModes.nut" import getSpawnsLimitByMissionParam
from "string" import format
from "guiRespawn" import getAvailableRespawnBases
from "mission" import get_game_mode, get_game_type, get_local_mplayer, get_mp_local_team, get_user_custom_state, get_mission_custom_state
from "guiMission" import get_mission_difficulty_int, get_respawns_left, get_respawns_total_count, get_current_mission_desc
from "blkGetters" import get_current_mission_info_cached, get_warpoints_blk
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import is_crew_slot_was_ready_at_host, stay_on_respawn_screen, get_local_player_country
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/teamsConsts.nut" import Team
from "%scripts/misCustomRules/ruleConsts.nut" import RESPAWNS_UNLIMITED
from "%scripts/unit/unitMrankSelectionState.nut" import getEffectiveMrank

let { g_mis_loading_state } = require("%scripts/respawn/misLoadingState.nut")
let { GUI } = require("%scripts/utils/configs.nut")



let Base = class {
  missionParams = null
  isSpawnDelayEnabled = false
  isScoreRespawnEnabled = false
  isTeamScoreRespawnEnabled = false
  isRageTokensRespawnEnabled = false
  isWarpointsRespawnEnabled = false
  hasRespawnCost = false
  needShowLockedSlots = true
  isWorldWar = false

  needLeftRespawnOnSlots = false

  customUnitRespawnsAllyListHeaderLocId  = "multiplayer/teamUnitsLeftHeader"
  customUnitRespawnsEnemyListHeaderLocId = "multiplayer/enemyTeamUnitsLeftHeader"

  fullUnitsLimitData = null
  fullEnemyUnitsLimitData = null

  constructor() {
    this.initMissionParams()
  }

  function initMissionParams() {
    this.missionParams = DataBlock()
    get_current_mission_desc(this.missionParams)

    let isVersus = isGameModeVersus(get_game_mode())
    this.isSpawnDelayEnabled = isVersus && (this.missionParams?.useSpawnDelay ?? false)
    this.isTeamScoreRespawnEnabled = isVersus && (this.missionParams?.useTeamSpawnScore ?? false)
    this.isScoreRespawnEnabled = this.isTeamScoreRespawnEnabled || (isVersus && (this.missionParams?.useSpawnScore ?? false))
    this.isRageTokensRespawnEnabled = isMissionExtrByName(this.missionParams?.name ?? "")
    this.isWarpointsRespawnEnabled = isVersus && (this.missionParams?.multiRespawn ?? false)
    this.hasRespawnCost = this.isScoreRespawnEnabled || this.isWarpointsRespawnEnabled
    this.isWorldWar = isVersus && (this.missionParams?.isWorldWar ?? false)
    this.needShowLockedSlots = this.missionParams?.needShowLockedSlots ?? true
  }

  function onMissionStateChanged() {
    this.fullUnitsLimitData = null
    this.fullEnemyUnitsLimitData = null
  }

  
  
  

  function getMaxRespawns() {
    return RESPAWNS_UNLIMITED
  }

  function getLeftRespawns() {
    let spawnsLimit = getSpawnsLimitByMissionParam(this.missionParams.maxRespawns)
    if (spawnsLimit == null)
      return RESPAWNS_UNLIMITED
    if (get_respawns_total_count() >= spawnsLimit)
      return 0
    if (this.isScoreRespawnEnabled)
      return RESPAWNS_UNLIMITED
    return get_respawns_left()
  }

  function hasCustomUnitRespawns() {
    return false
  }

  function getUnitLeftRespawns(unit, teamDataBlk = null) {
    if (!unit || !this.isUnitEnabledByRandomGroups(unit.name))
      return 0
    return this.getUnitLeftRespawnsByTeamDataBlk(unit, teamDataBlk || this.getMyTeamDataBlk())
  }

  function getUnitLeftWeaponShortText(unit) {
    let weaponsLimits = this.getWeaponsLimitsBlk()
    let unitWeaponLimit = weaponsLimits?[unit.name]
    if (!unitWeaponLimit)
      return ""

    let presetNumber = unitWeaponLimit.respawnsLeft
    if (!presetNumber)
      return ""

    let presetIconsText = get_weapon_icons_text(unit.name, unitWeaponLimit.name)
    if (u.isEmpty(presetIconsText))
      return ""

    return $"{presetNumber}{presetIconsText}"
  }

  function getRespawnInfoTextForUnit(unit) {
    let unitLeftRespawns = this.getUnitLeftRespawns(unit)
    if (unitLeftRespawns == RESPAWNS_UNLIMITED || this.isUnitAvailableBySpawnScore(unit))
      return ""
    return loc("respawn/leftTeamUnit", { num = unitLeftRespawns })
  }

  function getRespawnInfoTextForUnitInfo(unit) {
    let unitLeftRespawns = this.getUnitLeftRespawns(unit)
    if (unitLeftRespawns == RESPAWNS_UNLIMITED)
      return ""
    return "".concat(loc("unitInfo/team_left_respawns"), loc("ui/colon"), unitLeftRespawns)
  }

  function getSpecialCantRespawnMessage(_unit) {
    return null
  }

  
  function getCurCrewsRespawnMask() {
    local res = 0
    if (!this.hasCustomUnitRespawns() || !this.getLeftRespawns())
      return res

    let crewsList = getCrewsListByCountry(get_local_player_country())
    let myTeamDataBlk = this.getMyTeamDataBlk()
    if (!myTeamDataBlk)
      return (1 << crewsList.len()) - 1

    foreach (idx, crew in crewsList)
      if (this.getUnitLeftRespawns(getCrewUnit(crew), myTeamDataBlk) != 0)
        res = res | (1 << idx)

    return res
  }

  function clearUnitsLimitData() {
    this.fullUnitsLimitData = null
  }

  function getFullUnitLimitsData() {
    if (!this.fullUnitsLimitData)
      this.fullUnitsLimitData = this.calcFullUnitLimitsData()
    return this.fullUnitsLimitData
  }

  function getFullEnemyUnitLimitsData() {
    if (!this.fullEnemyUnitsLimitData)
      this.fullEnemyUnitsLimitData = this.calcFullUnitLimitsData(false)
    return this.fullEnemyUnitsLimitData
  }

  function getEventDescByRulesTbl(_rulesTbl) {
    return ""
  }

  function isStayOnRespScreen() {
    return stay_on_respawn_screen()
  }

  function isAnyUnitHaveRespawnBases() {
    let country = get_local_player_country()

    let crewsInfo = getCrewsList()
    foreach (crew in crewsInfo)
      if (crew.country == country)
        foreach (slot in crew.crews) {
          let airName = ("aircraft" in slot) ? slot.aircraft : ""
          let air = getAircraftByName(airName)
          if (air
            && isCrewAvailableInSession(slot, air)
            && is_crew_slot_was_ready_at_host(slot.idInCountry, airName, false)
            && this.isUnitEnabledBySessionRank(air)
          ) {
            let respBases = getAvailableRespawnBases(air.tags)
            if (respBases.len() != 0)
              return true
          }
        }
    return false
  }

  function getCurSpawnScore() {
    if (this.isTeamScoreRespawnEnabled)
      return (get_local_mplayer()?.teamSpawnScore ?? 0)
    return this.isScoreRespawnEnabled ? (get_local_mplayer()?.spawnScore ?? 0) : 0
  }

  function canRespawnOnUnitBySpawnScore(unit) {
    return this.isScoreRespawnEnabled ? unit.getSpawnScore() <= this.getCurSpawnScore() : true
  }

  function getMinimalRequiredSpawnScore() {
    local res = -1
    if (!this.isScoreRespawnEnabled)
      return res

    let crews = getCrewsListByCountry(get_local_player_country())
    if (!crews)
      return res

    foreach (crew in crews) {
      let unit = getCrewUnit(crew)
      if (!unit
        || !isCrewAvailableInSession(crew, unit)
        || !is_crew_slot_was_ready_at_host(crew.idInCountry, unit.name, false)
        || !this.isUnitEnabledBySessionRank(unit))
        continue

      let minScore = unit.getMinimumSpawnScore()
      if (res < 0 || res > minScore)
        res = minScore
    }
    return res
  }

  








  function getAvailableToSpawnUnitsData() {
    let res = []
    if (!(get_game_type() & (GT_VERSUS | GT_COOPERATIVE)))
      return res
    if (get_game_mode() == GM_SINGLE_MISSION || get_game_mode() == GM_DYNAMIC)
      return res
    if (!g_mis_loading_state.isCrewsListReceived())
      return res
    if (this.getLeftRespawns() == 0)
      return res

    let crews = getCrewsListByCountry(get_local_player_country())
    if (!crews)
      return res

    let curSpawnScore = this.getCurSpawnScore()
    foreach (c in crews) {
      local comment = ""
      let unit = getCrewUnit(c)
      if (!unit)
        continue

      if (!isCrewAvailableInSession(c, unit)
          || !is_crew_slot_was_ready_at_host(c.idInCountry, unit.name, false)
          || !getAvailableRespawnBases(unit.tags).len()
          || !this.getUnitLeftRespawns(unit)
          || !this.isUnitEnabledBySessionRank(unit)
          || unit.disableFlyout)
        continue

      if (this.isScoreRespawnEnabled && curSpawnScore >= 0
        && curSpawnScore < unit.getSpawnScore()) {
        if (curSpawnScore < unit.getMinimumSpawnScore())
          continue
        else
          comment = loc("respawn/withCheaperWeapon")
      }

      if (!this.canRespawnOnUnitByRageTokens(unit))
        continue

      res.append({
        unit = unit
        comment = comment
      })
    }

    return res
  }

  function getUnitFuelPercent(unitName) { 
    let unitsFuelPercentList = this.getCustomRulesBlk()?.unitsFuelPercentList
    return (unitsFuelPercentList?[unitName] ?? 0)
  }

  function hasWeaponLimits() {
    return this.getWeaponsLimitsBlk() != null
  }

  function isUnitWeaponAllowed(unit, weapon) {
    return !this.needCheckWeaponsAllowed(unit) || this.getUnitWeaponRespawnsLeft(unit, weapon) != 0
  }

  function getUnitWeaponRespawnsLeft(unit, weapon) {
    let limitsBlk = this.getWeaponsLimitsBlk()
    return limitsBlk ? this.getWeaponRespawnsLeftByLimitsBlk(unit, weapon, limitsBlk) : -1
  }

  function needCheckWeaponsAllowed(unit) {
    return !this.isMissionByUnitsGroups() && (unit.isAir() || unit.isHelicopter())
  }

  
  
  

  function getMisStateBlk() {
    return get_mission_custom_state(false)
  }

  function getMyStateBlk() {
    return get_user_custom_state(userIdInt64.get(), false)
  }

  function getCustomRulesBlk() {
    return get_current_mission_info_cached()?.customRules
  }

  function getTeamDataBlk(team, keyName) {
    let teamsBlk = this.getMisStateBlk()?[keyName]
    if (!teamsBlk)
      return null

    let res = teamsBlk?[get_team_name_by_mp_team(team)]
    return u.isDataBlock(res) ? res : null
  }

  function getMyTeamDataBlk(keyName = "teams") {
    return this.getTeamDataBlk(get_mp_local_team(), keyName)
  }

  function getEnemyTeamDataBlk(keyName = "teams") {
    let opponentTeamCode = g_team.getTeamByCode(get_mp_local_team()).opponentTeamCode
    if (opponentTeamCode == Team.none || opponentTeamCode == Team.Any)
      return null

    return this.getTeamDataBlk(opponentTeamCode, keyName)
  }

  
  function getUnitLeftRespawnsByTeamDataBlk(_unit, _teamDataBlk) {
    return RESPAWNS_UNLIMITED
  }

  function calcFullUnitLimitsData(_isTeamMine = true) {
    return {
      defaultUnitRespawnsLeft = RESPAWNS_UNLIMITED
      unitLimits = [] 
    }
  }

  function minRespawns(respawns1, respawns2) {
    if (respawns1 == RESPAWNS_UNLIMITED)
      return respawns2
    if (respawns2 == RESPAWNS_UNLIMITED)
      return respawns1
    return min(respawns1, respawns2)
  }

  function getWeaponsLimitsBlk() {
    return this.getMyStateBlk()?.weaponList
  }

  
  function getWeaponRespawnsLeftByLimitsBlk(unit, weapon, weaponLimitsBlk) {
    if (getAmmoCost(unit, weapon.name, AMMO.WEAPON).isZero())
      return -1

    foreach (blk in weaponLimitsBlk.getAllByName(unit.name))
      if (blk?.name == weapon.name)
        return max(blk?.respawnsLeft ?? 0, 0)
    return 0
  }

  function getRandomUnitsGroupName(unitName) {
    let randomGroups = this.getMyStateBlk()?.random_units
    if (!randomGroups)
      return null
    foreach (unitsGroup in randomGroups) {
      if (unitName in unitsGroup)
        return unitsGroup.getBlockName()
    }
    return null
  }

  function getRandomUnitsList(groupName) {
    let randomUnitsGroup = this.getMyStateBlk()?.random_units[groupName]
    if (!randomUnitsGroup)
      return []

    let unitNames = []
    let seenUnitNames = {}
    for (local i = 0; i < randomUnitsGroup.paramCount(); i++) {
      let unitName = randomUnitsGroup.getParamName(i)
      if (unitName in seenUnitNames)
        continue
      seenUnitNames[unitName] <- true
      unitNames.append(unitName)
    }
    return unitNames
  }

  function getRandomUnitsGroupLocName(groupName) {
    return "".concat(loc("icon/dice/transparent"),
      loc(GUI.get()?.randomSpawnUnitPresets?[groupName]?.name
      ?? "respawn/randomUnitsGroup/name"))
  }

  function getRandomUnitsGroupIcon(groupName) {
    return GUI.get()?.randomSpawnUnitPresets?[groupName]?.icon
      ?? "!#ui/unitskin#random_unit.ddsx"
  }

  function isUnitEnabledByRandomGroups(unitName) {
    let randomGroups = this.getMyStateBlk()?.random_units
    if (!randomGroups)
      return true

    foreach (unitsGroup in randomGroups) {
      if (unitName in unitsGroup)
        return unitsGroup[unitName]
    }
    return true
  }

  function getRandomUnitsGroupLocBattleRating(groupName) {
    let randomGroups = this.getMyStateBlk()?.random_units?[groupName]
    if (!randomGroups)
      return ""

    let ediff = get_mission_difficulty_int()
    let getBR = @(unit) unit.getBattleRating(ediff)
    let valueBR = this.getRandomUnitsGroupValueRange(randomGroups, getBR)
    let minBR = valueBR.minValue
    let maxBR = valueBR.maxValue
    return (minBR != maxBR ? format("%.1f-%.1f", minBR, maxBR) : format("%.1f", minBR))
  }

  function getForcedUnitWeapon(unit) {
    let groupName = this.getRandomUnitsGroupName(unit.name)
    if (groupName == null)
      return this.missionParams?.editSlotbar[unit.shopCountry][unit.name]["forceWeapon"]

    return getRandomUnitsForceWeapon(getEventEconomicName(getRoomEvent()), unit.name)
  }

  function getRandomUnitsGroupLocRank(groupName) {
    let randomGroups = this.getMyStateBlk()?.random_units?[groupName]
    if (!randomGroups)
      return ""

    let getRank = function(unit) { return unit.rank }
    let valueRank = this.getRandomUnitsGroupValueRange(randomGroups, getRank)
    let minRank = valueRank.minValue
    let maxRank = valueRank.maxValue
    let minRankText = get_roman_numeral(minRank)
    return minRank == maxRank ? minRankText : $"{minRankText}-{get_roman_numeral(maxRank)}"
  }

  function getRandomUnitsGroupValueRange(randomGroups, getValue) {
    local minValue
    local maxValue
    foreach (name, _u in randomGroups) {
      let unit = getAircraftByName(name)

      if (!unit)
        continue

      let value = getValue(unit)
      minValue = (minValue == null) ? value : min(minValue, value)
      maxValue = (maxValue == null) ? value : max(maxValue, value)
    }
    return {
      minValue = minValue ?? 0
      maxValue = maxValue ?? 0
    }
  }

  function isUnitForcedVisible(unitName) {
    if (this.getMyStateBlk()?.ownAvailableUnits[unitName] == true)
      return true

    let missionUnitName = this.getMyStateBlk()?.userUnitToUnitGroup[unitName] ?? ""

    return missionUnitName != "" && (this.getMyTeamDataBlk()?.limitedUnits[missionUnitName] ?? -1) >= 0
  }

  function isWorldWarUnit(unitName) {
    return this.isWorldWar && this.getMyStateBlk()?.ownAvailableUnits?[unitName] == false
  }

  function isUnitAvailableBySpawnScore(_unit) {
    return false
  }

  function isRespawnAvailable(unit) {
    return this.getUnitLeftRespawns(unit) != 0
      || (this.isUnitAvailableBySpawnScore(unit)
        && this.canRespawnOnUnitBySpawnScore(unit))
  }

  function isEnemyLimitedUnitsVisible() {
    return false
  }

  function isUnitForcedHiden(unitName) {
    return this.getMyStateBlk()?.forcedUnitsStates?[unitName]?.hidden ?? false
  }

  isMissionByUnitsGroups = @() this.missionParams?.unitGroups != null

  function getUnitsGroups() {
    let fullGroupsList = {}
    foreach (countryBlk in (this.missionParams?.unitGroups ?? []))
      for (local i = 0; i < countryBlk.blockCount(); i++) {
        let groupBlk = countryBlk.getBlock(i)
        let unitList = groupBlk?.unitList
        fullGroupsList[groupBlk.getBlockName()] <- {
          name = groupBlk?.name ?? ""
          defaultUnit = groupBlk?.defaultUnit ?? ""
          units = unitList != null ? unitList.getAllByName("unit") : []
        }
      }

    return fullGroupsList
  }

  function getOverrideCountryIconByTeam(team) {
    let icon = this.missionParams?[$"countryFlagTeam{team != Team.B ? "A" : "B"}"]
    return icon == "" ? null : icon
  }

  getMinSessionRank = @() this.missionParams?.ranks.min ?? 0
  function isUnitEnabledBySessionRank(unit) {
    if (!(this.missionParams?.disableUnitsOutOfSessionRank ?? false) || (unit == null))
      return true
    return getEffectiveMrank(unit, get_mission_difficulty_int()) >= this.getMinSessionRank()
  }

  isAllowSpareInMission = @() this.missionParams?.allowSpare ?? false

  getSpawnRageTokens = @() this.isRageTokensRespawnEnabled ? get_local_mplayer()?.rageTokens ?? 0 : 0
  getUnitSpawnRageTokens = @(unit) this.isRageTokensRespawnEnabled ? get_warpoints_blk()?.rageCost[unit.name] ?? 0 : 0
  canRespawnOnUnitByRageTokens = @(unit) !this.isRageTokensRespawnEnabled
    || this.getUnitSpawnRageTokens(unit) <= this.getSpawnRageTokens()
}

registerMissionRules("Base", Base)


registerMissionRules("Empty", class (Base) {})

return Base