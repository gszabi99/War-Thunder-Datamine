from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/weaponry/graphCompareBullets/bulletsGraphState.nut" import getBulletCacheSaveId
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%appGlobals/weaponry/graphCompareBulletsState.nut" import setGraphCompareBulletsField, resetGraphCompareBulletsScreen
from "eventbus" import eventbus_send
from "dagor.time" import get_time_msec
from "dagor.workcycle" import defer, setTimeout, clearTimer
from "%sqstd/math.nut" import round_by_value
from "%sqstd/time.nut" import secondsToMilliseconds, millisecondsToSeconds
from "%scripts/dagui_library.nut" import *

let bulletsBallisticOptions = require("%scripts/weaponry/graphCompareBullets/bulletsBallisticOptions.nut")
let { graphColorList } = require("%scripts/weaponry/graphCompareBullets/bulletsGraphState.nut")

const MAX_PLAY_VALUE = 1000

let isSameBullets = @(bullet1, bullet2)
  bullet1.bulletName == bullet2.bulletName && bullet1.weaponBlkName == bullet2.weaponBlkName

let getShotSettingsValues = @(shotSettings) shotSettings.reduce(
  function(res, setting) {
    let { id = "", value = null } = setting
    if (value != null)
      res[id] <- value
    return res
  },
  {})

function getMaxFlightTimeMs(graphParams) {
  local maxFlightTime = 0
  foreach (graph in graphParams) {
    let { graphData } = graph
    maxFlightTime = max(maxFlightTime, graphData.len() > 0 ? graphData.top().flightTime : 0)
  }

  return secondsToMilliseconds(maxFlightTime).tointeger()
}

let getPlayTimeMs = @(playValue, maxPlayTimeMs) playValue * maxPlayTimeMs / MAX_PLAY_VALUE

function getStartPlayingTime(curPlayValue, maxPlayTimeMs) {
  let curTimeMs = get_time_msec()
  if (curPlayValue == 0)
    return curTimeMs

  return curTimeMs - getPlayTimeMs(curPlayValue, maxPlayTimeMs)
}

let secondsText = @(ms) $"{round_by_value(millisecondsToSeconds(ms), 0.1)} {loc("measureUnits/seconds")}"

function mkShotSettingRow(setting) {
  let { id = null, locId = null, value = null } = setting
  if (setting?.isHeader ?? false)
    return { kind = "header", label = "".concat(loc(locId), loc("ui/colon")) }
  if ("values" in setting)
    return { kind = "mode", id, idx = setting.values.indexof(value), items = setting.values.map(setting.getItemText) }
  let { minValue, maxValue, step, getValueText } = setting
  return { kind = "slider", id, label = loc(locId), valueText = getValueText(value), value, minValue, maxValue, step }
}

let GraphCompareBulletsWnd = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/weaponry/graphCompareBulletsDargShell.blk"
  pagesConfig = null
  unit = null
  ammoName = null
  shotSettings = null
  canBeComparedBulletsByUnitType = null

  updateBulletsGraphDealyedTimer = null

  curBullet = null
  compareBulletsList = null

  curPage = null
  curSubPageIdx = 0
  cacheForPages = null
  hasRequestGraphData = false

  maxPlayTimeMs = 0
  curPlayValue = 0
  startPlayingTimeMs = 0

  applySelectedOptionAfterInit = false
  structure = null
  bulletsFilter = null

  
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "graphCompareBullets" }]

  function initScreen() {
    resetGraphCompareBulletsScreen()
    this.compareBulletsList = []
    this.cacheForPages = this.pagesConfig.reduce(@(res, page) res.$rawset(page.cacheDataId, {}), {})
    bulletsBallisticOptions.setParams(this.unit, this.ammoName)
    bulletsBallisticOptions.init(this.structure, this.bulletsFilter)
    this.curBullet = bulletsBallisticOptions.BULLET.value
    setGraphCompareBulletsField("pages", this.pagesConfig.map(@(page) loc(page.locId)))
    this.updateOptions()
    this.updateButtons()
    this.onChangePage(0)
    if (this.applySelectedOptionAfterInit)
      defer(function() { this?.onAddBulletForCompare() }.bindenv(this))
  }

  function onDestroy() {
    clearTimer(this.updateBulletsGraphDealyedTimer)
    hideDargTooltip(this)
  }

  updateOptions = @() setGraphCompareBulletsField("options", bulletsBallisticOptions.getView())

  function onChangePage(idx) {
    let newPage = this.pagesConfig?[idx]
    if (newPage == null || newPage == this.curPage)
      return

    this.curPage = newPage
    setGraphCompareBulletsField("pageIdx", idx)
    setGraphCompareBulletsField("subPages", (newPage?.subPages ?? []).map(@(v) loc(v.locId)))
    this.updateShotSettings()
    this.initPlayerPanel()
    this.updateBulletsGraphData()
  }

  function updateShotSettings() {
    let settings = getShotSettingsValues(this.shotSettings)
    let rows = !(this.curPage?.hasShotSetting ?? false) ? []
      : this.shotSettings.filter(@(s) s?.isVisible(settings) ?? true).map(mkShotSettingRow)
    setGraphCompareBulletsField("shotSettings", rows)
  }

  function requestGraphDataImpl() {
    let { id, cacheDataId, requestGraphData, needActualize, getGraphDataFromCache } = this.curPage
    let handlerCb = Callback(function handlerCb(res) {
      this.hasRequestGraphData = false
      if (id != this.curPage?.id)
        return
      let hasBullet = this.hasBulletInBulletsList(res)
      if (hasBullet)
        this.cacheForPages[cacheDataId][getBulletCacheSaveId(res)] <- res
      this.requestGraphDataImpl()
    }, this)

    let settings = this.shotSettings != null ? getShotSettingsValues(this.shotSettings) : null
    let cacheList = this.cacheForPages[cacheDataId]
    let bulletForRequest = this.compareBulletsList.findvalue(
      @(bullet) needActualize(cacheList?[getBulletCacheSaveId(bullet)], settings, bullet))
    if (bulletForRequest != null) {
      this.hasRequestGraphData = true
      setGraphCompareBulletsField("isRequesting", true)
      requestGraphData(bulletForRequest, settings, handlerCb)
      return
    }

    setGraphCompareBulletsField("isRequesting", false)
    this.updateBulletsGraphDataImpl(getGraphDataFromCache(this.compareBulletsList, this.cacheForPages[cacheDataId]))
  }

  function requestGraphData() {
    if (this.hasRequestGraphData)
      return

    this.requestGraphDataImpl()
  }

  function updateBulletsGraphData() {
    clearTimer(this.updateBulletsGraphDealyedTimer)
    if (this.curPage == null)
      return

    if ("getGraphData" in this.curPage) { 
      this.updateBulletsGraphDataImpl(this.curPage.getGraphData(this.compareBulletsList))
      return
    }

    this.requestGraphData()
  }

  function getPlayerData() {
    let { maxPlayTimeMs, curPlayValue, startPlayingTimeMs } = this
    return { maxPlayTimeMs, curPlayTimeMs = getPlayTimeMs(curPlayValue, maxPlayTimeMs), startPlayingTimeMs }
  }

  function updateBulletsGraphDataImpl(graphParams) {
    let { hasPlayerPanel = false } = this.curPage
    this.maxPlayTimeMs = hasPlayerPanel ? getMaxFlightTimeMs(graphParams) : 0
    if (hasPlayerPanel)
      this.updatePlayerPanel()
    let graphId = this.curPage?.subPages?[this.curSubPageIdx].id ?? this.curPage.id
    eventbus_send("update_bullets_graph_state", { graphData = { graphId, graphParams },
      graphPlayerData = this.getPlayerData() })
  }

  function updateGraphPlayerData() {
    if (this.curPage?.hasPlayerPanel ?? false)
      eventbus_send("update_bullets_graph_state", { graphPlayerData = this.getPlayerData() })
  }

  function updateBulletsGraphDataDelayed() {
    clearTimer(this.updateBulletsGraphDealyedTimer)
    let cb = Callback(this.updateBulletsGraphData, this)
    this.updateBulletsGraphDealyedTimer = setTimeout(0.8, @() cb())
  }

  function initPlayerPanel() {
    this.curPlayValue = 0
    this.startPlayingTimeMs = 0
    this.scene.findObject("player_timer").setUserData((this.curPage?.hasPlayerPanel ?? false) ? this : null)
    this.updatePlayerPanel()
  }

  function updatePlayerPanel() {
    if (!(this.curPage?.hasPlayerPanel ?? false)) {
      setGraphCompareBulletsField("player", null)
      return
    }
    let { maxPlayTimeMs, curPlayValue } = this
    let isPlayEnd = curPlayValue >= MAX_PLAY_VALUE
    if (isPlayEnd)
      this.startPlayingTimeMs = 0
    let hasPlayTime = maxPlayTimeMs > 0
    setGraphCompareBulletsField("player", {
      hasPlayTime
      isPlayEnd
      isPlaying = this.startPlayingTimeMs > 0
      value = curPlayValue
      totalText = hasPlayTime ? secondsText(maxPlayTimeMs) : loc("ui/not_applicable")
      curText = hasPlayTime ? secondsText(getPlayTimeMs(curPlayValue, maxPlayTimeMs)) : loc("ui/not_applicable")
    })
  }

  hasBulletInBulletsList = @(bullet) this.compareBulletsList.findvalue(@(v) isSameBullets(v, bullet)) != null

  canAddCurBullet = @() this.compareBulletsList.len() < graphColorList.len()
    && this.curBullet != null
    && !this.hasBulletInBulletsList(this.curBullet)
    && (this.canBeComparedBulletsByUnitType?(this.curBullet, this.compareBulletsList) ?? true)

  function onChangeOption() {
    let newBulletValue = bulletsBallisticOptions.BULLET.value
    if (this.curBullet == newBulletValue)
      return

    if (newBulletValue != null && this.curBullet != null && isSameBullets(this.curBullet, newBulletValue))
      return

    this.curBullet = newBulletValue
    this.updateButtons()
  }

  function selectOption(id, idx) {
    bulletsBallisticOptions.setValueIdx(id, idx)
    this.onChangeOption()
    this.updateOptions()
  }

  function applyNameFilter(text) {
    bulletsBallisticOptions.applyNameFilter(text)
    this.onChangeOption()
    this.updateOptions()
  }

  updateButtons = @() setGraphCompareBulletsField("canAddBullet", this.canAddCurBullet())

  function onAddBulletForCompare() {
    if (bulletsBallisticOptions.BULLET.values.len() == 0) {
      showInfoMsgBox(loc("msg/bulletForCompare/noShellsAvailable"))
      return
    }

    if (this.curBullet == null) {
      showInfoMsgBox(loc("msg/bulletForCompare/needSelectBullet"))
      return
    }

    if (this.hasBulletInBulletsList(this.curBullet)) {
      showInfoMsgBox(loc("msg/bulletForCompare/alreadyAddedForComparison"))
      return
    }

    let maxCount = graphColorList.len()
    if (this.compareBulletsList.len() >= maxCount) {
      showInfoMsgBox(loc("msg/bulletForCompare/maximumBulletsCountReached", { maxCount }))
      return
    }

    if (!(this.canBeComparedBulletsByUnitType?(this.curBullet, this.compareBulletsList) ?? true)) {
      showInfoMsgBox(loc("msg/bulletForCompare/bulletsCannotBeComparedByUnitTypes"))
      return
    }

    this.compareBulletsList.append(this.curBullet)
    this.updateBulletsList()
  }

  function updateBulletsList() {
    setGraphCompareBulletsField("bullets", this.compareBulletsList.map(@(b, idx) {
      name = b.locName
      color = graphColorList[idx].int
      iconLayers = b.iconLayers
      tooltipId = b.tooltipId
    }))
    this.updateBulletsGraphData()
    this.updateButtons()
  }

  function removeCachesForBullet(bullet) {
    let cacheId = getBulletCacheSaveId(bullet)
    foreach (cacheList in this.cacheForPages)
      if (cacheId in cacheList)
        cacheList.$rawdelete(cacheId)
  }

  function onDeleteBullet(idx) {
    if (idx not in this.compareBulletsList)
      return

    this.removeCachesForBullet(this.compareBulletsList.remove(idx))
    this.updateBulletsList()
  }

  getShotSettingById = @(id) this.shotSettings?.findvalue(@(v) v?.id == id)

  function onChangeShotSetting(id, value) {
    let option = this.getShotSettingById(id)
    if (option == null)
      return

    let isMode = "values" in option
    let newValue = isMode ? option.values?[value] : clamp(value, option.minValue, option.maxValue)
    if (newValue == null || option.value == newValue)
      return

    option.value = newValue
    this.updateShotSettings()
    if (isMode)
      this.updateBulletsGraphData()
    else
      this.updateBulletsGraphDataDelayed()
  }

  function onChangeSubPage(idx) {
    if (idx == this.curSubPageIdx || (this.curPage?.subPages?[idx] == null))
      return

    this.curSubPageIdx = idx
    setGraphCompareBulletsField("subPageIdx", idx)
    this.updateBulletsGraphData()
  }

  function onPlayerUpdate() {
    this.updatePlayerPanel()
    this.updateGraphPlayerData()
  }

  function onBtnBackward() {
    this.curPlayValue = 0
    if (this.startPlayingTimeMs != 0)
      this.startPlayingTimeMs = get_time_msec()
    this.onPlayerUpdate()
  }

  function onBtnForward() {
    this.curPlayValue = MAX_PLAY_VALUE
    this.onPlayerUpdate()
  }

  function onBtnPlayToggle() {
    this.startPlayingTimeMs = this.startPlayingTimeMs > 0 ? 0
      : getStartPlayingTime(this.curPlayValue, this.maxPlayTimeMs)
    this.onPlayerUpdate()
  }

  function onChangeTimelineValue(value) {
    if (value == this.curPlayValue)
      return
    this.curPlayValue = value
    if (this.startPlayingTimeMs != 0)
      this.startPlayingTimeMs = getStartPlayingTime(this.curPlayValue, this.maxPlayTimeMs)
    this.onPlayerUpdate()
  }

  function onUpdatePlayerPanelByTimer(_obj, _dt) {
    if (this.startPlayingTimeMs == 0)
      return

    let curPlayTime = get_time_msec() - this.startPlayingTimeMs
    this.curPlayValue = this.maxPlayTimeMs == 0 ? 0
      : min(curPlayTime * MAX_PLAY_VALUE / this.maxPlayTimeMs, MAX_PLAY_VALUE)
    this.updatePlayerPanel()
  }
}

register_gui_handler("GraphCompareBulletsWnd", GraphCompareBulletsWnd)

subscribeScreenActions("graphCompareBullets.action", GraphCompareBulletsWnd, {
  page = @(h, p) h.onChangePage(p.idx)
  subPage = @(h, p) h.onChangeSubPage(p.idx)
  option = @(h, p) h.selectOption(p.id, p.idx)
  filter = @(h, p) h.applyNameFilter(p.text)
  add = @(h, _) h.onAddBulletForCompare()
  remove = @(h, p) h.onDeleteBullet(p.idx)
  shot = @(h, p) h.onChangeShotSetting(p.id, p.value)
  playBack = @(h, _) h.onBtnBackward()
  playToggle = @(h, _) h.onBtnPlayToggle()
  playForward = @(h, _) h.onBtnForward()
  timeline = @(h, p) h.onChangeTimelineValue(p.value)
  back = @(h, _) h.goBack()
}.map(whenNoModals).__update({
  tooltip = @(h, p) p?.tooltipId == null ? hideDargTooltip(h) : showDargTooltip(h, p.tooltipId, p?.rect)
}))

return freeze({
  GraphCompareBulletsWnd
})
