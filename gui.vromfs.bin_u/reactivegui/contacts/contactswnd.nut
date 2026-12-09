
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import pictureName, mulAlpha
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/avatar.nut" import mkAvatarImage
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%rGui/components/contactTooltip.nut" import mkContactTooltip
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip, isPadLastUsed
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%appGlobals/contacts/contactsScreenState.nut" import contactsScreen, contactItems, contactItemW, battleContactsId
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "eventbus" import eventbus_send, eventbus_subscribe
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/moveResize.nut" as mkMoveResize
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let sIco = cssConst("sIco")
let cIco = cssConst("cIco")
let btnH = cssConst("buttonHeight")
let groupH = cssConst("groupHeight")

let groupGap = cssConst("slideGroupMargin")
let rowH = px("0.04@scrn_tgt")
let smallBtnH = cssConst("smallButtonHeight")
let smallBtnMargin = cssConst("smallButtonMargin")
let presencePad = 6

let colorFactor = @(color, factor) mulAlpha(color, factor * factor / 255)
let totalTextColor = colorFactor(cssColors.commonTextColor, 180)

let textShift = freeze([0, 1])
let defW = px("0.30@sf")
let defH = px("0.66@scrn_tgt")
let defPos = freeze([px("0.5*(sw - 1@slotbarWidthFull) + 0.7@sf + 1*@sf/@pf_outdated"),
  px("sh - 1@shopBottomOffset - 1@buttonHeight - 0.66@scrn_tgt")])
let minWndSize = freeze([px("0.05@sf + 6 * (1@sIco + 10*@sf/@pf_outdated)"), px("30*@scrn_tgt/100.0")])
let maxWndSize = freeze([sw(60), sh(80)])

let groups = Computed(@() contactsScreen.get().groups)
let curGroup = Computed(@() contactsScreen.get().curGroup)
let rows = Computed(@() contactsScreen.get().rows)
let hasMore = Computed(@() contactsScreen.get().hasMore)
let totalText = Computed(@() contactsScreen.get().totalText)
let selectedIdx = Computed(@() contactsScreen.get().selectedIdx)
let searchEdit = Watched(contactsScreen.get().search)
let searchTitle = Computed(@() contactsScreen.get().searchTitle)
let searchState = Computed(@() contactsScreen.get().searchState)
let wndSizes = Computed(@() contactsScreen.get().wndSizes)
let hoveredUid = Watched(null)

let hoverKind = Watched(null)
let setHoverKind = @(kind, isHovered) isHovered ? hoverKind.set(kind)
  : hoverKind.get() == kind ? hoverKind.set(null)
  : null
let scrollOffsY = Watched(0)
let resetScroll = @(_) scrollOffsY.set(0)
contactsScreen.subscribe(function(state) {
  if (searchEdit.get() == state.search)
    return
  searchEdit.set(state.search)
  resetScroll(null)
})
curGroup.subscribe(resetScroll)
let listContentH = Watched(0)
let listAreaW = Watched(0)
let listAreaH = Watched(0)

let rowKey = @(idx) $"contact_row_{idx}"
let tooltipKey = @(uid) $"contactTooltip_{uid}"


function showHoveredTooltip(_) {
  let uid = hoveredUid.get()
  let view = contactItems.get()?[uid].tooltip
  if (view != null)
    showTooltip(mkContactTooltip(view, tooltipKey(uid)))
}
contactItems.subscribe(showHoveredTooltip)


function dropHoveredTooltip(_) {
  let uid = hoveredUid.get()
  if (uid == null)
    return
  hoveredUid.set(null)
  hideTooltip(tooltipKey(uid))
}
rows.subscribe(dropHoveredTooltip)

function onRowHover(tipKey, isHovered, sendAction) {
  setHoverKind("player", isHovered)
  if (isHovered) {
    hoveredUid.set(tipKey)
    sendAction("tooltip", { tipKey })
    return
  }
  if (hoveredUid.get() == tipKey)
    hoveredUid.set(null)
  hideTooltip(tooltipKey(tipKey))
}

let mkText = @(text, font, color, ovr = {}) {
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  text
  font
  color
  colorTable = cssColorTable
}.__update(ovr)

let mkIcon = @(image, size, ovr = {}) {
  size
  rendObj = ROBJ_IMAGE
  keepAspect = KEEP_ASPECT_FIT
  image = Picture($"{pictureName(image)}:{size}:{size}:K")
}.__update(ovr)

const buttonsOrder = [
  ["btn_friendCreateCustomNick", "#ui/gameuiskin#btn_change_nick.svg", "mainmenu/addCustomNick"],
  ["btn_friendAdd", "#ui/gameuiskin#btn_friend_add.svg", "contacts/friendlist/add"],
  ["btn_friendRemove", "#ui/gameuiskin#btn_friend_remove.svg", "contacts/friendlist/remove"],
  ["btn_wishlistShow", "#ui/gameuiskin#go_to_wishlist.svg", "mainmenu/go_to_wishlist"],
  ["btn_blacklistAdd", "#ui/gameuiskin#btn_blacklist_add.svg", "contacts/blacklist/add"],
  ["btn_blacklistRemove", "#ui/gameuiskin#btn_blacklist_remove.svg", "contacts/blacklist/remove"],
  ["btn_message", "#ui/gameuiskin#btn_send_private_message.svg", "contacts/message"],
  ["btn_squadInvite", "#ui/gameuiskin#btn_invite.svg", "contacts/invite"],
  ["btn_usercard", "#ui/gameuiskin#btn_usercard.svg", "mainmenu/btnProfile"],
  ["btn_ww_invite", null, "worldwar/inviteToOperation"]
]


function mkHoverButton(uid, id, image, tooltipLocId, buttonsW, sendAction) {
  let content = image == null
    ? @(_, _, color) mkText(loc("icon/worldWar"), fontSmall, color, { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
    : @(_, _, color) mkIcon(image, sIco, { color, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  return button({ id = $"{id}_{uid}", size = [smallBtnH, smallBtnH], minWidth = smallBtnH, margin = smallBtnMargin,
      content,
      tooltip = @() id == "btn_squadInvite" ? buttonsW.get()?.squadInviteTooltip ?? loc(tooltipLocId)
        : locByVendor(tooltipLocId) },
    @() sendAction("button", { uid, id }))
}

function mkHoverButtons(uid, sendAction) {
  let itemW = contactItemW(uid)
  let buttonsW = Computed(@() itemW.get()?.buttons)
  let buttonComps = buttonsOrder.map(@(b) [b[0], mkHoverButton(uid, b[0], b[1], b[2], buttonsW, sendAction)])
  return @() {
    watch = buttonsW
    pos = [-sIco, 0]
    hplace = ALIGN_RIGHT
    vplace = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    children = buttonsW.get() == null ? null
      : buttonComps.filter(@(b) buttonsW.get()?[b[0]] ?? false).map(@(b) b[1])
  }
}


let mkRowTexts = @(name, presenceText, presenceAlpha) {
  margin = [0, 0, 0, blockInterval]
  pos = textShift
  vplace = ALIGN_CENTER
  flow = FLOW_VERTICAL
  children = [
    {
      padding = const [1, 0]
      children = mkText(name, fontSmall, cssColors.commonTextColor, name.indexof(PSN_ICON) == null ? {}
        : { text = psnIconToEmbed(name), embed = mkPsnIconEmbed(fontSmall) })
    }
    
    presenceText == "" ? null : {
      padding = [1, 0, 1, presencePad]
      children = mkText(presenceText, fontSmall, cssColors.commonTextColor,
        { opacity = presenceAlpha * presenceAlpha / 65025.0 })
    }
  ]
}


function mkRow(row, idx, sendAction) {
  let sf = Watched(0)
  let isMore = row == null
  let { uid = null, name = loc("mainmenu/showMore"), presenceText = "", presenceAlpha = 255,
    statusIcon = "", statusColor = "", avatar = null } = row
  let tipKey = row?.tipKey ?? uid
  let isSelectedW = Computed(@() selectedIdx.get() == idx)
  let statusImg = statusIcon == "" ? null
    : mkIcon(statusIcon, sIco, { hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, color = cssColorToInt(statusColor) })
  let avatarComp = mkAvatarImage(avatar, cIco).__update({ vplace = ALIGN_CENTER })
  let hoverButtons = isMore ? null : mkHoverButtons(uid, sendAction)
  let rowFlow = {
    size = FLEX
    padding = [0, blockInterval]
    flow = FLOW_HORIZONTAL
    children = [isMore ? null : avatarComp, mkRowTexts(name, presenceText, presenceAlpha)]
  }
  function rowPos() {
    let rect = gui_scene.getCompAABBbyKey(rowKey(idx))
    return rect == null ? null : [rect.l, rect.t]
  }
  return @() {
    watch = [sf, isSelectedW, showConsoleButtons]
    key = rowKey(idx)
    size = [FLEX, rowH]
    rendObj = ROBJ_SOLID
    color = isSelectedW.get() ? cssColors.contactSelColor : 0
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onHover = isMore ? null : @(on) onRowHover(tipKey, on, sendAction)
    onDetach = isMore ? null : @() onRowHover(tipKey, false, sendAction)
    onClick = isMore ? @() sendAction("more") : @() sendAction("menu", { uid, idx, pos = rowPos() })
    onDoubleClick = isMore ? null : @() sendAction("activate", { uid, idx, pos = rowPos() })
    
    children = [rowFlow, statusImg, (sf.get() & S_HOVER) != 0 && !showConsoleButtons.get() ? hoverButtons : null]
  }
}

let mkList = @(sendAction) @(listW, _offset, _viewH) @() {
  watch = [rows, hasMore]
  size = [listW, SIZE_TO_CONTENT]
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) listContentH.set(elem.getHeight())
  children = rows.get().map(@(row, idx) mkRow(row, idx, sendAction)) 
    .append(hasMore.get() ? mkRow(null, rows.get().len(), sendAction) : null) 
}

function mkListArea(sendAction) {
  let list = mkList(sendAction)
  let searchWait = { hplace = ALIGN_CENTER, children = mkSpinner({ height = cIco }) }
  let searchNotFound = mkText(loc("contacts/searchNotFound"), fontSmall, cssColors.commonTextColor,
    { size = FLEX_H, halign = ALIGN_CENTER })
  return @() {
    watch = [listAreaW, listAreaH, searchState]
    size = FLEX
    padding = [blockInterval, 0]
    behavior = Behaviors.RecalcHandler
    function onRecalcLayout(_initial, elem) {
      listAreaW.set(elem.getWidth())
      listAreaH.set(elem.getHeight() - 2 * blockInterval)
    }
    children = searchState.get() == "wait" ? searchWait
      : searchState.get() == "notFound" ? searchNotFound
      : listAreaH.get() <= 0 ? null
      : { size = FLEX, onAttach = @() scrollOffsY.set(0),
          children = scrollBox({ size = [listAreaW.get(), listAreaH.get()], contentHeight = listContentH, scrollOffsY },
            list) }
  }
}

let groupBottom = @() {
  watch = totalText
  size = FLEX_H
  padding = [0, 0, blockInterval, 0]
  children = totalText.get() == "" ? null
    : mkText(totalText.get(), fontSmall, totalTextColor,
        { size = FLEX_H, halign = ALIGN_RIGHT, margin = [0, blockInterval, blockInterval, 0], pos = const [0, -1] })
}

let closeHoverBg = freeze({ size = FLEX, rendObj = ROBJ_SOLID, color = cssColors.buttonCloseColorHover })

function mkCloseSearch(sendAction) {
  let sf = Watched(0)
  let closeSearchPic = Picture($"ui/gameuiskin#btn_close.svg:{smallBtnH}:{smallBtnH}:K")
  return @() {
    watch = sf
    key = "contacts_close_search"
    size = smallBtnH
    hplace = ALIGN_RIGHT
    vplace = ALIGN_CENTER
    rendObj = ROBJ_IMAGE
    image = closeSearchPic
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onClick = @() sendAction("closeSearch")
    children = (sf.get() & S_HOVER) == 0 ? null : closeHoverBg
  }
}


function mkGroupHeader(group, isCurrent, sendAction) {
  let sf = Watched(0)
  let { name, title, isSearch = false } = group
  let closeSearch = isSearch ? mkCloseSearch(sendAction) : null
  return @() {
    watch = isSearch ? [sf, searchTitle] : sf
    key = $"contacts_group_{name}"
    size = [FLEX, groupH]
    behavior = Behaviors.Button
    function onElemState(s) {
      sf.set(s)
      setHoverKind("group", (s & S_HOVER) != 0)
    }
    
    onDetach = @() setHoverKind("group", false)
    onClick = @() sendAction("group", { name })
    valign = ALIGN_CENTER
    children = commonBg({ image = isCurrent ? "#ui/gameuiskin#button_flat_focus"
        : (sf.get() & S_HOVER) != 0 ? "#ui/gameuiskin#button_flat_hover"
        : "#ui/gameuiskin#button_flat_",
      repeat = "expand", position = "3, 4, 3, 4", bgcolor = "#FFFFFFFF" })
      .append(
        mkText(isSearch && searchTitle.get() != "" ? searchTitle.get() : title, fontNormal,
          isCurrent || (sf.get() & S_HOVER) != 0 ? cssColors.activeTextColor : cssColors.commonTextColor,
          { margin = [0, blockInterval], pos = textShift }),
        closeSearch)
  }
}

function mkGroupBox(sendAction) {
  let listArea = mkListArea(sendAction)
  return @() {
    watch = [groups, curGroup]
    size = FLEX
    flow = FLOW_VERTICAL
    gap = groupGap
    children = groups.get().map(function(group) {
      let isCurrent = group.name == curGroup.get()
      let header = mkGroupHeader(group, isCurrent, sendAction) 
      return !isCurrent ? header : { size = FLEX, flow = FLOW_VERTICAL, children = [header, listArea, groupBottom] }
    })
  }
}

function mkConsoleSelectHint() {
  let padImg = mkImageCompByDargKey("J:A", null, { height = cIco })
  return @() {
    watch = [showConsoleButtons, hoverKind]
    size = [FLEX, showConsoleButtons.get() ? btnH : 0]
    children = !showConsoleButtons.get() || hoverKind.get() == null ? null : {
      size = [SIZE_TO_CONTENT, btnH]
      margin = [blockInterval, 0, 0, 0]
      hplace = ALIGN_RIGHT
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      gap = blockInterval
      children = [
        padImg
        mkText(loc(hoverKind.get() == "group" ? "contacts/chooseGroup" : "contacts/choosePlayer"), fontNormal,
          cssColors.commonTextColor)
      ]
    }
  }
}

let mkSearchButton = @(sendAction) button({ id = "contacts_search_btn", size = [btnH, btnH], minWidth = btnH,
    margin = [0, 0, 0, blockInterval],
    content = @(_, _, color) mkIcon("#ui/gameuiskin#btn_search.svg", cIco,
      { color, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER }),
    tooltip = @() loc("contacts/search") },
  @() sendAction("doSearch"))


let mkSearchRow = @(sendAction) {
  size = FLEX_H
  padding = [0, 0, dpPx, 0]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    editBox({ id = "contacts_search", editHint = loc("contacts/search_placeholder"),
      onReturn = @(_) sendAction("doSearch") }, searchEdit, @(_, value) sendAction("search", { value }))
    mkSearchButton(sendAction)
  ]
}

let mkContent = @(sendAction) {
  size = FLEX
  flow = FLOW_VERTICAL
  function onAttach() {
    hoveredUid.set(null)
    hoverKind.set(null)
  }
  children = [
    mkSearchRow(sendAction)
    {
      size = FLEX
      padding = blockInterval
      rendObj = ROBJ_SOLID
      color = cssColors.frameDarkBackgroundColor
      flow = FLOW_VERTICAL
      children = [mkGroupBox(sendAction), mkConsoleSelectHint()]
    }
  ]
}


let mkTitleText = @() {
  margin = [0, 0, 0, cssConst("frameHeaderPadding")]
  pos = textShift
  children = mkText(loc("mainmenu/contacts"), fontNormal, cssColors.activeTextColor)
}

function mkContactsWnd(sendAction) {
  let content = mkContent(sendAction)
  let headerLeft = mkTitleText()
  let close = @() sendAction("goBack")
  return function() {
    let [w, h] = wndSizes.get()?.size ?? [defW, defH]
    let [x, y] = wndSizes.get()?.pos ?? defPos
    
    let width = clamp(w, minWndSize[0], maxWndSize[0])
    let height = clamp(h, minWndSize[1], maxWndSize[1])
    let pos = [clamp(x, 0, sw(100) - width), clamp(y, 0, sh(100) - height)]
    return {
      watch = wndSizes
      size = FLEX
      children = wndNavFrame({
        headerLeft
        width
        height
        pos
        frameOvr = mkMoveResize({ pos, size = [width, height] }, minWndSize, maxWndSize,
          @(rect) sendAction("moveResize", rect))
        hasBlur = false
        onClose = close
        onBackdropClick = close
        closeHotkey = ""
        content
      })
    }
  }
}

const WND_KEY = "battleContacts"
const SEARCH_FOCUS_TIMER = "battleContactsFocusSearch"
eventbus_subscribe("contacts.focusSearchResult", function({ windowId, group, idx }) {
  if (idx < 0 || battleContactsId.get() != windowId)
    return
  let key = rowKey(idx)
  local attempts = 20
  function moveFocus() {
    if (battleContactsId.get() == windowId && curGroup.get() == group && isPadLastUsed()
        && !hasDaguiModalOverBattle.get() && !move_mouse_cursor(key, true) && --attempts > 0)
      gui_scene.resetTimeout(0.05, moveFocus, SEARCH_FOCUS_TIMER)
  }
  gui_scene.resetTimeout(0.01, moveFocus, SEARCH_FOCUS_TIMER)
})

battleContactsId.subscribe(function(windowId) {
  if (windowId == null)
    return removeModalWindow(WND_KEY)
  let send = @(action, params = {}) eventbus_send("contacts.action", params.__merge({ action, windowId }))
  function sendAction(action, params = {}) {
    if (battleContactsId.get() != windowId)
      return
    if (!hasDaguiModalOverBattle.get())
      return send(action, params)
    if (action == "search")
      searchEdit.trigger()
  }
  addModalWindow({
    key = WND_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    onDetach = @() battleContactsId.get() == windowId ? send("drop") : null
    children = [mkContactsWnd(sendAction), mkBattleCloseKeys(@() sendAction("back"))]
  })
})

return mkContactsWnd
