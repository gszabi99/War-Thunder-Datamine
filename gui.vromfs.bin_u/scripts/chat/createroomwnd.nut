import "%scripts/utils/getNavigationImagesText.nut" as getNavigationImagesText
import "%sqStdLibs/helpers/u.nut" as u
import "regexp2" as regexp2
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/daguiUtil.nut" import select_editbox
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/crossModuleEvents.nut" import CHAT_JOIN_ROOM
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "string" import format
from "%sqstd/string.nut" import clearBorderSymbols
from "chat" import is_chat_message_empty
from "%scripts/dagui_natives.nut" import gchat_raw_command, gchat_escape_target
from "%scripts/dagui_library.nut" import *

let { g_chat } = require("%scripts/chat/chat.nut")
let { g_chat_categories } = require("%scripts/chat/chatCategories.nut")
let { g_chat_room_type } = require("%scripts/chat/chatRoomType.nut")

let createRoomTabs = [
  {
    roomType = g_chat_room_type.THREAD
    tabBlockName = "thread_tab"
    locId = "chat/createThread/header"
  }
  {
    roomType = g_chat_room_type.DEFAULT_ROOM
    tabBlockName = "room_tab"
    locId = "chat/createRoom/header"
  }
]

function canCreateChatRoom(roomType, name, title) {
  if (!roomType.canCreateRoom() || !roomType.isVisible())
    return false
  if (roomType == g_chat_room_type.THREAD)
    return g_chat.checkThreadTitleLen(title)
  let onlyDigits = regexp2(@"\D").replace("", name)
  return !is_chat_message_empty(name) && onlyDigits.len() <= g_chat.MAX_ALLOWED_DIGITS_IN_ROOM_NAME
}

function joinNewChatRoom(roomName, password, invitationsOnly) {
  let name = "".concat("#", clearBorderSymbols(roomName, [" "]))
  let pass = password == "" ? "" : clearBorderSymbols(password, [" "])
  broadcastEvent(CHAT_JOIN_ROOM, { id = name, password = pass, onJoinFunc = function() {
    if (invitationsOnly)
      gchat_raw_command(format("MODE %s +i", gchat_escape_target(name)))
    }
  })
}

let getRoomLimitsTexts = @() {
  titleLimits = loc("chat/threadTitle/limits", { min = g_chat.getThreadTitleLenMin(), max = g_chat.getThreadTitleLenMax() })
  nameLimits = loc("chat/roomName/limits",
    { maxSymbols = g_chat.MAX_ALLOWED_CHARACTERS_IN_ROOM_NAME, maxDigits = g_chat.MAX_ALLOWED_DIGITS_IN_ROOM_NAME })
}

register_gui_handler("CreateRoomWnd", class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/chat/createChatroom.blk"

  static fullTabsList = createRoomTabs

  tabsList = null
  tabBlocksList = null
  curTabIdx = -1
  roomType = g_chat_room_type.DEFAULT_ROOM

  curName = ""
  curTitle = ""

  function initScreen() {
    this.tabsList = []
    this.tabBlocksList = []
    foreach (tab in this.fullTabsList) {
      u.appendOnce(tab.tabBlockName, this.tabBlocksList)
      if (tab.roomType.canCreateRoom())
        this.tabsList.append(tab)
    }

    if (!this.tabsList.len())
      return this.goBack()

    if (this.tabsList.len() > 1) {
      this.scene.findObject("caption_text").setValue("")
      this.fillTabs()
    }
    this.switchTab(0)

    let roomNameBoxObj = this.scene.findObject("room_name")
    roomNameBoxObj["max-len"] = g_chat.MAX_ALLOWED_CHARACTERS_IN_ROOM_NAME

    let { titleLimits, nameLimits } = getRoomLimitsTexts()
    this.scene.findObject("thread_title_header").setValue(titleLimits)
    this.scene.findObject("chat_room_name_text").setValue(nameLimits)

    this.initCategories()
  }

  function fillTabs() {
    let view = {
      tabs = []
    }
    foreach (idx, tab in this.tabsList)
      view.tabs.append({
        tabName = loc(tab.locId)
        navImagesText = getNavigationImagesText(idx, this.tabsList.len())
      })

    let tabsObj = showObjById("tabs_list", true, this.scene)
    let data = handyman.renderCached("%gui/frameHeaderTabs.tpl", view)
    this.guiScene.replaceContentFromText(tabsObj, data, data.len(), this)
    tabsObj.setValue(0)
  }

  function switchTab(idx) {
    if (idx == this.curTabIdx || !(idx in this.tabsList))
      return

    let curTab = this.tabsList[idx]
    this.curTabIdx = idx
    this.roomType = curTab.roomType

    let curTabBlock = curTab.tabBlockName
    foreach (blockName in this.tabBlocksList)
      showObjById(blockName, blockName == curTabBlock, this.scene)

    this.checkValues()
  }

  function initCategories() {
    let show = g_chat_categories.isEnabled()
    showObjById("thread_category_header", show, this.scene)
    let cListObj = showObjById("categories_list", show, this.scene)
    if (show)
      g_chat_categories.fillCategoriesListObj(cListObj, g_chat_categories.getChatDefaultCategoryName(), this)
  }

  function getSelThreadCategoryName() {
    let cListObj = this.scene.findObject("categories_list")
    return g_chat_categories.getSelCategoryNameByListObj(cListObj, g_chat_categories.getChatDefaultCategoryName())
  }

  function onTabChange(obj) {
    this.switchTab(obj.getValue())
  }

  function checkValues() {
    this.scene.findObject("btn_create_room").enable(canCreateChatRoom(this.roomType, this.curName, this.curTitle))
  }

  function onChangeRoomName(obj) {
    let value = obj.getValue()
    let validValue = g_chat.validateRoomName(value)
    if (value != validValue) {
      obj.setValue(validValue)
      return
    }
    this.curName = validValue
    this.checkValues()
  }

  function onChangeThreadTitle(obj) {
    this.curTitle = obj.getValue()
    this.checkValues()
  }

  onFocusPassword = @() select_editbox(this.scene.findObject("room_password"))

  function onCreateRoom() {
    if (!canCreateChatRoom(this.roomType, this.curName, this.curTitle))
      return

    if (this.roomType == g_chat_room_type.THREAD)
      g_chat.createThread(this.curTitle, this.getSelThreadCategoryName())
    else
      this.createChatRoom()

    this.goBack()
  }

  function createChatRoom() {
    joinNewChatRoom(this.curName, this.scene.findObject("room_password").getValue(),
      this.guiScene["room_invitation"].getValue())
  }
})

return freeze({ createRoomTabs, canCreateChatRoom, joinNewChatRoom, getRoomLimitsTexts })
