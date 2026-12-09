from "%rGui/globals/ui_library.nut" import *
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkIconPicture
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/components/paginator.nut" import mkPaginator
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%sqstd/math.nut" import calc_golden_ratio_columns
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
from "%rGui/components/userAvatar.nut" import mkAvatar
import "%rGui/components/button.nut" as button
import "%appGlobals/style/cssColors.nut" as cssColors

let dpPx = cssConst("dp")
let imageSize = cssConst("avatarButtonSize")
let gap = cssConst("blockInterval")
let cell = imageSize + 2 * gap
let framePad = cssConst("framePadding")
let header = cssConst("frameTopPadding")
let footer = cssConst("frameFooterHeight")
let maxW = min(px("0.75@rw"), px("0.75@maxProfileFrameWidth"))
let maxH = px("sh - 1@bh - 1@maxAccountHeaderHeight - 2@buttonHeight - 4@sf/@pf")
let top = px("1@maxAccountHeaderHeight + 3@sf/@pf")

function gridSize(count) {
  let maxCols = max(1, ((maxW - 2 * framePad) / cell).tointeger())
  let maxRows = max(1, ((maxH - header - footer) / cell).tointeger())
  if (maxCols * maxRows <= count)
    return [maxCols, maxRows]
  let total = max(8, count)
  local cols = min(maxCols, calc_golden_ratio_columns(total))
  let rows = min(maxRows, (total + cols - 1) / cols)
  cols = min(maxCols, (total + rows - 1) / rows)
  return [cols, rows]
}

function tile(item, isAvatar, selected, act, stateFor, lockedShade) {
  let { idx, enabled, image, tooltipId, unseen, hasCoupon } = item
  let key = $"profileImage_{isAvatar}_{idx}"
  let choose = @() act("choose", { idx })
  let lock = !enabled ? {
    size = cssConst("cIco")
    pos = [-gap, -gap]
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    rendObj = ROBJ_IMAGE
    image = mkIconPicture("#ui/gameuiskin#locked.svg", cssConst("cIco"))
  } : null
  let couponSize = cssConst("newWidgetIconHeight")
  let { hover, selectedFrame } = stateFor(key)
  let art = [
    isAvatar ? mkAvatar(imageSize, image, null, null)
      : mkAvatar(imageSize / 1.2, null, image, item.framesCount)
    !enabled ? lockedShade : null
    lock
    !hasCoupon ? null : { size = couponSize, pos = [gap, -gap], vplace = ALIGN_BOTTOM,
      rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#gc.svg", couponSize) }
    !unseen ? null : { size = cssConst("newWidgetIconHeight"), pos = [4 * dpPx, 4 * dpPx],
      rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#new_icon.svg", couponSize) }
  ]
  let onHover = @(on, evt) !on ? hideTooltipCard(key)
    : tooltipId == null ? null : requestTooltipCard(key, tooltipId, evt.targetRect)
  let focus = XmbNode({ onFocus = @() idx != selected.get() ? act("select", { idx }) : null })
  return @() {
    watch = [selected, hover]
    key
    size = cell
    behavior = Behaviors.Button
    xmbNode = focus
    onElemState = @(sf) hover.set(sf)
    onClick = choose
    onDoubleClick = @() act("activate", { idx })
    onHover
    onDetach = function() { hover.set(0); hideTooltipCard(key) }
    rendObj = ROBJ_BOX
    borderWidth = (hover.get() & S_HOVER) != 0 ? dpPx : 0
    borderColor = cssColors.buttonBorderColorFocus
    fillColor = 0
    children = selected.get() == idx ? [...art, selectedFrame] : art
  }
}

function mkProfileImagePicker(view, act, close) {
  let lockedShade = { size = [imageSize, imageSize / 2], margin = gap, vplace = ALIGN_BOTTOM,
    rendObj = ROBJ_IMAGE, image = Picture("ui/gameuiskin#wnd_gradient@@ss.svg"), color = 0xFF000000 }
  let tabs = [{ id = "pilotIcon", tabName = loc("profile/choose_profile_icon") },
    { id = "frame", tabName = loc("profile/choose_frame") }]
  let stateFor = cacheByKey(@(_) { hover = Watched(0), selectedFrame = mkFocusFrame() })
  let first = view.get()
  let [cols, rows] = gridSize(first.totalIcons)
  let width = cols * cell + 2 * framePad
  let height = rows * cell + header + footer
  let tab = Computed(@() view.get()?.tab ?? 0)
  let selected = Computed(@() view.get()?.selected ?? -1)
  let page = Computed(@() view.get()?.page)
  let buttonView = Computed(@() view.get()?.button)
  let text = Computed(@() buttonView.get()?.label ?? "")
  let actionButton = button({ id = "profileImageAction", visualStyle = "secondary", text, hotkey = "J:A" },
    @() act("footer"))
  let tiles = Computed(@() view.get()?.tiles)
  let grid = function() {
    let children = []
    foreach (i, item in tiles.get() ?? []) {
      if (i % cols == 0)
        children.append({ flow = FLOW_HORIZONTAL, children = [] })
      children.top().children.append(tile(item, tab.get() == 0, selected, act, stateFor, lockedShade))
    }
    return { watch = [tiles, tab], size = FLEX, flow = FLOW_VERTICAL, children }
  }
  let frame = wndNavFrame({
    width
    height
    pos = [(sw(100) - maxW + 1) / 2, top]
    frameOvr = { color = cssColors.gameModeColorSolid, stopMouse = true }
    isModal = false
    onClose = close
    closeHotkey = ""
    headerLeft = headerTabs({ tabs, prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right", hintsAtCurrent = true },
      tab, @(idx) act("tab", { idx }))
    navMiddle = [mkPaginator(page, @(idx) act("page", { idx }))]
    navRight = [@() { watch = [buttonView, showConsoleButtons], children = buttonView.get()?.label != null
      && (!(buttonView.get()?.padOnly ?? false) || showConsoleButtons.get()) ? actionButton : null }]
    content = grid
  })
  return frame.__update({ key = "profileImagePicker", onAttach = @() act("capacity", { count = rows * cols }) })
}

return mkProfileImagePicker
