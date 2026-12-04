import "%scripts/time.nut" as time
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/wndLib/multiSelectMenu.nut" import MultiSelectMenu
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/langUtils/language.nut" import getLangInfoByChatId, getGameLocalizationInfo
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child, select_editbox
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/chat/chatLatestThreads.nut" import getChatThreadsList, canChooseThreadsLang
from "%scripts/wndLib/rightClickMenu.nut" import openRightClickMenu
from "%sqStdLibs/helpers/u.nut" import find_in_array
from "chard" import get_charserver_time_sec
from "%scripts/dagui_library.nut" import *

let { g_chat } = require("%scripts/chat/chat.nut")
let { g_chat_categories } = require("%scripts/chat/chatCategories.nut")

const MOVE_DIFF_FOR_BORDER_PLACES_SEC = 10
const MAX_MOVE_PLACES = 14
let pinHours = [1, 2, 3, 4, 6, 12, 18, 24, 2 * 24, 3 * 24, 5 * 24, 7 * 24, 10 * 24, 14 * 24]

let mkPinTimeMenu = @(onTime) pinHours.map(@(hours) {
  text = loc("chat/pinThreadForTime", { time = time.hoursToString(hours) })
  action = @() onTime(get_charserver_time_sec() + time.hoursToSeconds(hours))
})

function getMovePlaceTime(threadInfo, place) {
  let list = getChatThreadsList()
  if (!list.len())
    return -1
  place = clamp(place, 0, list.len() - 1)
  let curPlace = find_in_array(list, threadInfo)
  if (curPlace >= 0 && curPlace < place)
    place++
  return place == curPlace ? threadInfo.timeStamp
    : place == 0 ? list[0].timeStamp + MOVE_DIFF_FOR_BORDER_PLACES_SEC
    : place >= list.len() ? list[list.len() - 1].timeStamp - MOVE_DIFF_FOR_BORDER_PLACES_SEC
    : list[place].timeStamp / 2 + list[place - 1].timeStamp / 2
}

function mkMoveTimeMenu(threadInfo, onTime) {
  let placesCount = min(getChatThreadsList().len(), MAX_MOVE_PLACES)
  return array(placesCount).map(@(_, place) {
    text = loc("chat/moveThreadToPosition", { place = place + 1 })
    function action() {
      let timeInt = getMovePlaceTime(threadInfo, place)
      if (timeInt > 0)
        onTime(timeInt)
    }
  })
}

let getThreadLangOptions = @(curLangs) getGameLocalizationInfo()
  .filter(@(lang) lang.isMainChatId)
  .map(@(lang) { text = lang.title, icon = lang.icon, value = lang.chatId, selected = isInArray(lang.chatId, curLangs) })

let getThreadTimeHeader = @(threadInfo) threadInfo.timeStamp <= 0 ? loc("chat/threadTime")
  : "".concat(loc("chat/threadTime"), loc("ui/colon"), time.buildDateTimeStr(threadInfo.timeStamp))

let getNewTimeText = @(timestamp) timestamp >= 0 ? $" -> {time.buildDateTimeStr(timestamp)}" : ""

register_gui_handler("modifyThreadWnd", class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/chat/modifyThreadWnd.blk"

  threadInfo = null

  curTitle = ""
  curTime = -1
  curLangs = null
  isValuesValid = false

  threadTime = -1

  function initScreen() {
    if (!this.threadInfo)
      return

    let ownerText = colorize("userlogColoredText", this.threadInfo.getOwnerText(false))
    let createdByText = loc("chat/threadCreatedBy", { player = ownerText })
    this.scene.findObject("created_by_text").setValue(createdByText)

    this.scene.findObject("thread_title_header").setValue(loc("chat/threadTitle/limits",
                                              {
                                                min = g_chat.getThreadTitleLenMin()
                                                max = g_chat.getThreadTitleLenMax()
                                              }))

    let titleEditbox = this.scene.findObject("thread_title_editbox")
    titleEditbox.setValue(this.threadInfo.title)
    move_mouse_on_child(titleEditbox)

    let hiddenCheckObj = this.scene.findObject("is_hidden_checkbox")
    hiddenCheckObj.setValue(this.threadInfo.isHidden)
    this.onChangeHidden(hiddenCheckObj)
    let pinnedCheckObj = this.scene.findObject("is_pinned_checkbox")
    pinnedCheckObj.setValue(this.threadInfo.isPinned)
    this.onChangePinned(pinnedCheckObj)

    if (this.threadInfo.timeStamp > 0)
      this.threadTime = this.threadInfo.timeStamp
    this.scene.findObject("thread_time_header").setValue(getThreadTimeHeader(this.threadInfo))

    this.initLangs()
    this.initCategories()
  }

  function initLangs() {
    this.curLangs = this.threadInfo.langs

    let show = canChooseThreadsLang()
    showObjById("language_block", show, this.scene)
    if (show)
      this.updateLangButton()
  }

  function updateLangButton() {
    let view = { countries = [] }
    foreach (chatId in this.curLangs) {
      let langInfo = getLangInfoByChatId(chatId)
      if (langInfo)
        view.countries.append({ countryIcon = langInfo.icon })
    }
    let data = handyman.renderCached("%gui/countriesList.tpl", view)
    this.guiScene.replaceContentFromText(this.scene.findObject("language_btn"), data, data.len(), this)
  }

  function initCategories() {
    let show = g_chat_categories.isEnabled()
    showObjById("thread_category_header", show, this.scene)
    let cListObj = showObjById("categories_list", show, this.scene)
    if (show)
      g_chat_categories.fillCategoriesListObj(cListObj, this.threadInfo.category, this)
  }

  function getSelThreadCategoryName() {
    let cListObj = this.scene.findObject("categories_list")
    return g_chat_categories.getSelCategoryNameByListObj(cListObj, this.threadInfo.category)
  }

  function onChangeTitle(obj) {
    if (!obj)
      return
    this.curTitle = obj.getValue() ?? ""
    this.checkValues()
  }

  function checkValues() {
    this.isValuesValid = g_chat.checkThreadTitleLen(this.curTitle)

    this.scene.findObject("btn_apply").enable(this.isValuesValid)
  }

  function onApply() {
    if (!this.isValuesValid || !checkObj(this.scene))
      return

    let modifyTable = {
      title = this.curTitle
      isHidden = this.scene.findObject("is_hidden_checkbox").getValue()
      isPinned = this.scene.findObject("is_pinned_checkbox").getValue()
      category = this.getSelThreadCategoryName()
    }
    if (this.curTime > 0)
      modifyTable.timeStamp <- this.curTime
    if (this.curLangs)
      modifyTable.langs <- this.curLangs

    if (g_chat.modifyThread(this.threadInfo, modifyTable) != false)
      this.goBack()
  }

  function onChangeHidden(obj) {
    if (!obj)
      return
    this.scene.findObject("is_pinned_checkbox").enable(!obj.getValue())
    this.scene.findObject("timestamp_editbox").enable(!obj.getValue())
  }

  function onChangePinned(obj) {
    if (!obj)
      return
    this.scene.findObject("is_hidden_checkbox").enable(!obj.getValue())
  }

  function updateSelTimeText(timestamp) {
    this.scene.findObject("new_time_text").setValue(getNewTimeText(timestamp))
  }

  function onChangeTimeStamp(obj) {
    let timeStr = obj.getValue() ?? ""
    this.curTime = timeStr != "" ? time.getTimestampFromStringLocal(timeStr, this.threadTime) : -1

    this.updateSelTimeText(this.curTime)
  }

  function goCancelTimeStamp(obj) {
    if (obj.getValue() == "")
      this.goBack()
    else
      obj.setValue("")
  }

  function setChatTime(timestamp) {
    let timeText = time.buildTabularDateTimeStr(timestamp, true)
    let timeObj = this.scene.findObject("timestamp_editbox")
    timeObj.setValue(timeText)
    select_editbox(timeObj)
  }

  function onPinChatMenu() {
    openRightClickMenu(mkPinTimeMenu(this.setChatTime.bindenv(this)), this)
  }

  function onMoveChatMenu() {
    let menu = mkMoveTimeMenu(this.threadInfo, this.setChatTime.bindenv(this))
    if (menu.len() > 0)
      openRightClickMenu(menu, this)
  }

  function onLangBtn(obj) {
    if (!this.curLangs)
      return

    loadHandler(MultiSelectMenu, {
      list = getThreadLangOptions(this.curLangs)
      align = "right"
      alignObj = obj
      onFinalApplyCb = Callback(function(langs) {
                         if (langs.len())
                           this.curLangs = langs
                         else
                           this.curLangs = this.threadInfo.langs
                         this.updateLangButton()
                       }, this)
    })
  }
})

return freeze({ mkPinTimeMenu, mkMoveTimeMenu, getThreadLangOptions, getThreadTimeHeader, getNewTimeText })
