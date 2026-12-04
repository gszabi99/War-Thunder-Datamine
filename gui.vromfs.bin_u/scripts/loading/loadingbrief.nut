import "%scripts/missions/changeStartMission.nut" as changeStartMission
import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/weaponry/weaponryDescription.nut" import getWeaponNameText
from "%scripts/viewUtils/objectTextUpdate.nut" import getHelpTextOnLoading
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/loading/loadingBriefState.nut" import loadingBrief, resetLoadingBrief, setLoadingBriefFields
from "%scripts/chat/chatStates.nut" import hasMenuChat
from "%scripts/loading/loadingTips.nut" import getTip
from "%scripts/missions/missionsUtils.nut" import getMissionLocaltionAndConditionText, getLevelMapBackgroundColors
from "%scripts/options/optionsExtNames.nut" import USEROPT_WEAPONS
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagImg
from "%scripts/unit/unitInfo.nut" import getUnitName, getCountryByAircraftName
from "%scripts/missions/missionsStates.nut" import get_mission_settings, currentCampaignMission
from "%scripts/missions/missionsText.nut" import loc_current_mission_desc, locCurrentMissionName
from "%scripts/weaponry/unitForWeapons.nut" import unitNameForWeapons
from "%scripts/statistics/mpStatisticsUtil.nut" import getCurMpTitle
from "%scripts/help/helpWnd.nut" import gui_modal_help
from "%scripts/chat/chatUtils.nut" import getChatObject
from "%sqStdLibs/helpers/u.nut" import find_in_array
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener, broadcastEvent
from "dagor.random" import frnd
from "guiOptions" import get_gui_option
from "multiplayer" import is_mplayer_peer
from "loading" import loading_is_finished, loading_press_apply, briefing_finish, loading_play_voice, loading_stop_voice, loading_stop_voice_but_named_events, loading_get_voice_len
  , loading_is_voice_playing, loading_play_music, loading_stop_music
from "mission" import get_game_mode, get_game_type, get_game_type_by_mode
from "%sqStdLibs/helpers/daguiString.nut" import clearBorderSymbolsMultiline
from "guiMission" import get_current_mission_desc
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_natives.nut" import stop_gui_sound, start_gui_sound, set_presence_to_player, gchat_is_enabled
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET
from "%scripts/utils_sa.nut" import is_multiplayer

let { g_mission_type } = require("%scripts/missions/missionType.nut")
let { GUI } = require("%scripts/utils/configs.nut")

const MIN_SLIDE_TIME = 2.0
const SLIDE_HIDE_SEC = 1.0

add_event_listener("FinishLoading", function(_p) {
  stop_gui_sound("slide_loop")
  loading_stop_voice()
  loading_stop_music()
})

let LoadingBrief = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/loading/loadingCamp.blk"
  
  needVoiceChat = false

  gm = 0
  gt = 0

  
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "loadingBrief",
    transform = { pos = [0, 0], size = [to_pixels("sw"), to_pixels("sh")] } }]

  function initScreen() {
    this.gm = get_game_mode()
    this.gt = get_game_type_by_mode(this.gm)

    set_presence_to_player("loading")
    resetLoadingBrief({ helpText = getHelpTextOnLoading() })

    let cutObj = this.guiScene["cutscene_update"]
    if (checkObj(cutObj))
      cutObj.setUserData(this)

    let missionBlk = DataBlock()
    local country = ""
    if (currentCampaignMission.get() || is_mplayer_peer()) {
      if (is_mplayer_peer()) {
        get_current_mission_desc(missionBlk)
        currentCampaignMission.set(missionBlk.getStr("name", ""))
      }
      else if (get_game_type() & GT_DYNAMIC)
        missionBlk.setFrom(get_mission_settings().mission)
      else
        get_current_mission_desc(missionBlk)

      if (this.gm == GM_TEST_FLIGHT)
        country = getCountryByAircraftName(unitNameForWeapons.get())
      else
        country = getCountryByAircraftName(missionBlk.getStr("player_class", ""))
      log($"0 player_class = {missionBlk.getStr("player_class", "")}; country = {country}")
      if (country != "" && !(get_game_type() & GT_VERSUS) && this.gm != GM_TRAINING)
        setLoadingBriefFields({ flagImage = getCountryFlagImg($"bgflag_{country}") })

      this.misObj_add = this.count_misObj_add(missionBlk)
    }

    this.partsList = []
    if (this.briefing) {
      let guiBlk = GUI.get()
      let exclBlock = guiBlk?.slides_exclude?["default"]
      let excludeArray = exclBlock ? exclBlock.getAllByName("name") : []

      local sceneInfo = ""
      let currentCampMission = currentCampaignMission.get()
      if (currentCampMission) {
        sceneInfo = loc($"mb/{currentCampMission}/date", "")
        sceneInfo = "".concat(sceneInfo, sceneInfo == "" ? "" : "\n", loc($"mb/{currentCampMission}/place", ""))
      }
      if (sceneInfo == "")
        sceneInfo = loc(this.briefing.getStr("place_loc", ""))
      this.setSceneInfo(sceneInfo)

      this.music = this.briefing.getStr("music", "action_01")
      if ((get_game_type() & GT_DYNAMIC) && country != "")
        this.music =$"{country}_main_theme"

      local prevSlide = ""

      for (local i = 0; i < this.briefing.blockCount(); i++) {
        let partBlock = this.briefing.getBlock(i);
        if (partBlock.getBlockName() == "part") {
          let part =
          {
            subtitles = loc(partBlock.getStr("event", ""))
            slides = []
          }
          part.event <- partBlock.getStr("event", "")
          for (local idx = part.event.indexof("/"); idx;)
            if (idx != null) {
              part.event = $"{part.event.slice(0, idx)}_{part.event.slice(idx + 1)}"
              idx = part.event.indexof("/")
            }
          part.voiceLen <- loading_get_voice_len(part.event) 
          log($"voice {part.event} len {part.voiceLen}")

          local totalSlidesTime = 0.0
          let freeTimeSlides = []
          foreach (slideBlock in partBlock.getAllByName("slide")) {
            let image = slideBlock.getStr("picture", "")
            if (image != "") {
              if (find_in_array(excludeArray, image, -1) >= 0) {
                log($"EXCLUDE by: default; slide {image}")
                continue
              }
            }
            let slide = {
              time = (slideBlock?.minTime ?? 0).tofloat()
              image = image
              map = slideBlock.getBool("map", false)
            }
            part.slides.append(slide)

            if (slide.time <= 0)
              freeTimeSlides.append(slide)
            if (slide.time < MIN_SLIDE_TIME)
              slide.time = MIN_SLIDE_TIME
            totalSlidesTime += slide.time

            if (slide.image != "")
              prevSlide = slide.image
          }

          if (!part.slides.len()) {
            local partTime = part.voiceLen
            if (partTime <= 0)
              partTime = (partBlock?.minTime ?? 0).tofloat()
            part.slides.append({
              time = max(partTime, MIN_SLIDE_TIME)
              image = prevSlide
              map = false
            })
          }
          else if (part.voiceLen > totalSlidesTime) {
            if (freeTimeSlides.len()) {
              let slideTimeDiff = (part.voiceLen - totalSlidesTime) / freeTimeSlides.len()
              foreach (slide in freeTimeSlides)
                slide.time += slideTimeDiff
            }
            else if (totalSlidesTime) {
              let slideTimeMul = part.voiceLen / totalSlidesTime
              foreach (slide in part.slides)
                slide.time *= slideTimeMul
            }
          }

          this.partsList.append(part)
        }
      }
    }
    if (this.partsList.len() == 0)
      this.finished = true

    if (gchat_is_enabled() && hasMenuChat.get())
      broadcastEvent("ChatSwitchObjectIfVisible", { obj = getChatObject(this.scene) })

    if (this.gt & GT_VERSUS) {
      let helpId = g_mission_type.getHelpPageIdForCurrentMission() ?? g_mission_type.getControlHelpName()
      let haveHelp = hasFeature("ControlsHelp") && helpId != null

      setLoadingBriefFields({ hasHelpButton = haveHelp })

      if (haveHelp) {
        let cfgPath = $"seen/help_mission_type/{helpId}"
        let isSeen = loadLocalByAccount(cfgPath, 0)
        if (!isSeen) {
          this.onHelp()
          saveLocalByAccount(cfgPath, 1)
        }
      }
    }

    let level = missionBlk?.level ?? ""
    if (level == "")
      return
    let { customMapBackColorInBriefing } = getLevelMapBackgroundColors(level)
    setLoadingBriefFields({ mapBgColor = customMapBackColorInBriefing })
  }

  function count_misObj_add(blk) {
    let res = []

    local m_aircraft = blk.getStr("player_class", "")
    local m_weapon = blk.getStr("player_weapons", "")

    if (this.gm == GM_TEST_FLIGHT) {
      m_aircraft = unitNameForWeapons.get()
      m_weapon = get_gui_option(USEROPT_WEAPONS)
    }
    if ((m_aircraft != "") && !(this.gt & GT_VERSUS)) {
      let unit = getAircraftByName(m_aircraft)
      res.append("".concat(loc("options/aircraft"), loc("ui/colon"), " ",
        getUnitName(m_aircraft), "; ", getWeaponNameText(unit, null, m_weapon, ", ")))
    }

    res.append(getMissionLocaltionAndConditionText(blk))
    return "\n".join(res, true)
  }

  function onUpdate(_obj, dt) {
    this.slideHideTimeLeft -= dt
    if (!this.finished)
      this.slidesUpdate(dt)

    if (this.nextSlideImg && this.isSlideReady()) {
      this.showSlide()
      this.checkNewSubtitles()
    }

    if (this.waitForMap)
      this.showMap()

    if (this.applyReady != loading_is_finished()) {
      this.applyReady = loading_is_finished()
      let showStart = !is_multiplayer() && this.gm != GM_TRAINING && !changeStartMission
      if ((this.applyReady && !showStart) || this.finished)
        this.finishLoading()
      else
        setLoadingBriefFields({ isSelectShown = this.applyReady && showStart, isLoadAnimShown = !this.applyReady })
    }

    if (this.finished && (!this.waitForMap)) {  
      this._tipTime -= dt
      if (this.tipShow && (this._tipTime < 0)) {
        this.setSceneInfo("")
        this.tipShow = false
      }
      if (this._tipTime < -1) {
        this._tipTime = this.tipShowTime
        this.tipShow = true
        this.setSceneInfo(getTip())
      }
    }
  }

  function checkNewSubtitles() {
    if (this.nextSubtitles) {
      this.setSubtitles(this.nextSubtitles)
      this.nextSubtitles = null
    }
  }

  function slidesUpdate(dt) {
    this.slideTime -= dt
    if (this.slideTime <= 0)
      this.checkNextSlide()
  }

  function checkNextSlide() {
    let isLastSlideInPart = this.slideIdx >= this.partsList[this.partIdx].slides.len() - 1
    if (isLastSlideInPart && loading_is_voice_playing())
      return

    if (!this.slidesStarted) {
      this.slidesStarted = true
      this.onSlidesStart()
    }

    if (!isLastSlideInPart)
      this.slideIdx++
    else {
      this.partIdx++
      this.setSubtitles("")
      if (this.partIdx >= this.partsList.len() || !this.partsList[this.partIdx].slides.len()) {
        this.setFinished()
        if (loading_is_finished())
          this.finishLoading()
        return
      }
      else {
        this.slideIdx = 0
        this.nextSubtitles = this.partsList[this.partIdx].subtitles
        loading_stop_voice_but_named_events()
        loading_play_voice(this.partsList[this.partIdx].event, true)
        log($"loading_play_voice {this.partsList[this.partIdx].event.tostring()}")
      }
    }

    
    let curSlide = this.partsList[this.partIdx].slides[this.slideIdx]

    this.slideTime = curSlide.time

    if (curSlide.map)
      this.showMap()
    else
      this.setSlide(curSlide.image)
  }

  function setFinished() {
    this.finished = true
    this.showMap()
  }

  function onSlidesStart() {
    setLoadingBriefFields({ title = getCurMpTitle() })
    if (this.partsList.len() > 0) {
      this.setSubtitles(this.partsList[0].subtitles)
      loading_play_music(this.music)
      loading_play_voice(this.partsList[0].event, true)
      log($"loading_play_voice {this.partsList[0].event.tostring()}")
    }
    start_gui_sound("slide_loop")
  }

  function setSlide(imgName) {
    this.nextSlideImg = (imgName != "") ? imgName : null
    this.hideSlide()
  }

  function hideSlide() {
    if (this.isSlideShown) {
      this.slideHideTimeLeft = SLIDE_HIDE_SEC
      this.isSlideShown = false
    }
    if (!this.hideSoundPlayed) {
      this.guiScene.playSound("slide_in")
      this.hideSoundPlayed = true
    }
  }

  function showSlide() {
    this.guiScene.playSound("slide_out")
    this.hideSoundPlayed = false
    this.isSlideShown = true
    setLoadingBriefFields({ hasProjectorGlow = true, hasSmallGlow = false,
      slideImage = this.nextSlideImg, slideRotation = 2.0 * frnd() - 1.0 })
    this.nextSlideImg = null
  }

  isSlideReady = @() !this.isSlideShown && this.slideHideTimeLeft <= 0

  setSceneInfo = @(text) text == "" ? setLoadingBriefFields({ isInfoShown = false })
    : setLoadingBriefFields({ info = text, isInfoShown = true })

  setSubtitles = @(text) text == "" ? setLoadingBriefFields({ isSubtitlesShown = false })
    : setLoadingBriefFields({ subtitles = text, isSubtitlesShown = true })

  function showMap() {
    if (this.isSlideReady()) {
      setLoadingBriefFields({ hasProjectorGlow = false, hasSmallGlow = true })
      this.checkNewSubtitles()
      this.waitForMap = false
      if (this.briefing) {
        local misObj = ""
        let currentCampMission = currentCampaignMission.get()
        if (currentCampMission)
          misObj = loc($"mb/{currentCampMission}/objective", "")
        if ((this.gt & GT_VERSUS) && currentCampMission)
          misObj = loc_current_mission_desc()
        if (misObj == "" && currentCampMission)
          misObj = loc($"missions/{currentCampMission}/objective", "")
        if (misObj == "")
          misObj = loc(this.briefing.getStr("objective_loc", ""))
        if (this.misObj_add != "")
          misObj = "".concat(misObj, misObj.len() ? "\n\n" : "", this.misObj_add)

        misObj = "".concat(colorize("userlogColoredText", locCurrentMissionName(false)),
          "\n\n", clearBorderSymbolsMultiline(misObj))
        setLoadingBriefFields({ objectives = misObj })
      }

      this.setSceneInfo("")
      if (!loadingBrief.get().isMapShown)
        this.guiScene.playSound("show_map")
      setLoadingBriefFields({ isMapShown = true })
    }
    else {
      this.hideSlide()
      this.waitForMap = true
    }
  }

  function onHelp(_obj = null) {
    gui_modal_help(HELP_CONTENT_SET.LOADING)
  }

  function onApply(_obj) {
    loading_stop_voice()
    loading_stop_music()
    loading_press_apply()
  }

  function finishLoading() {
    loading_stop_voice()
    loading_stop_music()
    briefing_finish()
  }

  nextSlideImg = null
  nextSubtitles = null
  waitForMap = false
  briefing = null
  partsList = null
  misObj_add = ""
  slideHideTimeLeft = 0.0
  isSlideShown = false

  slidesStarted = false
  finished = false
  slideTime = 1.0  
  partIdx = 0
  slideIdx = -1
  music = ""

  tipShowTime = 10
  _tipTime = 1
  tipShow = false

  hideSoundPlayed = false
  applyReady = true
}
register_gui_handler("LoadingBrief", LoadingBrief)

subscribeScreenActions("loadingBrief.action", LoadingBrief, {
  help = @(h, _) h.onHelp()
  apply = @(h, _) h.onApply(null)
}.map(whenNoModals))

return freeze({ LoadingBrief })
