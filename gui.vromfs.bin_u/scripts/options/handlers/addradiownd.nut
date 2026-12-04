from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqstd/string.nut" import clearBorderSymbols
from "%appGlobals/options/addRadioState.nut" import addRadioScreen, setAddRadioField, resetAddRadioScreen
from "chat" import is_chat_message_empty
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/dagui_natives.nut" import edit_internet_radio_station, get_internet_radio_stations, get_internet_radio_path, add_internet_radio_station
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


let AddRadioModalHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/empty.blk"

  editStationName = ""

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "addRadio" }]

  function initScreen() {
    resetAddRadioScreen()
    setAddRadioField("title", loc("".concat("options/internet_radio_", ((this.editStationName == "") ? "add" : "edit"))))
    if (this.editStationName != "") {
      setAddRadioField("name", this.editStationName)
      setAddRadioField("url", get_internet_radio_path(this.editStationName))
    }
  }

  function onAddRadio() {
    let { name, url } = addRadioScreen.get()
    if (is_chat_message_empty(name))
      return

    let stationName = clearBorderSymbols(name, [" "])
    let stationUrl = clearBorderSymbols(url, [" "])

    if (stationUrl == "")
      return this.msgBox("warning",
          loc("options/no_url_radio"),
          [["ok", function() {}]], "ok")

    let listRadio = get_internet_radio_stations()
    if (this.editStationName != "") {
      edit_internet_radio_station(this.editStationName, stationName, stationUrl)
    }
    else {
      foreach (radio in listRadio) {
        if (radio == stationName)
          return this.msgBox("warning",
            loc("options/msg_name_exists_radio"),
            [["ok", function() {}]], "ok")
        if (radio == stationUrl)
          return this.msgBox("warning",
            loc("options/msg_url_exists_radio"),
            [["ok", function() {}]], "ok")
      }
      add_internet_radio_station(stationName, stationUrl);
    }
    this.goBack()
    broadcastEvent("UpdateListRadio", {})
  }
}
register_gui_handler("AddRadioModalHandler", AddRadioModalHandler)

subscribeScreenActions("addRadio.action", AddRadioModalHandler,
  { onAddRadio = @(h, _) h.onAddRadio(), goBack = @(h, _) h.goBack() }.map(whenNoModals))

return freeze({
  openAddRadioWnd = @(editStationName = "") handlersManager.loadHandler(
    AddRadioModalHandler,
    { editStationName = editStationName }
  )
})
