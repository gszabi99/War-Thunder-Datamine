import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "chard" import save_profile
from "eventbus" import eventbus_subscribe
from "gameplayBinding" import isInFlight
import "%scripts/options/battleGraphicsEditor.nut" as openBattleGraphicsEditor
from "math" import round
from "postFxSettings" import setPostFxVignetteMultiplier, getPostFxVignetteMultiplier, getDefaultPostFxVignetteMultiplier, setSharpenTps, getSharpenTps, getDefaultSharpenTps, setSharpenGunner
  , getSharpenGunner, getDefaultSharpenGunner, setSharpenBomber, getSharpenBomber, getDefaultSharpenBomber, setSharpenCockpit, getSharpenCockpit
  , getDefaultSharpenCockpit, setLutTexture, getLutTexture, setUA, getUA, getDefaultUA, setUB
  , getUB, getDefaultUB, setUC, getUC, getDefaultUC, setUD, getUD
  , getDefaultUD, setUE, getUE, getDefaultUE, setUF, getUF, getDefaultUF
  , setLInvWhite, getLInvWhite, getDefaultLInvWhite, setUWhite, getUWhite, getDefaultUWhite, setTonemappingMode
  , getTonemappingMode, getDefaultTonemappingMode, useLenseFlares, setLenseFlareHaloPower, getLenseFlareHaloPower, getDefaultLenseFlareHaloPower, setLenseFlareGhostsPower
  , getLenseFlareGhostsPower, getDefaultLenseFlareGhostsPower, setLenseFlareMode, getLenseFlareMode, getDefaultLenseFlareMode, setIsUsingDynamicLut, getIsUsingDynamicLut
  , setEnableFilmGrain, getEnableFilmGrain
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%scripts/dagui_library.nut" import *
from "%appGlobals/options/postFxState.nut" import setPostFxField, setPostFxItem, resetPostFxScreen
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, locText, whenNoModals

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


const tonemappingMode_list = ["#options/hudDefault", "#options/reinard", "#options/polynom", "#options/logarithm"]
const lenseFlareMode_list = ["#options/disabled", "#options/enabled_in_replays", "#options/enabled_in_tps", "#options/enabled_everywhere"]

let lut_list = persist("lut_list", @() ["#options/hudDefault"])
let lut_textures = persist("lut_textures", @() [""])

const scale = 1000
const recScale = 0.001
const maxSliderSteps = 50

function getLutIndexByTexture(texture) {
  foreach (index, listName in lut_textures) {
    if (listName == texture)
      return index;
  }
  return 0;
}

let getDefaultLutTexture = @() lut_textures?[0] ?? ""

function check_cur_lut_texture() {
  if (!isInArray(getLutTexture(), lut_textures))
    setLutTexture(getDefaultLutTexture())
}

let isCustomLut = @() !getIsUsingDynamicLut()
let mkTonemappingCheck = @(mode) @() isCustomLut() && getTonemappingMode() == mode

function setDynamicLut(isOn) {
  setIsUsingDynamicLut(isOn) 
  setTonemappingMode(getTonemappingMode())
}

let curveSlider = @(id, get, set, def, maxValue = 5) { id, kind = "slider", min = 0.01, max = maxValue,
  hasValueText = true, get, set = @(v) set(v, true), def, isShown = mkTonemappingCheck(2) }


let postFxSettings = [
  { id = "isDynamicLut", kind = "switchbox", get = getIsUsingDynamicLut, set = setDynamicLut, def = @() true }
  { id = "vignette", kind = "slider", min = 0.01, max = 1, get = @() 1 - getPostFxVignetteMultiplier(),
    set = @(v) setPostFxVignetteMultiplier(1 - v), def = @() 1 - getDefaultPostFxVignetteMultiplier() }
  { id = "sharpenTPS", kind = "slider", min = 0, max = 0.4, get = getSharpenTps, set = setSharpenTps,
    def = getDefaultSharpenTps }
  { id = "sharpenGunner", kind = "slider", min = 0, max = 0.7, get = getSharpenGunner, set = setSharpenGunner,
    def = getDefaultSharpenGunner }
  { id = "sharpenBomber", kind = "slider", min = 0, max = 0.7, get = getSharpenBomber, set = setSharpenBomber,
    def = getDefaultSharpenBomber }
  { id = "sharpenCockpit", kind = "slider", min = 0, max = 0.7, get = getSharpenCockpit, set = setSharpenCockpit,
    def = getDefaultSharpenCockpit }
  { id = "lutTexture", kind = "combobox", items = @() lut_list, get = @() getLutIndexByTexture(getLutTexture()),
    set = @(idx) setLutTexture(lut_textures[idx]), def = @() getLutIndexByTexture(getDefaultLutTexture()),
    isShown = isCustomLut }
  { id = "lenseFlareMode", kind = "combobox", items = @() lenseFlareMode_list, get = getLenseFlareMode,
    set = setLenseFlareMode, def = getDefaultLenseFlareMode, isAvailable = useLenseFlares }
  { id = "lenseFlareHaloPower", kind = "slider", min = 0, max = 1, hasValueText = true, get = getLenseFlareHaloPower,
    set = setLenseFlareHaloPower, def = getDefaultLenseFlareHaloPower, isAvailable = useLenseFlares,
    isShown = @() getLenseFlareMode() > 0 }
  { id = "lenseFlareGhostsPower", kind = "slider", min = 0, max = 1, hasValueText = true,
    get = getLenseFlareGhostsPower, set = setLenseFlareGhostsPower, def = getDefaultLenseFlareGhostsPower,
    isAvailable = useLenseFlares, isShown = @() getLenseFlareMode() > 0 }
  { id = "tonemappingMode", kind = "combobox", items = @() tonemappingMode_list, get = getTonemappingMode,
    set = setTonemappingMode, def = getDefaultTonemappingMode, isShown = isCustomLut }
  { id = "L_inv_white", kind = "slider", min = 0, max = 1, hasValueText = true, get = getLInvWhite,
    set = setLInvWhite, def = getDefaultLInvWhite, isShown = mkTonemappingCheck(1) }
  curveSlider("U_A", getUA, setUA, getDefaultUA)
  curveSlider("U_B", getUB, setUB, getDefaultUB)
  curveSlider("U_C", getUC, setUC, getDefaultUC)
  curveSlider("U_D", getUD, setUD, getDefaultUD)
  curveSlider("U_E", getUE, setUE, getDefaultUE)
  curveSlider("U_F", getUF, setUF, getDefaultUF)
  curveSlider("UWhite", getUWhite, setUWhite, getDefaultUWhite, 4)
  { id = "enableFilmGrain", kind = "switchbox", get = getEnableFilmGrain, set = setEnableFilmGrain, def = @() false }
]

let toControlValue = @(s, v) s.kind == "slider" ? round(v * scale).tointeger() : v

function mkRowView(s) {
  let { id, kind } = s
  let row = { id, kind, label = loc($"options/{id}") }
  if (kind == "switchbox")
    return row.__update({ textChecked = "On", textUnchecked = "Off" })
  if (kind == "combobox")
    return row.__update({ items = s.items().map(locText) })
  let lo = toControlValue(s, s.min)
  let hi = toControlValue(s, s.max)
  return row.__update({ min = lo, max = hi, step = max(1, round((hi - lo).tofloat() / maxSliderSteps).tointeger()),
    hasValueText = s?.hasValueText ?? false })
}

let PostFxModel = class {
  settings = null

  function open() {
    
    setTonemappingMode(getTonemappingMode())
    if (useLenseFlares())
      setLenseFlareMode(getLenseFlareMode())

    this.settings = postFxSettings.filter(@(s) s?.isAvailable?() ?? true)
    resetPostFxScreen()
    setPostFxField("title", loc("mainmenu/btnPostFxSettings"))
    setPostFxField("rows", this.settings.map(mkRowView))
    setPostFxField("needPadCursor", !is_mouse_last_time_used())
    foreach (s in this.settings)
      this.showValue(s, toControlValue(s, s.get()))
    this.updateVisibility()
  }

  function showValue(s, value) {
    setPostFxItem(s.id, "value", value)
    if (s?.hasValueText)
      setPostFxItem(s.id, "valueText", (value * recScale).tostring())
  }

  function updateVisibility() {
    foreach (s in this.settings)
      setPostFxItem(s.id, "isShown", s?.isShown?() ?? true)
  }

  function applyValue(s, value) {
    this.showValue(s, value)
    s.set(s.kind == "slider" ? value * recScale : value)
  }

  function onValue(id, value) {
    let s = this.settings.findvalue(@(s) s.id == id)
    if (s == null)
      return
    this.applyValue(s, value)
    this.updateVisibility()
  }

  function onResetToDefaults() {
    foreach (s in this.settings)
      this.applyValue(s, toControlValue(s, s.def()))
    this.updateVisibility()
  }
}

let PostFxSettings = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"
  model = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "postFx" }]

  function initScreen() {
    this.model = PostFxModel()
    this.model.open()
  }

  function goBack() {
    save_profile(false);
    BaseGuiHandlerWT.goBack.call(this);
  }
}
register_gui_handler("PostFxSettings", PostFxSettings)

let actions = {
  value = @(model, p) model.onValue(p.id, p.value)
  onResetToDefaults = @(model, _) model.onResetToDefaults()
}

subscribeScreenActions("postFx.action", PostFxSettings, {
  value = @(h, p) actions.value(h.model, p)
  goBack = @(h, _) h.goBack()
  onResetToDefaults = @(h, p) actions.onResetToDefaults(h.model, p)
}.map(whenNoModals))

function guiStartPostfxSettings(owner) {
  if (!isInFlight())
    return handlersManager.loadHandler(PostFxSettings)
  return openBattleGraphicsEditor("postFx", owner, function() {
    let model = PostFxModel()
    model.open()
    return {
      value = @(p) actions.value(model, p)
      onResetToDefaults = @(p) actions.onResetToDefaults(model, p)
      save = @() save_profile(false)
    }
  })
}

function init_postfx() {
  let blk = DataBlock()
  blk.load("config/postFxOptions.blk")
  if (blk?.lut_list) {
    lut_list.clear()
    lut_textures.clear()
    foreach (lut in blk.lut_list.getAllByName("lut")) {
      lut_list.append("".concat("#options/", lut.getStr("id", "")))
      lut_textures.append(lut.getStr("texture", ""))
    }
    check_cur_lut_texture()
  }
}

eventbus_subscribe("on_renderer_init_environment", @(_) setTonemappingMode(getTonemappingMode()))

return freeze({
  init_postfx
  guiStartPostfxSettings
})
