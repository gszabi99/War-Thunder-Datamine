from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/options/dargOptionsModal.nut" import DargOptionsModal
from "%scripts/matchingRooms/matchingGameModesUtils.nut" import getCustomDifficultyOptions
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/options/optionsExt.nut" import set_option, get_option
from "guiOptions" import get_cd_preset, set_cd_preset, getCdOption, getCdBaseDifficulty
from "guiMission" import reload_cd
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%appGlobals/options/customDifficultyState.nut" import customDifficultyScreenModel, setCustomDifficultyField,
  resetCustomDifficultyScreen
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, locText, whenNoModals
from "%scripts/dagui_library.nut" import *
from "%globalScripts/difficultyConsts.nut" import *
from "%scripts/options/optionsExtNames.nut" import *
from "%scripts/controls/controlsConsts.nut" import optionControlType

let { g_difficulty } = require("%scripts/difficulty.nut")

let buttonCalls = freeze({
  btn_back = @(h) h.goBack()
  btn_reset = @(h) h.openPresets()
  btn_apply = @(h) h.onApply(null)
})


let OptionsCustomDifficultyModal = class (DargOptionsModal) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/options/dargOptionsModal.blk"
  sceneNavBlkName = null
  screenModel = customDifficultyScreenModel
  
  needVoiceChat = false

  afterApplyFunc = null
  applyAtClose = false

  curBaseDifficulty = DIFFICULTY_ARCADE

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "customDifficulty" }]

  function initScreen() {
    resetCustomDifficultyScreen()
    setCustomDifficultyField("needPadCursor", !is_mouse_last_time_used())
    this.publishOptions(getCustomDifficultyOptions())
    this.updateCurBaseDifficulty()
  }

  function reinitScreen() {
    foreach (o in getCustomDifficultyOptions()) {
      let option = get_option(o[0])
      if (option.controlType == optionControlType.LIST && option.values[option.value] != getCdOption(option.type))
        assert(false, "".concat("[ERROR] Custom difficulty param ", option.type, " (", option.id, ") value '", getCdOption(option.type), "' is out of range."))
      this.setSceneItemValue(option.id, option.value)
    }
    this.updateCurBaseDifficulty()
  }

  function updateCurBaseDifficulty() {
    this.curBaseDifficulty = getCdBaseDifficulty()
    setCustomDifficultyField("infoText", "".concat(loc("customdiff/value"), loc($"difficulty{this.curBaseDifficulty}")))
  }

  function applyFunc(_) {
    reload_cd()
    if (this.afterApplyFunc)
      this.afterApplyFunc()
  }

  function onApply(obj) {
    
    set_cd_preset(get_cd_preset(this.curBaseDifficulty))
    DargOptionsModal.onApply.call(this, obj)
  }

  function onCDChange(obj) {
    let option = this.get_option_by_id(obj.id)
    if (!option)
      return
    set_option(option.type, obj.getValue(), option)
    this.updateCurBaseDifficulty()
  }

  function openPresets() {
    let option = get_option(USEROPT_DIFFICULTY)
    let presets = []
    foreach (i, diffCode in option.diffCode) {
      if (diffCode == DIFFICULTY_CUSTOM)
        continue
      let difficulty = g_difficulty.getDifficultyByDiffCode(diffCode)
      presets.append({ text = locText(option.items[i]), icon = difficulty.icon, isSelected = i == this.curBaseDifficulty,
        value = difficulty.cdPresetValue })
    }
    setCustomDifficultyField("presets", presets)
  }

  closePresets = @() setCustomDifficultyField("presets", null)

  function applyCdPreset(cdValue) {
    this.closePresets()
    set_cd_preset(cdValue)
    this.reinitScreen()
  }
}
register_gui_handler("OptionsCustomDifficultyModal", OptionsCustomDifficultyModal)

subscribeScreenActions("customDifficulty.action", OptionsCustomDifficultyModal, {
  changeValue = @(h, p) h.setControlValue(p.id, p.value)
  button = @(h, p) buttonCalls?[p.id](h)
  preset = @(h, p) h.applyCdPreset(p.value)
  closePresets = @(h, _) h.closePresets()
}.map(whenNoModals))

return freeze({ OptionsCustomDifficultyModal })
