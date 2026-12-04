from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, mkIconPicture
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/components/chatRoom.nut" as mkChatRoom
import "%rGui/components/moveResize.nut" as mkMoveResize
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/chat/menuChatScreenState.nut" import menuChatScreen, isMenuChatOpen
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/chat/menuChatControls.nut" import messageEditFocused, searchEditFocused, isChatFrameHovered
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "eventbus" import eventbus_send
from "math" import min, max
from "%sqstd/functools.nut" import memoize
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt



const WND_KEY = "menuChat"
const UNGUARDED_ACTIONS = { input = true, moveResize = true }


let sendAction = @(action, params = {}) action not in UNGUARDED_ACTIONS && hasDaguiModalOverBattle.get() ? null
  : eventbus_send("menuChat.action", { ...params, action })
let close = @() sendAction("close")
let soundWt = require_optional("sound_wt")

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let buttonH = cssConst("buttonHeight")
let cIco = cssConst("cIco")
let sIco = cssConst("sIco")
let buttonMargin = cssConst("buttonMargin")
let cssDp = cssConst("dp")
let defSize = [px("0.7@sf"), px("0.66@scrn_tgt")]
let defRect = freeze({ size = defSize,
  pos = [(sw(100) - px("1@slotbarWidthFull")) / 2, sh(100) - px("1@shopBottomOffset") - buttonH - defSize[1]] })

let minWndSize = [px("55*@scrn_tgt/100.0"), px("30*@scrn_tgt/100.0")]
let maxWndSize = [sw(70), sh(80)]

function clampRect(rect) {
  let size = [clamp(rect.size[0], minWndSize[0], maxWndSize[0]), clamp(rect.size[1], minWndSize[1], maxWndSize[1])]
  return { size, pos = [clamp(rect.pos[0], 0, sw(100) - size[0]), clamp(rect.pos[1], 0, sh(100) - size[1])] }
}
let sidePanelMinW = max(px("15*@scrn_tgt/100.0"), 3 * sIco + px("0.26@sf"))
let userRowH = px("@sIco + 2*@sf/@pf_outdated")
let searchRowPadding = [0, 0, 0, px("1*@sf/@pf_outdated")]
let searchListPadding = [blockInterval + px("3*@sf/@pf_outdated"), 0, blockInterval, 0]

let userRowPadding = [px("4*@sf/@pf_outdated"), 0, 0, cssDp]

let rooms = Computed(@() menuChatScreen.get().rooms)
let curRoomIdx = Computed(@() menuChatScreen.get().curRoomIdx)
let curRoomId = Computed(@() rooms.get()?[curRoomIdx.get()]?.id)
let messages = Computed(@() menuChatScreen.get().messages)
let placeholder = Computed(@() menuChatScreen.get().placeholder)
let canInput = Computed(@() menuChatScreen.get().canInput)
let inputData = keepref(Computed(@() menuChatScreen.get().input))
let sendText = Computed(@() menuChatScreen.get().sendText)
let isSendEnabled = Computed(@() menuChatScreen.get().isSendEnabled)
let sendHint = Computed(@() menuChatScreen.get().sendHint)

let users = Computed(@() menuChatScreen.get().users)
let showUsersBtn = Computed(@() menuChatScreen.get().showUsersBtn)
let showCreateRoomBtn = Computed(@() menuChatScreen.get().showCreateRoomBtn)
let search = Computed(@() menuChatScreen.get().search)

let savedRect = Computed(@() menuChatScreen.get().rect)
let wndRect = Computed(@() clampRect(savedRect.get() ?? defRect))

let frameW = Watched(0)
let listW = Computed(@() (frameW.get() > 0 ? frameW.get() : wndRect.get().size[0]) - 2 * framePadding)

let sidePanelW = Computed(@() min(sidePanelMinW, roundPx(0.3 * listW.get())))
let sideListW = Computed(@() sidePanelW.get() - 3 * framePadding)
let chatW = Computed(@() listW.get() - (users.get() == null ? 0 : sidePanelW.get())
  - (search.get() == null ? 0 : sidePanelW.get()))
let threadListW = Computed(@() chatW.get() - 2 * cssDp)
let threadHeader = Computed(@() menuChatScreen.get().threadHeader)
let threadRows = Computed(@() menuChatScreen.get().threadRows)
let threadsBar = Computed(@() menuChatScreen.get().threadsBar)
let isThreadsWaiting = Computed(@() threadsBar.get()?.isWaiting ?? false)
let canRefreshThreads = Computed(@() threadsBar.get()?.canRefresh ?? false)
let refreshTip = Computed(@() threadsBar.get()?.refreshTip ?? "")
let searchLangIcons = Computed(@() threadsBar.get()?.langIcons)
let categoriesText = Computed(@() threadsBar.get()?.categories)


let roomColors = {
  squad = [cssColors.mChatSenderMySquadColorDark, cssColorToInt(cssColors.mChatSenderMySquadColor)]
  disbanded_squad = [cssColors.mChatSenderDisbandedSquadColorDark, cssColors.mChatSenderDisbandedSquadColor]
  friend = [cssColors.mChatSenderFriendColorDark, cssColorToInt(cssColors.mChatSenderFriendColor)]
}


let newImgPos = [-px("6@sf/@pf"), -cIco / 2]
let newGlowSize = roundPx(1.4 * cIco)
let primaryButtonBehaviors = [Behaviors.ProcessPointingInput, Behaviors.Button]
let isSecondaryMousePress = @(evt) evt.hit && evt.devId == DEVID_MOUSE && evt.btnId > 0
let mkNewImg = @(idx, onClick, onPointerPress) {
  size = cIco
  hplace = ALIGN_RIGHT
  pos = newImgPos
  
  behavior = primaryButtonBehaviors
  onClick
  onPointerPress
  children = [
    { size = newGlowSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
      image = Picture("ui/gameuiskin#mail_new_glow"), color = cssColors.textureGlowColor, keepAspect = KEEP_ASPECT_FIT }
    { key = $"menuchat_room_badge_{idx}", size = FLEX, rendObj = ROBJ_IMAGE,
      image = mkIconPicture("#ui/gameuiskin#chat_new.svg", cIco),
      keepAspect = KEEP_ASPECT_FIT }
  ]
}


let closeImgH = cssConst("buttonCloseHeight")
function mkCloseButton(key, size, action, ovr = {}) {
  let sf = Watched(0)
  function onClick(evt = null) {
    if ((evt?.button ?? 0) > 0)
      return
    soundWt?.playSound("click")
    action()
  }
  return @() {
    watch = sf
    key
    size
    rendObj = ROBJ_SOLID
    color = (sf.get() & S_ACTIVE) != 0 ? cssColors.buttonCloseColorPushed
      : (sf.get() & S_HOVER) != 0 ? cssColors.buttonCloseColorHover
      : 0
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    onClick
    
    children = { size = FLEX, rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#btn_close.svg", closeImgH) } 
  }.__update(ovr)
}


let tabLineSize = [FLEX, 2 * cssDp]
let tabSize = [SIZE_TO_CONTENT, buttonH]
let tabGap = cssConst("listboxItemsInterval")
let tabPadding = [0, cssConst("listboxHPadding")]
let closableTabPadding = [px("2*@sf/@pf_outdated+0.5*@scrn_tgt/100.0"), px("3*@scrn_tgt/100.0"),
  px("0.5*@scrn_tgt/100.0"), px("@scrn_tgt/100.0")]
let tabCloseH = cssConst("smallButtonCloseHeight")
let tabCloseOffs = px("2*@sf/@pf")
let tabClosePos = [-tabCloseOffs, tabCloseOffs]

let roomTabSf = {}

function mkRoomTab(room, isCur) {
  let key = $"menuchat_room_{room.idx}"
  if (key not in roomTabSf)
    roomTabSf[key] <- Watched(0)
  let sf = roomTabSf[key]
  
  let { idx, id, name, colorTag, tooltip, canClose, hasNew } = room
  let closeBtn = !canClose ? null : mkCloseButton($"menuchat_room_close_{idx}", tabCloseH,
    @() sendAction("closeRoom", { roomId = id }), { hplace = ALIGN_RIGHT, pos = tabClosePos })
  let onHover = tooltip == "" ? null : withHoverTooltip(key, @() { content = tooltip })
  let onClick = @(evt = null) isCur || (evt?.button ?? 0) > 0 ? null : sendAction("room", { roomId = id })
  function onPointerPress(evt) {
    if (!isSecondaryMousePress(evt) || (evt.accumRes & R_PROCESSED) != 0)
      return 0
    if (evt.btnId == 1)
      sendAction("roomMenu", { roomId = id })
    return R_PROCESSED
  }
  let newImg = hasNew ? mkNewImg(idx, onClick, onPointerPress) : null
  let padding = canClose ? closableTabPadding : tabPadding
  let nameEmbed = name.contains(PSN_ICON) ? mkPsnIconEmbed(fontSmall) : null
  let embedName = psnIconToEmbed(name)
  return function() {
    let isHover = (sf.get() & S_HOVER) != 0
    let tagColors = roomColors?[colorTag]
    let textColor = tagColors?[isHover || isCur ? 1 : 0]
      ?? (isCur ? cssColors.activeTextColor : isHover ? cssColors.headerOptionSelectedTextColor : cssColors.commonTextColor)
    return {
      watch = sf
      key
      size = tabSize
      rendObj = ROBJ_SOLID
      color = isCur ? cssColors.buttonColor : 0
      behavior = primaryButtonBehaviors
      onElemState = @(s) sf.set(s)
      onClick
      onPointerPress
      onDoubleClick = !canClose ? null : @(evt) (evt?.button ?? 0) > 0 ? null
        : sendAction("closeRoom", { roomId = id, ask = true })
      onHover
      function onDetach() {
        hideTooltip(key)
        roomTabSf.$rawdelete(key)
      }
      children = [
        {
          size = tabLineSize
          vplace = ALIGN_BOTTOM
          rendObj = ROBJ_SOLID
          color = isCur ? cssColors.headerOptionSelectedColor : isHover ? cssColors.headerOptionHoverColor : 0
        }
        {
          size = FLEX_V
          valign = ALIGN_CENTER
          padding
          children = nameEmbed == null ? mkText(name, fontSmall, textColor)
            : fitTextArea(embedName, fontSmall, textColor, { embed = nameEmbed })
        }
        
        newImg
        closeBtn
      ]
    }
  }
}

let roomTabs = @() {
  watch = [rooms, curRoomIdx]
  size = [FLEX, buttonH]
  padding = [0, 0, 0, tabGap]
  flow = FLOW_HORIZONTAL
  gap = tabGap
  children = rooms.get().filter(@(r) r.isShown).map(@(r) mkRoomTab(r, r.idx == curRoomIdx.get())) 
}

let { listArea, inputRow } = mkChatRoom({ messages, roomId = curRoomId, placeholder, canInput, input = inputData, sendText,
  isSendEnabled, sendHint, idPrefix = "menuChat",
  onAction = function(action, params) {
    if (action == "inputFocus")
      return messageEditFocused.set(params.isFocused)
    sendAction(action, action == "link" ? params.__merge({ roomId = curRoomId.get() }) : params)
  } })

let sendThread = @(kind, roomId, pos = null) sendAction("thread", { kind, roomId, pos })


let mkLangIcon = @(icon) (icon ?? "") == "" ? null : {
  size = cIco
  margin = [0, buttonMargin, 0, 0]
  rendObj = ROBJ_IMAGE
  image = mkIconPicture(icon, cIco)
  keepAspect = KEEP_ASPECT_FIT
}

let titleMaxH = px("0.09@sf")
let scrollBarW = cssConst("scrollBarSize")
let titleRightPadding = px("4*@sf/@pf_outdated")

let mkTitleText = @(title, width) textArea(title, fontSmall, cssColors.activeTextColor)
  .__update({ size = [width, SIZE_TO_CONTENT] })
let getTitleHeight = memoize(@(title, width) calc_comp_size(mkTitleText(title, width))[1],
  @(title, width) $"{width}:{title}", null, 256)

function mkThreadTitle(roomId, title, width, scrollOffsY) {
  let titleW = width - titleRightPadding
  if (getTitleHeight(title, titleW) <= titleMaxH)
    return mkTitleText(title, titleW)

  let contentH = getTitleHeight(title, titleW - scrollBarW)
  return {
    key = $"menuchat_title_scroll_{roomId}"
    children = scrollBox({ size = [titleW, titleMaxH], contentHeight = contentH, scrollOffsY },
      @(w, _, __) mkTitleText(title, w))
  }
}


function mkThreadInfo(thread, width, titleOffset, ownerPos = null) {
  let { roomId, owner, members, canEdit, langIcons, title } = thread
  return {
    size = FLEX_H
    padding = framePadding
    flow = FLOW_VERTICAL
    children = [
      {
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          ...langIcons.map(mkLangIcon)
          {
            behavior = ownerPos == null ? Behaviors.Button : [Behaviors.Button, Behaviors.RecalcHandler]
            onRecalcLayout = ownerPos == null ? null
              : @(_, elem) ownerPos.pos = [elem.getScreenPosX() + elem.getWidth(), elem.getScreenPosY()]
            onClick = @() sendThread("owner", roomId)
            children = fitTextArea(psnIconToEmbed(owner), fontSmall, cssColors.minorTextColor,
              owner.contains(PSN_ICON) ? { embed = mkPsnIconEmbed(fontSmall) } : {})
          }
          !canEdit ? null : button({ id = $"menuchat_thread_edit_{roomId}", text = loc("chat/editThread"),
            margin = [0, buttonMargin] }, @() sendThread("edit", roomId))
          { size = FLEX_H }
          mkText(members, fontSmall, cssColors.minorTextColor)
        ]
      }
      mkThreadTitle(roomId, title, width - 2 * framePadding, titleOffset)
    ]
  }
}

let joinedLine = { size = [FLEX, 3 * cssDp], rendObj = ROBJ_SOLID, color = cssColors.frameDarkSelectedBorderColor }


let mkThreadBox = @(isJoined, isHover, info) {
  size = FLEX_H
  rendObj = ROBJ_BOX
  fillColor = isHover ? cssColors.frameDarkHoverBgColor
    : isJoined ? cssColors.listboxSelOptionColor
    : cssColors.bottomBarBackgroundColor
  borderColor = cssColors.expandableFocusBorderColor
  borderWidth = isJoined ? cssDp : 0
  children = [info, isJoined ? joinedLine : null]
}

function mkThreadRow(thread, width, titleOffset) {
  let sf = Watched(0)
  let { roomId, isJoined } = thread
  
  let ownerPos = { pos = null }
  let info = mkThreadInfo(thread, width, titleOffset, ownerPos)
  return @() mkThreadBox(isJoined, (sf.get() & S_HOVER) != 0, info).__update({
    watch = sf
    key = $"menuchat_thread_{roomId}"
    margin = [blockInterval, 0, 0, 0]
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    
    onClick = @(evt = null) (evt?.button ?? 0) > 0 ? null
      : sendThread(showConsoleButtons.get() ? "menu" : "join", roomId, ownerPos.pos)
  })
}

local threadTitleOffsets = {}
function updateThreadTitleOffsets(_) {
  let offsets = {}
  foreach (row in threadRows.get() ?? [])
    offsets[row.roomId] <- threadTitleOffsets?[row.roomId] ?? Watched(0)
  let headerRoomId = threadHeader.get()?.roomId
  if (headerRoomId != null)
    offsets[headerRoomId] <- threadTitleOffsets?[headerRoomId] ?? Watched(0)
  threadTitleOffsets = offsets
}
updateThreadTitleOffsets(null)
threadRows.subscribe(updateThreadTitleOffsets)
threadHeader.subscribe(updateThreadTitleOffsets)

let headerBlock = function() {
  let thread = threadHeader.get()
  return {
    watch = [threadHeader, chatW]
    key = "menuchat_thread_header"
    size = FLEX_H
    margin = thread == null ? 0 : [0, 0, blockInterval, 0]
    children = thread == null ? null : mkThreadBox(thread.isJoined, false,
      mkThreadInfo( 
        thread, chatW.get(), threadTitleOffsets?[thread.roomId]))
  }
}

let threadsAreaH = Watched(0)
let threadsOffsY = Watched(0)
let threadsContentH = Watched(0)

let mkThreadsList = @(innerW, _offset, _viewH) @() {
  watch = threadRows
  key = "menuchat_threads"
  size = [innerW, SIZE_TO_CONTENT]
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) threadsContentH.set(elem.getHeight())
  children = (threadRows.get() ?? []).map(@(thread)
    mkThreadRow(thread, innerW, threadTitleOffsets?[thread.roomId])) 
}

let threadsArea = @() {
  watch = [threadsAreaH, threadListW]
  size = FLEX
  onAttach = @() threadsOffsY.set(0)
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) threadsAreaH.set(elem.getHeight())
  children = threadsAreaH.get() <= 0 ? null
    : scrollBox({ size = [threadListW.get(), threadsAreaH.get()], contentHeight = threadsContentH, scrollOffsY = threadsOffsY },
        mkThreadsList)
}


let langsMaxW = Computed(@() (0.5 * (listW.get() - cssConst("buttonWidth") - buttonH - 3 * blockInterval)).tointeger())
let mkLangsButton = @() button({ id = "menuChatThreadLangs", margin = 0, minWidth = 0,
    content = @(_sf, _isEnabled, _color) @() {
      watch = [searchLangIcons, langsMaxW]
      maxWidth = langsMaxW.get()
      clipChildren = true
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = (searchLangIcons.get() ?? []).map(mkLangIcon)
    } },
  @() sendAction("threadsLangs"))


let mkCategoriesButton = @() button({ id = "menuChatThreadCategories", size = [FLEX, buttonH], margin = 0,
    content = @(_sf, _isEnabled, color) @() {
      watch = categoriesText
      size = FLEX_V
      valign = ALIGN_CENTER
      children = mkText(categoriesText.get() ?? "", fontNormal, color)
    } },
  @() sendAction("threadsCategories"))

let mkRefreshIcon = @(color) { size = cIco, rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#refresh.svg", cIco),
  color, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER }
let mkWaitIcon = @() mkSpinner({ height = cIco }).__update({ hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })

let mkRefreshButton = @() button({ id = "menuChatThreadsRefresh", size = [buttonH, buttonH], minWidth = buttonH, margin = 0,
    isEnabled = canRefreshThreads, tooltip = refreshTip,
    content = @(_sf, _isEnabled, color) @() {
      watch = isThreadsWaiting
      size = [cIco, FLEX]
      children = isThreadsWaiting.get() ? mkWaitIcon() : mkRefreshIcon(color) 
    } },
  @() sendAction("threadsRefresh"))

let mkCreateButton = @() button({ id = "menuChatThreadCreate", text = loc("chat/createThread"), margin = 0 },
  @() sendAction("createRoom"))

function mkThreadsButtons() {
  let langsButton = mkLangsButton()
  let categoriesButton = mkCategoriesButton()
  let refreshButton = mkRefreshButton()
  let createButton = mkCreateButton()
  return @() {
    watch = [searchLangIcons, categoriesText]
    key = "menuchat_threads_bar"
    size = FLEX_H
    margin = framePadding
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = buttonMargin
    children = [
      searchLangIcons.get() == null ? null : langsButton
      categoriesText.get() == null ? const { size = FLEX_H } : categoriesButton
      refreshButton
      createButton
    ]
  }
}


let threadsButtons = @() { size = FLEX_H, children = mkThreadsButtons() }


let threadsBlock = {
  size = FLEX
  rendObj = ROBJ_SOLID
  color = cssColors.frameDarkBackgroundColor
  padding = cssDp
  flow = FLOW_VERTICAL
  children = [threadsArea, threadsButtons]
}
let messagesBlock = {
  size = FLEX
  rendObj = ROBJ_SOLID
  color = cssColors.frameDarkBackgroundColor
  padding = framePadding
  children = listArea
}
let roomBody = [headerBlock, messagesBlock, inputRow]

let chatBody = @() {
  watch = threadRows
  size = FLEX
  margin = [blockInterval, 0, 0, 0]
  flow = FLOW_VERTICAL
  children = threadRows.get() != null ? threadsBlock : roomBody
}

let mkIconButton = @(id, icon, tipId, onClick, iconH = sIco, visualStyle = "noBgr") button({
  id, size = [buttonH, buttonH], minWidth = buttonH, margin = 0, visualStyle, tooltip = @() loc(tipId),
  content = function(sf, isEnabled, color) {
    let iconColor = visualStyle != "noFrame" ? color
      : !isEnabled ? cssColors.menuButtonTextColorDisabled
      : sf & S_ACTIVE ? cssColors.menuButtonTextColorPushed
      : sf & S_HOVER ? cssColors.activeImageColor
      : cssColors.buttonFontColor
    return {
      size = [iconH, FLEX]
      children = { size = iconH, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = mkIconPicture(icon, iconH),
        color = iconColor }
    }
  }
}, onClick)

let searchToggle = mkIconButton("menuChatSearchToggle", "#ui/gameuiskin#btn_search.svg", "channel/search",
  @() sendAction("toggleSearch"), cIco, "noFrame")
let usersToggle = mkIconButton("menuChatUsersToggle", "#ui/gameuiskin#btn_room_list.svg", "channel/showPlayersList",
  @() sendAction("toggleUsers"), cIco, "noFrame")
let createRoomButton = mkIconButton("menuChatCreateRoom", "#ui/gameuiskin#btn_create_room.svg", "chat/createRoom",
  @() sendAction("createRoom"), cIco, "noFrame")
let headerButtons = @() {
  watch = [showUsersBtn, showCreateRoomBtn]
  flow = FLOW_HORIZONTAL
  children = [searchToggle, showUsersBtn.get() ? usersToggle : null, showCreateRoomBtn.get() ? createRoomButton : null]
}

function mkScrollList(key, rows, mkRow) {
  let areaH = Watched(0)
  let offsY = Watched(0)
  let contentH = Watched(0)
  let mkRows = @(innerW, _offset, _viewH) @() {
    watch = rows
    key
    size = [innerW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) contentH.set(elem.getHeight())
    children = (rows.get() ?? []).map(mkRow)
  }
  return @() {
    watch = [areaH, sideListW]
    size = FLEX
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) areaH.set(elem.getHeight())
    children = areaH.get() <= 0 ? null
      : scrollBox({ size = [sideListW.get(), areaH.get()], contentHeight = contentH, scrollOffsY = offsY }, mkRows)
  }
}

let mkUserIcon = @(icon) icon == "" ? null
  : { size = sIco, rendObj = ROBJ_IMAGE, image = mkIconPicture(icon, sIco), keepAspect = KEEP_ASPECT_FIT }

function mkUserRow(user) {
  let { nick, name, img, img2, voiceIcon } = user
  return {
    key = $"menuchat_user_{name}"
    size = [FLEX, userRowH]
    padding = userRowPadding
    behavior = Behaviors.Button
    
    onClick = @(evt) (evt?.button ?? 0) > 1 ? null
      : sendAction("user", { nick, isLeftClick = (evt?.button ?? 0) <= 0 && !showConsoleButtons.get() })
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = blockInterval
    children = [mkUserIcon(img), mkUserIcon(img2), mkUserIcon(voiceIcon), !name.contains(PSN_ICON)
      ? mkText(name, fontSmall, cssColors.commonTextColor)
      : fitTextArea(psnIconToEmbed(name), fontSmall, cssColors.commonTextColor, { embed = mkPsnIconEmbed(fontSmall) })]
  }
}


function mkSidePanel(outerPadding, innerPadding, ovr) {
  let panel = {
    size = FLEX
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkBackgroundColor
    padding = innerPadding
  }.__update(ovr)
  return @() {
    watch = sidePanelW
    size = [sidePanelW.get(), FLEX]
    padding = outerPadding
    children = panel
  }
}

let usersPanel = mkSidePanel([blockInterval, framePadding, 0, 0],
  [framePadding + blockInterval, framePadding],
  { key = "menuchat_users_panel", children = mkScrollList("menuchat_users", users, mkUserRow) })

let searchText = Watched("")
let selectedSearchRoomId = Watched(null)
let focusSearchEdit = @() set_kb_focus("menuChatSearchEdit")
let searchRooms = Computed(@() search.get()?.rooms)
function startSearch() {
  selectedSearchRoomId.set(null)
  sendAction("searchStart", { text = searchText.get() })
}

function showMainChannels() {
  selectedSearchRoomId.set(null)
  sendAction("mainChannels")
}

let joinSearchRoom = @(roomId) roomId == null ? null : sendAction("searchJoin", { roomId })

let searchEdit = editBox({
  id = "menuChatSearchEdit"
  onReturn = @(_) startSearch()
  
  function onCancel(_) {
    if (searchText.get() == "" && (search.get()?.isDefault ?? true))
      return sendAction("searchClose")
    searchText.set("")
    showMainChannels()
  }
  onFocus = @() searchEditFocused.set(true)
  onBlur = @() searchEditFocused.set(false)
}, searchText, @(_id, text) searchText.set(text), [FLEX, buttonH])

let searchStartButton = mkIconButton("menuChatSearchStart", "#ui/gameuiskin#btn_search.svg", "channel/search",
  startSearch, cIco, null)
let mainChannelsButton = mkIconButton("menuChatMainChannels", "#ui/gameuiskin#btn_undo.svg", "chat/backToMainChannels",
  showMainChannels)

function mkSearchRow(room, idx) {
  let key = $"menuchat_search_{idx}"
  function onClick(evt = null) {
    if ((evt?.button ?? 0) > 0)
      return
    if (showConsoleButtons.get())
      joinSearchRoom(room.id)
    else
      selectedSearchRoomId.set(room.id)
  }
  return function() {
    let isSelected = selectedSearchRoomId.get() == room.id
    return {
      watch = selectedSearchRoomId
      key
      size = [FLEX, userRowH]
      padding = searchRowPadding
      valign = ALIGN_CENTER
      rendObj = ROBJ_SOLID
      color = isSelected ? cssColors.contactSelColor : 0
      behavior = primaryButtonBehaviors
      onPointerPress = @(evt) isSecondaryMousePress(evt) ? R_PROCESSED : 0
      onClick
      onDoubleClick = @(evt) (evt?.button ?? 0) > 0 ? null : joinSearchRoom(room.id)
      children = mkText(room.name, fontSmall, isSelected ? cssColors.activeTextColor : cssColors.commonTextColor)
    }
  }
}

let mkSearchJoinButton = @(text, width) button({ id = "menuChatSearchJoin", size = [width, buttonH], minWidth = 1,
  margin = 0, text }, @() joinSearchRoom(selectedSearchRoomId.get()))

let notFoundText = textArea(loc("contacts/searchNotFound"), fontSmall, cssColors.commonTextColor,
  const { halign = ALIGN_CENTER })
let searchTitle = mkText(loc("channel/search"), fontSmall, cssColors.activeTextColor,
  const { size = FLEX_H, minHeight = 24, valign = ALIGN_CENTER })

let searchState = @() {
  watch = search
  size = FLEX_H
  halign = ALIGN_CENTER
  children = search.get()?.isWaiting ? mkSpinner({ height = sIco }) 
    : search.get()?.isNotFound ? notFoundText
    : null
}

let searchPanel = mkSidePanel([blockInterval, 0, 0, blockInterval], framePadding, {
  key = "menuchat_search_panel"
  flow = FLOW_VERTICAL
  
  
  onAttach = @() search.get()?.isFocus ? gui_scene.resetTimeout(0.01, focusSearchEdit) : null
  onDetach = @() selectedSearchRoomId.set(null)
  children = [
    @() {
      watch = search
      size = FLEX_H
      valign = ALIGN_CENTER
      flow = FLOW_HORIZONTAL
      children = [searchTitle, search.get()?.hasMainChannels ? mainChannelsButton : null]
    }
    { size = FLEX_H, flow = FLOW_HORIZONTAL, gap = blockInterval, children = [searchEdit, searchStartButton] }
    searchState
    
    { size = FLEX, padding = searchListPadding, children = mkScrollList("menuchat_search", searchRooms, mkSearchRow) }
    @() {
      watch = [showConsoleButtons, sideListW]
      children = showConsoleButtons.get() ? null : mkSearchJoinButton(loc("chat/btnJoin"), sideListW.get())
    }
  ]
})

let mainRow = @() {
  watch = [users, search]
  size = FLEX
  flow = FLOW_HORIZONTAL
  children = [users.get() == null ? null : usersPanel, chatBody, search.get() == null ? null : searchPanel]
}

let frameBody = {
  size = FLEX
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) frameW.set(elem.getWidth())
  rendObj = ROBJ_SOLID
  color = cssColors.frameDarkTransparentBgColor
  flow = FLOW_VERTICAL
  children = [
    {
      size = [FLEX, buttonH]
      rendObj = ROBJ_SOLID
      color = cssColors.frameHeaderBackgroundColor
      flow = FLOW_HORIZONTAL
      children = [roomTabs, headerButtons,
        mkCloseButton("menuchat_close", buttonH, close, { margin = [cssDp, cssDp, 0, 0] })]
    }
    {
      size = FLEX
      padding = framePadding
      children = mainRow
    }
  ]
}


let menuChatWnd = @() {
  watch = wndRect
  key = "menuchat_frame"
  size = wndRect.get().size
  pos = wndRect.get().pos
  
  stopMouse = true
  onElemState = @(sf) isChatFrameHovered.set((sf & S_HOVER) != 0)
  
  function onDetach() {
    searchText.set("")
    frameW.set(0)
    isChatFrameHovered.set(false)
  }
  children = frameBody
}.__update(mkMoveResize(wndRect.get(), minWndSize, maxWndSize, @(rect) sendAction("moveResize", rect)))


let updateWnd = @(open) open
  ? addModalWindow({ key = WND_KEY, onClick = close, children = menuChatWnd })
  : removeModalWindow(WND_KEY)
isMenuChatOpen.subscribe(updateWnd)
updateWnd(isMenuChatOpen.get())

return menuChatWnd
