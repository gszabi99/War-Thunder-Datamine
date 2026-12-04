from "%scripts/sqDagui/daguiUtil.nut" import check_obj
from "%scripts/sqDagui/daguiNativeApi.nut" import *

const TIME_INTERVAL_SWITCH_OFF = 1000000.0

let DaguiSceneTimers = class {

  timersList = null
  updaterObj = null
  updateInterval = 1.0
  curTime = null

  constructor(updateInterval_) {
    this.timersList = []
    this.curTime = {v = 0.0}
    this.updateInterval = updateInterval_
  }

  
  
  

  function addTimer(time, action) {
    let timer = {
      time = time + this.curTime.v
      action = action
    }
    this.timersList.append(timer)
    this.sortTimers()
    return timer
  }

  function removeTimer(timer) {
    let idx = this.timersList.indexof(timer)
    if (idx != null)
      this.timersList.remove(idx)
  }

  function setUpdaterObj(obj) {
    if (check_obj(this.updaterObj)) {
      this.setObjTimeInterval(this.updaterObj, TIME_INTERVAL_SWITCH_OFF)
      this.updaterObj.setUserData(null)
    }
    if (!check_obj(obj)) {
      this.updaterObj = null
      return
    }

    this.updaterObj = obj
    this.updaterObj.timer_handler_func = "onUpdate"
    this.updaterObj.setUserData(this)
    this.setObjTimeInterval(this.updaterObj, this.updateInterval)
  }

  
  
  

  function onUpdate(_obj, dt) {
    this.curTime.v += dt
    foreach (timer in this.timersList) {
      if (timer.time > this.curTime.v)
        break

      timer.action()
      this.removeTimer(timer)
    }
  }

  function sortTimers() {
    this.timersList.sortby("time")
  }

  function setObjTimeInterval(obj, interval) {
     obj.timer_interval_msec = (1000 * interval).tointeger().tostring()
  }
}

return DaguiSceneTimers