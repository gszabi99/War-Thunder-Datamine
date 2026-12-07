from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture
from "%rGui/components/battleTaskCard.nut" import mkProgress, mkCardExpandImg
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
import "%rGui/components/discountMarkers.nut" as mkDiscountMarkers
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
import "%appGlobals/user/profileAchievementsState.nut" as view
import "%appGlobals/style/cssColors.nut" as colors
import "%rGui/style/fontsState.nut" as fonts
from "%rGui/utils/cacheByKey.nut" import cacheByKey
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/button.nut" as button
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/user/profileCategoryTree.nut" as mkProfileCategoryTree

let gap = cssConst("blockInterval")
let dpPx = cssConst("dp")
let small = fonts.get("small")
let normal = fonts.get("normal")
let pad = cssConst("profileUnockIconPadding")
let iconW = cssConst("profileUnockIconWidth")
let rows = Computed(@() view.get()?.rows ?? [])
let category = Computed(@() view.get()?.category ?? "")
let selected = Computed(@() view.get()?.selected ?? "")
let cards = Computed(@() view.get()?.cards ?? [])

let withCard = @(key, tooltipId, comp) tooltipId == null ? comp : comp.__merge({ key,
  behavior = Behaviors.Button, onHover = @(on, evt) on ? requestTooltipCard(key, tooltipId, evt.targetRect) : hideTooltipCard(key),
  onDetach = @() hideTooltipCard(key) })
let textLine = @(text, top = 0) text == "" ? { size = [0, top] } : textArea(text, small, colors.profilePageTextColor)
  .__update({ margin = [top, 0, 0, 0] })
let image = @(path, size) { size, rendObj = ROBJ_IMAGE, image = mkIconPicture(path, size), keepAspect = KEEP_ASPECT_FIT }

function progressBar(item, maxW, discountMarkers) {
  if (item.progress == null)
    return null
  let width = min(maxW, px("500@sf/@pf"))
  let bar = mkProgress(item.progress, [width, px("5@sf/@pf")])
  if (!(item.discount?.markers.len() ?? 0))
    return bar
  return { size = bar.size, children = [bar, discountMarkers($"achievementDiscount_{item.id}",
    item.discount.markers, item.discount.tooltip, width, bar.size[1])] }
}

function mkActions(item, width, onAction) {
  let send = @(op) onAction(op, { id = item.id })
  let action = @(op, text, visualStyle, hotkey, hint = null) button({
    id = $"achievement_{op}_{item.id}", text, visualStyle, hotkey, tooltip = hint }, @() send(op))
  let cellW = width / 4
  let cellH = cssConst("buttonHeight")
  let spacing = px("6@sf/@pf")
  let step = cellW + px("70@sf/@pf")
  let cols = max(1, (width / step).tointeger())
  let subs = item.subunlocks.map(function(sub, i) {
    let child = sub.canJump ? button({ id = $"achievement_jump_{item.id}_{sub.id}", text = sub.title, size = [cellW, cellH] }, @() onAction("jump", { id = sub.id }))
      : mkOverflowText({ text = sub.title, font = normal, color = sub.isUnlocked ? colors.commonTextColor : colors.fadedTextColor,
          width = cellW, height = cellH, isActive = true })
    return withCard($"achievement_sub_{item.id}_{sub.id}", sub.tooltipId, { size = [cellW, cellH],
      pos = [(i % cols) * step, (i / cols) * (cellH + spacing) + spacing], children = child })
  })
  let subGrid = subs.len() == 0 ? null : { size = [width, ((subs.len() + cols - 1) / cols) * (cellH + spacing) + spacing],
    children = subs }
  return { size = FLEX_H, flow = FLOW_VERTICAL, children = [subGrid, {
    pos = [-spacing, 0], margin = [cssConst("unlocksListboxItemInterval"), 0, 0, 0], size = FLEX_H, flow = FLOW_HORIZONTAL, gap, children = [
      item.buyText == null ? null : action("buy", item.buyText, "purchase", "J:Y", @() loc("mainmenu/btnBuyInstantly/tooltip"))
      !item.claim ? null : action("claim", loc("items/getRewardShort"), "purchase", "J:Y")
      item.trophyId == null ? null : action("prizes", loc("profile/awards"), "secondary", "J:L.Thumb")
      !item.preview ? null : action("preview", loc("mainmenu/btnPreview"), "secondary", "J:L.Thumb")
      !item.units ? null : action("units", loc("mainmenu/showVehicles"), "secondary", "J:X")
      action("favorite", loc(item.isFav ? "preloaderSettings/untrackProgress" : "preloaderSettings/trackProgress"),
        "secondary", "J:LT", @() loc(item.isFav ? "mainmenu/UnlockAchievementsRemoveFromFavorite/hint"
          : "mainmenu/UnlockAchievementsToFavorite/hint"))
    ] }] }
}

function mkAchievement(item, width, onAction, scrollToSelection, discountMarkers, sf) {
  let key = $"achievement_{item.id}"
  let isSelected = Computed(@() selected.get() == item.id)
  let title = mkText(item.title, normal, colors.unlockHeaderColor, { size = [FLEX, SIZE_TO_CONTENT],
    textOverflow = TOVERFLOW_ELLIPSIS })
  let stageW = cssConst("unlockIconSize")
  let stageList = { flow = FLOW_HORIZONTAL, vplace = ALIGN_CENTER,
    children = item.stages.map(@(s, i) withCard($"{key}_stage_{i}", s.tooltipId, image(s.image, stageW))) }
  let stageGap = px("0.05@sf")
  let textW = max(1, width - 2 * pad - iconW - px("27@sf/@pf") - stageGap - stageW * item.stages.len())
  let iconOvr = item.effect == "desaturated" ? { picSaturate = 0.0, color = colors.gray }
    : item.effect == "darkened" ? { color = colors.gray } : null
  let actions = @() !isSelected.get() ? { watch = isSelected } : mkActions(item, textW, onAction).__update({
    watch = isSelected, behavior = Behaviors.RecalcHandler, onRecalcLayout = @(initial, _) initial ? scrollToSelection(key) : null })
  let children = [
    { size = FLEX_H, padding = pad, flow = FLOW_HORIZONTAL, children = [
      { size = iconW, children = mkMarkupIcon(item.icon, [iconW, iconW], iconOvr) }
      { size = [textW, SIZE_TO_CONTENT], margin = [0, 0, 0, px("27@sf/@pf")], minHeight = iconW, flow = FLOW_VERTICAL,
        children = [
          { size = FLEX_H, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children = [
            item.isLocked ? image("#ui/gameuiskin#locked.svg", px("1.33@cIco")) : null, title ] }
          textLine(item.desc, px("17@sf/@pf"))
          progressBar(item, textW, discountMarkers)
          textLine(item.mainCond, gap + px("3@sf/@pf"))
          textLine(item.multDesc)
          textLine(item.conditions)
          item.reward == "" ? null : withCard($"{key}_reward", item.rewardTooltip, textLine(item.reward, px("0.005@sf")))
          actions
        ] }
      { margin = [0, 0, 0, stageGap], vplace = ALIGN_CENTER, children = stageList }
    ] }
    { size = FLEX, rendObj = ROBJ_9RECT, image = Picture("ui/gameuiskin#item_selection"), color = 0x22222222,
      screenOffs = 8, texOffs = 8 }
    item.subunlocks.len() == 0 ? null
      : @() isSelected.get() ? { watch = isSelected } : mkCardExpandImg().__update({ watch = isSelected })
    item.unseen ? image("#ui/gameuiskin#new_icon.svg", cssConst("newWidgetIconHeight")).__update({
      pos = [px("10@sf/@pf"), px("10@sf/@pf")] }) : null
  ]
  return @() {
    watch = [sf, isSelected]
    key
    size = [width, SIZE_TO_CONTENT]
    onElemState = @(v) sf.set(v)
    onDetach = @() sf.set(0)
    rendObj = ROBJ_BOX
    fillColor = isSelected.get() ? colors.listboxSelOptionColor : (sf.get() & S_HOVER) ? colors.buttonColor : colors.bottomBarBackgroundColor
    borderWidth = isSelected.get() ? dpPx : 0
    borderColor = colors.expandableFocusBorderColor
    behavior = Behaviors.Button
    onClick = @() onAction("select", { id = item.id })
    onDoubleClick = @() onAction("favorite", { id = item.id })
    children
  }
}

function mkAchievementsPage(pageW, pageH, onAction, onBack) {
  let discountMarkers = mkDiscountMarkers()
  let filter = Watched(view.get()?.filterText ?? "")
  function setFilter(text) {
    filter.set(text)
    onAction("filter", { text })
  }
  let box = editBox({ id = "filter_edit_box", editHint = loc("contacts/search_placeholder"),
    onCancel = @(_) filter.get() == "" ? onBack() : setFilter("") }, filter, @(_, text) setFilter(text),
    [px("243@sf/@pf"), cssConst("buttonHeight")])
  let topH = 8 * gap
  let count = Computed(@() view.get()?.count ?? 0)
  let header = { size = [pageW, topH], padding = [0, gap], valign = ALIGN_CENTER, rendObj = ROBJ_SOLID,
    color = colors.evenTrColor, children = [
      @() { watch = count, children = mkText(loc("profile/achievements/totalReceived", { count = count.get() }), normal, colors.activeTextColor) }
      { hplace = ALIGN_RIGHT, children = box } ] }
  let leftW = roundPx(pageW * 0.18)
  let rightW = cssConst("profilePageRightPartWidth")
  let h = pageH - topH - 4 * gap
  let offset = Watched(0)
  let scrollToSelection = function(key) {
    let a = gui_scene.getCompAABBbyKey(key)
    let b = gui_scene.getCompAABBbyKey("achievements_viewport")
    if (a != null && b != null && (a.t < b.t || a.b > b.b))
      offset.set(max(0, offset.get() + a.t - b.t))
  }
  let tree = mkProfileCategoryTree("achievements", leftW, h, rows, category, @(id) onAction("category", { id }))
  let topPad = px("5@sf/@pf")
  let listW = rightW + cssConst("unlockListRightMargin")
  let stateFor = cacheByKey(@(_) Watched(0))
  let bodyH = Watched(0)
  let body = @() { watch = cards, size = [rightW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
    gap = gap + cssConst("unlocksListboxItemInterval"), behavior = Behaviors.RecalcHandler,
    onRecalcLayout = @(_, elem) bodyH.set(elem.getHeight()),
    children = cards.get().map(@(c) mkAchievement(c, rightW, onAction, scrollToSelection, discountMarkers, stateFor(c.id))) }
  let fadeH = px("36@sf/@pf")
  let fade = { size = [rightW, fadeH], vplace = ALIGN_BOTTOM,
    rendObj = ROBJ_IMAGE, color = 0xFF111922, image = mkIconPicture("#ui/gameuiskin#wnd_gradient@@ss.svg", 4, 32) }
  let list = { size = [listW, h - topPad], key = "achievements_viewport",
    children = [scrollBox({ size = [listW, h - topPad], contentHeight = bodyH, scrollOffsY = offset }, @(_, _offset, _height) body),
      @() bodyH.get() <= h - topPad - fadeH ? { watch = bodyH } : fade.__merge({ watch = bodyH })] }
  let content = { size = FLEX, flow = FLOW_HORIZONTAL, children = [tree,
    { size = [px("2@sf/@pf"), h - 3 * gap], margin = [0, cssConst("profilePagePartsMargin")],
      rendObj = ROBJ_SOLID, color = colors.separatorColor },
    { padding = [topPad, 0, 0, 0], children = list } ] }
  let empty = mkText(loc("profile/achievements/filterStrong"), normal, colors.activeTextColor,
    { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  let emptyPage = { size = FLEX, children = empty }
  return @() { watch = rows, size = [pageW, pageH], hplace = ALIGN_CENTER, padding = [2 * gap, 0, 0, 0],
    gap = 2 * gap, flow = FLOW_VERTICAL, children = [header, rows.get().len() ? content : emptyPage] }
}

return freeze({ mkAchievementsPage })
