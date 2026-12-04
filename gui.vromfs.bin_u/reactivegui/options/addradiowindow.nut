

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "chat" import is_chat_message_empty
from "%rGui/dagui/units.nut" import px
from "%rGui/components/text.nut" import mkText
from "%appGlobals/options/addRadioState.nut" import addRadioScreen, setAddRadioField
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/control/gui_buttons.nut" as JB

const NAME_ID = "newradio_name"
const URL_ID = "newradio_url"
const NAME_MAX_LEN = 24

let fontNormal = fontsState.get("normal")
let wndW = px("0.4@scrn_tgt")

const labelGap = 7
const boxGap = 5

let boxPadding = freeze([boxGap, 0, px("8@sf/@pf"), 0])

let sendAction = @(action) eventbus_send("addRadio.action", { action })


let getAddRadioBlockReason = @(name, url) is_chat_message_empty(url) ? loc("options/no_url_radio")
  : is_chat_message_empty(name) ? loc("options/no_name_radio")
  : ""

let titleW = Computed(@() addRadioScreen.get().title)
let nameW = Computed(@() addRadioScreen.get().name)
let urlW = Computed(@() addRadioScreen.get().url)
let blockReasonW = Computed(@() getAddRadioBlockReason(nameW.get(), urlW.get()))
let canAddW = Computed(@() blockReasonW.get() == "")

let label = @(locId, top) { padding = [top, 0, 0, 0], children = mkText(loc(locId), fontNormal, cssColors.commonTextColor) }

function mkAddRadioWindow() {
  let nameBox = editBox({ id = NAME_ID, maxLen = NAME_MAX_LEN, tooltip = @() loc("guiHints/internet_radio_name"),
      onReturn = @(_) set_kb_focus(URL_ID), onCancel = @(_) sendAction("goBack") },
    nameW, @(_, value) setAddRadioField("name", value))
  let urlBox = editBox({ id = URL_ID, tooltip = @() loc("guiHints/internet_radio_url"),
      onReturn = @(_) sendAction("onAddRadio"), onCancel = @(_) sendAction("goBack") },
    urlW, @(_, value) setAddRadioField("url", value))
  let addButton = button({ id = "addRadioSubmit", text = titleW, hotkey = JB.A, isEnabled = canAddW,
    tooltip = blockReasonW }, @() sendAction("onAddRadio"))
  return wndNavFrame({
    title = titleW
    width = wndW
    onClose = @() sendAction("goBack")
    content = {
      size = FLEX_H
      flow = FLOW_VERTICAL
      onAttach = @() gui_scene.resetTimeout(0.01, @() set_kb_focus(NAME_ID))
      
      hotkeys = [["Tab", @() set_kb_focus(URL_ID)]]
      children = [
        label("options/internet_radio_name", 0)
        { size = FLEX_H, padding = boxPadding, children = nameBox }
        label("options/internet_radio_url", labelGap)
        { size = FLEX_H, padding = boxPadding, children = urlBox }
      ]
    }
    navMiddle = [addButton]
  })
}

return freeze({
  mkAddRadioWindow
  getAddRadioBlockReason
})
