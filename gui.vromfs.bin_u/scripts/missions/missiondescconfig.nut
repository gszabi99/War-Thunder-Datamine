import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/money.nut" import Cost
from "%scripts/options/optionsExtNames.nut" import USEROPT_TIME_LIMIT
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/missions/missionsText.nut" import buildRewardText, getMissionLocName, getMissionTimeText, getWeatherLocName
from "%scripts/weaponry/weaponryDescription.nut" import getWeaponNameText
from "%scripts/controls/hotas.nut" import checkJoystickThustmasterHotas
from "%scripts/missions/missionsUtilsModule.nut" import getMissionRewardsView
from "%scripts/tutorials/tutorialsData.nut" import getTutorialFirstCompletRewardData
from "%scripts/unlocks/unlocksState.nut" import getFullUnlockDescByName
from "%scripts/missions/missionsStates.nut" import is_user_mission, isUrlMission
from "%scripts/options/optionsExt.nut" import get_option
from "%scripts/missions/missionsUtils.nut" import isMissionForUnitType, canPlayGamemodeBySquad
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "string" import format
from "mission" import get_game_type_by_mode
from "blkGetters" import get_pve_awards_blk
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_game_mode_name, get_player_multipliers, map_to_location
from "%globalScripts/unitTypeConsts.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%globalScripts/loc_helpers.nut" import locCtrlId
from "%scripts/dagui_library.nut" import *
from "%globalScripts/difficultyConsts.nut" import *

local chapterImages = null
function getChapterImages() {
  if (chapterImages != null)
    return chapterImages
  chapterImages = {}
  let chaptersBlk = DataBlock()
  chaptersBlk.load("config/chapters.blk")
  foreach (cBlk in chaptersBlk.getAllByName("images"))
    if (u.isDataBlock(cBlk))
      for (local i = 0; i < cBlk.paramCount(); i++)
        chapterImages[cBlk.getParamName(i)] <- true
  return chapterImages
}

function getHeaderDescConfig(mission) {
  let config = {}
  let nameLocId = "".concat(mission.isCampaign ? "campaigns/" : "chapters/", mission.id)
  config.name <- loc(nameLocId)
  config.maintext <- loc($"{nameLocId}/desc", "")
  if (mission.id in getChapterImages())
    config.chapterImg <-$"ui/chapters/{mission.id}"
  return config
}

function getBlkMissionDescConfig(mission, gm, previewBlk = null) {
  let config = {}
  let blk = isUrlMission(mission)
              ? mission.urlMission.getMetaInfo()
              : mission?.blk
  if (!blk)
    return config

  let gt = get_game_type_by_mode(gm)
  if (previewBlk)
    config.previewBlk <- previewBlk
  else {
    let m = DataBlock()
    m.load(blk.getStr("mis_file", ""))
    config.previewBlk <- m
  }

  config.name <- mission.getNameText()

  if (gm == GM_CAMPAIGN)
      config.date <- loc($"mb/{mission.id}/date")
  else if (gm == GM_SINGLE_MISSION || gm == GM_TRAINING) {
    config.date <- loc($"missions/{mission.id}/date")
    config.objectiveItem <- $"{loc("sm_objective")}{loc("ui/colon")}"
    config.objective <- loc($"missions/{mission.id}/objective")

    if (checkJoystickThustmasterHotas(false) && gm == GM_TRAINING) {
      if (isMissionForUnitType(blk, ES_UNIT_TYPE_TANK))
        config.hotas4_tutorial_usage_restriction <- locCtrlId("tutorials/hotas_restriction/tank")
      else if (mission.chapter == "tutorial_adv")
        config.hotas4_tutorial_usage_restriction <- locCtrlId("tutorials/hotas_restriction")
    }
  }
  if (gm == GM_SINGLE_MISSION) {
    let missionAvailableForCoop = blk.getBool("gt_cooperative", false)
      && canPlayGamemodeBySquad(gm)
      && !is_user_mission(blk)
    config.coop <- missionAvailableForCoop ? loc("single_mission/available_for_coop") : ""
  }
  if (gm == GM_CAMPAIGN || gm == GM_DYNAMIC) {
    config.objectiveItem <- $"{loc("sm_objective")}{loc("ui/colon")}"
    config.objective <- loc($"mb/{mission.id}/objective")
  }

  config.condition <- loc($"missions/{mission.id}/condition", "")
  if ((config.condition == "") && (gm != GM_TEAMBATTLE) && (gm != GM_DOMINATION) && (gm != GM_SKIRMISH)) {
    local sm_location = blk.getStr("locationName", map_to_location(blk.getStr("level", "")))
    if (sm_location != "")
      sm_location = loc($"location/{sm_location}")

    local sm_time = blk.getStr("time", blk.getStr("environment", ""))
    if (sm_time != "")
      sm_time = getMissionTimeText(sm_time)

    local sm_weather = blk.getStr("weather", "")
    if (sm_weather != "")
      sm_weather = getWeatherLocName(sm_weather)

    config.condition = "".concat(config.condition,
      "; ".join([sm_location, sm_time, sm_weather], true))

    if (gm == GM_DYNAMIC) {
      config.date <- config.condition
      config.condition = ""
    }
  }
  if (config.condition != "")
    config.conditionItem <- $"{loc("sm_conditions")}{loc("ui/colon")}"

  let aircraft = blk.getStr("player_class", "")
  if ((aircraft != "") && !(gt & GT_VERSUS)
      && (gm != GM_EVENT) && (gm != GM_TOURNAMENT) && (gm != GM_DYNAMIC) && (gm != GM_BUILDER) && (gm != GM_BENCHMARK)) {
    config.aircraftItem <- $"{loc("options/aircraft")}{loc("ui/colon")}"

    let unit = getAircraftByName(aircraft)
    let missionWeapon = blk.getStr("player_weapons", "")
    config.aircraft <- "; ".concat(getUnitName(aircraft),
      getWeaponNameText(unit, null, missionWeapon, ", "))

    config.flag <- unit == null || gm == GM_TRAINING ? ""
      : getCountryIcon(unit.getOperatorCountry(), false)
  }

  config.maintext <- loc($"missions/{mission.id}/desc", "")
  if (gm == GM_SKIRMISH && config.maintext != "" && !("objective" in config)) {
    config.objective <- $"\n{config.maintext}"
    config.maintext = ""
  }
  else if (gm == GM_DOMINATION && blk?.timeLimit) {
    let option = get_option(USEROPT_TIME_LIMIT)
    let timeLimitText = loc("ui/colon").concat(option.getTitle(), option.getValueLocText(blk.timeLimit))
    config.maintext = "".concat(config.maintext, config.maintext.len() ? "\n\n" : "", timeLimitText)
  }

  if ((blk?["locDescTeamA"].len() ?? 0) > 0)
    config.objective <- getMissionLocName(blk, "locDescTeamA")
  else if ((blk?.locDesc.len() ?? 0) > 0)
    config.objective <- getMissionLocName(blk, "locDesc")
  if (blk.getStr("recommendedPlayers", "") != "")
    config.maintext = "".concat(config.maintext, format(loc("players_recommended"), blk.getStr("recommendedPlayers", "1-4")), "\n")

  let rBlk = get_pve_awards_blk()
  if (gm == GM_CAMPAIGN || gm == GM_SINGLE_MISSION || gm == GM_TRAINING) {
    let status = max(mission.singleProgress, mission.onlineProgress)
    config.status <- status
    let dataBlk = rBlk?[get_game_mode_name(gm)]
    if (dataBlk) {
      let rewardsConfig = [{
        highlighted = DIFFICULTY_ARCADE > status
        isComplete = DIFFICULTY_ARCADE <= status
        isBaseReward = true
      }]

      if (gm != GM_TRAINING)
        rewardsConfig.append({
          locId = "difficulty1"
          diff = DIFFICULTY_REALISTIC
          highlighted = DIFFICULTY_REALISTIC > status
          isComplete = DIFFICULTY_REALISTIC <= status
          isAdditionalReward = true
        },
        {
          locId = "difficulty2"
          diff = DIFFICULTY_HARDCORE
          highlighted = DIFFICULTY_HARDCORE > status
          isComplete = DIFFICULTY_HARDCORE <= status
          isAdditionalReward = true
        })
      else {
        let firstCompletRewardData = getTutorialFirstCompletRewardData(dataBlk?[mission.id], {
          showFullReward = true
          isMissionComplete = DIFFICULTY_ARCADE <= status
        })
        if (firstCompletRewardData.hasReward && !firstCompletRewardData?.isComplete)
          rewardsConfig.append(firstCompletRewardData)
      }
      config.rewards <- getMissionRewardsView(dataBlk, mission.id, rewardsConfig)
    }
  }
  else if (gm == GM_DYNAMIC && rBlk?.dynamic) {
    let dataBlk = rBlk.dynamic
    let rewMoney = Cost()
    const xpId = "xpEarnedWinDiff0"
    const wpId = "wpEarnedWinDiff0"
    let muls = get_player_multipliers()

    rewMoney.rp = (dataBlk?[xpId] != null)
                   ? dataBlk[xpId] * muls.xpMultiplier
                   : 0

    rewMoney.wp = (dataBlk?[wpId] != null)
                  ? dataBlk[wpId] * muls.wpMultiplier
                  : 0

    let mul = ("presetName" in mission)
                ? dataBlk[mission.presetName]
                : 0.0
    if (mul)
      config.baseReward <- buildRewardText(loc("baseReward"), rewMoney.multiply(mul), true, true)

    let reqAir = ("player_class" in mission.blk ? mission.blk.player_class : "")
    if (reqAir != "") {
      config.aircraftItem <- $"{loc("options/aircraft")}{loc("ui/colon")}"
      config.aircraft <- getUnitName(reqAir)
    }
  }

  if ((gm == GM_SINGLE_MISSION) && (mission.progress >= 4)) {
    config.requirementsItem <- $"{loc("unlocks/requirements")}{loc("ui/colon")}"
    if ("mustHaveUnit" in mission) {
      let unitNameLoc = colorize("activeTextColor", getUnitName(mission.mustHaveUnit))
      config.requirements <- loc("conditions/char_unit_exist/single", { value = unitNameLoc })
    }
    else {
      let unlockName = $"{mission.blk.chapter}/{mission.blk.name}"
      config.requirements <- getFullUnlockDescByName(unlockName, 1)
    }
  }

  return config
}

function getUrlMissionDescConfig(mission, gm) {
  let urlMission = mission?.urlMission
  if (!urlMission)
    return {}

  let config = getBlkMissionDescConfig(mission, gm, urlMission.fullMissionBlk)
  config.name <- urlMission.name
  config.maintext <- urlMission.hasErrorByLoading ? colorize("badTextColor", urlMission.url) : urlMission.url
  return config
}

function getMissionDescConfig(mission, gm, previewBlk = null) {
  if (mission == null)
    return {}
  if (isUrlMission(mission))
    return getUrlMissionDescConfig(mission, gm)
  if (mission.isHeader)
    return getHeaderDescConfig(mission)
  if ("blk" in mission)
    return getBlkMissionDescConfig(mission, gm, previewBlk)
  return {}
}

return freeze({
  getMissionDescConfig
})
