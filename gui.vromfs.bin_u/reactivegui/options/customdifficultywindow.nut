

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText
from "%rGui/components/actionsList.nut" import mkActionsList
from "%rGui/components/optionRows.nut" import mkRowsList
from "%rGui/components/battleButtonView.nut" import battleButtonBg, mkBattleButtonText
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/options/customDifficultyState.nut" import customDifficultyScreen, customDifficultyItems,
  customDifficultyItemW
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/control/gui_buttons.nut" as JB
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom

let soundWt = require_optional("sound_wt")

let fontNormal = fontsState.get("normal")
let fontBattle = fontsState.get("normalBold")
let framePadding = cssConst("framePadding")
let frameW = px("@srw")
let frameH = px("@maxWindowHeight")
let contentW = frameW - 2 * framePadding
let navBarH = cssConst("frameFooterHeightLarge")
let contentH = frameH - cssConst("frameTopPadding") - navBarH

let framePos = [(sw(100) - frameW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = frameH })]
let rightCellMaxW = cssConst("optContainerRightCellWidth")

let rowH = cssConst("optContainerCompactHeight")
let rowPitch = rowH + cssConst("blockInterval")
let battleBtnH = cssConst("navBarBattleButtonHeight")
let battleBtnMinW = cssConst("navBarBattleButtonMinWidth")
let btnTextPad = cssConst("buttonTextPadding")
let btnImgMargin = cssConst("buttonImgMargin")

const APPLY_KEY = "btn_apply"
const RESET_KEY = "btn_reset"
const APPLY_HOTKEYS = [["^J:X | Enter"]]

let sendAction = @(action, params = {}) eventbus_send("customDifficulty.action", params.__merge({ action }))
let sendButton = @(id) sendAction("button", { id })
let closePresets = @() sendAction("closePresets")
let presetMenuHotkeys = freeze([["^J:Y", closePresets]])

let rowsW = Computed(@() customDifficultyScreen.get().rows)
let shownRowsW = Computed(@() rowsW.get().filter(@(row) customDifficultyItems.get()?[row.itemId]?.shown ?? true))
let contentHeightW = Computed(@() shownRowsW.get().len() * rowPitch)
let infoTextW = Computed(@() customDifficultyScreen.get().infoText)
let presetsW = Computed(@() customDifficultyScreen.get().presets)
let activeRowIdW = Watched(null)
rowsW.subscribe(@(_) activeRowIdW.set(null))

let rowCtx = {
  itemW = customDifficultyItemW
  activeRowIdW
  leftW = @(w) w / 2
  isLabelLeft = false
  rightMaxW = rightCellMaxW
  rowH
  onChange = @(id, value) sendAction("changeValue", { id, value })
  onHover = @(row) activeRowIdW.set(row.id)
}


let infoTextMargin = [0, framePadding - cssConst("frameHeaderPad"), 0, 0]
let infoText = @() { watch = infoTextW, margin = infoTextMargin,
  children = mkText(infoTextW.get(), fontNormal, cssColors.commonTextColor) }


function mkApplyButton() {
  let text = loc("mainmenu/btnApply")
  let size = [max(battleBtnMinW, calc_str_box(text, { font = fontBattle })[0] + 2 * btnTextPad), battleBtnH]
  let hint = mkImageCompByDargKey("J:X", null, { height = battleBtnH, pos = [btnImgMargin, 0], hplace = ALIGN_LEFT })
  
  let textAfterHint = freeze({ hplace = ALIGN_LEFT, pos = [battleBtnH, 0] })
  function onClick() {
    soundWt?.playSound("click")
    sendButton(APPLY_KEY)
  }
  return watchElemState(function(sf) {
    let label = mkBattleButtonText(text, true, sf)
    return {
      watch = showConsoleButtons
      key = APPLY_KEY
      size
      halign = ALIGN_CENTER
      behavior = Behaviors.Button
      hotkeys = APPLY_HOTKEYS
      onClick
      children = showConsoleButtons.get()
        ? battleButtonBg(true, sf, size).append(hint, label.__update(textAfterHint))
        : battleButtonBg(true, sf, size).append(label)
    }
  })
}

function mkPresetItem(preset, idx) {
  let { value } = preset
  function onClick() {
    soundWt?.playSound("choose")
    sendAction("preset", { value })
  }
  return { ...preset, key = $"cdPreset{idx}", onClick }
}


function presetMenu() {
  let presets = presetsW.get()
  let anchor = presets == null ? null : gui_scene.getCompAABBbyKey(RESET_KEY) 
  if (presets == null || anchor == null)
    return { watch = presetsW }
  let selectedIdx = presets.findindex(@(p) p.isSelected) ?? 0
  return {
    watch = presetsW
    size = FLEX
    
    children = mkActionsList({
      key = "cdPresetMenu"
      anchor
      items = presets.map(mkPresetItem)
      onClose = closePresets
      hotkeys = presetMenuHotkeys
      getCursorKey = @() customDifficultyScreen.get().needPadCursor ? $"cdPreset{selectedIdx}" : null
    })
  }
}

function mkCustomDifficultyWindow() {
  return {
    size = FLEX
    
    onAttach = @() customDifficultyScreen.get().needPadCursor ? moveCursorToKey(APPLY_KEY) : null
    children = [
      wndNavFrame({
        title = loc("profile/difficulty")
        width = frameW
        pos = framePos
        navBarH
        headerRight = infoText
        onClose = @() sendButton("btn_back")
        content = scrollBox({ size = [contentW, contentH], contentHeight = contentHeightW },
          mkRowsList(shownRowsW, rowCtx))
        navLeft = [
          
          button({ id = "btn_back", margin = 0, text = loc("mainmenu/btnBack"), hintKey = JB.B }, @() sendButton("btn_back"))
          button({ id = RESET_KEY, margin = 0, text = loc("mainmenu/btnReset"), hotkey = "J:Y" }, @() sendButton(RESET_KEY))
        ]
        navRight = [mkApplyButton()]
      })
      @() mkGamercardTop({ onBack = @() sendButton("btn_back") })
      @() mkGamercardBottom()
      presetMenu
    ]
  }
}

return mkCustomDifficultyWindow
