from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture, textArea, fitTextArea
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/help/helpScreen.nut" import frameSize, mkHelpPreview
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/controls/controlsWizardState.nut" import controlsWizard, wizardAxisValue, wizardInputText,
  wizardAxisName, wizardDaguiModal
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/filterTabs.nut" as filterTabs
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/navBar.nut" as navBar
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/controls/controlsInputCapture.nut" as mkControlsInputCapture
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "controlsWizard"
let headerH = cssConst("frameHeaderHeight")
let framePad = cssConst("framePadding")
let frameTopPad = cssConst("frameTopPadding")
let headerPad = cssConst("frameHeaderPadding")
let gap = cssConst("blockInterval")
let trackH = px("0.03@scrn_tgt")
let trackW = px("0.25@scrn_tgt")
let verticalTrackH = px("0.2@scrn_tgt")
let trackBorder = cssConst("dp")
let medium = fontsState.get("medium")
let normal = fontsState.get("normal")
let small = fontsState.get("small")
let preview = mkHelpPreview()
let imageSize = const [160, 95]
let inputMargin = [px("0.02@scrn_tgt"), 0, 0, 0]
let navHeight = cssConst("frameFooterHeight")
let choiceHeight = px("0.5@sf")
let optionSize = [px("0.29@scrn_tgt"), px("0.07@scrn_tgt")]
let presetSize = [px("0.6@scrn_tgt"), px("@baseTrHeight-4@dp")]
let btnRowH = cssConst("buttonHeight") + 2 * cssConst("buttonMargin")

let choiceButtonsY = (0.4 * (0.57 * frameSize[1] - btnRowH)).tointeger()
let notConsole = Computed(@() !showConsoleButtons.get())

let centerText = @(text, font = medium, color = cssColors.activeTextColor)
  mkText(text, font, color, const { hplace = ALIGN_CENTER })
let centerArea = @(text, font = medium, color = cssColors.commonTextColor)
  textArea(text, font, color, const { halign = ALIGN_CENTER })

function axisTrack(vertical, picture, ends = null) {
  let size = vertical ? [trackH, verticalTrackH] : [trackW, trackH]
  let travel = (vertical ? size[1] : size[0]) - trackH
  let point = @(p) {
    size = trackH
    rendObj = ROBJ_IMAGE
    image = picture
    color = ends == null ? 0xFFFF0000 : 0xFFFFFF00
    hplace = vertical ? ALIGN_CENTER : null
    vplace = vertical ? null : ALIGN_CENTER
    pos = vertical ? [0, trackBorder + p * travel] : [trackBorder + p * travel, 0]
  }
  
  return {
    key = "wizardAxisTrack"
    size = size.map(@(v) v + 2 * trackBorder)
    margin = [px("0.01@scrn_tgt") - trackBorder, 0, 0, 0]
    rendObj = ROBJ_BOX
    fillColor = cssColors.frameBackgroundColor
    borderColor = cssColors.frameBorderColor
    borderWidth = trackBorder
    children = ends?.map(point) ?? @() { watch = wizardAxisValue, children = point(wizardAxisValue.get()) }
  }
}

function mkBinding(view, parts) {
  let prompt = view.prompt
  return {
    key = $"wizardBinding_{view.itemId}"
    size = FLEX_H
    minHeight = px("0.3@scrn_tgt")
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    children = [
      centerArea(view.itemText, medium, cssColors.activeTextColor)
      centerArea(view.currentAssign, normal)
      parts.promptImage
      !view.isListenButton ? null : parts.inputText
      !(view.isListenButton || view.isListenAxis) ? null
        : centerText(prompt.text, normal).__update({ margin = [px("0.01@scrn_tgt"), 0, 0, 0] })
      !view.isListenAxis ? null : parts.axisName
      !view.isListenAxis ? null : axisTrack(view.axisVertical, parts.axisPoint)
    ]
  }
}

function mkQuestion(view, send, selectedIdx) {
  let { text, items, selected } = view.question
  if (view.page == "choice")
    return {
      key = $"wizardChoice_{view.itemId}"
      size = FLEX_H
      children = [
        centerArea(text)
        {
          size = [FLEX, 0]
          pos = [0, ph(80)]
          children = {
            hplace = ALIGN_CENTER
            pos = [0, choiceButtonsY]
            flow = FLOW_HORIZONTAL
            onAttach = @() showConsoleButtons.get() ? moveCursorToKey($"wizardChoice_{selected}") : null
            children = items.map(@(item, idx) button({ id = $"wizardChoice_{idx}", text = item.text },
              @() send("answer", { idx })))
          }
        }
      ]
    }

  let confirm = @() send("answer", { idx = selectedIdx.get() })
  let step = @(dir) selectedIdx.set(clamp(selectedIdx.get() + dir, 0, items.len() - 1))
  return {
    key = $"wizardOptions_{view.itemId}"
    size = [FLEX, choiceHeight]
    hotkeys = [["Left | J:D.Left", @() step(-1)], ["Right | J:D.Right", @() step(1)]]
    children = [
      {
        size = FLEX_H
        flow = FLOW_VERTICAL
        halign = ALIGN_CENTER
        children = [
          centerArea(text)
          {
            margin = [px("0.1@scrn_tgt"), 0, 0, 0]
            onAttach = @() showConsoleButtons.get() ? moveCursorToKey($"wizardOption_{selected}") : null
            children = filterTabs({ items = items.map(@(item, idx) { id = $"wizardOption_{idx}", text = item.text }),
                itemSize = optionSize, optionList = true, onActivate = @(idx) send("answer", { idx }) },
              selectedIdx, @(idx) selectedIdx.set(idx))
          }
          {
            margin = [px("0.05@scrn_tgt") - framePad, 0, 0, 0]
            children = button({ id = "wizardSelectOption", text = loc("mainmenu/btnSelect"), hotkey = JB.A }, confirm)
          }
        ]
      }
      @() {
        watch = selectedIdx
        size = FLEX_H
        vplace = ALIGN_BOTTOM
        children = centerArea(items?[selectedIdx.get()]?.hint ?? "", normal)
      }
    ]
  }
}

function mkWizard(sessionId) {
  let send = @(action, args = {}) eventbus_send("controlsWizard.action", { ...args, action, sessionId })
  let cancel = @() send("cancel")
  let keep = @() send("keep")
  let promptImage = Computed(@() controlsWizard.get()?.prompt?.image ?? "")
  let fixedAxis = Computed(@() controlsWizard.get()?.fixedAxis ?? false)
  let parts = {
    axisPoint = Picture("ui/gameuiskin#axis_point1")
    promptImage = @() promptImage.get() == "" ? { watch = promptImage } : {
      watch = promptImage
      size = imageSize
      margin = inputMargin
      rendObj = ROBJ_IMAGE
      image = mkIconPicture(promptImage.get(), imageSize[0], imageSize[1])
    }
    inputText = @() centerText(wizardInputText.get(), medium)
      .__update({ watch = wizardInputText, margin = inputMargin })
    axisName = @() centerText(wizardAxisName.get(), medium,
        fixedAxis.get() ? cssColors.fixedAxisColor : cssColors.activeTextColor)
      .__update({ watch = [wizardAxisName, fixedAxis], margin = [px("0.005@scrn_tgt"), 0, 0, 0] })
  }
  let closeButtonView = closeButton(cancel, "")
  let close = @() closeButtonView().__merge(const { key = "wizardClose" })
  let dropFocus = @() set_kb_focus(null)
  let capture = mkControlsInputCapture(@(device, btn, isDown) send("input", { device, btn, isDown }))
  let captureInput = capture.__merge({
    size = FLEX
    onAttach = dropFocus
    onPointerPress = @(evt) (evt.accumRes & R_PROCESSED) != 0 ? 0 : capture.onPointerPress(evt)
    onPointerRelease = @(evt) (evt.accumRes & R_PROCESSED) != 0 ? 0 : capture.onPointerRelease(evt)
  })
  let question = Computed(@() controlsWizard.get()?.question)
  let selectedOption = Watched(0)
  let selectDefault = @(value) selectedOption.set(value?.selected ?? 0)
  function onAttach() {
    dropFocus()
    selectDefault(question.get())
    question.subscribe(selectDefault)
  }

  function onDetach() {
    question.unsubscribe(selectDefault)
    if (controlsWizard.get()?.sessionId == sessionId)
      send("detach")
  }
  let presetItems = Computed(@() controlsWizard.get()?.presets)
  let presetIdx = Computed(@() controlsWizard.get()?.presetIdx ?? 0)
  let presetSelect = @() {
    watch = presetItems
    onAttach = @() showConsoleButtons.get() ? moveCursorToKey("wizardPreset") : null
    children = comboBox({
      id = "wizardPreset"
      options = (presetItems.get() ?? []).map(@(item) item.__merge({ font = small }))
      hotkey = "J:Y"
    }, presetIdx, @(_id, idx) send("preset", { idx }), presetSize)
  }
  let manual = button({ id = "wizardManual", text = loc("mainmenu/btnControlsWizard"), hotkey = "J:X", font = small },
    @() send("manual"))
  let applyPreset = button({ id = "wizardApplyPreset", text = loc("controls/presetSelect"), hotkey = "J:X",
    font = small }, @() send("applyPreset"))
  
  let mkFooterButton = @(p, action) [button(p, action),
    button(p.__merge({ hotkey = null, isEnabled = notConsole, canClickDisabled = true }), action)]
  let [previous, previousListening] = mkFooterButton({ id = "wizardPrevious", text = loc("mainmenu/btnPrev"),
    hotkey = "J:LB" }, @() send("previous"))
  let [keepCurrent, keepListening] = mkFooterButton({ id = "wizardKeep",
    text = loc("hotkeys/tip/KeepCurrentAssign"), hotkey = "J:X" }, keep)
  let resetAxis = button({ id = "wizardResetAxis", text = loc("mainmenu/btnReset"), hotkey = "J:Start" },
    @() send("resetAxis"))
  let mkToggleInput = @(isOn, keyParams) button(keyParams.__merge({
    id = "wizardToggleInput"
    content = @(_sf, _isEnabled, textColor) fitTextArea("{0} (<color=@{1}>{2}</color>)".subst(loc("mainmenu/shortcuts"),
        isOn ? "goodTextColor" : "warningTextColor", loc(isOn ? "options/enabled" : "options/disabled")),
      normal, textColor).__update(const { vplace = ALIGN_CENTER })
  }), @() send("switch"))
  let toggleButtons = mkToggleInput(true, { hintKey = "J:Start" })
  let toggleAxis = mkToggleInput(true, { hotkey = "J:Start" })
  let toggleOff = mkToggleInput(false, { hotkey = "J:Start" })

  function header() {
    let view = controlsWizard.get()
    return {
      watch = controlsWizard
      size = [FLEX, headerH]
      padding = [0, 0, 0, headerPad]
      rendObj = ROBJ_SOLID
      color = cssColors.frameHeaderBackgroundColor
      valign = ALIGN_CENTER
      children = view == null ? null : [
        {
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          gap = gap
          children = [
            mkText(view.title, small, cssColors.activeTextColor)
            view.page == "presets" ? presetSelect : null
            view.page != "presets" ? null : view.usePreset ? applyPreset : manual
          ]
        }
        view.canClose ? close : null
      ]
    }
  }

  function page() {
    let view = controlsWizard.get()
    if (view == null || view.page == "presets")
      return { watch = controlsWizard, size = FLEX, padding = [frameTopPad, framePad, framePad, framePad],
        children = view == null ? null : preview }
    let isBinding = view.page == "binding"
    let panel = isBinding ? mkBinding(view, parts)
      : view.page == "status" ? { key = "wizardStatus", size = FLEX_H, flow = FLOW_VERTICAL, halign = ALIGN_CENTER,
          children = [centerArea(view.statusText),
            view.statusEnds == null ? null : axisTrack(view.axisVertical, parts.axisPoint, view.statusEnds)] }
      : mkQuestion(view, send, selectedOption)
    let share = isBinding ? 0.3 : 0.4
    return {
      watch = controlsWizard
      size = FLEX
      children = [
        view.isListenButton ? captureInput : null
        {
          size = FLEX
          padding = [0, framePad]
          flow = FLOW_VERTICAL
          children = [
            { size = flex(share) }
            panel
            { size = flex(1.0 - share) }
          ]
        }
      ]
    }
  }

  function footer() {
    let view = controlsWizard.get()
    if (view == null || view.page == "presets")
      return { watch = controlsWizard }
    let isListening = view.isListenButton || view.isListenAxis
    let toggleInput = view.isListenButton ? toggleButtons : view.isListenAxis ? toggleAxis : toggleOff
    return {
      watch = controlsWizard
      size = [FLEX, navHeight]
      vplace = ALIGN_BOTTOM
      children = navBar({
        navLeft = [!view.canGoBack ? null : isListening ? previousListening : previous,
          view.canSwitch ? toggleInput : null, view.canResetAxis ? resetAxis : null]
        navRight = [view.page != "binding" ? null : isListening ? keepListening : keepCurrent]
        height = navHeight
        hasSeparator = true
      })
    }
  }

  let frameChildren = [page, header, footer]
  let frameKeys = Computed(function() {
    let v = controlsWizard.get()
    return v == null || v.isListenButton ? null
      : { escKeeps = v.page == "binding" || v.page == "status", canClose = v.canClose }
  })
  function frame() {
    let keys = frameKeys.get()
    let onEsc = keys?.escKeeps ? keep : cancel
    return {
      watch = frameKeys
      size = frameSize
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      rendObj = ROBJ_SOLID
      color = cssColors.frameDarkTransparentBgColor
      hotkeys = keys == null ? null
        : keys.canClose ? [["^Esc", onEsc], [$"^{JB.B}", cancel]]
        : [["^Esc", onEsc]]
      children = frameChildren
    }
  }
  
  let daguiModalBlock = @() { watch = wizardDaguiModal, size = FLEX, stopHotkeys = wizardDaguiModal.get() }

  return {
    key = WND_KEY
    blockControls = true
    hotkeys = null
    onClick = @() null
    onAttach
    onDetach
    children = [wndBlurPanel, frame, daguiModalBlock]
  }
}

local openSessionId = null
function updateWindow(view) {
  let sessionId = view?.sessionId
  if (openSessionId == sessionId)
    return
  openSessionId = sessionId
  if (sessionId == null)
    removeModalWindow(WND_KEY)
  else
    addModalWindow(mkWizard(sessionId))
}

controlsWizard.subscribe(updateWindow)
updateWindow(controlsWizard.get())
