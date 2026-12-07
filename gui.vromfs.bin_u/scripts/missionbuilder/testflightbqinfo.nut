from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/options/optionsExtNames.nut" import USEROPT_DIFFICULTY
from "guiOptions" import get_gui_option
from "chard" import get_charserver_time_sec
from "%scripts/dagui_library.nut" import *

let testFlightData = {
  diff = ""
  unit = ""
  sessionStartSec = 0
}

function sendStartTestFlightToBq(unitName, source) {
  testFlightData.unit = unitName
  testFlightData.diff = get_gui_option(USEROPT_DIFFICULTY)
  testFlightData.sessionStartSec = get_charserver_time_sec()
  if (source == "")
    testFlightData.$rawdelete("source")
  else
    testFlightData.source <- source
  sendBqEvent("CLIENT_GAMEPLAY_1", "testdrive.start", testFlightData)
}

function sendFinishTestFlightToBq() {
  sendBqEvent("CLIENT_GAMEPLAY_1", "testdrive.finish", testFlightData.__merge({
    sessionTimeSec = get_charserver_time_sec() - testFlightData.sessionStartSec
  }))
  testFlightData.$rawdelete("source")
}

return freeze({
  sendStartTestFlightToBq
  sendFinishTestFlightToBq
})