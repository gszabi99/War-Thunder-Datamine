










from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send, eventbus_subscribe
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip, isTooltipPadMode, mkTooltipText, isHoldOpening,
  isCursorOnTooltip
from "%rGui/components/contactTooltip.nut" import mkContactTooltip
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "daRg" as darg
from "json" import parse_json, object_to_json_string
from "%sqstd/underscore.nut" import isEqual
from "%rGui/components/battleTaskCard.nut" import mkTaskCardParts, mkImage
from "%rGui/components/unitInfoPanel.nut" import mkUnitInfoPanel
import "%rGui/components/unlockBlock.nut" as mkUnlockBlock
import "%rGui/components/shortUnlockTooltip.nut" as shortUnlockTooltip
import "%rGui/components/decorationTooltip.nut" as mkDecorationTooltip
import "%rGui/components/scrollBox.nut" as scrollBox
from "%rGui/components/unitSlot.nut" import getPlateColorsPrefix
from "%rGui/weapons/weaponTooltip.nut" import mkWeaponTooltip, mkModificationTooltip, mkInfantryArmorTooltip, weaponTooltipFrame
from "%rGui/components/text.nut" import textArea, LINE_SPACING
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/components/unitDmTooltip.nut" as mkUnitDmTooltip
import "%rGui/components/userLogRewardTooltip.nut" as mkUserLogRewardTooltip
import "%rGui/debriefing/debriefStatRowTooltip.nut" as mkDebriefStatRowTooltip
from "%rGui/components/itemDescPanel.nut" import mkItemTooltip
import "%appGlobals/style/cssColors.nut" as cssColors

const TIMERS_TIMER = "tooltipCardTimers"
const LEAVE_TIMER = "tooltipCardLeave"
const LEAVE_GRACE_SEC = 0.15
const CONSOLE_SLOT_SEC = 0.8

let panelW = cssConst("modalInfoWindowWidth")
let margin = cssConst("modalInfoWindowMargin")
let dpPx = cssConst("dp")
let safeT = cssConst("bh")
let blockGap = cssConst("modalInfoBlocksInterval")

let unitCardBg = freeze({ borderColor = cssColors.modalInfoBorderColor, padding = margin + dpPx })
let topLine = freeze({ size = [panelW + 2 * (margin + dpPx), dpPx], pos = [-margin - dpPx, -margin - dpPx],
  rendObj = ROBJ_SOLID, color = cssColors.modalInfoBorderColorTopLine })
let unitTopLineH = cssConst("unitTooltipTopLineHeight")

let mkUnitTopLine = @(view) { size = [panelW + 2 * margin, unitTopLineH], pos = [-margin, -margin - 1],
  rendObj = ROBJ_SOLID, color = cssColors[$"{getPlateColorsPrefix(view)}TopLineColor"] }
let timersW = Watched(null)
let slotCardDelay = @() showConsoleButtons.get() ? CONSOLE_SLOT_SEC : null

local pending = null
local shown = null
local dismissedRow = null
local nextRequestId = 0
let showCardTooltip = @(params) showTooltip(pending?.delay == null ? params : params.__merge({ delay = pending.delay }))

function requestCard(key, tooltipId, rect, options) {
  let { onNoCard = null, onCard = null, dismissOnClick = false, delay = null, onShellCard = null,
    trackRequest = false, unitLinks = null } = options
  if (dismissOnClick && dismissedRow?.key == key && dismissedRow.tooltipId == tooltipId)
    return
  pending?.unitLinks?.close()
  dismissedRow = null
  gui_scene.clearTimer(TIMERS_TIMER)
  let requestId = trackRequest ? ++nextRequestId : null
  pending = { key, tooltipId, rect, onNoCard, onCard, dismissOnClick, onShellCard, requestId,
    unitLinks, overCard = false, delay = isHoldOpening() ? 0 : delay }
  eventbus_send("tooltipCard.request", { key, tooltipId, ...(trackRequest ? { requestId } : null),
    ...(unitLinks != null ? { hasUnitCardLinks = true } : null),
    ...(onShellCard != null ? { respawnGraph = true } : null) })
}

let requestTooltipCard = @(key, tooltipId, rect, onNoCard = null, onCard = null, dismissOnClick = false,
    delay = null, onShellCard = null, trackRequest = false)
  requestCard(key, tooltipId, rect, { onNoCard, onCard, dismissOnClick, delay, onShellCard, trackRequest })

function showOnHover(key, tooltipId, rect, options) {
  if (isTooltipPadMode())
    return false
  requestCard(key, tooltipId, rect, options)
  return true
}

let showTooltipCard = @(key, tooltipId, rect, onNoCard = null) showOnHover(key, tooltipId, rect, { onNoCard })

let showUnitPickerCard = @(key, tooltipId, rect, unitLinks = null)
  showOnHover(key, tooltipId, rect, { dismissOnClick = true, unitLinks })

function hideShownCard() {
  if (shown == null)
    return
  hideTooltip(shown)
  shown = null
}

function hideTooltipCard(key = null) {
  if (key == null || dismissedRow?.key == key)
    dismissedRow = null
  if (key == null || pending?.key == key) {
    pending?.unitLinks?.close()
    pending = null
    gui_scene.clearTimer(TIMERS_TIMER)
  }
  if (key == null || shown?.key == key)
    hideShownCard()
}

let requestNativeTooltipCard = @(key, tooltipId, rect, onNoCard, delay = null)
  requestTooltipCard(key, object_to_json_string(parse_json(tooltipId).__update({ noDaguiFallback = true }), false),
    rect, onNoCard, null, false, delay)

let mkTaskTooltip = @(canShow, keyPrefix = "") function(tooltipId, key, comp) {
  if (tooltipId == null)
    return comp
  let owner = $"{keyPrefix}{key}"
  let close = @() hideTooltipCard(owner)
  return comp.__merge({ key, behavior = Behaviors.Button, skipDirPadNav = true, eventPassThrough = true,
    onHover = @(on, evt) on && canShow()
      ? requestNativeTooltipCard(owner, tooltipId, evt.targetRect, close) : close()
    onDetach = close
  })
}

function leaveTooltipCard(key) {
  if (dismissedRow?.key == key)
    dismissedRow = null
  let req = pending
  if (req?.key != key)
    return
  function checkLeave() {
    if (pending != req || req.overCard)
      return
    if (req.unitLinks != null) {
      let pos = darg.get_mouse_cursor_pos()
      if (req.unitLinks.isCursorOn(pos.x, pos.y) || (shown?.key == key && isCursorOnTooltip(shown, pos)))
        return gui_scene.resetTimeout(LEAVE_GRACE_SEC, checkLeave, LEAVE_TIMER)
    }
    hideTooltipCard(key)
  }
  gui_scene.resetTimeout(LEAVE_GRACE_SEC, checkLeave, LEAVE_TIMER)
}

let mkUnitPanel = @(view, width, timers, imageCut, statsScroll, mkTooltipInput, dismissOnClick)
  mkUnitInfoPanel(view, width, {
    keyPrefix = "unitCard"
    timersW = view?.timers == null ? null : timers
    isUnitPickerForm = dismissOnClick
    imageCut, statsScroll, mkTooltipInput
  })

let wrapUnitCard = @(view, panel) {
  size = [panelW, SIZE_TO_CONTENT]
  children = [panel, topLine, mkUnitTopLine(view)]
}

let mkUnitCard = @(view, timers, imageCut, statsScroll, mkTooltipInput, dismissOnClick)
  wrapUnitCard(view, mkUnitPanel(view, panelW, timers, imageCut, statsScroll, mkTooltipInput, dismissOnClick))

function mkFittedUnitCard(view, timers, maxH, scrollOffset = null, mkTooltipInput = null, dismissOnClick = false) {
  maxH = max(1, maxH)
  let card = mkUnitCard(view, timers, 0, null, mkTooltipInput, dismissOnClick)
  let cut = calc_comp_size(card)[1] - maxH
  if (cut <= 0)
    return card
  let statsScroll = scrollOffset == null ? null : { maxH, offset = scrollOffset }
  let cutCard = mkUnitCard(view, timers, cut, statsScroll, mkTooltipInput, dismissOnClick)
  if (statsScroll == null)
    return cutCard
  let cutHeight = calc_comp_size(cutCard)[1]
  if (cutHeight <= maxH)
    return cutCard
  let contentHeight = Watched(cutHeight)
  let scroll = scrollBox({ size = [panelW, maxH], contentHeight, scrollOffsY = scrollOffset },
    function(innerW, _offset, _h) {
      let panel = mkUnitPanel(view, innerW, timers, cut, null, mkTooltipInput, dismissOnClick)
      return panel.__update({ behavior = Behaviors.RecalcHandler,
        onRecalcLayout = @(_initial, elem) contentHeight.set(elem.getHeight()) })
    })
  return wrapUnitCard(view, { key = "unitCardFullScroll", size = [panelW, maxH], children = scroll })
}

function mkUnitCardTooltip(view, timers, rect, side, scrollOffset = null, mkTooltipInput = null, dismissOnClick = false) {
  let maxH = ((side == "center" || side == "bottom") && rect != null
    ? side == "bottom" ? sh(100) - safeT - rect.b
      : max(rect.t - safeT, sh(100) - safeT - rect.b)
    : sh(100) - 2 * safeT
  ) - 2 * (margin + dpPx)
  let fittedScroll = scrollOffset != null ? scrollOffset : side == "bottom" ? Watched(0) : null
  let card = side == "center" || fittedScroll != null
    ? mkFittedUnitCard(view, timers, maxH, fittedScroll, mkTooltipInput, dismissOnClick)
    : mkUnitCard(view, timers, 0, null, mkTooltipInput, dismissOnClick)
  return { rect, side, bgOvr = unitCardBg, content = card }
}

function showUnitCard(owner, tooltipId, rect, side, view, timers) {
  timersW.set(timers)
  gui_scene.clearTimer(TIMERS_TIMER)
  let { key, unitName } = pending
  if (view?.timers != null)
    gui_scene.setInterval(1.0,
      @() eventbus_send("tooltipCard.timers", { key, tooltipId, unitName, viewTimers = view.timers }), TIMERS_TIMER)
  let req = pending
  let { unitLinks } = req
  unitLinks?.close()
  let input = unitLinks?.mkTooltipInput(owner, req.dismissOnClick)
  let card = mkUnitCardTooltip(view, timersW, rect, side, null, input, req.dismissOnClick)
  card.overlays <- unitLinks?.cards
  if (req.dismissOnClick)
    card.bgOvr = unitCardBg.__merge({
      behavior = Behaviors.Button
      stopMouse = true
      skipDirPadNav = true
      function onElemState(sf) {
        if (pending != req)
          return
        let wasOver = req.overCard
        req.overCard = (sf & S_HOVER) != 0
        if (wasOver && !req.overCard)
          leaveTooltipCard(key)
      }
      function onClick(evt = null) {
        if (pending != req)
          return
        hideTooltipCard(key)
        if (evt != null && rect != null && rect.l <= evt.screenX && evt.screenX <= rect.r
            && rect.t <= evt.screenY && evt.screenY <= rect.b)
          dismissedRow = req
      }
    })
  showCardTooltip(card.__update({ key = owner, delay = slotCardDelay() }))
}


let withHolderFill = @(card) card.__update({ rendObj = ROBJ_SOLID, color = cssColors.frameHeaderBackgroundColor })
let mkWeaponCard = @(rect, side, view) { rect, side, ...weaponTooltipFrame, content = withHolderFill(mkWeaponTooltip(view)) }
let mkModificationCard = @(rect, side, view)
  { rect, side, ...weaponTooltipFrame, content = withHolderFill(mkModificationTooltip(view)) }
let mkDmUnitCard = @(rect, side, view) { rect, side, bgOvr = unitCardBg, content = mkUnitDmTooltip(view) }
let mkSimpleUnitCard = @(rect, side, view) { rect, side, bgOvr = unitCardBg,
  content = { size = [panelW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
    view.title == null ? null : textArea(view.title, fontsState.get("normal"), cssColors.activeTextColor)
      .__update({ margin = [0, 0, blockGap, 0] })
    ...[view.shortDesc, view.description].map(@(s) s == null ? null
      : textArea(s, fontsState.get("normal"), cssColors.commonTextColor))
  ] } }


let nestedUnitCardBuilders = freeze({
  UNIT_DM_TOOLTIP = mkDmUnitCard
  UNIT_INFO_APS = mkDmUnitCard
  WEAPON_PRESET_TIER = mkWeaponCard
  MODIFICATION = mkModificationCard
  MODIFICATION_DELAYED_TIER = mkModificationCard
  SINGLE_BULLET = mkModificationCard
  INFANTRY_WEAPON = mkModificationCard
  INFANTRY_ARMOR = @(rect, side, view)
    { rect, side, ...weaponTooltipFrame, content = withHolderFill(mkInfantryArmorTooltip(view)) }
  UNIT_SIMPLE_TOOLTIP = mkSimpleUnitCard
  SHIP_ENGINE_TOOLTIP = mkSimpleUnitCard
  UNIT_INFO_ARMOR = mkSimpleUnitCard
  UNIT_INFO_PROTECTION_TYPE = mkSimpleUnitCard
})

let showWeaponCard = @(key, _id, rect, side, view, _timers)
  showCardTooltip(mkWeaponCard(rect, side, view).__update({ key }))
let showShellCard = @(key, _id, rect, side, view, _timers)
  showCardTooltip(mkModificationCard(rect, side, view).__update({ key }))
let showTextCard = @(key, _id, rect, side, text, _timers) text == "" ? null
  : showCardTooltip({ key, rect, side, content = { padding = const [1, 0],
    children = mkTooltipText(text, const { lineSpacing = LINE_SPACING, parSpacing = LINE_SPACING }) } })
function showItemCard(owner, tooltipId, rect, side, view, _timers) {
  gui_scene.clearTimer(TIMERS_TIMER)
  let req = pending
  if (view?.isTimed)
    gui_scene.setInterval(1.0, @() pending == req ? eventbus_send("tooltipCard.request", { key = req.key, tooltipId })
      : gui_scene.clearTimer(TIMERS_TIMER), TIMERS_TIMER)
  if (isEqual(req?.itemView, view))
    return
  req.itemView <- view
  showCardTooltip({ key = owner, rect, side, content = mkItemTooltip(view), delay = slotCardDelay() })
}

let { mkTaskCardContent } = mkTaskCardParts(null, @(_id, _key, comp) comp,
  { hasRequirements = false, fontNormal = fontsState.get("small") })
function showTaskCard(key, _id, rect, side, view, _timers) {
  let width = cssConst("unlockBlockWidth")
  showCardTooltip({ key, rect, side, content = { size = [width, SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
    children = mkTaskCardContent(view, true, width, view.status == "done" || view.status == "expired") } })
}

let cardShowers = freeze({
  USER_LOG_REWARD = @(key, _id, rect, side, view, _timers)
    showCardTooltip({ key, rect, side, content = mkUserLogRewardTooltip(view) })
  DEBRIEF_STAT_ROW = @(key, _id, rect, side, view, _timers)
    showCardTooltip({ key, rect, side, content = mkDebriefStatRowTooltip(view) })
  ITEM = showItemCard
  SUBTROPHY = showTextCard
  PRIZE = showItemCard
  INVENTORY = showItemCard
  DAILY_FREE_SPARE = showItemCard
  MP_STAT_PLAYER = @(key, _id, rect, side, view, _timers)
    showCardTooltip(mkContactTooltip(view, key).__update({ rect, side }))
  MP_STAT_PLAYER_PARAM = showTextCard
  REWARD_TOOLTIP = @(key, _id, rect, side, view, _timers) showCardTooltip({ key, rect, side,
    content = "icon" in view ? mkMarkupIcon(view.icon, const [128, 128])
      : "image" in view ? mkImage(view.image, [128, 128 / max(0.01, view.ratio)])
      : mkTooltipText(view.text, { maxWidth = px("0.5@sf") }) })
  BATTLE_TASK = showTaskCard
  BATTLE_PASS_CHALLENGE = showTaskCard
  UNLOCK_SHORT = @(key, _id, rect, side, view, _timers)
    showCardTooltip({ key, rect, side, content = shortUnlockTooltip(view) })
  UNLOCK = @(key, _id, rect, side, view, _timers)
    showCardTooltip({ key, rect, side, content = mkUnlockBlock(view,
      cssConst("unlockBlockWidth") - 2 * cssConst("framePadding")) })
  DECORATION = @(key, _id, rect, side, view, _timers) showTooltip({ key, rect, side, content = mkDecorationTooltip(view) })
  DAMAGE_DECAL = @(key, _id, rect, side, view, _timers) showTooltip({ key, rect, side, content = mkDecorationTooltip(view) })
  UNIT = showUnitCard
  WEAPON = showWeaponCard
  SPARE = showShellCard
  SINGLE_WEAPON = showWeaponCard
  WEAPON_PRESET_TIER = @(key, _tooltipId, rect, _side, view, _timers)
    showCardTooltip(mkWeaponCard(rect, "outside", view).__update({ key }))
  MODIFICATION = showShellCard
  SINGLE_BULLET = showShellCard
})

eventbus_subscribe("respawn.hideTooltipCard", function(_) {
  foreach (key in [pending?.key, shown?.key])
    if (type(key) == "string" && key.startswith("respawn"))
      hideTooltipCard(key)
})

eventbus_subscribe("tooltipCard.view", function(p) {
  if (pending == null || pending.key != p?.key || pending.tooltipId != p?.tooltipId || pending.requestId != p?.requestId)
    return
  let respawnNonKineticShell = p?.respawnNonKineticShell ?? false
  if (p?.view == null) {
    let { onNoCard } = pending
    if (onNoCard == null)
      return
    pending = null
    hideShownCard()
    return onNoCard()
  }
  let { key, tooltipId, rect, onCard } = pending
  if (pending.onShellCard != null
      && (respawnNonKineticShell || p.view?.bulletPenetrationData?.kineticPenetration?.tooltipId != null)) {
    hideShownCard()
    let { onShellCard } = pending
    pending = null
    onShellCard(p.view, p?.side ?? "right")
    return
  }
  let ttype = p?.ttype
  let showCard = cardShowers?[ttype]
  if (showCard == null)
    return
  pending.onCard = null
  pending.unitName <- p?.unitName
  pending.ttype <- ttype
  
  shown = shown?.key == key ? shown : freeze({ key })
  onCard?()
  showCard(shown, tooltipId, rect, p?.side ?? "right", p.view, p?.timers)
})

eventbus_subscribe("tooltipCard.refillUnit", @(unitName) unitName != null && pending?.unitName == unitName
  ? eventbus_send("tooltipCard.request", { key = pending.key, tooltipId = pending.tooltipId,
    ...(pending.unitLinks != null ? { hasUnitCardLinks = true } : null) }) : null)
eventbus_subscribe("tooltipCard.refillItems", @(_) pending?.ttype == "ITEM" || pending?.ttype == "INVENTORY"
  ? eventbus_send("tooltipCard.request", { key = pending.key, tooltipId = pending.tooltipId }) : null)
eventbus_subscribe("tooltipCard.timersView", @(p) pending != null && pending.key == p?.key && pending.tooltipId == p?.tooltipId
  ? timersW.set(p?.timers) : null)

let hasTooltipCard = @(tooltipId) tooltipId != "" && parse_json(tooltipId)?.ttype in cardShowers

return freeze({ mkTaskTooltip, requestNativeTooltipCard, requestTooltipCard, showTooltipCard, showUnitPickerCard,
  hideTooltipCard, leaveTooltipCard, hasTooltipCard,
  mkUnitCardTooltip, nestedUnitCardBuilders, mkFittedUnitCard })
