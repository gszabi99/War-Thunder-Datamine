import "%scripts/seen/seenList.nut" as seenList
import "%scripts/seen/seenListEvents.nut" as seenListEvents
import "%sqStdLibs/helpers/u.nut" as u
from "json" import parse_json
from "%globalScripts/guiBehaviourConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import save_to_json










let BhvUnseen = class {
  eventMask    = EV_ON_CMD
  valuePID     = dagui_propid_add_name_id("value")

  function onAttach(obj) {
    if (obj?.value)
      this.setNewConfig(obj, this.buildConfig(obj.value))
    this.updateView(obj)
    return RETCODE_NOTHING
  }

  function buildConfig(value) {
    local seenData = this.getVerifiedData(value)

    if (!u.isArray(seenData))
      return [this.getConfig(seenData)]

    seenData = seenData.map((@(s) this.getVerifiedData(s)).bindenv(this))

    return seenData.map((@(s) this.getConfig(s)).bindenv(this))
  }

  function getVerifiedData(value) {
    if (value == "")
      return null
    return u.isString(value)
      ? seenList.isSeenList(value)
        ? { listId = value }
        : parse_json(value)
      : u.isTable(value)
        ? value
        : null
  }

  function getConfig(valueTbl) {
    if (!valueTbl?.listId)
      return null

    let entity = valueTbl?.entity
    let list = u.isArray(entity) ? entity
      : u.isString(entity) ? [entity]
      : null

    return {
      seen = seenList.get(valueTbl.listId)
      entitiesList = list
      hasCounter = !list || list.len() > 1
    }
  }

  function setValue(obj, valueTbl) {
    this.setNewConfig(obj, this.buildConfig(valueTbl))
    this.updateView(obj)
    return u.isString(valueTbl) || u.isTable(valueTbl)
  }

  function setNewConfig(obj, config) {
    obj.setUserData(config) 
                            
    if (!config)
      return

    foreach (seenData in config) {
      if (!seenData?.seen)
        continue

      local entities = seenData?.entitiesList
      if (entities)
        foreach (entity in entities)
          if (seenData.seen.hasSublist(entity)) {
            entities = null 
            seenData.hasCounter = true
            break
          }

      seenListEvents.subscribe(seenData.seen.id, entities,
        Callback(this.getOnSeenChangedCb(obj), seenData))
    }
  }

  function getOnSeenChangedCb(obj) {
    let bhvClass = this
    return @() checkObj(obj) && bhvClass.updateView(obj)
  }

  function updateView(obj) {
    let config = obj.getUserData()
    local hasCounter = false
    local count = 0

    if (config)
      foreach (seenData in config)
        if (seenData) {
          count += seenData.seen.getNewCount(seenData.entitiesList)
          hasCounter = hasCounter || seenData.hasCounter
        }

    obj.isActive = count ? "yes" : "no"

    if (!count || !obj.childrenCount())
      return

    let textObj = obj.getChild(0)
    textObj.isActive = hasCounter ? "yes" : "no"

    if (hasCounter)
      textObj.setValue(count.tostring())
  }
}

replace_script_gui_behaviour("bhvUnseen", BhvUnseen)

let unseenBhv = BhvUnseen()


function getUnseenInfo(value) {
  let config = unseenBhv.buildConfig(value).filter(@(s) s != null)
  return {
    hasUnseen = config.findvalue(@(s) s.seen.hasUnseenItems(s.entitiesList)) != null
    listIds = config.map(@(s) s.seen.id)
  }
}

let makeConfig = @(listId, entity = null) { listId, entity }
let makeConfigStr = @(listId, entity = null)
  entity ? save_to_json(makeConfig(listId, entity)) : listId
let makeConfigStrByList = @(unseenList) save_to_json(unseenList)

return freeze({
  getUnseenInfo
  makeConfig
  makeConfigStr
  makeConfigStrByList
})
