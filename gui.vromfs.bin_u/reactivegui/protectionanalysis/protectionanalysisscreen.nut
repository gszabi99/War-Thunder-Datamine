from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send, eventbus_subscribe, eventbus_unsubscribe
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/shellTooltipCard.nut" import hoverShellCard, hideShellCard, shellGraphHover
from "%rGui/weapons/shellSelectOptions.nut" import shellSelectOptions, mkSliderRowCache
from "%appGlobals/protectionAnalysis/protectionAnalysisState.nut" import protectionAnalysisScreen, protectionAnalysisUiBoxes
from "%sqstd/underscore.nut" import isEqual
import "%rGui/components/button.nut" as button
import "%rGui/components/switchBox.nut" as switchBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
from "%rGui/screenHelpOverlay/screenHelpOverlayState.nut" import openScreenHelp, closeScreenHelp, screenHelpItems
from "%rGui/components/modalWindowsMngr.nut" import hasModalWindows
from "%rGui/screenHelpOverlay/screenHelpOverlay.nut" import screenHelpOverlay, daguiHelpStyle
from "%rGui/style/screenState.nut" import safeAreaSizeMenu
from "%rGui/hud/hitCamera/hitCamera.nut" import mkHitCamera
from "%rGui/hud/hitCamera/hitCameraState.nut" import hitCameraVisibility
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let [fontNormal, fontMedium] = ["normal", "medium"].map(@(f) fontsState.get(f))
let [dpPx, bw, blockInterval, tablePad, framePad, headerH, cIco, btnH, btnMargin] = ["dp", "bw",
  "blockInterval", "tablePad", "framePadding", "frameHeaderHeight", "cIco", "buttonHeight", "buttonMargin"].map(cssConst)
let [frameTopPad, toggleSize, titleX, panelW, panelY, scrollMaxH, hitCameraY] = ["1@frameTopPadding",
  "1@arrowButtonHeight", "1@baseToggleButtonWidth + 1@frameHeaderPadding",
  "1@sliderWidth + 1@blockInterval + 1@dmInfoTextWidth + 2@tablePad + 2@framePadding", "150@sf/@pf",
  "@rh - @gamercardHeight - 250@sf/@pf", "1@topBarHeight + 2@blockInterval"].map(px)
let [helpInterval, filterHintW, mapHintShiftX] = ["1@helpInterval",
  "1@sliderWidth + 1@blockInterval + 1@dmInfoTextWidth + 2@framePadding", "2@helpInterval + 1.5@shopWidthMax"].map(px)
let bottomRowY = sh(100) - cssConst("bottomBarHeight") - blockInterval
let listBottomMargin = cssConst("bottomMenuPanelHeight")
let halfUp = @(space, size) roundPx((space - size) / 2.0)
let soundWt = require_optional("sound_wt")
const toggleKey = "protection_analysis_toggle"
const shellCardKey = "protection_analysis_shell_card"


let sendAction = @(action, params = {}) screenHelpItems.get() != null ? null
  : eventbus_send("protectionAnalysis.action", { ...params, action })
let goBack = @() sendAction("back")
let onEsc = @() screenHelpItems.get() != null ? closeScreenHelp() : goBack()
let hideShell = @() hideShellCard(shellCardKey)
let onTooltip = @(tooltipId, rect) hoverShellCard(shellCardKey, tooltipId, rect)

function setUiBox(id, box) {
  if (!isEqual(protectionAnalysisUiBoxes.get()?[id], box))
    protectionAnalysisUiBoxes.mutate(@(v) box == null ? v.$rawdelete(id) : v.$rawset(id, box))
}
function boxOf(elem) {
  let [l, t] = [elem.getScreenPosX(), elem.getScreenPosY()]
  return { l, t, r = l + elem.getWidth(), b = t + elem.getHeight() }
}
let reportUiBox = @(id) @(_, elem) setUiBox(id, boxOf(elem))

let markFullScreen = @(id) @(isOn) setUiBox(id, isOn ? { l = 0, t = 0, r = sw(100), b = sh(100) } : null)
let [markHelp, markModal, markShellCard] = [markFullScreen("help"), markFullScreen("modal"), markFullScreen("shellCard")]
let shellCardMark = { size = 0, onAttach = @() markShellCard(true), onDetach = @() markShellCard(false) }
function shellHover() {
  let hover = shellGraphHover()
  return hover.__merge({ children = hover.children == null ? null : [shellCardMark].extend(hover.children) })
}

local hitCameraBox = null
local isHitCameraShown = false
let publishHitCamera = @() setUiBox("hitCamera", isHitCameraShown ? hitCameraBox : null)
function onHitCameraVisibility(v) {
  isHitCameraShown = isHitCameraShown || v.isVisible
  publishHitCamera()
}

let [optionsW, filterResetIdW, saveChoiceW, devChecksW, mapW, verticalAngleW, hitFileW, shotKeysW, damageW] = ["options",
  "filterResetId", "saveChoice", "devChecks", "map", "verticalAngle", "hitFile", "shotKeys", "damage"]
  .map(@(f) Computed(@() protectionAnalysisScreen.get()[f]))
let mainOptionsW = Computed(@() optionsW.get().filter(@(r) !r?.isDev))
let isMapBuildingW = Computed(@() mapW.get()?.progress != null)
let canChangeAngleW = Computed(@() !isMapBuildingW.get())
let hasMapW = Computed(@() mapW.get() != null)

let separator = @(w) { size = [w, dpPx], margin = [blockInterval, 0, 0, 0], rendObj = ROBJ_SOLID,
  color = cssColors.separatorBlockColor }
let rowMargin = [2 * blockInterval, 0, blockInterval, tablePad]
let devAccentColor = cssColors.warningIconColor
let devStripeW = max(1, roundPx(3 * dpPx))
let devPanelBorder = [0, 0, 0, devStripeW]
let devCheckMargin = [blockInterval, 0]

function checkRow(id, text, valueW, action, hotkey = null) {
  let state = Computed(@() valueW.get() ?? false)
  return mkFormCheckbox({ id, text, hotkey, width = SIZE_TO_CONTENT, font = fontNormal }, state,
    @(_, value) sendAction(action, { value }))
}

function devPanel(w) {
  let explosionW = Computed(@() devChecksW.get()?.explosionTest)
  let projectileW = Computed(@() devChecksW.get()?.testProjectileProps)
  let isOffsetShownW = Computed(@() (devChecksW.get()?.explosionTest ?? false)
    && optionsW.get().findindex(@(r) r.id == "OFFSET") != null)
  let turretPoseW = Computed(@() devChecksW.get()?.turretPose)
  let isDepthShownW = Computed(@() optionsW.get().findindex(@(r) r.id == "DEPTH") != null)
  let onSlider = @(id, value) sendAction("slider", { id, value })
  let sliderRowOf = mkSliderRowCache(optionsW, w - 2 * tablePad, onSlider, "pa_")

  let explosion = { margin = devCheckMargin, children = checkRow("checkboxExplosionTest",
    loc("mainmenu/btnExplosionTest"), explosionW, "explosionTest") }
  let explosionBlock = @() { watch = isOffsetShownW, flow = FLOW_VERTICAL, children = [explosion,
    isOffsetShownW.get() ? sliderRowOf("OFFSET") : null] }
  let turretPose = { margin = devCheckMargin, children = checkRow("checkboxTurretPose",
    loc("protectionAnalysis/turretPose"), turretPoseW, "turretPose") }
  let turretPoseBlock = @() { watch = turretPoseW, flow = FLOW_VERTICAL, children = [turretPose,
    turretPoseW.get() ? sliderRowOf("TURRET_YAW") : null, turretPoseW.get() ? sliderRowOf("GUN_PITCH") : null] }
  let projectile = { margin = devCheckMargin, children = checkRow("checkboxTestProjectileProps",
    loc("mainmenu/btnTestProjectileProps"), projectileW, "testProjectile") }
  let detachablePartsW = Computed(@() devChecksW.get()?.detachablePartsRemoved)
  let detachableParts = { margin = devCheckMargin, children = checkRow("checkboxRemoveDetachableParts",
    loc("protectionAnalysis/removeDetachableParts"), detachablePartsW, "removeDetachableParts") }
  let depthBlock = @() { watch = isDepthShownW, children = isDepthShownW.get() ? sliderRowOf("DEPTH") : null }
  
  let panel = {
    size = [w - tablePad, SIZE_TO_CONTENT]
    margin = [2 * blockInterval, 0, blockInterval, 0]
    padding = [blockInterval, 0, blockInterval, tablePad]
    rendObj = ROBJ_FRAME
    borderWidth = devPanelBorder
    color = devAccentColor
    flow = FLOW_VERTICAL
    children = [mkText("DEV", fontNormal, devAccentColor), explosionBlock, turretPoseBlock, projectile, detachableParts,
      depthBlock]
  }
  let line = separator(w)
  let hasDevW = Computed(@() devChecksW.get() != null)
  return @() { watch = hasDevW, flow = FLOW_VERTICAL, children = hasDevW.get() ? [line, panel] : null }
}

function mkMapRow() {
  let progressText = @() { watch = mapW, margin = [0, blockInterval],
    children = mkText($"{mapW.get()?.progress}%", fontNormal, cssColors.commonTextColor) }
  let wait = { size = [SIZE_TO_CONTENT, btnH], flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
    children = [progressText, mkSpinner({ height = btnH })] }
  let mapButtons = {
    protection = button({ id = "btnProtectionMap", text = loc("mainmenu/protectionMap"), hotkey = "J:X", margin = 0 },
      @() sendAction("protectionMap"))
    crew = button({ id = "btnCrewMap", text = loc("mainmenu/crewMap"), hotkey = "J:X", margin = 0 },
      @() sendAction("crewMap"))
  }
  return @() {
    watch = [mapW, isMapBuildingW]
    margin = rowMargin
    flow = FLOW_HORIZONTAL
    children = [mapButtons?[mapW.get()?.kind], isMapBuildingW.get() ? wait : null]
  }
}

function mkHitFileRow() {
  let hitFileBtn = @(id, text, hotkey, action, top) button({ id, text = loc(text), hotkey, margin = [top, 0, 0, 0] },
    @() sendAction(action))
  let buttons = {
    canOpen = hitFileBtn("btnOpenHitFile", "hitsAnalisys/openHitFile", "J:LB", "openHitFile", 0)
    canSave = hitFileBtn("btnSaveHitFile", "hitsAnalisys/saveHitFile", "J:LS", "saveHitFile", blockInterval)
    canReplay = hitFileBtn("btnSimulateHit", "hitsAnalisys/replayShot", "J:RB", "replayHit", blockInterval)
  }
  return @() {
    watch = hitFileW
    margin = [blockInterval, 0, blockInterval, tablePad]
    flow = FLOW_VERTICAL
    children = ["canOpen", "canSave", "canReplay"].map(@(f) hitFileW.get()?[f] ? buttons[f] : null)
  }
}

function verticalAngleRow(w) {
  let check = mkFormCheckbox({ id = "checkboxVerticalAngle", text = loc("mainmenu/considerCameraVerticalAngle"),
    hotkey = "J:RS", isEnabled = canChangeAngleW, width = w - tablePad - framePad, font = fontNormal },
    Computed(@() verticalAngleW.get() ?? false), @(_, value) sendAction("verticalAngle", { value }))
  return @() { watch = verticalAngleW, margin = rowMargin, children = verticalAngleW.get() == null ? null : check }
}

function mkContent(w, filterText) {
  let optionsWidth = w - 2 * tablePad
  let saveChoice = checkRow("checkboxSaveChoice", loc("mainmenu/btnSaveChoice"), saveChoiceW, "saveChoice", "J:Y")
  let compare = { margin = rowMargin, children = button({ id = "btnCompareBullets", text = loc("mainmenu/compareBullets"),
    margin = 0 }, @() sendAction("compare")) }
  let mapLine = { ...separator(w), watch = hasMapW }
  return {
    size = [w, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [
      { padding = [0, tablePad], flow = FLOW_VERTICAL, children = [
        shellSelectOptions({ optionsW = mainOptionsW, width = optionsWidth, filterText, onTooltip, onBack = onEsc, keyPrefix = "pa_",
          onSelect = @(id, idx) sendAction("option", { id, idx }), onSlider = @(id, value) sendAction("slider", { id, value }),
          onFilter = @(text) sendAction("filter", { text }), listBottomMargin, onClose = hideShell })
        @() { watch = saveChoiceW, margin = [2 * blockInterval, 0, blockInterval, 0],
          children = saveChoiceW.get() == null ? null : saveChoice }
      ] }
      devPanel(w)
      separator(w)
      compare
      
      @() hasMapW.get() ? mapLine : { watch = hasMapW }
      mkMapRow()
      mkHitFileRow()
      verticalAngleRow(w)
    ]
  }
}

function mkLeftPanel() {
  let isCollapsed = Watched(false)
  let filterText = Watched("")
  let clearFilter = @(_) filterText.set("")
  let contentH = Watched(0)
  
  let scroll = scrollBox({ size = [panelW - 2 * framePad, scrollMaxH], contentHeight = contentH },
    @(w, _, __) { behavior = Behaviors.RecalcHandler, onRecalcLayout = @(_, elem) contentH.set(elem.getHeight()),
      children = mkContent(w, filterText) })
  let header = { size = [panelW, headerH], rendObj = ROBJ_SOLID, color = cssColors.frameHeaderBackgroundColor,
    children = mkText(loc("mainmenu/btnProtectionAnalysis"), fontMedium, cssColors.activeTextColor,
      { key = "wnd_title", pos = [titleX, halfUp(headerH, calc_str_box("A", { font = fontMedium })[1])] }) }
  let frameChildren = freeze([header, { pos = [framePad, frameTopPad], children = scroll }])
  let frame = @() {
    watch = contentH
    key = "wnd_frame"
    size = [panelW, frameTopPad + min(contentH.get(), scrollMaxH) + framePad]
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkTransparentBgColor
    clipChildren = true
    children = frameChildren
  }
  let toggleSf = Watched(0)
  let hideHint = tooltipDetach(toggleSf, toggleKey)
  let onToggleState = withHint(toggleSf, toggleKey, @() loc(isCollapsed.get() ? "mainmenu/btnExpand" : "mainmenu/btnCollapse"))
  let arrow = Picture($"ui/gameuiskin#spinnerListBox_arrow_up.svg:{cIco}:{cIco}:P")
  let toggle = @() {
    watch = [isCollapsed, toggleSf]
    key = toggleKey
    size = toggleSize
    rendObj = ROBJ_SOLID
    color = toggleSf.get() & S_ACTIVE ? cssColors.menuButtonColorPushed
      : toggleSf.get() & S_HOVER ? cssColors.menuButtonColorHover
      : cssColors.frameHeaderBackgroundColor
    behavior = Behaviors.Button
    onElemState = onToggleState
    function onDetach() {
      hideHint()
      toggleSf.set(0)
    }
    function onClick() {
      soundWt?.playSound("click")
      isCollapsed.set(!isCollapsed.get())
    }
    children = {
      size = cIco
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      rendObj = ROBJ_IMAGE
      image = arrow
      color = toggleSf.get() & S_HOVER ? 0xFFFFFFFF : cssColors.commonTextColor
      transform = { rotate = isCollapsed.get() ? 90 : 270 }
    }
  }
  let onPanelLayout = reportUiBox("panel")
  return @() {
    watch = isCollapsed
    key = "protection_analysis_left_panel"
    pos = [bw, panelY]
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = onPanelLayout
    function onAttach() {
      filterResetIdW.subscribe(clearFilter)
      if (showConsoleButtons.get())
        moveCursorToKey(toggleKey)
    }
    onDetach = @() filterResetIdW.unsubscribe(clearFilter)
    children = [isCollapsed.get() ? null : frame, toggle]
  }
}

let hintPos = [-btnMargin, 0]
let onHintLayout = reportUiBox("hint")
let dropHintBox = @() setUiBox("hint", null)
let analysisHint = @() {
  watch = shotKeysW
  size = const [FLEX, 0]
  children = shotKeysW.get() == null ? null : {
    key = "analysis_hint_shot"
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = onHintLayout
    onDetach = dropHintBox
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    pos = hintPos
    padding = framePad
    rendObj = ROBJ_BOX
    fillColor = cssColors.frameBackgroundColor
    borderColor = cssColors.frameBorderColor
    borderWidth = dpPx
    flow = FLOW_HORIZONTAL
    gap = blockInterval
    children = [shotKeysW.get(), loc("ui/mdash"), loc("protectionAnalysis/hint/shot")]
      .map(@(text) mkText(text, fontNormal, cssColors.activeTextColor))
  }
}

function mkDamageSwitches() {
  let isOnW = Computed(@() damageW.get()?.isOn ?? false)
  let isCutOnW = Computed(@() damageW.get()?.isCutOn ?? false)
  let mkSwitch = @(id, text, state, action) { margin = btnMargin, vplace = ALIGN_CENTER, children = switchBox({ id,
    textChecked = text, textUnchecked = text }, state, @(_, value) sendAction(action, { value })) }
  let cut = mkSwitch("switch_cut", loc("protection_analysis/btn_allow_cutting"), isCutOnW, "cut")
  let damage = mkSwitch("switch_damage", loc("protection_analysis/btn_allow_damage"), isOnW, "damage")
  return @() { watch = [damageW, isOnW], flow = FLOW_HORIZONTAL,
    children = damageW.get() == null ? null : [isOnW.get() ? cut : null, damage] }
}

function mkRepairButton() {
  let repair = button({ id = "btn_repair", text = loc("protection_analysis/btn_repair") },
    @() sendAction("repair"))
  return @() { watch = damageW, children = (damageW.get()?.isOn ?? false) ? repair : null }
}

let mkBottomRow = @() {
  size = [sw(100) - bw, bottomRowY]
  children = {
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    flow = FLOW_VERTICAL
    children = [
      analysisHint
      {
        flow = FLOW_HORIZONTAL
        behavior = Behaviors.RecalcHandler
        onRecalcLayout = reportUiBox("buttons")
        children = [mkDamageSwitches(), button({ id = "btn_weapons", text = loc("mainmenu/btnWeapons"),
            image = "#ui/gameuiskin#btn_weapons.svg", hotkey = "J:LT" }, @() sendAction("weapons")), mkRepairButton(),
          button({ id = "btn_back", text = loc("mainmenu/btnBack"), hintKey = JB.B }, goBack)]
      }
    ]
  }
}

let hitCameraPlace = { size = [sw(100) - bw, SIZE_TO_CONTENT], pos = [0, hitCameraY],
  children = { ...mkHitCamera({ hasStatusPanel = false }), behavior = Behaviors.RecalcHandler,
    function onRecalcLayout(_, elem) {
      hitCameraBox = boxOf(elem)
      publishHitCamera()
    } } }


function openHelp() {
  let rightOf = function(key, shiftX = 0, isCentered = false) {
    let box = gui_scene.getCompAABBbyKey(key)
    return box == null ? {} : { hintPos = [box.l + panelW + shiftX, isCentered ? (box.t + box.b) / 2 : box.t],
      valign = isCentered ? ALIGN_CENTER : ALIGN_TOP }
  }
  let filterBox = gui_scene.getCompAABBbyKey("pa_filter_edit_box")
  openScreenHelp([
    { targetKey = "analysis_hint_shot", text = loc("help/protectionAnalysisHintShot"),
      hintPos = [sw(100) - bw, cssConst("bh") + sh(50)], halign = ALIGN_RIGHT }
    { targetKey = ["pa_UNITTYPE", "pa_COUNTRY", "pa_RANK", "pa_UNIT", "pa_tr_BULLET"],
      text = loc("help/protectionAnalysisSelectUnit") }.__update(rightOf("pa_UNITTYPE"))
    { targetKey = "pa_filter_edit_box", text = loc("help/protectionAnalysisSearch"), textMaxWidth = filterHintW,
      hintPos = filterBox == null ? null : [filterBox.l, filterBox.t - roundPx(1.5 * helpInterval)], valign = ALIGN_BOTTOM }
    { targetKey = "pa_tr_DISTANCE", text = loc("help/protectionAnalysisDistance") }
      .__update(rightOf("pa_tr_DISTANCE", 0, true))
    { targetKey = "checkboxSaveChoice", text = loc("help/protectionAnalysisSaveBullet") }
      .__update(rightOf("checkboxSaveChoice", 0, true))
    { targetKey = "btnProtectionMap", text = loc("help/protectionAnalysisMap") }
      .__update(rightOf("btnProtectionMap", mapHintShiftX, true))
    { targetKey = "checkboxVerticalAngle", text = loc("help/protectionAnalysisVerticalAngle") }
      .__update(rightOf("checkboxVerticalAngle"))
  ], safeAreaSizeMenu.get(), daguiHelpStyle)
}
let onHelpEvent = @(_) openHelp()
let uiBoxWatches = [[screenHelpItems, markHelp], [hasModalWindows, markModal], [hitCameraVisibility, onHitCameraVisibility]]

return @() {
  size = [sw(100), sh(100)]
  hotkeys = [[$"^Esc | {JB.B}", { action = onEsc, description = loc("mainmenu/btnBack") }]]
  function onAttach() {
    eventbus_subscribe("protectionAnalysis.help", onHelpEvent)
    isHitCameraShown = false
    foreach (p in uiBoxWatches) {
      p[0].subscribe(p[1])
      p[1](p[0].get())
    }
  }
  function onDetach() {
    eventbus_unsubscribe("protectionAnalysis.help", onHelpEvent)
    foreach (p in uiBoxWatches)
      p[0].unsubscribe(p[1])
    protectionAnalysisUiBoxes.set({})
    hideShell()
  }
  children = [hitCameraPlace, mkLeftPanel(), mkBottomRow(), shellHover, screenHelpOverlay]
}
