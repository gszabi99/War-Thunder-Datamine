
import "sony.social" as psnSocial
import "%gdkLib/toXuid.nut" as toXuid
from "%sqstd/uint64Id.nut" import toUint64Id
from "%scripts/social/crossplay.nut" import canInteractCrossConsole
from "%sqstd/platform.nut" import isSony, isXbox
from "%appGlobals/clientState/platform.nut" import isXBoxPlayerName, isPlayerFromPS4
from "%scripts/onlineShop/url.nut" import openUrl
from "%scripts/contacts/contactsState.nut" import addContact, removeContact
from "%scripts/contacts/customNicknames.nut" import openNickEditBox
from "%scripts/user/complaints.nut" import checkCanComplainAndProceed
from "%scripts/contacts/contacts.nut" import getContact
from "%scripts/penitentiary/banhammer.nut" import gui_modal_ban, gui_modal_complain
from "%scripts/penitentiary/tribunal.nut" import REPORT_CTX_PROFILE
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "%scripts/dagui_natives.nut" import myself_can_devoice, myself_can_ban
from "%scripts/utils_sa.nut" import is_myself_anyof_moderators
from "%gdkLib/impl/user.nut" import show_profile_card
from "app" import APP_ID
from "url" import encode_uri_component
from "%globalScripts/externalPlayerListConsts.nut" import EPL_FRIENDLIST, EPL_BLOCKLIST
from "%scripts/dagui_library.nut" import *


function getUserCardButtons(player, externalIds, isMyPage = false) {
  let contact = getContact(player?.uid, player.name)
  let isMe = contact?.isMe() ?? false
  let showExternalProfile = !isMyPage && !isMe
  let canBan = !isMe && (myself_can_devoice() || myself_can_ban())
  let isFriend = contact?.isInFriendGroup() ?? false
  let isBlock = contact?.isInBlockGroup() ?? false
  let isPS4Player = isPlayerFromPS4(player.name)
  let canBlock = !isXbox || !isXBoxPlayerName(player.name)
  return {
    btn_friendAdd = canInteractCrossConsole(player.name) && !isMe && !isFriend && !isBlock
    btn_friendRemove = isFriend
    btn_blacklistAdd = !isMe && !isFriend && !isBlock && canBlock && !isPS4Player
    btn_blacklistRemove = isBlock && canBlock && !isPS4Player
    btn_moderatorBan = is_myself_anyof_moderators() && canBan
    btn_complain = !isMe
    btn_friendChangeNick = hasFeature("CustomNicks") && !isMe
    btn_achievements_url = !isMe && hasFeature("AchievementsUrl") && hasFeature("AllowExternalLink")
    btn_xbox_profile = isXbox && showExternalProfile && toXuid(externalIds?.xboxId) != null
    btn_psn_profile = isSony && showExternalProfile && psnSocial?.open_player_profile != null && toUint64Id(externalIds?.psnId) != null
  }
}

let getAchievementsUrlText = @() loc("mainmenu/compareAchievements",
  { name = getCurCircuitOverride("operatorName", "Gaijin.Net") })


let userCardActions = {
  btn_friendChangeNick = @(player, _) openNickEditBox(player)
  btn_friendAdd = @(player, _) addContact(player, EPL_FRIENDLIST)
  btn_friendRemove = @(player, _) removeContact(player, EPL_FRIENDLIST)
  btn_blacklistAdd = @(player, _) addContact(player, EPL_BLOCKLIST)
  btn_blacklistRemove = @(player, _) removeContact(player, EPL_BLOCKLIST)
  btn_moderatorBan = @(player, _) gui_modal_ban({ name = player?.name ?? "", uid = player?.uid ?? "",
    clanTag = player?.clanTag ?? "" })
  function btn_complain(player, _) {
    if ("uid" in player)
      checkCanComplainAndProceed(player.uid, @() gui_modal_complain(player, REPORT_CTX_PROFILE))
  }
  btn_achievements_url = @(player, _) openUrl(getCurCircuitOverride("achievementsURL", loc("url/achievements"))
    .subst({ appId = APP_ID, name = encode_uri_component(player.name) }), false, false, "profile_page")
  function btn_xbox_profile(_, externalIds) {
    show_profile_card(externalIds?.xboxId, null)
  }
  function btn_psn_profile(_, externalIds) {
    let psnId = toUint64Id(externalIds?.psnId)
    if (psnId != null)
      psnSocial?.open_player_profile(psnId, psnSocial.PlayerAction.DISPLAY, "", {})
  }
}

return freeze({ getUserCardButtons, getAchievementsUrlText, userCardActions })
