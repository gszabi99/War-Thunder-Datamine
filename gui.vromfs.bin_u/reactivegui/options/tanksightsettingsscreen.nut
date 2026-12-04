


from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/tooltipCard.nut" import showUnitPickerCard, hideTooltipCard, leaveTooltipCard
from "%appGlobals/options/tankSightSettingsState.nut" import tankSightSettingsScreen, tankSightSettingsItemW,
  setTankSightSettingsField
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/comboBox.nut" as comboBox
from "%rGui/components/modalWindowsMngr.nut" import hasModalWindows
import "%rGui/components/editBox.nut" as editBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const PRESET_NAME_ID = "tank_sight_preset_name"
const PRESET_NAME_MAX_LEN = 50
const PRESET_NAME_MASK = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890_"
let fontMedium = fontsState.get("medium")
let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let frameTopPadding = cssConst("frameTopPadding")
let footerH = cssConst("frameFooterHeight")
let headerH = cssConst("frameHeaderHeight")
let headerTextPad = cssConst("frameHeaderPadding")
let comboH = cssConst("baseTrHeight") - 4 * dpPx
let btnH = cssConst("buttonHeight")
let iconSize = cssConst("cIco")
let paneTop = px("40@sf/@pf")
let bodyPad = [blockInterval, px("12@sf/@pf")]
let arrowSize = px("20@sf/@pf")
let arrowPad = px("8@sf/@pf")
let unitPaneSize = [px("380@sf/@pf"), px("350@sf/@pf")]
let settingsPaneW = px("400@sf/@pf")
let unitInnerW = unitPaneSize[0] - 2 * framePadding - 2 * bodyPad[1]
let settingsInnerW = settingsPaneW - 2 * framePadding - 2 * bodyPad[1]
let bottomPad = px("1@bh")

let sendAction = @(action, params = {}) eventbus_send("tankSightSettings.action", { ...params, action })
let sendButton = @(id) sendAction("button", { id })
let sendListOpen = @(isOpen) sendAction("listOpen", { isOpen })

let isPreviewModeW = Computed(@() tankSightSettingsScreen.get().isPreviewMode)
let expandedSectionW = Computed(@() tankSightSettingsScreen.get().expandedSection)
let canDeletePresetW = Computed(@() tankSightSettingsScreen.get().canDeletePreset)
let toggleTextsW = Computed(@() tankSightSettingsScreen.get().toggleTexts)
let presetNameW = Computed(@() tankSightSettingsScreen.get().presetName)

let isPresetNameTakenW = Computed(@() presetNameW.get() != ""
  && tankSightSettingsScreen.get().presetNames.contains(presetNameW.get()))
let canSavePresetW = Computed(@() presetNameW.get() != "" && !isPresetNameTakenW.get())


let mkTextArea = @(text, color) { padding = const [1, 0], children = mkText(text, fontNormal, color) }

let separator = @(margin){ size = [FLEX, dpPx], margin, rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }

function mkItemCombo(id, onChange, margin, width) {
  let item = tankSightSettingsItemW(id)
  let itemsW = Computed(@() item.get()?.items ?? [])
  let valueW = Computed(@() item.get()?.value ?? 0)
  let widthW = type(width) == "integer" || type(width) == "float" ? null : width
  let cardKey = $"tankSight_{id}"
  let onClose = @() hideTooltipCard(cardKey)
  function onHover(idx, rect) {
    let tooltipId = itemsW.get()?[idx].tooltipId
    if (tooltipId != null)
      showUnitPickerCard(cardKey, tooltipId, rect)
    else
      onClose()
  }
  return @() {
    watch = [itemsW, widthW]
    margin
    children = comboBox({ id, options = itemsW.get(), onHover, onClose, onUnhover = @() leaveTooltipCard(cardKey) },
      valueW, onChange, [widthW?.get() ?? width, comboH])
  }
}

let paneButton = @(id, text, hotkey, marginTop, width)
  button({ id, text = loc(text), hotkey, size = [width, btnH], margin = [marginTop, 0, 0, 0] },
    @() sendButton(id))


function mkPane(title, size, pos, children) {
  let [w, h] = size
  return {
    size
    pos
    padding = [frameTopPadding, framePadding, footerH, framePadding]
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkTransparentBgColor
    children = [
      {
        size = [w, headerH]
        pos = [-framePadding, -frameTopPadding]
        rendObj = ROBJ_SOLID
        color = cssColors.frameHeaderBackgroundColor
        valign = ALIGN_CENTER
        children = mkText(loc(title), fontMedium, cssColors.activeTextColor, { margin = [0, 0, 0, headerTextPad] })
      }
      { size = [FLEX, h == SIZE_TO_CONTENT ? SIZE_TO_CONTENT : FLEX], padding = bodyPad, flow = FLOW_VERTICAL, children }
    ]
  }
}

function mkUnitPane() {
  let { unitPickers } = tankSightSettingsScreen.get()
  return mkPane("tankSight/changeSpectator", unitPaneSize, [0, paneTop],
    
    unitPickers.map(@(id, idx) mkItemCombo(id, @(_, value) sendAction("unitOption", { id, idx = value }),
        [(idx == 0 ? 3 : 2) * blockInterval, 0, 0, 0], unitInnerW))
      .append(
        separator([4 * blockInterval, 0, 0, 0])
        paneButton("btn_save", "save/btnSave", "J:X", 4 * blockInterval, unitInnerW)
        paneButton("btn_reset", "mainmenu/btnReset", "J:Y", 2 * blockInterval, unitInnerW)))
}

function mkSection(section) {
  let { id, title, options } = section
  let sf = Watched(0)
  let combos = options.map(@(optId) mkItemCombo(optId, @(_, idx) sendAction("sightOption", { id = optId, idx }),
    [blockInterval, 0, 0, 0], settingsInnerW))
  let arrowPic = Picture($"ui/gameuiskin#drop_menu_icon.svg:{arrowSize}:{arrowSize}:K")
  return function() {
    let isExpanded = expandedSectionW.get() == id
    let color = isExpanded || (sf.get() & S_HOVER) != 0 ? cssColors.activeTextColor : cssColors.gray60
    return {
      watch = [expandedSectionW, sf]
      key = $"tso_options_{id}"
      size = FLEX_H
      flow = FLOW_VERTICAL
      children = [
        {
          size = FLEX_H
          margin = [blockInterval, 0, 0, 0]
          behavior = Behaviors.Button
          onElemState = @(s) sf.set(s)
          onClick = @() sendAction("section", { id })
          valign = ALIGN_CENTER
          children = [
            mkTextArea(title, color)
            {
              size = arrowSize
              hplace = ALIGN_RIGHT
              margin = [0, arrowPad, 0, 0]
              rendObj = ROBJ_IMAGE
              image = arrowPic
              color
              transform = { rotate = isExpanded ? 180 : 0 }
            }
          ]
        }
      ].extend(isExpanded ? combos : [])
    }
  }
}

function mkSettingsPane() {
  let { sections } = tankSightSettingsScreen.get()
  let trashPic = Picture($"ui/gameuiskin#icon_trash_bin.svg:{iconSize}:{iconSize}:K")
  let deleteButton = button({ id = "delete_user_preset_btn", size = [btnH, btnH], minWidth = btnH, margin = 0,
      tooltip = @() loc("tankSight/deletePresetTooltip"),
      content = @(_sf, _isEnabled, textColor) { size = iconSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
        image = trashPic, color = textColor } },
    @() sendButton("btn_delete_preset"))
  return mkPane("tankSight/presetSettings", [settingsPaneW, SIZE_TO_CONTENT], [sw(100) - settingsPaneW, paneTop], [
    mkTextArea(loc("tankSight/choosePreset"), cssColors.activeTextColor)
    {
      size = FLEX_H
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        mkItemCombo("select_preset_combobox", @(_, idx) sendAction("preset", { idx }), 0,
          Computed(@() settingsInnerW - (canDeletePresetW.get() ? btnH : 0)))
        @() { watch = canDeletePresetW, children = canDeletePresetW.get() ? deleteButton : null }
      ]
    }
    paneButton("btn_save_preset", "tankSight/savePreset", "J:RS", 2 * blockInterval, settingsInnerW)
    separator([4 * blockInterval, 0, 2 * blockInterval, 0])
    { size = FLEX_H, flow = FLOW_VERTICAL, children = sections.map(mkSection) }
  ])
}

function mkBottomButtons() {
  let toggleText = @(id) Computed(@() toggleTextsW.get()?[id] ?? "")
  return {
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    margin = [0, 0, bottomPad, 0]
    flow = FLOW_HORIZONTAL
    children = [
      button({ id = "btn_toggle_preview", hotkey = "J:LS",
          text = Computed(@() loc(isPreviewModeW.get() ? "tankSight/showSettings" : "mainmenu/btnPreview")) },
        @() sendButton("btn_toggle_preview"))
      button({ id = "btn_toggle_lighting", hotkey = "J:LB", text = toggleText("btn_toggle_lighting") },
        @() sendButton("btn_toggle_lighting"))
      button({ id = "btn_toggle_nv", hotkey = "J:LT", text = toggleText("btn_toggle_nv") },
        @() sendButton("btn_toggle_nv"))
      button({ id = "btn_toggle_thermal", hotkey = "J:RB", text = toggleText("btn_toggle_thermal") },
        @() sendButton("btn_toggle_thermal"))
      
      button({ id = "btn_back", hintKey = JB.B, text = loc("mainmenu/btnBack") }, @() sendButton("btn_back"))
    ]
  }
}


function mkTankSightPresetNameWnd() {
  let sendNameAction = @(action, params = {}) eventbus_send("tankSightPresetName.action", { ...params, action })
  let save = @() canSavePresetW.get() ? sendNameAction("save", { name = presetNameW.get() }) : null
  let nameBox = editBox({ id = PRESET_NAME_ID, maxLen = PRESET_NAME_MAX_LEN, charMask = PRESET_NAME_MASK,
      warning = isPresetNameTakenW, tooltip = @() isPresetNameTakenW.get() ? loc("tankSight/presetAlreadyExists") : null,
      onReturn = @(_) save(), onCancel = @(_) sendNameAction("close") },
    presetNameW, @(_, value) setTankSightSettingsField("presetName", value))
  return wndNavFrame({
    title = loc("tankSight/savePreset")
    width = px("0.5@sf")
    onClose = @() sendNameAction("close")
    content = {
      size = FLEX_H
      flow = FLOW_VERTICAL
      gap = blockInterval
      onAttach = @() gui_scene.resetTimeout(0.01, @() set_kb_focus(PRESET_NAME_ID))
      children = [
        { size = FLEX_H, rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, font = fontNormal,
          color = cssColors.commonTextColor, text = loc("tankSight/enterPresetName") }
        nameBox
      ]
    }
    navRight = [button({ id = "tankSightPresetOk", text = loc("mainmenu/btnOk"), hotkey = JB.A, margin = 0,
      isEnabled = canSavePresetW }, save)]
  })
}

function mkTankSightSettingsScreen() {
  let unitPane = mkUnitPane()
  let settingsPane = mkSettingsPane()
  let bottomButtons = mkBottomButtons()
  return {
    size = FLEX
    
    onAttach = @() hasModalWindows.subscribe(sendListOpen)
    onDetach = @() hasModalWindows.unsubscribe(sendListOpen)
    children = @() {
      watch = isPreviewModeW
      size = FLEX
      children = isPreviewModeW.get() ? bottomButtons : [unitPane, settingsPane, bottomButtons]
    }
  }
}

return freeze({ mkTankSightSettingsScreen, mkTankSightPresetNameWnd })
