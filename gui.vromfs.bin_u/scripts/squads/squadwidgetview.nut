






import "%scripts/social/crossplay.nut" as crossplayModule
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/chat/chatStates.nut" import chatStatesCanUseVoice
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/user/playerContextMenu.nut" import showMenu
from "%scripts/gamercard/gamercardView.nut" import getGcAvatar
from "%scripts/contacts/contacts.nut" import getContact, getContactTooltipView
from "%scripts/shop/shopCountriesList.nut" import checkCountry
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/clans/clanState.nut" import myClanInfo, is_in_my_clan
from "%scripts/squads/squadsConsts.nut" import squadMemberState
from "%scripts/chat/chatConsts.nut" import voiceChatStats
import "%scripts/squads/voiceChatTalkers.nut" as getVoiceChatTalkers
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%appGlobals/squads/squadWidgetState.nut" import squadWidgetView, squadMemberCard, squadInvitesView
from "%scripts/squads/squadInviteListWnd.nut" import squadInviteListWnd
from "%scripts/squads/leaderWwOperationStates.nut" import getSquadLeaderOperation
from "%scripts/contacts/searchForSquadHandler.nut" import openSearchSquadPlayer
from "%scripts/globalWorldwarUtils.nut" import joinOperationById
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/gamercard/gamercard.nut" import getGamercardOwner
from "%scripts/dagui_natives.nut" import ps4_is_ugc_enabled, ps4_is_chat_enabled
from "%sqStdLibs/helpers/u.nut" import isEqual
from "chat" import get_option_voicechat
from "worldwar" import wwGetOperationId
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import defer, deferOnce
from "%scripts/dagui_library.nut" import *

const SQUAD_MEMBERS_TO_HIDE_TITLE = 3

let statusNames = {
  [squadMemberState.SQUAD_LEADER] = "leader",
  [squadMemberState.SQUAD_MEMBER] = "notReady",
  [squadMemberState.SQUAD_MEMBER_READY] = "ready",
  [squadMemberState.SQUAD_MEMBER_OFFLINE] = "offline",
}

function mkMemberView(member) {
  let isActual = member.isActualData()
  let hasCountry = isActual && checkCountry(member.country, $"squad member data ( uid = {member.uid})", true)
  return {
    uid = member.uid
    avatar = getGcAvatar(member.pilotIcon)
    countryIcon = hasCountry ? getCountryIcon(member.country) : ""
    status = isActual ? (statusNames?[g_squad_manager.getPlayerStatusInMySquad(member.uid)] ?? "") : ""
    isMe = member.isMe()
    isWaiting = !isActual
    isTalking = isActual && getContact(member.uid)?.voiceStatus == voiceChatStats.talking
    hasCrossplay = member.crossplay
    name = isActual ? getPlayerName(member.name) : ""
  }
}

function updateSquadWidgetView() {
  let leader = g_squad_manager.getSquadLeaderData()
  let others = g_squad_manager.getMembers().values().filter(@(m) m != leader)
  let isInTransition = g_squad_manager.isStateInTransition()
  let showVoice = chatStatesCanUseVoice() && get_option_voicechat()
  let voiceTalkers = showVoice ? getVoiceChatTalkers().filter(@(name) name != null) : const []
  let canInvite = g_squad_manager.canInviteMember()
  let canOpenInvites = squadInviteListWnd.canOpen()
  let operation = getSquadLeaderOperation()
  let canSwitchReady = g_squad_manager.canSwitchReadyness() && operation == null
  squadWidgetView.set({
    isShown = isInTransition || canInvite || g_squad_manager.isInSquad()
    isInTransition
    showVoice
    showCrossplay = crossplayModule.needShowCrossPlayInfo()
    members = (leader == null ? others : [leader].extend(others)).map(mkMemberView)
    voiceTalkers
    clanTalkers = showVoice && !g_squad_manager.isInSquad() && myClanInfo.get()?.members != null ? voiceTalkers : null
    hasTitle = g_squad_manager.canManageSquad() && g_squad_manager.getMembers().len() < SQUAD_MEMBERS_TO_HIDE_TITLE
    readyText = !canSwitchReady ? null
      : loc(g_squad_manager.isMeReady() ? "multiplayer/btnNotReady" : "mainmenu/btnReady")
    canInvite
    isInviteEnabled = ps4_is_ugc_enabled() && ps4_is_chat_enabled()
    worldWarTooltip = operation == null || operation.id == wwGetOperationId() ? null
      : " ".concat(loc("worldwar/squadLeaderInOperation"), loc("ui/quotes", { text = operation.getNameText() }))
    canOpenInvites
    hasNewApplications = g_squad_manager.getHasNewApplication()
    canLeave = g_squad_manager.canLeaveSquad()
  })
  let sizes = g_squad_manager.getSquadSizesList()
  let maxSize = g_squad_manager.getMaxSquadSize()
  let mkInviteView = @(m) { uid = m.uid, avatar = getGcAvatar(m.pilotIcon) }
  let sizesView = !g_squad_manager.canChangeSquadSize(false) ? null : {
    texts = sizes.map(@(s) "".concat(s.value, loc("ui/comma"), loc($"squadSize/{s.name}")))
    idx = sizes.findindex(@(s) s.value == maxSize) ?? 0
    isEnabled = g_squad_manager.canChangeSquadSize()
  }
  let oldSizes = squadInvitesView.get()?.sizes
  let invitesView = {
    invites = g_squad_manager.getInvitedPlayers().values().map(mkInviteView)
    applications = g_squad_manager.getApplicationsToSquad().values().map(mkInviteView)
    
    sizes = isEqual(sizesView, oldSizes) ? oldSizes : sizesView
    receiveApplications = { value = g_squad_manager.isApplicationsEnabled(),
      isEnabled = g_squad_manager.canChangeReceiveApplications() }
  }
  
  if (!isEqual(invitesView, squadInvitesView.get()))
    squadInvitesView.set(invitesView)
}

let isVoiceOfView = @(uid) g_squad_manager.getMemberData(uid) != null || is_in_my_clan(null, uid)

let requestUpdate = @(_ = null) deferOnce(updateSquadWidgetView)

addListenersWithoutEnv({
  SquadSetReady = requestUpdate
  SquadDataUpdated = requestUpdate
  SquadStatusChanged = requestUpdate
  SquadSizeChanged = requestUpdate
  QueueChangeState = requestUpdate
  MyStatsUpdated = requestUpdate
  VoiceChatOptionUpdated = requestUpdate
  VoiceChatStatusUpdated = @(p) isVoiceOfView(p?.uid ?? "") ? requestUpdate() : null
  SquadHasNewApplications = requestUpdate
  SquadInvitesChanged = requestUpdate
  SquadApplicationsChanged = requestUpdate
  SquadPropertiesChanged = requestUpdate
  OperationInfoUpdated = requestUpdate
  WWGlobalStatusChanged = requestUpdate
})
isInMenu.subscribe(requestUpdate)
myClanInfo.subscribe(requestUpdate)

function publishMemberCard(uid) {
  let contact = getContact(uid)
  squadMemberCard.set(contact == null ? null : { uid, view = getContactTooltipView(contact) })
}

function openMemberMenu(member, pos) {
  if (member != null)
    showMenu(null, null, { playerName = member.name, uid = member.uid, clanTag = member.clanTag, squadMemberData = member,
      position = pos })
}

let findInvite = @(uid) g_squad_manager.getInvitedPlayers()?[uid] ?? g_squad_manager.getApplicationsToSquad()?[uid]

function setReceiveApplications(value) {
  if (value == g_squad_manager.isApplicationsEnabled())
    return
  g_squad_manager.enableApplications(value)
  
  requestUpdate()
  if (!g_squad_manager.isApplicationsEnabled() && g_squad_manager.getApplicationsToSquad().len() > 0)
    getGamercardOwner()?.msgBox("denyAllMembershipApplications", loc("squad/ConfirmDenyApplications"),
      [["yes", @() g_squad_manager.denyAllAplication()], ["no", @() null]], "no")
}

function setSquadSize(idx) {
  let size = g_squad_manager.getSquadSizesList()?[idx]
  if (size != null)
    g_squad_manager.setSquadSize(size.value)
}

function askLeaveSquad() {
  if (g_squad_manager.isInSquad())
    getGamercardOwner()?.msgBox("leave_squad", loc("squad/ask/leave"),
      [["yes", @() g_squad_manager.leaveSquad()], ["no", @() null]], "yes", { cancel_fn = @() null })
}

function joinLeaderOperation() {
  let id = getSquadLeaderOperation()?.id
  if (id != null && id != wwGetOperationId())
    defer(@() joinOperationById(id, g_squad_manager.getWwOperationCountry()))
}


let squadActions = {
  memberCard = @(p) publishMemberCard(p.uid)
  memberMenu = @(p) openMemberMenu(g_squad_manager.getMemberData(p.uid), p?.pos)
  inviteMenu = @(p) openMemberMenu(findInvite(p.uid), p?.pos)
  invite = @(_) openSearchSquadPlayer()
  ready = @(_) wwGetOperationId() < 0 ? g_squad_manager.setReadyFlag() : null
  leave = @(_) askLeaveSquad()
  worldWar = @(_) joinLeaderOperation()
  invitesSeen = @(_) g_squad_manager.markAllApplicationsSeen()
  squadSize = @(p) setSquadSize(p.idx)
  receiveApplications = @(p) setReceiveApplications(p.value)
}

eventbus_subscribe("squadWidget.action", @(p) squadActions?[p.action](p))

requestUpdate()

return {}
