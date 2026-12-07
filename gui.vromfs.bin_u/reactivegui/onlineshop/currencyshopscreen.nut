from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send, eventbus_subscribe
from "lastInputMonitor" import DEV_GAMEPAD, get_last_used_device_mask
from "%rGui/dagui/units.nut" import px, roundPx
from "%rGui/components/text.nut" import textArea, mkLinkContent
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/gamercard/gamercard.nut" import mkHeaderBalance, chapterSeparator
from "%appGlobals/onlineShop/currencyShopState.nut" import currencyShopScreen
import "%rGui/components/button.nut" as button
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let [fontSmall, fontNormal, fontMedium, fontBigBold] = ["small", "normal", "medium", "bigBold"].map(fontsState.get)
let [tileW, tileH, tileMargin] = [342, 230, 24].map(@(v) px($"({v}@sf/@pf) \\ 1"))
let [headerH, tilePad, digitH, iconSize, captionTop, listTop, textTop, smallGap, spaceGap] =
  [70, 12, 52, 158, 40, 16, 4, 2, 14].map(@(v) px($"{v}@sf/@pf"))
let dpPx = px("1@dp")
const COLUMNS = 3
let colW = COLUMNS * tileW + (COLUMNS + 1) * tileMargin
let captionSize = [roundPx(0.95 * colW), SIZE_TO_CONTENT]
let viewW = px("1@swOrRwInVr")
let viewH = px("1@shOrRhInVr")
let bannerSize = [viewW, min(roundPx(0.212 * viewW), roundPx(0.4 * viewH))]

const BG_COLOR = 0xFF141D28
const TILE_COLOR = 0xFF242B34

let cursorNavAnchor = [elemw(80), elemh(90)]
let captionTags = freeze({ b = { font = fontMedium } })
let rightAlign = freeze({ halign = ALIGN_RIGHT })

let linkPos = freeze({ pos = [0, -2 * dpPx] })
let hoverFrame = freeze({ size = FLEX, rendObj = ROBJ_FRAME, borderWidth = dpPx, color = 0xFF464F5A })

let sendAction = @(action, params = {}) eventbus_send("currencyShop.action", { ...params, action })
let [currencyW, captionW, rowsW] = ["currency", "caption", "rows"].map(@(f) Computed(@() currencyShopScreen.get()[f]))
let hoveredOffer = Watched(null)

let offerKey = @(id) $"currency_offer_{id}"
function focusOffer(id) {
  if ((get_last_used_device_mask() & DEV_GAMEPAD) != 0)
    moveCursorToKey(offerKey(id))
}

eventbus_subscribe("currencyShop.focus", @(p) focusOffer(p.id))

function mkBuyButton(id, externalLink) {
  let style = externalLink ? { content = mkLinkContent(loc("mainmenu/btnBuy"), fontNormal, linkPos) }
    : { text = loc("mainmenu/btnBuy"), visualStyle = "purchase", hasGlance = true }
  return { size = FLEX, padding = tilePad, halign = ALIGN_RIGHT, valign = ALIGN_BOTTOM, children = button(
    style.__update({ id = $"currency_buy_{id}", hotkey = JB.Confirm, hintKey = JB.A, skipDirPadNav = true, margin = 0 }),
    @() sendAction("buy", { id })) }
}

let mkDigits = @(digits) { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, flow = FLOW_HORIZONTAL,
  children = digits.map(@(d) { size = [px($"{d.ratio}*52@sf/@pf"), digitH], rendObj = ROBJ_IMAGE,
    margin = [0, 0, 0, d.needSpace ? spaceGap : smallGap], image = Picture(d.src) }) }

function mkTile(row, idx, headerPic) {
  let { id, itemIcon, externalLink, amount, cost, savingText, digits } = row
  let key = offerKey(id)
  let buyButton = mkBuyButton(id, externalLink)
  return {
    key
    size = [tileW, tileH]
    pos = [tileMargin + (idx % COLUMNS) * (tileW + tileMargin), (idx / COLUMNS) * (tileH + tileMargin)]
    rendObj = ROBJ_SOLID
    color = TILE_COLOR
    behavior = Behaviors.Button
    cursorNavAnchor
    onElemState = @(s) (s & S_HOVER) != 0 ? hoveredOffer.set(id)
      : hoveredOffer.get() == id ? hoveredOffer.set(null)
      : null
    onAttach = idx != 0 ? null
      : @() focusOffer(id)
    children = [
      { size = [FLEX, headerH], padding = [0, tilePad, smallGap, 0], rendObj = ROBJ_IMAGE, image = headerPic,
        children = mkDigits(digits) }
      { size = iconSize, vplace = ALIGN_BOTTOM, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
        image = Picture(itemIcon) }
      { size = FLEX_H, pos = [0, headerH], padding = [textTop, tilePad, 0, 0], flow = FLOW_VERTICAL, children = [
        textArea(amount, fontSmall, 0xFFFAFAFA, rightAlign)
        cost == "" ? null : textArea(cost, fontBigBold, cssColors.activeTextColor, rightAlign)
        textArea(savingText, fontSmall, cssColors.activeTextColor, rightAlign)
      ] }
      @() { watch = hoveredOffer, size = FLEX, children = hoveredOffer.get() == id ? [hoverFrame, buyButton] : null }
    ]
  }
}

function offersList() {
  let headerPic = Picture($"!ui/images/ingame_currency_shop/{currencyW.get()}/item_header_bg.avif")
  return {
    key = "currency_shop_offers"
    watch = [rowsW, currencyW]
    size = [colW, (rowsW.get().len() + COLUMNS - 1) / COLUMNS * (tileH + tileMargin)]
    margin = [listTop + tileMargin, 0, 0, 0]
    children = rowsW.get().map(@(row, idx) mkTile(row, idx, headerPic))
  }
}

let caption = @() { watch = captionW, size = captionSize, hplace = ALIGN_CENTER, margin = [captionTop, 0, 0, 0],
  children = textArea(captionW.get(), fontNormal, cssColors.commonTextColor,
    { halign = ALIGN_CENTER, tagsTable = captionTags }) }

let banner = @() { watch = currencyW, size = bannerSize, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
  image = Picture($"!ui/images/ingame_currency_shop/{currencyW.get()}/header_banner.avif") }

return function() {
  let headerW = px("1@rw")
  return {
    size = [viewW, viewH]
    vplace = ALIGN_CENTER
    stopMouse = true
    stopHotkeys = true
    rendObj = ROBJ_SOLID
    color = BG_COLOR
    onDetach = @() hoveredOffer.set(null)
    children = [
      { size = FLEX, flow = FLOW_VERTICAL, children = [banner, { size = [colW, SIZE_TO_CONTENT], hplace = ALIGN_CENTER,
        flow = FLOW_VERTICAL, children = [caption, offersList] }] }
      { size = [headerW, SIZE_TO_CONTENT], pos = [(viewW - headerW) / 2, px("1@bh")], children = [
        { hplace = ALIGN_RIGHT, pos = [-px("1@buttonCloseHeight"), 0], children = mkHeaderBalance(chapterSeparator) }
        { key = "currency_shop_close", hplace = ALIGN_RIGHT,
          children = closeButton(@() sendAction("close"), $"^Esc | {JB.B}", 0) }
      ] }
    ]
  }
}
