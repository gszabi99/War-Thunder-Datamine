from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "lastInputMonitor" import DEV_GAMEPAD, get_last_used_device_mask
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture, pictureName, textArea
from "%rGui/components/wndFrame.nut" import frameHeader
from "%rGui/components/popupFilter.nut" import mkPopupFilter
from "%rGui/components/unitInfoPanel.nut" import mkUnitInfoPanel
from "%rGui/components/unitSlot.nut" import getPlateColorsPrefix
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/components/optionRows.nut" import scrollToRow
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/gamercard/gamercard.nut" import mkHeaderBalance, chapterSeparator
from "%appGlobals/wishlist/wishlistScreenState.nut" import wishlistScreen
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/navBar.nut" as mkNavBar
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColorTable.nut" as cssColorTable

const ROW_COLOR = 0xFF191C23
const ROW_SELECTED_COLOR = 0xFF3E494F
const ROW_BORDER_COLOR = 0xFF54656D

let soundWt = require_optional("sound_wt")
let [fontTiny, fontSmall, fontNormal, fontNormalBold] = ["tiny", "small", "normal", "normalBold"].map(@(f) fontsState.get(f))
let [bw, dpPx, bi, framePad, frameTop, navBarH, btnH, trashH, bottomPanelH, infoW, infoMargin, topLineH] = ["bw", "dp",
  "blockInterval", "framePadding", "frameTopPadding", "frameFooterHeight", "buttonHeight", "trashButtonHeight",
  "bottomMenuPanelHeight", "modalInfoWindowWidth", "modalInfoWindowMargin", "unitTooltipTopLineHeight"].map(cssConst)
let [rowH, mainGap, infoColW, searchW] = [176, 20, 630, 450].map(@(v) px($"{v}@sf/@pf"))
let frameW = px("@rw")
let frameH = min(px("@rh"), px("sh-@bottomMenuPanelHeight"))
let framePos = [bw, roundPx((sh(100) - frameH - bottomPanelH) / 2.0)]
let innerW = frameW - 2 * framePad
let mainTop = frameTop + dpPx + mainGap
let mainH = frameH - mainTop - navBarH
let listW = innerW - infoColW
let listH = mainH - btnH - bi
let nestW = innerW - listW - 2 * bi - dpPx
let imgW = roundPx(540.0 * rowH / 294)
let flagSize = [roundPx(0.4 * imgW), roundPx(0.4 * rowH)]
let unitImgSize = [imgW, roundPx(0.5 * imgW)]
let rowPad = 2 * bi
let discountPad = cssConst("discountBoxPadding")

let sendAction = @(action, params = {}) eventbus_send("wishlist.action", { ...params, action })
let field = @(name) Computed(@() wishlistScreen.get()[name])
let [titleW, countTextW, maxCountTextW, filterViewW, hasFilterW, rowsW, selectedW, emptyTextW, unitInfoW,
  unitTimersW] = ["title", "countText", "maxCountText", "filterView", "hasFilter", "rows", "selected", "emptyText",
  "unitInfo", "unitTimers"].map(field)
let selectedRowW = Computed(@() rowsW.get().findvalue(@(r) r.unitName == selectedW.get()))
let goBack = @() sendAction("back")


let markupText = @(text, font, color) { padding = const [1, 0], children = { rendObj = ROBJ_TEXTAREA,
  behavior = Behaviors.TextArea, preformatted = FMT_NO_WRAP | FMT_KEEP_SPACES, font, color, colorTable = cssColorTable,
  text } }


function mkDiscount(discount, xShare, key) {
  let textW = calc_str_box(discount, { font = fontNormal })[0]
  let w = max(roundPx(1.5 * btnH) + 2 * discountPad, textW + 2 * discountPad)
  return { key, size = [w, btnH], pos = [roundPx((1 - xShare) * w), -roundPx(0.8 * btnH)], hplace = ALIGN_RIGHT,
    rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#discount", w, btnH), transform = const { rotate = -30 },
    halign = ALIGN_CENTER, valign = ALIGN_CENTER,
    children = mkText(discount, fontNormal, cssColors.discountTextColor, const { fontFx = FFT_SHADOW }) }
}

let priceContent = @(text) @(_, __, color) markupText(text, fontNormal, color)


function mkBuyButtons(b, p) {
  let { unitName = null, isEnabled = null, discountShare = 0.45 } = p
  
  
  let params = { isEnabled, margin = 0, skipDirPadNav = true, eventPassThrough = unitName != null,
    hotkey = unitName == null ? "J:X" : null }
  let idOf = @(id) unitName == null ? id : $"{id}_{unitName}"
  let send = @(action) @() sendAction(action, { unitName })
  let withDiscount = @(btn, discount, key) discount == null ? btn
    : { children = [btn, mkDiscount(discount, discountShare, key)] }
  return [
    !b.hasShopButton ? null : withDiscount(button(params.__merge({ id = idOf("btnShop"), text = loc("mainmenu/btnOrder"),
      visualStyle = "purchase", hasGlance = true, image = "#ui/gameuiskin#store_icon.svg" }), send("shop")), b.shopDiscount,
      idOf("btn_shop_discount"))
    !b.hasBuyButton ? null : withDiscount(button(params.__merge({ id = idOf("btnBuy"), visualStyle = "purchase",
      hasGlance = true, content = priceContent(unitName == null ? b.navPriceText : b.rowPriceText) }), send("buy")),
      b.buyDiscount, unitName == null ? "buy_discount" : idOf("btn_buy_discount"))
    !b.hasMarketPlaceButton ? null : button(params.__merge({ id = idOf("btnMarketplace"), visualStyle = "secondary",
      text = loc("msgbox/btn_find_on_marketplace"), image = "#ui/gameuiskin#gc.svg" }), send("marketplace"))
    !b.hasUseCouponButton ? null : button(params.__merge({ id = idOf("btnUseCoupon"), visualStyle = "secondary",
      text = loc("item/consume/coupon"), image = "#ui/gameuiskin#gc.svg" }), send("coupon"))
    !b.hasGiftButton ? null : button(params.__merge({ id = idOf("btnGift"), visualStyle = "purchase", hasGlance = true,
      text = loc("wishlist/btnGift"), image = "#ui/gameuiskin#store_icon.svg" }), send("gift"))
    !b.hasConditionsButton ? null : button(params.__merge({ id = idOf("btnConditions"), visualStyle = "secondary",
      hasGlance = true, text = loc("sm_conditions") }), send("conditions"))
  ]
}

function mkTrashButton(unitName, isEnabledW) {
  let sf = Watched(0)
  let pic = mkIconPicture("#ui/gameuiskin#icon_trash_bin.svg", trashH)
  return @() {
    watch = [sf, isEnabledW]
    size = trashH
    rendObj = ROBJ_SOLID
    color = isEnabledW.get() && (sf.get() & S_HOVER) != 0 ? cssColors.buttonCloseColorHover : 0
    behavior = Behaviors.Button
    skipDirPadNav = true
    eventPassThrough = true
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    function onClick() {
      if (!isEnabledW.get())
        return
      soundWt?.playSound("click")
      sendAction("remove", { unitName })
    }
    children = { size = FLEX, rendObj = ROBJ_IMAGE, image = pic,
      color = !isEnabledW.get() ? cssColors.buttonFontColorDisabled
        : (sf.get() & S_HOVER) != 0 ? cssColors.buttonFontColorHover
        : cssColors.buttonFontColor }
  }
}

function selectRow(unitName) {
  if (selectedW.get() == unitName)
    return
  soundWt?.playSound("choose")
  sendAction("select", { unitName })
}

let hoveredRowW = Watched(null)

function mkRow(r, w) {
  let { unitName, unitFullName, unitType, unitAge, unitRating, countryImage, unitImage, comment, time } = r
  let isSelectedW = Computed(@() selectedW.get() == unitName)
  let isHoveredW = Computed(@() hoveredRowW.get() == unitName)
  let textW = w - imgW - 2 * rowPad
  let images = { size = [imgW, rowH], children = [
    { size = flagSize, rendObj = ROBJ_IMAGE, image = Picture(pictureName(countryImage)) }
    { size = unitImgSize, pos = [0, rowH - unitImgSize[1]], rendObj = ROBJ_IMAGE, image = Picture(pictureName(unitImage)) }
  ] }
  let texts = { size = [textW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
    markupText(unitFullName, fontNormalBold, cssColors.activeTextColor)
    unitType == "" ? null : markupText(unitType, fontSmall, cssColors.commonTextColor).__update({ margin = [bi, 0, 0, 0] })
    { margin = [bi, 0, 0, 0], flow = FLOW_HORIZONTAL, gap = bi, children = [
      { flow = FLOW_HORIZONTAL, children = [markupText($"{loc("shop/age")}{loc("ui/colon")}", fontSmall, cssColors.commonTextColor),
        markupText(unitAge, fontSmall, cssColors.activeTextColor)] }
      { flow = FLOW_HORIZONTAL, children = [
        markupText($"{loc("shop/battle_rating")}{loc("ui/colon")}", fontSmall, cssColors.commonTextColor),
        markupText(unitRating, fontSmall, cssColors.activeTextColor)] }
    ] }
    comment == "" ? null : { size = [roundPx(0.7 * textW), SIZE_TO_CONTENT], margin = [roundPx(0.5 * bi), 0, 0, 0],
      children = textArea(comment, fontSmall, cssColors.commonTextColor) }
  ] }
  
  texts.pos <- [0, roundPx((rowH - 2 * rowPad - calc_comp_size(texts)[1]) / 2.0)]
  let topRight = { size = [SIZE_TO_CONTENT, trashH], hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, gap = rowPad,
    valign = ALIGN_CENTER, children = [markupText(time, fontSmall, cssColors.commonTextColor),
      r.hasTrashBin ? mkTrashButton(unitName, isSelectedW) : null] }
  let buttons = { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, flow = FLOW_HORIZONTAL,
    children = mkBuyButtons(r, { unitName, isEnabled = isSelectedW, discountShare = 0.7 }) }
  let textBlock = { pos = [imgW + rowPad, rowPad], size = [textW, rowH - 2 * rowPad], children = [texts, topRight, buttons] }
  let frame = mkFocusFrame()
  
  function onElemState(s) {
    let isHover = (s & S_HOVER) != 0
    if (isHover || hoveredRowW.get() == unitName)
      hoveredRowW.set(isHover ? unitName : null)
    if (isHover && (get_last_used_device_mask() & DEV_GAMEPAD) != 0)
      selectRow(unitName)
  }
  return @() {
    watch = [isSelectedW, isHoveredW, showConsoleButtons]
    key = unitName
    size = [w, rowH]
    rendObj = ROBJ_BOX
    fillColor = isSelectedW.get() ? ROW_SELECTED_COLOR : ROW_COLOR
    borderColor = ROW_BORDER_COLOR
    borderWidth = isSelectedW.get() || isHoveredW.get() ? dpPx : 0
    behavior = Behaviors.Button
    onElemState
    onDetach = @() hoveredRowW.get() == unitName ? hoveredRowW.set(null) : null
    onClick = @() selectRow(unitName)
    children = [images, textBlock, showConsoleButtons.get() && isHoveredW.get() ? frame : null]
  }
}

let rowsH = Computed(@() max(0, rowsW.get().len() * (rowH + rowPad) - rowPad))
let listScrollOffs = Watched(0)

function mkList() {
  let list = scrollBox({ size = [listW, listH], contentHeight = rowsH, scrollOffsY = listScrollOffs },
    @(w, _, __) @() { watch = rowsW, size = [w, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, gap = rowPad,
      children = rowsW.get().map(@(r) mkRow(r, w)) }) 
  
  function showSelected(unitName) {
    let idx = rowsW.get().findindex(@(r) r.unitName == unitName)
    if (idx == null)
      return
    scrollToRow(listScrollOffs, listH, idx, rowH + rowPad)
  }
  function onAttach() {
    listScrollOffs.set(0)
    showSelected(selectedW.get())
    selectedW.subscribe(showSelected)
  }
  return { pos = [0, btnH + bi], onAttach, onDetach = @() selectedW.unsubscribe(showSelected), children = list }
}

function mkTopRow() {
  let searchTextW = Watched("")
  let filter = mkPopupFilter({ id = "wishlist_filter", columnsW = filterViewW, hotkey = "J:Y", popupHalign = ALIGN_CENTER,
    onChange = @(id, typeName, value) sendAction("filter", { id, typeName, value }) })
  let search = editBox({ id = "filter_edit_box", editHint = loc("contacts/search_placeholder"),
    function onCancel(_) {
      sendAction("searchCancel", { text = searchTextW.get() })
      searchTextW.set("")
    } }, searchTextW,
    function(_, text) {
      searchTextW.set(text)
      sendAction("search", { text })
    }, [FLEX, btnH])
  return {
    size = [listW, btnH]
    children = [
      @() { watch = [countTextW, maxCountTextW], vplace = ALIGN_CENTER, flow = FLOW_HORIZONTAL, valign = ALIGN_BOTTOM,
        children = countTextW.get() == null ? null : [markupText(countTextW.get(), fontSmall, cssColors.activeTextColor),
          markupText(maxCountTextW.get(), fontTiny, cssColors.commonTextColor)] }
      @() { watch = hasFilterW, size = [searchW, btnH], hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, gap = bi,
        children = hasFilterW.get() ? [filter, search] : null }
    ]
  }
}

let panelH = Watched(0)
let onPanelLayout = @(_, elem) panelH.set(elem.getHeight() + 2 * infoMargin)
let infoScrollOffs = Watched(0)
let showTooltip = @(p) sendAction("tooltip", p ?? {})
let timersParams = freeze({ keyPrefix = "wishlist", timersW = unitTimersW, onTooltip = showTooltip })
const COUNTRY_LINE_ID = "aircraft-country_and_level-tr"


function fitView(view) {
  let panel = mkUnitInfoPanel(view, infoW, timersParams)
  return calc_comp_size(panel)[1] <= mainH ? panel
    : mkUnitInfoPanel(view.__merge({ hiddenIds = (view?.hiddenIds ?? {}).__merge({ [COUNTRY_LINE_ID] = true }) }), infoW,
        timersParams)
}

let topLineSize = [infoW + 2 * infoMargin, topLineH]

function mkInfoPanel() {
  let topLine = @() { watch = unitInfoW, size = topLineSize, pos = const [0, -1], rendObj = ROBJ_SOLID,
    color = cssColors[$"{getPlateColorsPrefix(unitInfoW.get())}TopLineColor"] }
  let scroll = scrollBox({ size = [nestW, mainH], contentHeight = panelH, scrollOffsY = infoScrollOffs },
    @(_, __, ___) @() { watch = unitInfoW, children = unitInfoW.get() == null ? null : [topLine, {
      pos = [infoMargin, infoMargin], behavior = Behaviors.RecalcHandler, onRecalcLayout = onPanelLayout,
      children = fitView(unitInfoW.get()) }] })
  return { pos = [listW + bi, 0], flow = FLOW_HORIZONTAL, gap = bi, onAttach = @() infoScrollOffs.set(0), children = [
    { size = [dpPx, mainH], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }, scroll] }
}

let btnMargin = cssConst("buttonMargin")

function mkNavActions() {
  let trash = button({ id = "btnTrashBin", text = loc("msgbox/btn_remove"), margin = 0,
    image = "#ui/gameuiskin#icon_trash_bin.svg", hotkey = "J:RB" }, @() sendAction("remove"))
  let preview = button({ id = "btnPreview", text = loc("mainmenu/btnPreview"), image = "#ui/gameuiskin#btn_preview.svg",
    margin = 0, hotkey = "J:LS" }, @() sendAction("preview"))
  let goToUnit = button({ id = "btnGoToVechicle", text = loc("menu/goToVechicle"), margin = 0, hotkey = "J:RS" },
    @() sendAction("goToUnit"))
  return @() {
    watch = selectedRowW
    flow = FLOW_HORIZONTAL
    gap = btnMargin
    children = selectedRowW.get() == null ? null : [selectedRowW.get().hasTrashBin ? trash : null, preview,
      selectedRowW.get().hasGoToVechicleButton ? goToUnit : null]
      .extend(mkBuyButtons(selectedRowW.get(), {})) 
  }
}

function mkMain() {
  let list = mkList()
  let topRow = mkTopRow()
  let infoPanel = mkInfoPanel()
  return @() {
    watch = emptyTextW
    size = [innerW, mainH]
    pos = [framePad, mainTop]
    children = emptyTextW.get() != null
      ? [topRow, { size = FLEX, children = textArea(emptyTextW.get(), fontNormal, cssColors.activeTextColor,
          const { halign = ALIGN_CENTER }).__update({ vplace = ALIGN_CENTER }) }]
      : [topRow, list, infoPanel]
  }
}


let backdrop = fullScreenBlurPanel.__merge({ picSaturate = 0.7 })

return function() {
  let main = mkMain()
  let navButtons = mkNavActions()
  let backTextW = Watched(loc("mainmenu/btnBack"))
  return { size = FLEX, children = [backdrop, {
    size = [frameW, frameH]
    pos = framePos
    children = [
      @() { watch = titleW, size = [frameW, SIZE_TO_CONTENT],
        children = frameHeader(titleW.get(), backTextW, goBack, $"^Esc | {JB.B}") }
      { hplace = ALIGN_RIGHT, pos = [-px("1@buttonCloseHeight"), 0], children = mkHeaderBalance(chapterSeparator) }
      { size = [innerW, dpPx], pos = [framePad, frameTop], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }
      main
      @() { watch = emptyTextW, size = [innerW, navBarH], pos = [framePad, frameH - navBarH],
        children = mkNavBar({ height = navBarH, hasSeparator = true,
          navRight = emptyTextW.get() != null ? [] : [navButtons] }) }
    ]
  }] }
}
