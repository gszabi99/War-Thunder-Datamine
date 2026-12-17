
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "%appGlobals/hud/hudExpoState.nut" import hudExpoView, hudExpoCardAnchor, isExpoModelsHighQuality
from "eventbus" import eventbus_send, eventbus_subscribe, eventbus_unsubscribe
from "json" import parse_json
from "%rGui/components/text.nut" import mkText, mulAlpha, mkIconPicture
from "%rGui/components/tooltipCard.nut" import mkFittedUnitCard
from "%rGui/components/unitCardLinks.nut" import mkUnitCardLinks
from "%rGui/components/shellCardComponents.nut" import mkShellGraph
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/style/screenState.nut" import safeAreaSizeHud
from "%rGui/weapons/weaponTooltip.nut" import mkWeaponTooltip, mkModificationTooltip
import "%rGui/components/button.nut" as button
import "%rGui/hints/hints.nut" as hints
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%sqstd/underscore.nut" import isEqual
from "dagor.workcycle" import deferOnce

const CARD_KEY = "hudExpoCard"
const TIMERS_TIMER_HUD = "hudExpoCardTimers"
const TIMERS_TIMER_MAP = "showroomMapCardTimers"

let [buttonsBottom, hintH, cardW, dotSize] = ["24@sf/@pf", "30@sf/@pf", "574@sf/@pf", "60@sf/@pf"]
  .map(px)
let buttonMargin = cssConst("buttonMargin")
let unitMargin = cssConst("modalInfoWindowMargin")
let shadowSide = px("3@sf/@pf")
let shadowTop = px("1@sf/@pf")
let shadowSvg = px("40@sf/@pf")
let shadowPad = [shadowTop, shadowSide, px("5@sf/@pf"), shadowSide].map(@(v) max(v - 1, 0))

let centerShift = (shadowPad[2] - shadowPad[0]) / 2
let cardGap = px("16@sf/@pf")
let textFont = fontsState.get("normal")

let sendAction = @(action) eventbus_send("hudExpo.action", { action })
let isExpoShown = Computed(@() hudExpoView.get() != null)
let cardId = Computed(@() hudExpoView.get()?.cardId)
let mapCardId = Computed(@() hudExpoView.get()?.mapCardId)
let buttonsWidth = Watched(0)
local prevButtonKeys = null

function sendCardRequest(id) {
  if (id == null)
    return
  eventbus_send("tooltipCard.request",
    { key = CARD_KEY, tooltipId = id, hasUnitCardLinks = parse_json(id)?.ttype == "UNIT" })
}

function mkButtonContent(btn) {
  let { shortcutId, text, isLink, isWarning } = btn
  let hint = {
    size = [SIZE_TO_CONTENT, hintH]
    minWidth = hintH
    margin = [0, cssConst("blockInterval"), 0, 0]
    vplace = ALIGN_CENTER
    children = hints("".concat("{{", shortcutId, "}}"), { place = "expoButton" })
  }
  let contentKey = $"expo_content_{btn.id}"
  return function(sf, _isEnabled, textColor) {
    let linkColor = (sf & (S_HOVER | S_ACTIVE)) != 0 ? cssColors.linkTextHoverColor : cssColors.linkTextColor
    return {
      key = contentKey
      size = FLEX_V
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        hint
        {
          flow = FLOW_VERTICAL
          children = [
            mkText(text, textFont, isLink ? linkColor : isWarning ? cssColors.redMenuButtonColor : textColor)
            isLink ? { size = [FLEX, 1], rendObj = ROBJ_SOLID, color = linkColor } : null
          ]
        }
      ]
    }
  }
}

function mkExpoButton(btn, width) {
  let onClick = @() sendAction(btn.action)
  return {
    hotkeys = [[$"^@{btn.shortcutId}", onClick]]
    children = button({
      id = btn.id
      minWidth = width
      contentLeft = true
      margin = buttonMargin
      visualStyle = btn.visualStyle
      hasGlance = btn.visualStyle == "purchase"
      content = mkButtonContent(btn)
    }, onClick)
  }
}


function refreshButtonsWidth() {
  let buttons = hudExpoView.get()?.buttons ?? []
  let width = buttons.len() == 0 ? 0
    : calc_comp_size({ flow = FLOW_VERTICAL, children = buttons.map(@(btn) mkExpoButton(btn, 0).children) })[0]
      - 2 * buttonMargin
  buttonsWidth.set(width)
}

function onHudExpoChanged(data) {
  let keys = (data?.buttons ?? []).map(@(b) [b.shortcutId, b.text])
  if (isEqual(keys, prevButtonKeys))
    return
  prevButtonKeys = keys
  deferOnce(refreshButtonsWidth)
}


let onHintsChanged = @(_) deferOnce(refreshButtonsWidth)

let expoButtons = @() {
  watch = [hudExpoView, buttonsWidth]
  vplace = ALIGN_BOTTOM
  margin = [0, 0, buttonsBottom, 0]
  flow = FLOW_VERTICAL
  children = (hudExpoView.get()?.buttons ?? []).map(@(btn) mkExpoButton(btn, buttonsWidth.get()))
}

function mkUnitCard(view, hudH, cardTimers, statsOffset, cardLinks) {
  let maxH = (0.92 * hudH).tointeger() - 2 * unitMargin
  
  let card = mkFittedUnitCard(view.__merge({ secondaryWeapon = null }), cardTimers, maxH, statsOffset,
    cardLinks.mkTooltipInput(view))
  return { padding = unitMargin, children = card }
}


let mkCardBox = @(content, isUnit) {
  minWidth = isUnit ? cardW + 2 : 0
  padding = 1
  rendObj = ROBJ_BOX
  fillColor = cssColors.frameHeaderBackgroundColor
  borderColor = cssColors.modalInfoBorderColor
  borderWidth = 1
  children = content
}

let cardShadow = @() { size = FLEX, children = commonBg({ repeat = "expand", position = "5, 0, 5, 10",
  image = $"#ui/gameuiskin#modalInfoShadow.svg:{shadowSvg}:{shadowSvg}:K" }) }


let centerDot = @() {
  size = dotSize
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  image = mkIconPicture("#ui/gameuiskin#shell_projection.svg", dotSize)
  color = mulAlpha(0xFFFFFFFF, 128)
}

let lowQualityModelWarning = @() isExpoModelsHighQuality.get() ? { watch = isExpoModelsHighQuality } : {
  watch = isExpoModelsHighQuality
  key = "lowQualityModelWarning"
  size = FLEX_H
  pos = [0, px("740@sf/@pf")]
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  font = Fonts.small_text_hud
  color = cssColors.warningTextColor
  text = loc("low_quality_model_in_hangar")
}


function mkExpoHud(showHudChrome, timersTimerId, linkKeyPrefix) {
  let cardView = Watched(null)
  let cardTimers = Watched(null)
  let statsOffset = Watched(0)
  let cardLinks = mkUnitCardLinks({ isOwnerShown = @(view) view == cardView.get()?.view,
    cardKey = $"{linkKeyPrefix}LinkCard", graphLinkKey = $"{linkKeyPrefix}PenetrationLink",
    graphKey = $"{linkKeyPrefix}PenetrationGraph" })
  let shellGraph = mkShellGraph($"{linkKeyPrefix}ShellGraphLink", $"{linkKeyPrefix}ShellGraph")
  function closeLinkCards(_ = null) {
    cardLinks.close()
    shellGraph.close()
  }
  let closeShellGraph = @(_) shellGraph.close()
  let mkGraphLink = @(view) @(id) shellGraph.mkLink(id, @() cardView.get()?.view == view, true)
  let shownCard = Watched(null)
  let shellCardX = Watched(0)
  local requestedId = null
  local isCardOnLeft = false
  let isViewMine = Computed(@() (hudExpoView.get()?.isMapHover ?? false) == !showHudChrome)
  let viewCardId = showHudChrome ? cardId : mapCardId

  let mkShellCard = @(view, _) mkModificationTooltip(view, mkGraphLink(view))
  let cardBuilders = {
    UNIT = @(view, hudH) mkUnitCard(view, hudH, cardTimers, statsOffset, cardLinks)
    MODIFICATION = mkShellCard
    SINGLE_BULLET = mkShellCard
    SINGLE_WEAPON = @(view, _) mkWeaponTooltip(view, mkGraphLink(view))
  }

  function updateTimers() {
    let card = cardView.get()
    let viewTimers = card?.view?.timers
    if (viewTimers == null)
      return
    eventbus_send("tooltipCard.timers", { key = CARD_KEY, tooltipId = viewCardId.get(), unitName = card.unitName, viewTimers })
  }

  function onCardView(p) {
    if (p?.key != CARD_KEY || p?.tooltipId != viewCardId.get())
      return
    cardTimers.set(p?.timers)
    cardView.set(p?.view == null ? null : { ttype = p.ttype, view = p.view, unitName = p?.unitName })
  }

  function onTimersView(p) {
    if (p?.key != CARD_KEY || p?.tooltipId != viewCardId.get())
      return
    let timers = p?.timers
    if (!isEqual(timers, cardTimers.get()))
      cardTimers.set(timers)
  }

  
  let onRefillUnit = @(unitName) unitName != null && viewCardId.get() != null && cardView.get()?.unitName == unitName
    ? sendCardRequest(viewCardId.get()) : null

  
  function requestCard(id) {
    if (id == requestedId)
      return
    requestedId = id
    cardView.set(null)
    cardTimers.set(null)
    statsOffset.set(0)
    sendCardRequest(id)
  }

  
  
  function updateShownCard(_ = null) {
    closeLinkCards()
    let card = cardView.get()
    let build = cardBuilders?[card?.ttype]
    let content = build == null ? null : build(card.view, safeAreaSizeHud.get().size[1])
    if (content == null) {
      shownCard.set(null)
      return
    }
    let isUnit = card.ttype == "UNIT"
    let box = { children = [cardShadow, { padding = shadowPad, children = mkCardBox(content, isUnit) }] }
    shownCard.set({ box, isUnit, width = showHudChrome && isUnit ? 0 : calc_comp_size(box)[0] - 2 * shadowSide })
  }
  let shownSources = [cardView, safeAreaSizeHud]

  
  function placeShellCard(_ = null) {
    let cardWidth = shownCard.get()?.width ?? 0
    let anchor = hudExpoCardAnchor.get()
    let { borders, size } = safeAreaSizeHud.get()
    let rw = size[0]
    local x = shellCardX.get()
    if (anchor == null || anchor[0] > anchor[1])
      isCardOnLeft = false
    else {
      let left = max(0, anchor[0] - borders[1])
      let right = min(rw, anchor[1] - borders[1])
      if (right > left) {
        let leftX = left - cardGap - cardWidth
        let rightX = right + cardGap
        let fitsLeft = leftX >= 0
        let fitsRight = rightX + cardWidth <= rw
        if (isCardOnLeft ? (!fitsLeft && fitsRight) : (!fitsRight && fitsLeft))
          isCardOnLeft = !isCardOnLeft
        x = clamp(isCardOnLeft ? leftX : rightX, 0, max(0, rw - cardWidth))
      }
    }
    shellCardX.set(x.tointeger())
  }
  let placeSources = [hudExpoCardAnchor, shownCard, safeAreaSizeHud]

  function infoCard() {
    let card = shownCard.get()
    if (card == null)
      return { watch = shownCard }
    let anchoredCard = { watch = [shownCard, shellCardX], vplace = ALIGN_CENTER,
      pos = [shellCardX.get() - shadowSide, centerShift], children = card.box }
    if (showHudChrome)
      return card.isUnit
        ? { watch = shownCard, hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, pos = [shadowSide, centerShift], children = card.box }
        : anchoredCard
    
    return anchoredCard.__merge({ behavior = Behaviors.Button, skipDirPadNav = true })
  }

  let expoArea = @() {
    watch = [safeAreaSizeHud, isViewMine]
    pos = [safeAreaSizeHud.get().borders[1], safeAreaSizeHud.get().borders[0]]
    size = safeAreaSizeHud.get().size
    children = [
      showHudChrome && isViewMine.get() ? expoButtons : null,
      isViewMine.get() ? infoCard : null,
      showHudChrome ? centerDot : null,
      showHudChrome ? lowQualityModelWarning : null,
    ]
  }

  return @() {
    watch = isExpoShown
    size = FLEX
    function onAttach() {
      eventbus_subscribe("tooltipCard.view", onCardView)
      eventbus_subscribe("tooltipCard.timersView", onTimersView)
      eventbus_subscribe("tooltipCard.refillUnit", onRefillUnit)
      requestCard(viewCardId.get())
      viewCardId.subscribe(requestCard)
      shownSources.each(@(w) w.subscribe(updateShownCard))
      updateShownCard()
      placeSources.each(@(w) w.subscribe(placeShellCard))
      placeShellCard()
      gui_scene.setInterval(1.0, updateTimers, timersTimerId)
      statsOffset.subscribe(closeLinkCards)
      isViewMine.subscribe(closeLinkCards)
      shellCardX.subscribe(closeShellGraph)
      if (showHudChrome) {
        eventbus_subscribe("hints.configResponse", onHintsChanged)
        refreshButtonsWidth()
        hudExpoView.subscribe(onHudExpoChanged)
      }
    }
    function onDetach() {
      statsOffset.unsubscribe(closeLinkCards)
      isViewMine.unsubscribe(closeLinkCards)
      shellCardX.unsubscribe(closeShellGraph)
      closeLinkCards()
      gui_scene.clearTimer(timersTimerId)
      placeSources.each(@(w) w.unsubscribe(placeShellCard))
      shownSources.each(@(w) w.unsubscribe(updateShownCard))
      shownCard.set(null)
      isCardOnLeft = false
      viewCardId.unsubscribe(requestCard)
      eventbus_unsubscribe("tooltipCard.refillUnit", onRefillUnit)
      eventbus_unsubscribe("tooltipCard.timersView", onTimersView)
      eventbus_unsubscribe("tooltipCard.view", onCardView)
      cardView.set(null)
      cardTimers.set(null)
      requestedId = null
      if (showHudChrome) {
        hudExpoView.unsubscribe(onHudExpoChanged)
        eventbus_unsubscribe("hints.configResponse", onHintsChanged)
        prevButtonKeys = null
      }
    }
    children = isExpoShown.get()
      ? [expoArea, ...cardLinks.cards, cardLinks.backKeys, shellGraph.component, shellGraph.backKeys]
      : null
  }
}

return freeze({
  hudExpo = mkExpoHud(true, TIMERS_TIMER_HUD, "hudExpo")
  showroomMapCard = mkExpoHud(false, TIMERS_TIMER_MAP, "showroomMap")
})
