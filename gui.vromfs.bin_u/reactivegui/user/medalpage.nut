
from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%sqstd/string.nut" import utf8ToLower
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture
from "%rGui/components/battleTaskCard.nut" import mkProgress
from "%globalScripts/loc_helpers.nut" import locByVendor
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/hFlowLayout.nut" as hFlowLayout
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

const TILE_FRAME_COLOR = 0x22222222

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let px2 = px("2@sf/@pf")
let barPlaceW = cssConst("scrollBarSize")
let topBarH = 8 * blockInterval
let rowH = px("40@sf/@pf")
let rowGap = px("8@sf/@pf")
let rowPad = px("0.02@scrn_tgt")

let countShift = px("3@sf/@pf")
let filterW = px("243@sf/@pf")
let bigIconSize = px("280@sf/@pf")
let bigIconGap = px("25@sf/@pf")
let descMinH = px("350@sf/@pf")
let progressSize = [px("500@sf/@pf"), px("5@sf/@pf")]
let medalMargin = cssConst("medalItemMargin")
let separatorBottom = px("19@sf/@pf")

local pageInputBlocked = hasDaguiModalOverBattle
let pageMedals = Watched(null)
let medalFilter = Watched("")

let setMedalFilter = @(text) pageInputBlocked.get() ? medalFilter.trigger() : medalFilter.set(text)

let selection = Watched({})
let medalDescs = Watched({})
let gridScroll = Watched(0)

let countryHover = {}
let medalHover = {}
local pageOpenId = null


function filteredCountries(countries, filter) {
  let lower = utf8ToLower(filter)
  return countries
    .map(function(c) {
      let medals = filter == "" ? c.medals : c.medals.filter(@(m) m.search.indexof(lower) != null)
      return { ...c, medals, countText = $"{medals.filter(@(m) m.unlocked).len()}/{medals.len()}" }
    })
    .filter(@(c) c.medals.len() > 0)
}

let shownCountries = Computed(@() filteredCountries(pageMedals.get()?.countries ?? [], medalFilter.get()))
let shownCountry = Computed(@() shownCountries.get().findvalue(@(c) c.id == selection.get()?.country)
  ?? shownCountries.get()?[0])

let shownMedal = Computed(function() {
  let medals = shownCountry.get()?.medals ?? []
  let saved = selection.get()?[shownCountry.get()?.id]
  return medals.findvalue(@(m) m.id == saved)?.id ?? medals?[0].id
})

shownCountry.subscribe(@(_) pageInputBlocked.get() ? null : gridScroll.set(0))

function requestDesc(id) {
  if (id != null && id not in medalDescs.get())
    eventbus_send("userCardWnd.medal", { openId = pageOpenId, country = shownCountry.get()?.id, id, needDesc = true })
}
shownMedal.subscribe(requestDesc)


function choose(countryId, medalId = null) {
  let sel = selection.get()
  
  if (pageInputBlocked.get() || (medalId == null ? countryId == sel?.country : medalId == sel?[countryId]))
    return
  
  soundWt?.playSound("choose")
  selection.mutate(function(v) {
    v.country <- countryId
    if (medalId != null)
      v[countryId] <- medalId
  })
  eventbus_send("userCardWnd.medal", { openId = pageOpenId, country = countryId, id = medalId, isChoice = true })
}

eventbus_subscribe("userCardWnd.medalsView", function(p) {
  if (p?.openId != pageOpenId)
    return
  let previousMedal = shownMedal.get()
  medalDescs.set({})
  selection.set(clone p.medals.selected)
  
  foreach (c in p.medals.countries) {
    countryHover[c.id] <- countryHover?[c.id] ?? Watched(0)
    foreach (m in c.medals)
      medalHover[m.id] <- medalHover?[m.id] ?? Watched(0)
  }
  pageMedals.set(p.medals)
  if (previousMedal != null && previousMedal == shownMedal.get())
    requestDesc(previousMedal)
})

eventbus_subscribe("userCardWnd.medalDesc", function(p) {
  if (p?.openId == pageOpenId)
    medalDescs.mutate(@(v) v[p.id] <- p.desc)
})

function mkCountryRow(c) {
  let sf = countryHover[c.id]
  return function() {
    let isSelected = shownCountry.get()?.id == c.id
    let textColor = isSelected || (sf.get() & S_HOVER) != 0 ? cssColors.activeTextColor : cssColors.headerOptionTextColor
    return {
      watch = [sf, shownCountry]
      size = [FLEX, rowH]
      margin = [0, 0, rowGap, 0]
      padding = [0, rowPad]
      rendObj = ROBJ_SOLID
      color = isSelected ? cssColors.listboxSelOptionColor
        : (sf.get() & S_HOVER) != 0 ? cssColors.listboxHoverOptionColor
        : 0
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      onClick = @() choose(c.id)
      valign = ALIGN_CENTER
      children = [
        mkText(c.text, fontNormal, textColor)
        mkText(c.countText, fontNormal, textColor, { hplace = ALIGN_RIGHT, pos = [countShift, 0] })
      ]
    }
  }
}


let pageText = @(text, margin = 0, padding = 0) text == "" ? null
  : { size = FLEX_H, margin, padding, children = textArea(text, fontSmall, cssColors.profilePageTextColor) }

function mkDesc(desc) {
  if (desc == null)
    return { size = [FLEX, descMinH] }
  let { title, image, mainCond = "", multDesc = "", conds = "", rewardText = null, isFav = null } = desc
  let favorite = @() !pageInputBlocked.get() ? eventbus_send("userCardWnd.medal",
    { openId = pageOpenId, country = shownCountry.get()?.id, id = shownMedal.get(), favorite = true }) : null
  return {
    size = FLEX_H
    minHeight = descMinH
    flow = FLOW_HORIZONTAL
    children = [
      { size = bigIconSize, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
        image = mkIconPicture(image, bigIconSize) }
      {
        size = FLEX_H
        margin = [0, 0, 0, bigIconGap]
        flow = FLOW_VERTICAL
        children = [
          { size = FLEX_H, padding = [0, 0, px("10@sf/@pf"), 0], children = textArea(title, fontNormal, cssColors.activeTextColor) }
          !(desc?.hasProgress ?? false) ? null : mkProgress(desc.unlockProgress, progressSize,
            { key = "medalProgress", margin = [px("0.01@sf"), 0, px("8@sf/@pf"), 0] })
          pageText(mainCond, [blockInterval, 0, px("8@sf/@pf"), 0], [0, 0, px("5@sf/@pf"), 0])
          pageText(multDesc)
          isFav != null && conds == "" ? { size = [FLEX, px("4@sf/@pf")] } : pageText(conds, 0, [px("4@sf/@pf"), 0, 0, 0])
          rewardText == null ? null
            : pageText($"{loc("challenge/reward")} {rewardText}", 0, [px("4@sf/@pf"), 0, 0, 0])
          isFav == null ? null : button({ id = "checkbox_favorites", visualStyle = "secondary", hotkey = "J:LT",
            margin = [px("13@sf/@pf"), 0, 0, 0],
            text = loc(isFav ? "preloaderSettings/untrackProgress" : "preloaderSettings/trackProgress"),
            tooltip = @() locByVendor(isFav ? "mainmenu/UnlockAchievementsRemoveFromFavorite/hint"
              : "mainmenu/UnlockAchievementsToFavorite/hint") }, favorite)
        ]
      }
    ]
  }
}

function mkMedalTile(m, country, frame, size, pos) {
  let sf = medalHover[m.id]
  let imgSize = roundPx(0.9 * size)
  let tileChildren = [
    frame
    { size = imgSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
      image = mkIconPicture(m.image, imgSize), color = m.unlocked ? cssColors.activeTextColor : cssColors.lockedDecal }
  ]
  return @() {
    watch = [sf, shownMedal]
    key = $"medal_{m.id}"
    size
    pos
    rendObj = ROBJ_SOLID
    color = shownMedal.get() == m.id ? cssColors.listboxSelOptionColor
      : (sf.get() & S_HOVER) != 0 ? cssColors.listboxHoverOptionColor
      : 0
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    onClick = @() choose(country, m.id)
    children = tileChildren
  }
}


let gridLayout = @(country, tileBox, lineW) hFlowLayout(country.medals.map(@(_) tileBox), lineW + 2 * medalMargin)


function mkMedalGrid(country, layout, tileSize, lineW) {
  let { boxes, height } = layout
  let frame = { size = FLEX, rendObj = ROBJ_9RECT, image = Picture("ui/gameuiskin#item_selection"),
    color = TILE_FRAME_COLOR, texOffs = 8, screenOffs = 8 }
  return {
    size = [lineW, height - medalMargin]
    children = country.medals.map(@(m, i)
      mkMedalTile(m, country.id, frame, tileSize, [boxes[i][0] - medalMargin, boxes[i][1] - medalMargin]))
  }
}


function mkMedalPage(pageW, pageH, closeCard, openId, inputBlocked = null, initialCountry = null) {
  pageInputBlocked = inputBlocked ?? hasDaguiModalOverBattle
  pageOpenId = openId
  pageMedals.set(null)
  medalDescs.set({})
  medalFilter.set("")
  let leftW = roundPx(0.18 * pageW)
  
  let partsMargin = cssConst("profilePagePartsMargin")
  let rightW = cssConst("profilePageRightPartWidth")
  let tileSize = ((rightW + medalMargin - 8 * medalMargin) / 8).tointeger()
  let tileBox = { w = tileSize, h = tileSize, mx = medalMargin, my = medalMargin }
  let contentH = pageH - 2 * blockInterval - topBarH - 2 * blockInterval
  let gridH = contentH - descMinH - partsMargin - separatorBottom - px2
  let filterBox = editBox({ id = "filter_edit_box", editHint = loc("contacts/search_placeholder"),
    
    onCancel = @(_) medalFilter.get() != "" ? setMedalFilter("") : closeCard() }, medalFilter, @(_id, text) setMedalFilter(text),
    [filterW, cssConst("buttonHeight")])
  let totalText = @() { watch = pageMedals,
    children = mkText(pageMedals.get()?.totalText ?? "", fontNormal, cssColors.activeTextColor) }
  let topBar = {
    size = [FLEX, topBarH]
    margin = [0, 0, 2 * blockInterval, 0]
    padding = [0, blockInterval]
    rendObj = ROBJ_SOLID
    color = cssColors.evenTrColor
    valign = ALIGN_CENTER
    children = [
      totalText
      { hplace = ALIGN_RIGHT, children = filterBox }
    ]
  }
  
  let emptyText = { size = FLEX, children = mkText(loc("profile/medals/filterStrong"), fontNormal, cssColors.activeTextColor,
    { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, pos = [0, -(topBarH + 2 * blockInterval) / 2] }) }
  let separator = { size = [px2, contentH - 3 * blockInterval], margin = [0, partsMargin], rendObj = ROBJ_SOLID,
    color = cssColors.separatorColor }
  let descSeparator = { size = [FLEX, px2], margin = [partsMargin, 0, separatorBottom, 0],
    rendObj = ROBJ_SOLID, color = cssColors.separatorColor }
  let shownLayout = Computed(@() shownCountry.get() == null ? null : gridLayout(shownCountry.get(), tileBox, rightW))
  let gridContentH = Computed(@() (shownLayout.get()?.height ?? medalMargin) - medalMargin)
  let countryList = @() {
    watch = shownCountries
    size = [leftW, FLEX]
    flow = FLOW_VERTICAL
    children = shownCountries.get().map(mkCountryRow)
  }
  let desc = @() { watch = [shownMedal, medalDescs], size = FLEX_H, children = mkDesc(medalDescs.get()?[shownMedal.get()]) }
  
  let grid = scrollBox({ size = [rightW + barPlaceW, gridH], contentHeight = gridContentH, scrollOffsY = gridScroll },
    @(_innerW, _offset, _viewH) @() {
      watch = [shownCountry, shownLayout]
      children = shownLayout.get() == null ? null
        : mkMedalGrid(shownCountry.get(), shownLayout.get(), tileSize, rightW)
    })
  let content = {
    size = FLEX
    flow = FLOW_HORIZONTAL
    children = [
      countryList
      separator
      { size = [rightW, FLEX], flow = FLOW_VERTICAL, children = [desc, descSeparator, grid] }
    ]
  }
  return @() {
    watch = [pageMedals, shownCountries]
    size = [pageW, pageH]
    hplace = ALIGN_CENTER
    function onAttach() {
      let firstOpen = pageMedals.get() == null
      if (firstOpen || inputBlocked != null)
        eventbus_send("userCardWnd.medals", { openId, initialCountry = firstOpen ? initialCountry : null })
    }
    padding = [2 * blockInterval, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      topBar
      pageMedals.get() == null ? null
        : shownCountries.get().len() == 0 ? emptyText
        : content
    ]
  }
}

return freeze({ mkMedalPage })
