import "%scripts/time.nut" as time
import "statsd" as statsd
from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/loading/animBg.nut" import animBgLoad
from "%scripts/login/loginManager.nut" import addLoginState
from "%appGlobals/login/updaterState.nut" import setUpdaterField
from "%appGlobals/login/platformLoginState.nut" import resetPlatformLogin
from "string" import format
from "math" import floor
from "dagor.workcycle" import setInterval, clearTimer
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *
from "%appGlobals/login/loginConsts.nut" import LOGIN_STATE

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")



let contentUpdater = require_optional("contentUpdater")
if (contentUpdater == null)
  return

let { start_updater_with_config_once, stop_updater,
      UPDATER_EVENT_STAGE, UPDATER_EVENT_PROGRESS, UPDATER_EVENT_ERROR, UPDATER_EVENT_FINISH,
      UPDATER_DOWNLOADING, UPDATER_DOWNLOADING_YUP, UPDATER_CHECKING_FAST, UPDATER_CHECKING,
      UPDATER_RESPATCH, UPDATER_COPYING } = contentUpdater

const ContentUpdaterEventId = "contentupdater.modal.event"

eventbus_subscribe(ContentUpdaterEventId, function (evt) {
  let handler = handlersManager.findHandlerClassInScene(get_gui_handler("UpdaterModal"))
  if ((handler?.isValid() ?? false))
    handler?.onUpdaterCallback(evt)
})

let getActiveUpdater = @() handlersManager.findHandlerClassInScene(get_gui_handler("UpdaterModal"))

eventbus_subscribe("updater.cancel", @(_) getActiveUpdater()?.onCancel())

const UPDATE_PERIOD_SEC = 1.0

let updateActiveUpdater = @() getActiveUpdater()?.onUpdate()


let UpdaterModal = class (BaseGuiHandler) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/empty.blk"
  timeToShowCancel = 600
  timer = -1

  bgChangeInterval = 300
  bgTimer = -1

  configPath = ""

  stage = -1
  errorCode = -1

  percent = 0
  dspeed = 0
  etaSec = 0

  isCancel = false
  wasCancelButtonShownOnce = false
  isFinished = false

  onFinishCallback = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "updater" }]

  function initScreen() {
    resetPlatformLogin() 
    this.resetTimer()
    this.onUpdate()
    setInterval(UPDATE_PERIOD_SEC, updateActiveUpdater)

    this.updateText()

    if (!start_updater_with_config_once(this.configPath, ContentUpdaterEventId))
      this.onFinish()
  }

  onDestroy = @() clearTimer(updateActiveUpdater)

  function resetTimer() {
    this.timer = this.timeToShowCancel
    setUpdaterField("canCancel", false)
  }

  function onUpdaterCallback(evt) {
    if (this.isFinished || !this.isValid())
      return
    let { eventType } = evt
    if (eventType == UPDATER_EVENT_STAGE ) {
      this.stage = evt?.stage
      this.updateText()
      this.updateProgressbar()
    }
    else if ( eventType == UPDATER_EVENT_PROGRESS) {
      this.percent = evt?.percent
      this.dspeed  = evt?.dspeed
      this.etaSec  = evt?.etaSec
      this.updateText()
      this.updateProgressbar()
    }
    else if (eventType == UPDATER_EVENT_ERROR) {
      this.errorCode = evt?.error
    }
    else if (eventType == UPDATER_EVENT_FINISH){
      this.onFinish()
    }
  }

  function allowCancelCurrentStage() {
    let canCancel = this.stage == UPDATER_DOWNLOADING || this.stage == UPDATER_DOWNLOADING_YUP
    setUpdaterField("canCancel", canCancel && !this.isCancel)
    return canCancel
  }

  function onUpdate() {
    this.bgTimer -= UPDATE_PERIOD_SEC
    if (this.bgTimer <= 0) {
      animBgLoad()
      this.bgTimer = this.bgChangeInterval
    }

    this.timer -= UPDATE_PERIOD_SEC
    if (this.timer < 0 && this.allowCancelCurrentStage()) {
      if (!this.wasCancelButtonShownOnce) {
        statsd.send_counter("sq.updater.longdownload", 1)
        this.wasCancelButtonShownOnce = true
      }
    }
  }

  updateProgressbar = @() setUpdaterField("percent", this.percent)

  function onFinish() {
    if (this.isFinished)
      return
    this.isFinished = true

    if (this.errorCode < 0)
      this.goBack()
    else {
      let errorText = loc($"updater/error/{this.errorCode}")
      this.msgBox("updater_error", errorText, [["ok", this.goBack ]], "ok")
    }
  }

  function updateText() {
    let { stage, dspeed, etaSec } = this 
    let text = []
    let textSub = []
    if (stage == UPDATER_DOWNLOADING)
      text.append(loc("updater/downloading"))
    else
      text.append(loc("pl1/check_profile")) 

    if (stage == UPDATER_CHECKING_FAST || stage == UPDATER_CHECKING
      || stage == UPDATER_RESPATCH || stage == UPDATER_DOWNLOADING
      || stage == UPDATER_COPYING) {
      text.append(": ")
      text.append(floor(this.percent))
      text.append("%")
    }
    if (stage == UPDATER_DOWNLOADING) {
      if (dspeed > 0) {
        local meas = 0.0;
        local desc = loc("updater/dspeed/b")
        meas = dspeed / 1073741824.0; 
        if (meas > 0.5)
          desc = loc("updater/dspeed/gb")
        else {
          meas = dspeed / 1048576.0; 
          if (meas > 0.5)
            desc = loc("updater/dspeed/mb");
          else {
            meas = dspeed / 1024.0; 
            desc = meas > 0.5 ? loc("updater/dspeed/kb") : loc("updater/dspeed/b"); 
          }
        }
        textSub.append(time.secondsToString(etaSec), format(" ( %.1f%s )", meas, desc))
      }
    }

    setUpdaterField("text", "".join(text))
    setUpdaterField("subText", "".join(textSub))
  }

  function onCancel() {
    this.isCancel = true
    statsd.send_counter("sq.updater.cancelled", 1)
    stop_updater()
    setUpdaterField("canCancel", false)
  }

  function onEventSignOut() {
    stop_updater()
    statsd.send_counter("sq.updater.signedout", 1)
  }

  function afterModalDestroy() {
    if (this.onFinishCallback)
      this.onFinishCallback()
    addLoginState(LOGIN_STATE.AUTHORIZED)
  }
}
register_gui_handler("UpdaterModal", UpdaterModal)
