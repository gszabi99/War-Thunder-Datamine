





from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "sound_wt" import playSound
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, textArea
from "%rGui/components/avatar.nut" import mkAvatarImage
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/popupMenu.nut" import mkPopupMenuArrow
from "%rGui/squads/squadPlayerCard.nut" import onPlayerCardHover
from "%appGlobals/squads/squadWidgetState.nut" import squadInvitesView
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/modalPopupWnd.nut" as modalPopupWnd
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const POPUP_UID = "squadInvites"
const MAX_COLUMNS = 5

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let dpPx = cssConst("dp")
let blockGap = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let optionsW = px("0.35@sf")
let comboSize = freeze([optionsW, cssConst("buttonHeight")])
let headerMargin = freeze([blockGap, 0, 0, 0])

let headerPos = freeze([px("0.01@sf"), 0])

let textRowH = calc_str_box("A", { font = fontNormal })[1] + 2
let itemSize = cssConst("mIco")
let avatarSize = itemSize - cssConst("squadInvitesWidgetPadding")

let avatarFrame = freeze({ pos = [-dpPx, -dpPx], size = avatarSize + 2 * dpPx, rendObj = ROBJ_FRAME,
  color = 0xFF000000, borderWidth = dpPx })

let sendAction = @(action, params = {}) eventbus_send("squadWidget.action", { ...params, action })
let closeSquadInvitesPopup = @() modalPopupWnd.remove(POPUP_UID)

function mkPlayer(player) {
  let { uid, avatar } = player
  let key = $"squadInvite{uid}"
  let onHover = @(on) onPlayerCardHover(uid, key, on)
  return {
    key
    size = itemSize
    behavior = Behaviors.Button
    function onClick() {
      playSound("click")
      let box = gui_scene.getCompAABBbyKey(key)
      sendAction("inviteMenu", { uid, pos = box == null ? null : [box.l, box.t] })
    }
    onHover
    onDetach = @() onHover(false)
    children = { size = avatarSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
      children = [mkAvatarImage(avatar, avatarSize), avatarFrame] }
  }
}

let mkHeader = @(locId) { size = [SIZE_TO_CONTENT, textRowH], margin = headerMargin, pos = headerPos, hplace = ALIGN_CENTER,
  children = mkText(loc(locId), fontNormal, cssColors.activeTextColor) }

function mkPlayersList(field, locId) {
  let playersW = Computed(@() squadInvitesView.get()[field])
  let header = mkHeader(locId)
  return function() {
    let players = playersW.get()
    if (players.len() == 0)
      return { watch = playersW }
    let rows = (players.len() + MAX_COLUMNS - 1) / MAX_COLUMNS
    let columns = (players.len() + rows - 1) / rows
    return {
      watch = playersW
      hplace = ALIGN_CENTER
      flow = FLOW_VERTICAL
      children = [
        header
        {
          hplace = ALIGN_CENTER
          flow = FLOW_VERTICAL
          children = array(rows).map(@(_, row) {
            hplace = ALIGN_CENTER
            flow = FLOW_HORIZONTAL
            children = players.slice(row * columns, (row + 1) * columns).map(mkPlayer)
          })
        }
      ]
    }
  }
}

function mkSizeOption() {
  let sizesW = Computed(@() squadInvitesView.get()?.sizes)
  let idxW = Computed(@() sizesW.get()?.idx)
  let isEnabledW = Computed(@() sizesW.get()?.isEnabled)
  let title = { size = [SIZE_TO_CONTENT, textRowH], hplace = ALIGN_CENTER,
    children = mkText(loc("options/squadSize"), fontNormal, cssColors.activeTextColor) }
  let hint = textArea(loc("guiHints/squadSize"), fontSmall, cssColors.commonTextColor,
    const { size = FLEX_H, halign = ALIGN_CENTER })
  return @() sizesW.get() == null ? { watch = sizesW } : {
    watch = sizesW
    size = [optionsW, SIZE_TO_CONTENT]
    padding = [0, 0, blockGap, 0]
    flow = FLOW_VERTICAL
    gap = blockGap
    children = [
      title
      
      comboBox({ id = "squad_size_option", options = sizesW.get().texts.map(@(text) { text }),
        hotkey = sizesW.get().isEnabled ? "J:X" : null, isEnabled = isEnabledW }, idxW,
        @(_, idx) sendAction("squadSize", { idx }), comboSize)
      hint
    ]
  }
}

function mkReceiveApplications() {
  let valueW = Computed(@() squadInvitesView.get().receiveApplications.value)
  let isEnabledW = Computed(@() squadInvitesView.get().receiveApplications.isEnabled)
  let checkbox = mkFormCheckbox({ id = "receive_applications", text = loc("squad/receiveApplications"),
    isEnabled = isEnabledW, hotkey = "J:Y", font = fontNormal, color = cssColors.commonMenuButtonColor },
    valueW, @(_, value) sendAction("receiveApplications", { value }))
  return { size = FLEX_H, children = checkbox }
}

let markSeen = @(_ = null) sendAction("invitesSeen")

function mkPopup(isAbove) {
  return {
    uid = POPUP_UID
    popupBg = const { blockControls = true }
    popupValign = isAbove ? ALIGN_BOTTOM : ALIGN_TOP
    rendObj = ROBJ_SOLID
    color = cssColors.frameBackgroundColor
    hotkeys = [[$"^{JB.B}", closeSquadInvitesPopup]]
    function onAttach() {
      squadInvitesView.subscribe(markSeen)
      markSeen()
    }
    onDetach = @() squadInvitesView.unsubscribe(markSeen)
    children = [
      {
        padding = framePadding
        flow = FLOW_VERTICAL
        children = [
          mkSizeOption()
          mkReceiveApplications()
          mkPlayersList("invites", "squad/invitedPlayers")
          mkPlayersList("applications", "squad/applications")
        ]
      }
      
      { size = FLEX, rendObj = ROBJ_FRAME, color = cssColors.frameBorderColor, borderWidth = dpPx }
      mkPopupMenuArrow(isAbove)
    ]
  }
}


function openSquadInvitesPopup(box) {
  if (box != null)
    modalPopupWnd.add(box, mkPopup(box.t > sh(100) - box.b))
}

return freeze({ openSquadInvitesPopup, closeSquadInvitesPopup })
