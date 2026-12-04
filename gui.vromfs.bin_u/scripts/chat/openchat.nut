from "%appGlobals/clientState/platform.nut" import isPlayerFromXboxOne
from "%scripts/chat/chatStates.nut" import hasMenuChat
from "%scripts/gamercard/gamercardHelpers.nut" import getLastGamercardScene
from "%scripts/contacts/contactsActions.nut" import find_contact_by_name_and_do
from "%scripts/chat/chatHandler.nut" import openChatHandlerScene, menuChatHandler
from "%scripts/chat/chatUtils.nut" import getChatObject
from "%scripts/wndLib/multiSelectMenu.nut" import closeDargMultiSelectMenu
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%scripts/dagui_natives.nut" import gchat_is_enabled
from "gameplayBinding" import isInFlight
from "%appGlobals/chat/menuChatScreenState.nut" import setMenuChatField, resetMenuChatScreen
from "%scripts/clientState/localProfile.nut" import loadLocalByScreenSize, saveLocalByScreenSize
from "%scripts/utils_sa.nut" import save_to_json
from "json" import parse_json
from "%scripts/dagui_library.nut" import *

let { chatRooms } = require("%scripts/chat/chatStorage.nut")

const RECT_ID = "menu_chat_darg_rect"


function loadRect() {
  foreach (id in [RECT_ID, "menu_chat_sizes"]) {
    let data = loadLocalByScreenSize(id)
    let rect = data == null ? null : parse_json(data)
    if (rect?.pos != null && rect?.size != null)
      return { pos = rect.pos.map(@(v) v.tointeger()), size = rect.size.map(@(v) v.tointeger()) }
  }
  return null
}

function saveMenuChatRect(rect) {
  saveLocalByScreenSize(RECT_ID, save_to_json(rect))
  setMenuChatField("rect", rect)
}

function closeMenuChat() {
  let chat = menuChatHandler.get()
  if (!chat?.isDargMode())
    return
  closeDargMultiSelectMenu(false)
  chat.leaveDargMode()
  resetMenuChatScreen()
}

function openMenuChat(toggle = false) {
  let chat = menuChatHandler.get()
  
  if (chat == null || !isInFlight())
    return
  if (chat.isDargMode()) {
    if (toggle)
      closeMenuChat()
    return
  }
  setMenuChatField("rect", loadRect())
  chat.enterDargMode()
  setMenuChatField("isOpen", true)
}

function openChatScene(ownerHandler = null) {
  if (!gchat_is_enabled() || !hasMenuChat.get()) {
    showInfoMsgBox(loc("msgbox/notAvailbleYet"))
    return false
  }
  if (isInFlight()) {
    openMenuChat()
    return true
  }

  let scene = ownerHandler ? ownerHandler.scene : getLastGamercardScene()
  if (!scene?.isValid())
    return false

  let obj = getChatObject(scene)
  openChatHandlerScene(obj.getScene(), obj, true)
  return true
}

function openChatRoom(roomId, ownerHandler = null) {
  if (!openChatScene(ownerHandler))
    return

  broadcastEvent("ChatSwitchCurRoom", { roomId })
}

function openWWOperationChatRoomById(operationId) {
  foreach (room in chatRooms) {
    if (room.type.typeName != "WW_OPERATION")
      continue
    if (room.type.getOperationId(room.id) != operationId)
      continue

    openChatRoom(room.id)
    return
  }
}

function openPrivateRoom(name, ownerHandler) {
  if (openChatScene(ownerHandler))
    broadcastEvent("ChatChangePrivateTo", { user = name })
}

function openChatPrivate(playerName, ownerHandler = null) {
  if (!isPlayerFromXboxOne(playerName))
    return openPrivateRoom(playerName, ownerHandler)

  find_contact_by_name_and_do(playerName, function(contact) {
    if (contact.xboxId == "")
      return contact.updateXboxIdAndDo(@() openPrivateRoom(contact.name, ownerHandler))

    contact.checkCanChat(function(is_enabled) {
      if (is_enabled) {
        openPrivateRoom(contact.name, ownerHandler)
      }
    })
  })
}

return freeze({
  openMenuChat
  closeMenuChat
  saveMenuChatRect
  openChatRoom
  openWWOperationChatRoomById
  openChatPrivate
})
