





from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "%globalScripts/guiGeom/guiBox.nut" import GuiBox, cutBoxesAroundTargets
from "%globalScripts/guiGeom/linesGenerator.nut" import findGoodPosForBox
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/text.nut" import fitTextArea, mkText
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "tutorWnd"
const STEP_TIMEOUT_SEC = 30
const ARROW_COLOR = 0xFF417927
const FRAME_COLOR = 0x70707070

const TARGET_SIZE_ADD = -2

let fontMedium = fontsState.get("medium")
let arrowW = px("1@tutorArrowSize")
let arrowH = 3 * arrowW
let msgMaxW = px("70%sw")
let hintGap = px("0.05@scrn_tgt")
let hintTextGap = cssConst("framePadding")
let bh = px("1@bh")
let closePos = freeze([0, px("1@topGamercardButtonsPos")])

let closePlaceW = px("@rw + @bw") + cssConst("frameHeaderPad")
let arrowAnim = freeze([{ prop = AnimProp.translate, from = [0, 0], to = [0, arrowH - arrowW], duration = 1,
  play = true, loop = true, easing = CosineFull }])

function unionBox(targets) {
  local res = null
  foreach (target in targets)
    foreach (r in type(target) == "array" ? target : [target])
      if (r == null)
        continue
      else if (res == null)
        res = GuiBox(r.l, r.t, r.r, r.b)
      else
        res.addBox(GuiBox(r.l, r.t, r.r, r.b))
  return res
}

let mkHint = @() {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    showConsoleButtons.get() ? mkImageCompByDargKey(JB.A) : null
    
    mkText(loc(showConsoleButtons.get() ? "PRESS_TO_CONTINUE" : "help/NEXT_ACTION"), fontMedium,
      cssColors.activeTextColor, { margin = [0, 0, 0, hintTextGap], padding = [1, 0, 1, 1] })
  ]
}


let centerIn = @(outer, inner) ((outer - inner) / 2.0 + 0.5).tointeger()

function mkMessage(text) {
  let textComp = fitTextArea(text, fontMedium, cssColors.commonTextColor, { halign = ALIGN_CENTER, maxWidth = msgMaxW })
  let hint = mkHint()
  let [textW, textH] = calc_comp_size(textComp)
  let [hintW, hintH] = calc_comp_size(hint)
  let w = max(textW, hintW)
  return {
    key = "tutorMessage"
    size = [w, textH + hintGap + hintH]
    children = [textComp.__update({ pos = [centerIn(w, textW), 0] }),
      hint.__update({ pos = [centerIn(w, hintW), textH + hintGap] })]
  }
}

function mkArrow(box, isTop) {
  let image = { size = arrowW, rendObj = ROBJ_IMAGE, color = ARROW_COLOR,
    image = Picture($"ui/gameuiskin#arrow_tutor.svg:{arrowW}:{arrowW}:K"), animations = arrowAnim,
    transform = { rotate = isTop ? 0 : 180 } }
  return { pos = [(box.c1[0] + box.c2[0] - arrowW) / 2, isTop ? box.c1[1] - arrowH : box.c2[1]],
    size = [arrowW, arrowH], children = image }
}

let mkSolid = @(box, color) { pos = [box.c1[0], box.c1[1]], size = [box.c2[0] - box.c1[0], box.c2[1] - box.c1[1]],
  rendObj = ROBJ_SOLID, color }

function mkStep(step) {
  let box = unionBox(step.boxes)
  let message = mkMessage(step.text)
  let [msgW, msgH] = message.size
  let msgX = centerIn(sw(100), msgW)
  let msgY = centerIn(sh(100), msgH)
  let msgBox = GuiBox(msgX, msgY, msgX + msgW, msgY + msgH)
  let obstacles = box == null ? [] : [box.cloneBox(arrowH)]
  let msgTop = findGoodPosForBox(msgBox, 1, obstacles, bh, sh(100) - bh) ?? msgBox.c1[1]
  
  let frame = box?.cloneBox(TARGET_SIZE_ADD + 1)
  let dark = cutBoxesAroundTargets(GuiBox(0, 0, sw(100), sh(100)), box == null ? [] : [box.cloneBox(0)], TARGET_SIZE_ADD)
  return dark.map(@(b) mkSolid(b, cssColors.modalShadeColor))
    .append(frame == null ? null : mkSolid(frame, 0).__update({ rendObj = ROBJ_BOX, borderWidth = 1,
        borderColor = FRAME_COLOR, fillColor = 0 }),
      box == null ? null : mkArrow(box, msgTop < box.c1[1]),
      message.__update({ pos = [msgBox.c1[0], msgTop] }))
}

let closeTutorWnd = @() removeModalWindow(WND_KEY)

function openTutorWnd(steps, p = {}) {
  if (steps.len() == 0)
    return
  let { isCancelable = false } = p
  let stepIdx = Watched(0)
  let canClose = Watched(isCancelable)
  let allowClose = @() canClose.set(true)
  
  let armClose = @() gui_scene.resetTimeout(STEP_TIMEOUT_SEC, allowClose, allowClose)
  function next() {
    if (stepIdx.get() >= steps.len() - 1)
      return closeTutorWnd()
    stepIdx.set(stepIdx.get() + 1)
    armClose()
  }
  let closeBtn = closeButton(closeTutorWnd, $"^Esc | {JB.B}")
  addModalWindow({
    key = WND_KEY
    onClick = next
    hotkeys = [[$"^{JB.A}", next]]
    onAttach = function() {
      armClose()
      p?.onAttach()
    }
    onDetach = function() {
      gui_scene.clearTimer(allowClose)
      p?.onDetach()
    }
    children = [
      @() { watch = [stepIdx, showConsoleButtons], size = FLEX, children = mkStep(steps[stepIdx.get()]) }
      @() { watch = canClose, pos = closePos, size = [closePlaceW, SIZE_TO_CONTENT],
        children = canClose.get() ? closeBtn : null }
    ]
  })
}

return freeze({ openTutorWnd, closeTutorWnd })
