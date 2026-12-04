
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/invites/invitesScreenState.nut" import battleInvitesId, invitesScreen
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "eventbus" import eventbus_send
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/chat/battleSquadVoiceChat.nut" as battleSquadVoiceChat
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const LIST_KEY = "invites_list"

let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let iconSize = cssConst("cIco")
let btnH = cssConst("buttonHeight")
let imgMargin = cssConst("buttonImgMargin")
let textPad = cssConst("buttonTextPadding")
let padImgGap = px("2*@sf/@pf_outdated")
let textGap = px("0.01@scrn_tgt")
let wndSize = px("0.7@sf")
let wndPos = freeze([(sw(100) - wndSize) / 2,
  objPx("1@centeredWndTopPosUnderLogo", { pw = sw(100), ph = sh(100), w = wndSize, h = wndSize })])
let disabledW = Watched(false)

let rows = Computed(@() invitesScreen.get().rows)
let hasMore = Computed(@() invitesScreen.get().hasMore)
let hasInvites = Computed(@() invitesScreen.get().hasInvites)
let isAutoClose = Computed(@() invitesScreen.get().isAutoClose)
let search = Computed(@() invitesScreen.get().search)
let selectedIdx = Watched(0)
let lastRowIdx = @() rows.get().len() + (hasMore.get() ? 1 : 0) - 1
rows.subscribe(@(_) selectedIdx.set(clamp(selectedIdx.get(), 0, max(0, lastRowIdx()))))
let scrollOffsY = Watched(0)
search.subscribe(@(_) scrollOffsY.set(0))
let listContentH = Watched(0)
let listAreaH = Watched(0)

let rowKey = @(idx) $"invite_row_{idx}"
let nameKey = @(uid) $"invite_name_{uid}"


let mkTextArea = @(text, color, ovr = {}, boxOvr = {}) text == "" ? null : {
  size = FLEX_H
  padding = const [1, 0]
  children = {
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text
    font = fontNormal
    color
    colorTable = cssColorTable
    lineSpacing = 2
    parSpacing = 2
  }.__update(ovr)
}.__update(boxOvr)


let psnTextOvr = @(text) text.indexof(PSN_ICON) == null ? {}
  : { text = psnIconToEmbed(text), embed = mkPsnIconEmbed(fontNormal) }

let mkIcon = @(image, ovr = {}) (image ?? "") == "" ? null
  : { size = iconSize, rendObj = ROBJ_IMAGE, image = Picture(pictureName(image)), keepAspect = KEEP_ASPECT_FIT }.__update(ovr)


function mkRowButton(id, image, hotkey, tooltipLocId, isEnabled, isSelectedW, onClick) {
  let icon = mkIcon(image, { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  
  let imgAfterPad = { pos = [btnH + padImgGap - textPad, 0], size = [btnH - 2 * padImgGap, FLEX], children = icon }
  let padImg = mkImageCompByDargKey(hotkey, null,
    { height = btnH, pos = [imgMargin - textPad, 0], vplace = ALIGN_CENTER })
  let withPadImg = [padImg, imgAfterPad]
  let content = @(_, _, _) @() {
    watch = [isSelectedW, showConsoleButtons]
    size = [2 * btnH - 2 * textPad, FLEX]
    children = isSelectedW.get() && showConsoleButtons.get() ? withPadImg : icon
  }
  return button({ id, size = [2 * btnH, btnH], minWidth = btnH, isEnabled, canClickDisabled = true, content,
    tooltip = @() loc(tooltipLocId) }, onClick)
}

function scrollToRow(idx) {
  let row = gui_scene.getCompAABBbyKey(rowKey(idx))
  let view = gui_scene.getCompAABBbyKey(LIST_KEY)
  if (row == null || view == null)
    return
  let offset = row.b > view.b ? scrollOffsY.get() + row.b - view.b
    : row.t < view.t ? scrollOffsY.get() - (view.t - row.t)
    : scrollOffsY.get()
  
  scrollOffsY.set(clamp(offset, 0, max(0, listContentH.get() - listAreaH.get())))
}

let curUid = @() rows.get()?[selectedIdx.get()].uid


function selectRow(idx, sendAction) {
  if (idx == selectedIdx.get())
    return
  selectedIdx.set(idx)
  if (idx >= rows.get().len())
    sendAction("more")
  if (showConsoleButtons.get())
    moveCursorToKey(rowKey(idx))
  gui_scene.resetTimeout(0.05, @() scrollToRow(idx), LIST_KEY)
}

function stepSelection(dir, sendAction) {
  if (lastRowIdx() >= 0)
    selectRow(clamp(selectedIdx.get() + dir, 0, lastRowIdx()), sendAction)
}

function showSelectedInviterMenu(sendAction) {
  let row = rows.get()?[selectedIdx.get()]
  if (row?.inviterName == null)
    return
  let rect = gui_scene.getCompAABBbyKey(nameKey(row.uid))
  sendAction("inviter", { uid = row.uid, pos = rect == null ? null : [rect.r, rect.t] })
}

function mkInviterName(row, isSelectedW, sendAction) {
  let sf = Watched(0)
  let onClick = @() sendAction("inviter", { uid = row.uid })
  let padImg = mkImageCompByDargKey("J:Y", null, { height = iconSize, margin = [0, textGap, 0, 0] })
  let nameOvr = psnTextOvr(row.inviterName)
  return @() {
    watch = [sf, isSelectedW, showConsoleButtons]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      isSelectedW.get() && showConsoleButtons.get() ? padImg : null
      {
        key = nameKey(row.uid)
        padding = const [1, 0]
        behavior = Behaviors.Button
        onElemState = @(s) sf.set(s)
        onClick
        skipDirPadNav = true
        children = {
          rendObj = ROBJ_TEXTAREA
          behavior = Behaviors.TextArea
          text = row.inviterName
          font = fontNormal
          color = (sf.get() & S_HOVER) != 0 ? cssColors.hoverTextColor : cssColors.userlogColoredText
        }.__update(nameOvr)
      }
    ]
  }
}


function mkRow(row, idx, sendAction) {
  let sf = Watched(0)
  let isSelectedW = Computed(@() selectedIdx.get() == idx)
  let isMore = row == null
  let inviterNameComp = row?.inviterName == null ? null : mkInviterName(row, isSelectedW, sendAction)
  let { uid = null, icon = "", text = loc("mainmenu/showMore"), restrictions = "", hasRestrictions = false } = row
  let buttons = isMore ? null : {
    vplace = ALIGN_BOTTOM
    flow = FLOW_HORIZONTAL
    children = [
      mkRowButton($"invite_accept_{uid}", "#ui/gameuiskin#favorite", "J:X", "invite/accept",
        hasRestrictions ? disabledW : null, isSelectedW, @() sendAction("accept", { uid }))
      mkRowButton($"invite_reject_{uid}", "#ui/gameuiskin#icon_primary_fail.svg", "J:LB", "invite/reject",
        null, isSelectedW, @() sendAction("reject", { uid }))
    ]
  }
  let children = [
    {
      size = FLEX_H
      padding = [0, framePadding, framePadding, 0]
      flow = FLOW_VERTICAL
      children = [
        inviterNameComp
        {
          size = FLEX_H
          flow = FLOW_HORIZONTAL
          children = [
            mkIcon(icon)
            mkTextArea(text, cssColors.activeTextColor, psnTextOvr(text), { margin = [0, 0, 0, textGap] })
          ]
        }
        mkTextArea(restrictions, cssColors.warningTextColor, {}, { padding = [1, 0, 1, iconSize + textGap] })
      ]
    }
    buttons
  ]
  return function() {
    let isSelected = isSelectedW.get()
    let isHover = (sf.get() & S_HOVER) != 0
    return {
      watch = [isSelectedW, sf]
      key = rowKey(idx)
      size = FLEX_H
      margin = [blockInterval, 0, 0, 0]
      
      padding = [framePadding, 0, 0, framePadding]
      rendObj = ROBJ_BOX
      fillColor = isSelected ? cssColors.listboxSelOptionColor
        : isHover ? cssColors.frameDarkHoverBgColor
        : cssColors.bottomBarBackgroundColor
      borderColor = cssColors.expandableFocusBorderColor
      borderWidth = isSelected ? dpPx : 0
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onClick = @() selectRow(idx, sendAction)
      onDoubleClick = isMore ? null : @() sendAction("accept", { uid })
      skipDirPadNav = true
      flow = FLOW_HORIZONTAL
      children
    }
  }
}

let mkList = @(sendAction) @(listW, _offset, _viewH) @() {
  watch = [rows, hasMore]
  size = [listW, SIZE_TO_CONTENT]
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) listContentH.set(elem.getHeight())
  children = rows.get().map(@(r, i) mkRow(r, i, sendAction)) 
    .append(hasMore.get() ? mkRow(null, rows.get().len(), sendAction) : null) 
}

let listW = wndSize - 2 * framePadding
function mkListArea(sendAction) {
  let list = mkList(sendAction)
  let hotkeys = [
    ["^J:D.Down | Down", @() stepSelection(1, sendAction)],
    ["^J:D.Up | Up", @() stepSelection(-1, sendAction)],
    ["^J:X", @() sendAction("accept", { uid = curUid() })],
    ["^J:LB", @() sendAction("reject", { uid = curUid() })],
    ["^J:Y", @() showSelectedInviterMenu(sendAction)]
  ]
  return @() {
    watch = listAreaH
    key = LIST_KEY
    size = FLEX
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) listAreaH.set(elem.getHeight())
    hotkeys
    children = listAreaH.get() <= 0 ? null
      : scrollBox({ size = [listW, listAreaH.get()], contentHeight = listContentH, scrollOffsY }, list)
  }
}


function mkContent(sendAction) {
  let searchBox = editBox({ id = "invites_search", editHint = loc("contacts/search_placeholder") },
    search, @(_, value) sendAction("search", { value }))
  let noInvitesText = mkTextArea(loc("invite/noNewInvites"), cssColors.commonTextColor,
    { key = "invites_empty", halign = ALIGN_CENTER }, { vplace = ALIGN_CENTER })
  let listContent = [searchBox, mkListArea(sendAction)]
  
  return @() {
    watch = hasInvites
    size = FLEX
    flow = hasInvites.get() ? FLOW_VERTICAL : null
    children = hasInvites.get() ? listContent : noInvitesText
  }
}

function onWndAttach() {
  scrollOffsY.set(0)
  selectedIdx.set(0)
  if (showConsoleButtons.get())
    moveCursorToKey(rowKey(selectedIdx.get()))
}

let mkInvitesWnd = @(sendAction) wndNavFrame({
  title = loc("mainmenu/invites")
  width = wndSize
  height = wndSize
  pos = wndPos
  onClose = @() sendAction("goBack")
  onBackdropClick = @() sendAction("goBack")
  closeHotkey = ""
  content = { size = FLEX, onAttach = onWndAttach, children = mkContent(sendAction) }
  navLeft = [mkFormCheckbox({ id = "auto_close", text = loc("invite/closeWndOnAccept"), width = SIZE_TO_CONTENT,
      font = fontNormal },
    isAutoClose, @(_, value) sendAction("autoClose", { value }))]
})

const WND_KEY = "battleInvites"

battleInvitesId.subscribe(function(id) {
  if (id == null)
    return removeModalWindow(WND_KEY)
  let send = @(action, params = {}) eventbus_send("invites.action", { ...params, action, id })
  let sendAction = @(action, params = {}) battleInvitesId.get() == id && !hasDaguiModalOverBattle.get()
    ? send(action, params) : null
  addModalWindow({
    key = WND_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    onDetach = @() send("drop")
    children = [mkInvitesWnd(sendAction), battleSquadVoiceChat, mkBattleCloseKeys(@() sendAction("back"))]
  })
})

return mkInvitesWnd
