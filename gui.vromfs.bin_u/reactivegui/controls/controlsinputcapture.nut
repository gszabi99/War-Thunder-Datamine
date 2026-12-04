from "%rGui/globals/ui_library.nut" import *

const WHEEL_UP = 5
const WHEEL_DOWN = 6
let devices = freeze({
  [DEVID_KEYBOARD] = "keyboard",
  [DEVID_MOUSE] = "mouse",
  [DEVID_JOYSTICK] = "joystick",
})
let behaviors = const [Behaviors.ProcessKeyInput, Behaviors.ProcessPointingInput, Behaviors.WheelScroll]

return function mkControlsInputCapture(onInput) {
  function send(devId, btn, isDown) {
    let device = devices?[devId]
    if (device != null)
      onInput(device, btn, isDown)
    return R_PROCESSED
  }

  function sendWheel(delta) {
    if (delta == 0)
      return
    let btn = delta > 0 ? WHEEL_UP : WHEEL_DOWN
    send(DEVID_MOUSE, btn, true)
    send(DEVID_MOUSE, btn, false)
  }

  return {
    behavior = behaviors
    onKeyPress = @(evt) send(evt.devId, evt.btnId, true)
    onKeyRelease = @(evt) send(evt.devId, evt.btnId, false)
    onPointerPress = @(evt) send(evt.devId, evt.btnId, true)
    onPointerRelease = @(evt) send(evt.devId, evt.btnId, false)
    onWheelScroll = sendWheel
  }
}
