from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%appGlobals/options/hdrSettingsState.nut" import setHdrSettingsField, setHdrSettingsItem, resetHdrSettingsScreen
from "chard" import save_profile
from "gameplayBinding" import isInFlight
import "%scripts/options/battleGraphicsEditor.nut" as openBattleGraphicsEditor
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "graphicsOptions" import getPaperWhiteNits, setPaperWhiteNits, getDefaultPaperWhiteNits, getHdrBrightness, setHdrBrightness, getDefaultHdrBrightness, getHdrShadows
  , setHdrShadows, getDefaultHdrShadows, isHdrEnabled
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


const LOCAL_PATH_SHOWED_HDR_ON_START = "isShowedHdrSettingsOnStart"

let hdrSettingsConfig = [
  { id = "paper_white_nits", minVal = 1, maxVal = 10 step = 5, scale = 50,
    getter = getPaperWhiteNits, setter = setPaperWhiteNits, defgetter = getDefaultPaperWhiteNits }, 

  { id = "hdr_brightness", minVal = 0.5, maxVal = 2, step = 1, scale = 10, recScale = true,
    getter = getHdrBrightness, setter = setHdrBrightness, defgetter = getDefaultHdrBrightness }, 

  { id = "hdr_shadows", minVal = 0, maxVal = 2, step = 1, scale = 10, recScale = true,
    getter = getHdrShadows, setter = setHdrShadows, defgetter = getDefaultHdrShadows }
]

let toSliderValue = @(s, raw) (raw * (s?.recScale ? s.scale : 1)).tointeger()

function onSettingChanged(id, sliderValue) {
  let setting = hdrSettingsConfig.findvalue(@(s) s.id == id)
  if (setting == null)
    return

  setHdrSettingsItem(id, "value", sliderValue)
  let value = sliderValue.tofloat() / (setting?.recScale ? setting.scale : 1)
  setHdrSettingsItem(id, "valueText", value.tostring())
  setting.setter(value, true)
}

function initScreen() {
  resetHdrSettingsScreen()
  setHdrSettingsField("title", loc("mainmenu/btnHdrSettings"))
  let rows = hdrSettingsConfig.map(@(s) {
    id = s.id, label = loc($"options/{s.id}"), min = s.minVal * s.scale, max = s.maxVal * s.scale, step = s.step })
  setHdrSettingsField("rows", rows)
  foreach (idx, s in hdrSettingsConfig)
    onSettingChanged(s.id, clamp(toSliderValue(s, s.getter()), rows[idx].min.tointeger(), rows[idx].max.tointeger()))
}

function onResetToDefaults() {
  foreach (s in hdrSettingsConfig)
    onSettingChanged(s.id, toSliderValue(s, s.defgetter()))
}

function saveSettings() {
  save_profile(false)
  saveLocalByAccount(LOCAL_PATH_SHOWED_HDR_ON_START, true)
}

let fxOptions = class (BaseGuiHandler) {
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "hdrSettings" }]
  initScreen = @() initScreen()

  function goBack() {
    saveSettings()
    BaseGuiHandler.goBack.call(this)
  }
}
register_gui_handler("fxOptions", fxOptions)

subscribeScreenActions("hdrSettings.action", fxOptions, {
  value = @(_, p) onSettingChanged(p.id, p.value)
  goBack = @(h, _) h.goBack()
  onResetToDefaults = @(_, __) onResetToDefaults()
}.map(whenNoModals))

let battleActions = freeze({
  value = @(p) onSettingChanged(p.id, p.value)
  onResetToDefaults = @(_) onResetToDefaults()
  save = saveSettings
})

function openHdrSettings(owner = null) {
  if (isInFlight() && owner != null)
    return openBattleGraphicsEditor("hdr", owner, function() {
      initScreen()
      return battleActions
    })

  if (handlersManager.findHandlerClassInScene(fxOptions) == null)
    handlersManager.loadHandler(fxOptions)
}

return freeze({
  openHdrSettings
  needShowHdrSettingsOnStart = @() isHdrEnabled() && !loadLocalByAccount(LOCAL_PATH_SHOWED_HDR_ON_START, false)
})
