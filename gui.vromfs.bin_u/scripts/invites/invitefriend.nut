from "%scripts/contacts/contactsState.nut" import addContact, rejectContact
from "%scripts/invites/invitesClasses.nut" import registerInviteClass
from "%scripts/contacts/contactsChecks.nut" import isPlayerInContacts
from "%scripts/contacts/contacts.nut" import getContact
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_library.nut" import *

let BaseInvite = require("%scripts/invites/inviteBase.nut")

let Friend = class (BaseInvite) {
  static function getUidByParams(params) {
    return "".concat("FR_", (params?.inviterUid ?? ""))
  }

  function updateCustomParams(_params, initial = false) {
    this.isAutoAccepted = this.isAlreadyAccepted()

    if (initial)
      add_event_listener("ContactsGroupUpdate",
                           function (_p) {
                             if (this.isAlreadyAccepted())
                               this.remove()
                           },
                           this)
  }

  function isValid() {
    return BaseInvite.isValid.call(this) && this.inviterUid != null && this.inviterUid != ""
  }

  function isOutdated() {
    return BaseInvite.isOutdated.call(this) || this.isAlreadyAccepted()
  }

  function isAlreadyAccepted() {
    return isPlayerInContacts(this.inviterUid, EPL_FRIENDLIST)
  }

  function isVisible() {
    return !this.isOutdated()
      && !this.isDelayed
      && !this.isAutoAccepted
      && !this.isRejected
      && !isPlayerInContacts(this.inviterUid, EPL_BLOCKLIST)
  }

  function getInviteText() {
    return loc("contacts/friend_invitation_received/no_nick")
  }

  function getPopupText() {
    return loc("contacts/popup_friend_invitation_received",
      { userName = colorize("goodTextColor", this.getInviterName()) })
  }

  function getIcon() {
    return "#ui/gameuiskin#btn_friend_add.svg"
  }

  function accept() {
    if (this.isValid())
      addContact(getContact(this.inviterUid, this.inviterName), EPL_FRIENDLIST)
    this.remove()
  }

  function reject() {
    if (this.isValid())
      rejectContact({ uid = this.inviterUid, name = this.inviterName })
    this.remove()
  }
}

registerInviteClass("Friend", Friend)
