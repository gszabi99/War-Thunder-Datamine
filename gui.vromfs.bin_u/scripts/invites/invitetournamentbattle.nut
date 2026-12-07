import "%scripts/penitentiary/antiCheat.nut" as antiCheat
import "DataBlock" as DataBlock
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/social/crossplay.nut" import getTextWithCrossplayIcon, needShowCrossPlayInfo
from "%scripts/userLog/userlogUtils.nut" import saveOnlineJob
from "%scripts/user/xboxFeatures.nut" import checkAndShowMultiplayerPrivilegeWarning, isMultiplayerPrivilegeAvailable
from "%scripts/user/balanceFeatures.nut" import isShowGoldBalanceWarning
from "%scripts/invites/invitesClasses.nut" import registerInviteClass
from "%scripts/invites/invites.nut" import INVITE_CHAT_LINK_PREFIX, registerInviteUserlogHandler, showExpiredInvitePopup, showLeaveSessionFirstPopup, addTournamentBattleInvite
from "%scripts/popups/popups.nut" import addPopup
from "%scripts/matchingRooms/sessionLobbyActions.nut" import joinBattle
from "chard" import get_charserver_time_sec
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_user_log_blk_body, disable_user_log_entry, get_user_logs_count
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/dagui_library.nut" import *

let BaseInvite = require("%scripts/invites/inviteBase.nut")

let knownTournamentInvites = []

let TournamentBattle = class (BaseInvite) {
  
  battleId = ""
  inviteTime = -1
  startTime = -1
  endTime = -1
  isAccepted = false
  needCheckSystemRestriction = true

  static function getUidByParams(params) {
    return "".concat("TB_", (params?.battleId ?? ""))
  }

  function updateCustomParams(params, _initial = false) {
    this.battleId = (params?.battleId ?? this.battleId)
    this.inviteTime = (params?.inviteTime ?? this.inviteTime)
    this.startTime = (params?.startTime ?? this.startTime)
    this.endTime = (params?.endTime ?? this.endTime)
    this.isAccepted = false

    this.setTimedParams(this.inviteTime, this.startTime)
  }

  function getTournamentBattleLink() {
    return $"{INVITE_CHAT_LINK_PREFIX}TB_{this.battleId}"
  }

  function getChatInviteText() {
    return "<Link={0}>{1}</Link>".subst(
      this.getTournamentBattleLink(),
      colorize(this.inviteActiveColor,
        getTextWithCrossplayIcon(
          needShowCrossPlayInfo(),
          loc("multiplayer/invite_to_tournament_battle_link_text")
        )
      )
    )
  }

  function getInviteText() {
    return getTextWithCrossplayIcon(needShowCrossPlayInfo(), loc("multiplayer/invite_to_tournament_battle_message"))
  }

  function getPopupText() {
    return this.getInviteText()
  }

  function getIcon() {
    return "#ui/gameuiskin#lb_each_player_session.svg"
  }

  function disableCurInviteUserlog() {
    local needSave = false

    let total = get_user_logs_count()
    for (local i = total - 1; i >= 0; i--) {
      let blk = DataBlock()
      get_user_log_blk_body(i, blk)

      if ((blk.type == EULT_INVITE_TO_TOURNAMENT) &&
           ((blk.body?.battleId ?? "")  == this.battleId) &&
           (disable_user_log_entry(i)))
        needSave = true
    }
    return needSave
  }

  function remove() {
    let needSave = this.disableCurInviteUserlog()

    BaseInvite.remove.call(this)

    if (needSave) {
      log("Invites: Tournament: invite - needSave")
      saveOnlineJob()
    }
  }

  function haveRestrictions() {
    return !isInMenu.get() || !this.isAvailableByCrossPlay() || this.isOutdated() || !isMultiplayerPrivilegeAvailable.get()
  }

  function getRestrictionText() {
    if (!this.haveRestrictions())
      return ""

    if (this.isOutdated())
      return loc("multiplayer/invite_is_overtimed")
    if (!isMultiplayerPrivilegeAvailable.get())
      return loc("xbox/noMultiplayer")
    if (!this.isAvailableByCrossPlay())
      return locByVendor("xbox/crossPlayRequired")

    return loc("invite/session/cant_apply_in_flight")
  }

  function accept() {
    if (this.isOutdated())
      return showExpiredInvitePopup()

    if (!isInMenu.get())
      return showLeaveSessionFirstPopup()

    if (!antiCheat.showMsgboxIfEacInactive({ enableEAC = true }))
      return

    if (!isMultiplayerPrivilegeAvailable.get()) {
      checkAndShowMultiplayerPrivilegeWarning()
      return
    }

    if (isShowGoldBalanceWarning())
      return

    if (!this.isAvailableByCrossPlay())
      return addPopup(null, locByVendor("xbox/crossPlayRequired"))

    log($"Invites: Tournament: Going to join to battleId({this.battleId}) via accepted invite")
    joinBattle(this.battleId)

    this.isAccepted = true
    this.remove()
  }

}

registerInviteUserlogHandler(EULT_INVITE_TO_TOURNAMENT, function(blk, idx) {
  if (!hasFeature("Tournaments")) {
    disable_user_log_entry(idx)
    return false
  }

  let body = blk?.body
  if (body == null)
    return
  let ulogId = blk.id
  let battleId = body?.battleId ?? ""
  let inviteTime = body.getInt("inviteTime", -1)
  let startTime = body.getInt("startTime", -1)
  let endTime = body.getInt("endTime", -1)

  log($"checking battle invite ulog ({ulogId}) : battleId '{battleId}'");
  if (startTime <= get_charserver_time_sec()
    || isInArray(ulogId, knownTournamentInvites))
    return

  knownTournamentInvites.append(ulogId)

  log($"Got userlog EULT_INVITE_TO_TOURNAMENT: battleId '{battleId}'");
  addTournamentBattleInvite(battleId, inviteTime, startTime, endTime)
  return true
})

registerInviteClass("TournamentBattle", TournamentBattle)
