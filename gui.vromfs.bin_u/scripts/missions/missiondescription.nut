from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/missions/mapPreview.nut" import setMapPreview
from "%scripts/missions/missionDescConfig.nut" import getMissionDescConfig
from "%scripts/missions/missionsStates.nut" import isUrlMission
from "%scripts/missions/missionsUtils.nut" import getLevelMapBackgroundColors
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "string" import format
from "mission" import get_game_mode
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *

let { g_url_missions } = require("%scripts/missions/urlMissionsList.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")













let MissionDescription = class (BaseGuiHandlerWT) {
  wndType = handlerType.CUSTOM
  sceneBlkName = "%gui/missionDescr.blk"

  curMission = null
  mapPreviewBlk = null 
  gm = GM_SINGLE_MISSION

  descItems = ["name", "date", "coop", "aircraftItem", "aircraft", "maintext",
               "objectiveItem", "objective", "conditionItem", "condition", "wpAward",
               "location", "locationItem", "time", "timeItem", "weather", "weatherItem",
               "playable", "playableItem", "rank", "rankItem",
               "difficulty", "difficultyItem", "players", "playersItem",
               "fuelAndAmmo", "fuelAndAmmoItem", "repeat", "repeatItem",
               "roundsItem", "rounds", "aircraftsListItem", "aircraftsList",
               "requirementsItem", "requirements", "baseReward",
               "hotas4_tutorial_usage_restriction"]

  static function create(nest, mission = null) {
    let params = {
      scene = nest
      curMission = mission
    }
    return handlersManager.loadHandler(get_gui_handler("MissionDescription"), params)
  }

  function initScreen() {
    this.gm = get_game_mode()
    this.update()
  }

  function setMission(mission, previewBlk = null) {
    this.curMission = mission
    this.mapPreviewBlk = previewBlk
    this.update()
  }

  function update() {
    this.applyDescConfig(getMissionDescConfig(this.curMission, this.gm, this.mapPreviewBlk))
    this.updateButtons()
  }

  function updateButtons() {
    showObjById("btn_url_mission_refresh", isUrlMission(this.curMission), this.scene)
  }

  function updateTacticalMapBg(level) {
    let { customMapBackColorInBriefing } = getLevelMapBackgroundColors(level)
    let mapBgObj = this.scene.findObject("tactical-map-bg")
    mapBgObj.bgcolor = customMapBackColorInBriefing
  }

  function applyDescConfig(config) {
    let previewBlk = config?.previewBlk
    setMapPreview(this.scene.findObject("tactical-map"), previewBlk)
    let level = previewBlk?.mission_settings.mission.level ?? ""
    if (level != "")
      this.updateTacticalMapBg(level)

    this.guiScene.applyPendingChanges(false) 

    this.guiScene.setUpdatesEnabled(false, false)

    foreach (name in this.descItems)
      this.getObj($"descr-{name}").setValue((name in config) ? config[name] : "")

    this.getObj("descr-flag")["background-image"] = ("flag" in config && this.gm != GM_BENCHMARK) ? config.flag : ""
    this.getObj("descr-chapterImg")["background-image"] = ("chapterImg" in config) ? config.chapterImg : ""

    let rewardsObj = this.getObj("descr-rewards")
    let isShow = (config?.rewards.len() ?? 0) > 0
    rewardsObj.show(isShow)
    if (isShow) {
      let markup = handyman.renderCached("%gui/missions/missionReward.tpl", { rewards = config.rewards })
      this.guiScene.replaceContentFromText(rewardsObj, markup, markup.len(), this)
    }

    let countriesObj = this.getObj("descr-countries")
    if ("countries" in config) {
      let markup = "".join(config.countries.map(@(c)
        format("optionImg{ background-image:t='%s'; enable:t='%s' } ", c.image, c.isEnabled ? "yes" : "no")))
      this.guiScene.replaceContentFromText(countriesObj, markup, markup.len(), this)
      countriesObj.show(true)
    }
    else
      countriesObj.show(false)

    this.guiScene.setUpdatesEnabled(true, true)

    let nameObj = this.getObj("descr_scroll_top_point")
    if (checkObj(nameObj))
      nameObj.scrollToView()
  }

  function onUrlMissionRefresh(_obj) {
    if (isUrlMission(this.curMission))
      g_url_missions.loadBlk(this.curMission)
  }
}
register_gui_handler("MissionDescription", MissionDescription)

return freeze({ MissionDescription })
