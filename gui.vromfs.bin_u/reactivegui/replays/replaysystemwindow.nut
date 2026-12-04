from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%appGlobals/replays/replaySystemState.nut" import replaySystemScreen, replaySystemItemW
import "%rGui/components/button.nut" as button
import "%rGui/components/slider.nut" as slider
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let { ascent, descent } = get_font_metrics(font)

let headerH = (ascent + descent).tointeger() + 2
let gap = cssConst("blockInterval")
let halfGap = px("0.5@blockInterval")
let btnH = cssConst("buttonHeight")
let arrowSize = 2 * gap
let headerPad = px("2.5@blockInterval")
let contentIndent = 6 * gap
let panelW = sw(60)
let panelMaxH = sh(60)
let panelPos = [0, sh(20)]
let pageMinH = sh(40)
let closedH = pageMinH + 2 * gap
let trackTimeW = px("150@sf/@pf")
let keyValueW = px("650@sf/@pf")
const HEADER_COLOR = 0xFF294A7A
const HEADER_HOVER_COLOR = 0xFF387CCC

let openTabs = Watched({})
let scrollOffsY = Watched(0)
let contentH = Watched(closedH)
let viewH = Computed(@() min(contentH.get(), panelMaxH))

let sendAction = @(action, id, value = null) eventbus_send("replaySystemScreen.action", { action, id, value })

let label = @(text) mkText(text, font, cssColors.activeTextColor, { vplace = ALIGN_CENTER })

let row = @(children, padLeft = gap) {
  size = FLEX_H
  padding = [0, 0, 0, padLeft]
  flow = FLOW_HORIZONTAL
  gap
  children
}

let rowButton = @(id, text) button({ id, text, margin = 0 }, @() sendAction("button", id))

function sliderBox(id, w) {
  let item = replaySystemItemW(id)
  let rangeW = Computed(@() [item.get()?.min ?? 0, item.get()?.max ?? 0])
  let valueW = Computed(@() item.get()?.value ?? 0)
  let textW = Computed(@() item.get()?.text ?? "")
  let onChange = @(_, value) sendAction("slider", id, value)
  return @() {
    watch = rangeW
    size = [w, btnH]
    children = [
      slider({ id, minVal = rangeW.get()[0], maxVal = rangeW.get()[1], step = 1 }, valueW, onChange, [w, btnH])
      @() {
        watch = textW
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        rendObj = ROBJ_TEXT
        font
        color = cssColors.activeTextColor
        text = textW.get()
      }
    ]
  }
}

let sliderRow = @(id, text, rowW, lead = null) row([lead, sliderBox(id, (0.66 * rowW + 0.5).tointeger()), label(text)])

function checkboxRow(id, text) {
  let item = replaySystemItemW(id)
  let state = Computed(@() item.get()?.value ?? false)
  let onChange = @(_, value) sendAction("checkbox", id, value)
  return row(mkFormCheckbox({ id, text, font, color = cssColors.activeTextColor }, state, onChange), 0)
}

let textValue = @(field, w) @() {
  watch = replaySystemScreen
  size = [w, btnH]
  rendObj = ROBJ_SOLID
  color = cssColors.sliderBgColor
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = mkText(replaySystemScreen.get()[field], font, cssColors.commonTextColor)
}

let keyIndexText = @() label(replaySystemScreen.get().keyIndex).__update({ watch = replaySystemScreen })

let keyValueRow = @(field, text) row([textValue(field, keyValueW), label(text)])

function tab(title, mkRows, w) {
  let sf = Watched(0)
  let isOpen = Computed(@() openTabs.get()?[title] ?? false)
  let titleText = mkText(title, font, cssColors.activeTextColor, { vplace = ALIGN_CENTER })
  let arrowPic = Picture("!ui/gameuiskin#expand_info")
  let header = @() {
    watch = [sf, isOpen]
    size = [w, headerH]
    rendObj = ROBJ_SOLID
    color = (sf.get() & S_HOVER) != 0 ? HEADER_HOVER_COLOR : HEADER_COLOR
    padding = [0, 0, 0, headerPad]
    flow = FLOW_HORIZONTAL
    gap = headerPad
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    onClick = @() openTabs.mutate(@(v) v[title] <- !isOpen.get())
    children = [
      {
        size = arrowSize
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        image = arrowPic
        transform = { rotate = isOpen.get() ? 0 : 270 }
      }
      titleText
    ]
  }
  let rowsW = w - contentIndent
  let content = {
    size = [rowsW, SIZE_TO_CONTENT]
    margin = [gap, 0, gap, contentIndent]
    padding = [halfGap, 0]
    flow = FLOW_VERTICAL
    gap = halfGap
    children = mkRows(rowsW)
  }
  return @() {
    watch = isOpen
    size = [w, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [header, isOpen.get() ? content : null]
  }
}

let mkPages = @(w) [
  tab("Replay", @(rw) [sliderRow("rewind_slider", "time to rewind", rw, rowButton("rewind_button", "Rewind"))], w)
  tab("Options", @(rw) [
    sliderRow("free_camera_inertia_slider", "Free Camera Inertia", rw)
    sliderRow("camera_max_speed_slider", "Camera Max speed", rw)
    sliderRow("camera_max_orient_speed_slider", "Camera Max Orient speed", rw)
    sliderRow("camera_fov_slider", "Camera Fov", rw)
    sliderRow("free_camera_zoom_speed_slider", "Free Camera Zoom Speed", rw)
    row(rowButton("reset_camera_roll_button", "Reset Camera Roll"))
  ], w)
  tab("Depth of Field (DoF)", @(rw) [
    checkboxRow("enable_dof_checkbox", "Enable Depth of Field")
    tab("Near Dof", @(nw) [
      sliderRow("neardof_distance_slider", "Distance", nw)
      sliderRow("neardof_fade_distance_slider", "Fade Distance", nw)
      sliderRow("neardof_blur_slider", "Blur", nw)
      checkboxRow("soft_render_checkbox", "Soft render")
    ], rw)
    tab("Far Dof", @(fw) [
      sliderRow("fardof_distance_slider", "Distance", fw)
      sliderRow("fardof_fade_distance_slider", "Fade Distance", fw)
      sliderRow("fardof_blur_slider", "Blur", fw)
    ], rw)
    checkboxRow("linear_blend_checkbox", "Linear blend")
  ], w)
  tab("Camera keyframes track editor", @(rw) [
    row([rowButton("add_key_button", "Add key"), rowButton("remove_last_key_button", "Remove last Key"),
      rowButton("clear_all_key_button", "Clear all Keys")])
    row([rowButton("jump_prev_key", "jumpPrevKey"), textValue("trackTime", trackTimeW),
      rowButton("jump_next_key", "jumpNextKey"), label("keyNo:"), keyIndexText])
    keyValueRow("keyTime", "time")
    keyValueRow("keyFov", "fov")
    keyValueRow("keyRoll", "roll")
    tab("Apply keys filter parameters", @(_) [
      checkboxRow("play_keys_position", "Play key`s position")
      checkboxRow("play_keys_rotation", "Play key`s rotation")
      checkboxRow("play_keys_roll", "Play key`s roll")
      checkboxRow("play_keys_fov", "Play key`s fov")
    ], rw)
  ], w)
]


let pagesByW = {}
function pagesBox(innerW, _offset, _viewH) {
  if (innerW not in pagesByW)
    pagesByW[innerW] <- {
      size = [innerW, SIZE_TO_CONTENT]
      padding = gap
      behavior = Behaviors.RecalcHandler
      onRecalcLayout = @(_initial, elem) contentH.set(elem.getHeight())
      children = {
        size = [innerW - 2 * gap, SIZE_TO_CONTENT]
        minHeight = pageMinH
        padding = [halfGap, 0, 0, 0]
        rendObj = ROBJ_SOLID
        color = cssColors.blurBgrColor
        flow = FLOW_VERTICAL
        gap = halfGap
        children = mkPages(innerW - 2 * gap)
      }
    }
  return pagesByW[innerW]
}

function onDetach() {
  pagesByW.clear()
  openTabs.set({})
  scrollOffsY.set(0)
  contentH.set(closedH)
}

let replaySystemWindow = {
  size = FLEX
  children = @() {
    watch = viewH
    key = "replaySystemWindow"
    size = [panelW, viewH.get()]
    pos = panelPos
    hplace = ALIGN_CENTER
    behavior = Behaviors.Button
    skipDirPadNav = true
    stopMouse = true
    stopHover = true
    onDetach
    children = scrollBox({ size = [panelW, viewH.get()], contentHeight = contentH, scrollOffsY }, pagesBox)
  }
}

return replaySystemWindow
