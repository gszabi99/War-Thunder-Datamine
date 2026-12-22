







from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "sound_wt" import playSound
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import pictureName, mkText, mkIconPicture
from "%rGui/components/avatar.nut" import mkAvatarImage
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/commonBg.nut" import commonBg, winkAnimations
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/squads/squadWidgetState.nut" import squadWidgetView
from "%rGui/squads/squadPlayerCard.nut" import onPlayerCardHover
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/teamColors.nut" as teamColors
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/squads/squadInvitesPopup.nut" import openSquadInvitesPopup, closeSquadInvitesPopup

let fontTiny = fontsState.get("tiny")
let fontSmall = fontsState.get("small")
let btnH = cssConst("bigButtonHeight")
let btnW = cssConst("buttonCloseHeight")
let textPad = cssConst("bigButtonTextPadding")
let blockGap = cssConst("blockInterval")
let glowSize = roundPx(1.1 * btnH)

const SQUAD_IMG_COLOR = 0x00A0A0A0
let dIco = cssConst("dIco")
let sIco = cssConst("sIco")
let dpPx = cssConst("dp")
let slotSize = freeze([dIco + sIco + 3 * cssConst("buttonImgPadding") + 2 * dpPx, cssConst("bigButtonHeight")])
let rowSize = freeze([FLEX, cssConst("cIco")])

let avatarPos = freeze([cssConst("buttonImgPadding"), (cssConst("cIco") - dIco) / 2])
let statusSize = cssConst("squadMemberStatusSize")
let leaderSize = cssConst("squadMemberLeaderStatusSize")
let crossplaySize = cssConst("squadMemberCrossPlaySize")
let voipSize = freeze([px("(5@sf/@pf) \\1 * 2"), px("(7@sf/@pf) \\1 * 2")])
let flagSize = freeze([sIco, roundPx(0.66 * sIco)])
let stateMargin = freeze([0, 0, 0, 2 * dpPx])
let rowMargin = freeze([0, px("2@buttonTextPadding"), 0, 0])

const NOT_READY_COLOR = 0xFFFF7E00
const LEADER_COLOR = 0xFFFDCF17
let statusColors = freeze({
  offline = cssColors.voiceChatIconMuteColor
  ready = cssColors.voiceChatIconActiveColor
  notReady = NOT_READY_COLOR
  leader = LEADER_COLOR
})


let avatarFrame = freeze({ pos = [-dpPx, -dpPx], size = dIco + 2 * dpPx, rendObj = ROBJ_FRAME, color = 0xFF000000,
  borderWidth = dpPx })

let sendAction = @(action, uid = null, pos = null) eventbus_send("squadWidget.action", { action, uid, pos })
let focusedUid = Watched(null)

let mkMemberHover = @(uid, key) function(on) {
  if (on)
    focusedUid.set(uid)
  else
    focusedUid.set(focusedUid.get() == uid ? null : focusedUid.get())
  onPlayerCardHover(uid, key, on)
}


function mkNickBubble(uid, name, nickBg) {
  let bubble = { pos = [0, -blockGap], hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM,
    children = [...nickBg, mkText(name, fontTiny, cssColors.activeTextColor, { margin = blockGap })] }
  return @() {
    watch = [focusedUid, showConsoleButtons]
    size = const [FLEX, 0]
    children = focusedUid.get() != uid || !showConsoleButtons.get() || name == "" ? null : bubble
  }
}

function mkHeroLines(color) {
  let line = { size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color }
  return { size = FLEX, children = [line.__merge({ pos = [0, -dpPx] }), line.__merge({ pos = [0, dpPx], vplace = ALIGN_BOTTOM })] }
}

function mkStateMarks(member, view, pics) {
  let { status, isTalking, hasCrossplay } = member
  let isLeader = status == "leader"
  let markSize = isLeader ? leaderSize : statusSize
  let mark = { size = markSize, rendObj = ROBJ_IMAGE, image = isLeader ? pics.leader : pics.status,
    color = statusColors?[status] ?? statusColors.offline }
  return {
    minHeight = ph(50)
    flow = FLOW_HORIZONTAL
    children = [
      !view.showCrossplay ? mark : {
        size = crossplaySize
        children = [
          { size = FLEX, rendObj = ROBJ_IMAGE, image = pics.crossplay,
            color = hasCrossplay ? 0xFFFFFFFF : cssColors.imageNotSelectedColor }
          mark.__merge({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
        ]
      }
      !view.showVoice ? null : { size = voipSize, margin = stateMargin, rendObj = ROBJ_IMAGE, image = pics.voip,
        color = isTalking ? cssColors.voiceChatIconActiveColor : cssColors.voiceChatIconMuteColor }
    ]
  }
}

function mkMember(member, view, pics, spinner, heroColor, skipDirPadNav, nickBg) {
  let { uid, avatar, countryIcon, isMe, isWaiting, name = "" } = member
  let key = $"squadMember{uid}"
  let onHover = mkMemberHover(uid, key)
  return {
    key
    size = slotSize
    behavior = Behaviors.Button
    skipDirPadNav
    function onClick() {
      playSound("click")
      
      let box = gui_scene.getCompAABBbyKey(key)
      sendAction("memberMenu", uid, box == null ? null : [box.l, box.t])
    }
    onHover
    onDetach = @() onHover(false)
    children = [
      mkNickBubble(uid, name, nickBg)
      isMe ? mkHeroLines(heroColor) : null
      {
        size = rowSize
        vplace = ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        children = [
          { size = dIco, pos = avatarPos, children = [mkAvatarImage(avatar, dIco), avatarFrame] }
          isWaiting ? null : {
            size = FLEX_V
            margin = stateMargin
            flow = FLOW_VERTICAL
            children = [
              mkStateMarks(member, view, pics)
              countryIcon == "" ? null
                : { size = flagSize, rendObj = ROBJ_IMAGE, image = Picture(pictureName(countryIcon)), keepAspect = KEEP_ASPECT_FIT }
            ]
          }
        ]
      }
      isWaiting ? spinner : null
    ]
  }
}



function mkSquadButton(p, skipDirPadNav) {
  let { key, action = null, onBox = null, content, tooltip = null, width = btnW, isActiveW = null, onRemove = null } = p
  let sf = Watched(0)
  let onElemState = tooltip == null ? @(s) sf.set(s) : withHint(sf, key, tooltip)
  let hideHint = tooltip == null ? null : tooltipDetach(sf, key)
  function onClick() {
    playSound("click")
    if (onBox != null)
      onBox(gui_scene.getCompAABBbyKey(key))
    else
      sendAction(action)
  }
  function onDetach() {
    hideHint?()
    sf.set(0)
    onRemove?()
  }
  return function() {
    let flags = sf.get()
    let isActive = isActiveW?.get() ?? true
    return {
      watch = [sf, isActiveW]
      key
      size = [width, btnH]
      behavior = Behaviors.Button
      skipDirPadNav
      onElemState
      onDetach
      onClick = isActive ? onClick : null
      rendObj = ROBJ_SOLID
      
      color = !isActive ? cssColors.menuButtonColorDisabled
        : (flags & S_ACTIVE) != 0 ? cssColors.menuButtonColorPushed
        : (flags & S_HOVER) != 0 ? cssColors.menuButtonColorHover
        : 0
      children = content(flags)
    }
  }
}

function mkSquadImage(image, color = SQUAD_IMG_COLOR) {
  let pic = mkIconPicture(image, dIco)
  let pos = [roundPx(0.5 * (btnW - dIco)), roundPx(0.5 * (btnH - dIco))]
  return @(sf) { size = dIco, pos, rendObj = ROBJ_IMAGE, image = pic,
    keepAspect = KEEP_ASPECT_FIT, color = (sf & S_HOVER) != 0 ? 0xFFFFFFFF : color }
}

let squadTextColor = @(sf) (sf & S_HOVER) != 0 ? cssColors.menuButtonTextColorHover : cssColors.menuButtonTextColor

function mkSquadButtons(skipDirPadNav) {
  let title = loc("squad/title")
  let titleY = roundPx(0.5 * (btnH - calc_str_box(title, { font = fontSmall })[1]))
  let readyTexts = [loc("mainmenu/btnReady"), loc("multiplayer/btnNotReady")]
  
  let readyW = readyTexts.reduce(@(res, t) max(res, calc_str_box(t, { font = fontSmall })[0]), 0) + 2 * textPad
  let readyTextW = Computed(@() squadWidgetView.get()?.readyText ?? "")
  let invitesImage = mkSquadImage("#ui/gameuiskin#lb_members_cnt.svg", cssColors.gray)
  let plusImage = mkSquadImage("#ui/gameuiskin#btn_inc.svg")
  let leaveImage = mkSquadImage("#ui/gameuiskin#btn_close.svg")
  let hasNewW = Computed(@() squadWidgetView.get()?.hasNewApplications ?? false)
  let glow = { size = glowSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
    image = Picture("ui/gameuiskin#mail_new_glow"), color = cssColors.textureGlowColor, animations = winkAnimations }
  let mk = @(p) mkSquadButton(p, skipDirPadNav)
  return {
    title = { pos = [0, titleY], vplace = ALIGN_TOP, margin = [0, cssConst("buttonTextPadding"), 0, 0],
      children = mkText(title, fontSmall, cssColors.activeTextColor) }
    ready = mk({ key = "btn_squad_ready", action = "ready", width = readyW,
      function content(sf) {
        let color = squadTextColor(sf)
        return @() { watch = readyTextW, size = FLEX, halign = ALIGN_CENTER, valign = ALIGN_CENTER,
          children = mkText(readyTextW.get(), fontSmall, color) }
      } })
    invite = mk({ key = "btn_squadPlus", action = "invite", content = plusImage,
      tooltip = @() loc("contacts/invite"), isActiveW = Computed(@() squadWidgetView.get()?.isInviteEnabled ?? true) })
    worldWar = mk({ key = "btn_world_war", action = "worldWar", tooltip = @() squadWidgetView.get()?.worldWarTooltip,
      content = @(sf) { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
        children = mkText(loc("icon/worldWar"), fontsState.get("bigBold"), squadTextColor(sf)) } })
    
    invites = mk({ key = "btn_squadInvites", onBox = openSquadInvitesPopup, onRemove = closeSquadInvitesPopup,
      tooltip = @() loc("squad/invited_players"),
      content = @(sf) @() { watch = hasNewW, size = FLEX, children = [hasNewW.get() ? glow : null, invitesImage(sf)] } })
    leave = mk({ key = "btn_squadLeave", action = "leave", content = leaveImage,
      tooltip = @() loc("squadAction/leave") })
  }
}

function mkSquadWidget(skipDirPadNav) {
  let pics = {
    status = Picture($"ui/gameuiskin#squad_status.svg:{statusSize}:{statusSize}:P")
    leader = Picture($"ui/gameuiskin#squad_leader_star.svg:{leaderSize}:{leaderSize}:P")
    crossplay = Picture($"ui/gameuiskin#cross_play_icon.svg:{crossplaySize}:{crossplaySize}:P")
    voip = Picture($"ui/gameuiskin#voip_status.svg:{voipSize[0]}:{voipSize[1]}:P")
  }
  let spinner = mkSpinner({ height = dIco }).__update({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  
  let squadSpinner = mkSpinner({ height = cssConst("gamercardHeight") - px("6@sf/@pf") })
  let buttons = mkSquadButtons(skipDirPadNav)
  let nickBg = commonBg({ image = "#ui/gameuiskin#block_bg_rounded_gray", repeat = "expand", position = "2" })
  return function() {
    let view = squadWidgetView.get()
    let heroColor = teamColors.get().hudColorHero
    return {
      watch = [squadWidgetView, teamColors]
      margin = rowMargin
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = !view.isShown ? null
        : [
            view?.hasTitle ? buttons.title : null
            view?.readyText != null ? buttons.ready : null
            view?.canInvite ? buttons.invite : null
            view?.worldWarTooltip != null ? buttons.worldWar : null
            view.isInTransition ? squadSpinner : null
          ]
          .extend(view.members.map(@(m) mkMember(m, view, pics, spinner, heroColor, skipDirPadNav, nickBg)))
          .append(view?.canOpenInvites ? buttons.invites : null, view?.canLeave ? buttons.leave : null)
    }
  }
}

return freeze({ mkSquadWidget })
