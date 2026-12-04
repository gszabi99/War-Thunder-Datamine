import "%scripts/wndLib/editBoxHandler.nut" as openEditBoxDialog
import "regexp2" as regexp2
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/dirtyWordsFilter.nut" import isNamePassing
from "%appGlobals/user/nickTools.nut" import cutPlayerNamePrefix, cutPlayerNamePostfix
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv, broadcastEvent
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "%sqstd/underscore.nut" import isDataBlock
from "%sqstd/datablock.nut" import convertBlk
from "%scripts/dagui_library.nut" import *
from "%scripts/contacts/contactsConsts.nut" import contactEvent
from "eventbus" import eventbus_send, eventbus_subscribe
from "gameplayBinding" import isInFlight
from "%scripts/baseGuiHandlerManagerWT.nut" import canOpenBattleDargModal

const CUSTOM_NICKS_SAVE_ID = "contacts/custom_nicks"
const CUSTOM_NICK_MARKER = "*"
const MAX_NICK_LENGHT = 16

const NICK_CHARS = "_0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
let validateNickRegexp = regexp2($"[^{NICK_CHARS}]")

local isInited = false
local uidToCustomNick = {}

function initOnce() {
  if (isInited || !isProfileReceived.get() || !hasFeature("CustomNicks"))
    return

  isInited = true

  let blk = loadLocalAccountSettings(CUSTOM_NICKS_SAVE_ID, null)
  if (!isDataBlock(blk))
    return

  uidToCustomNick = convertBlk(blk)
}

function invalidateCache() {
  uidToCustomNick.clear()
  isInited = false
}

function changeCustomNick(contact, customNick) {
  initOnce()
  if (!isInited)
    return

  let contactName = cutPlayerNamePrefix(cutPlayerNamePostfix(contact.name))
  if (customNick == contactName) {
    if (contact.uid in uidToCustomNick)
      uidToCustomNick.$rawdelete(contact.uid)
    else
      return
  }
  else
    uidToCustomNick[contact.uid] <- customNick

  saveLocalAccountSettings(CUSTOM_NICKS_SAVE_ID, uidToCustomNick)
}

function getCustomNick(contact) {
  initOnce()
  if (!isInited)
    return null

  return (contact?.uid in uidToCustomNick)
    ? $"{uidToCustomNick[contact.uid]}{CUSTOM_NICK_MARKER}"
    : null
}

function applyCustomNick(contact, nick) {
  if (!isNamePassing(nick)) {
    showInfoMsgBox(loc("invalid_nickname"), "guest_login_invalid_nickname")
    return
  }
  changeCustomNick(contact, nick)
  broadcastEvent(contactEvent.CONTACTS_UPDATED)
}

function openNickEditBox(contact) {
  let { uid, name } = contact
  
  let nick = validateNickRegexp.replace("", cutPlayerNamePrefix(cutPlayerNamePostfix(name)))
  
  if (isInFlight()) {
    if (canOpenBattleDargModal())
      eventbus_send("customNickWnd.open", { uid, name, nick, maxLen = MAX_NICK_LENGHT, charMask = NICK_CHARS })
    return
  }
  openEditBoxDialog({
    title = loc("mainmenu/chooseName")
    label = loc("choose_nickname_req")
    maxLen = MAX_NICK_LENGHT
    validateFunc = @(v) validateNickRegexp.replace("", v)
    editboxWarningTooltip = loc("invalid_nickname")
    checkWarningFunc = isNamePassing
    value = nick
    okFunc = @(v) applyCustomNick(contact, v)
  })
}

eventbus_subscribe("customNickWnd.apply", @(p) applyCustomNick(p, p.nick))

addListenersWithoutEnv({
  SignOut = @(_p) invalidateCache()
  CloseBattleDargModals = @(_) eventbus_send("customNickWnd.hide", {})
})

return freeze({
  openNickEditBox
  changeCustomNick
  getCustomNick
})