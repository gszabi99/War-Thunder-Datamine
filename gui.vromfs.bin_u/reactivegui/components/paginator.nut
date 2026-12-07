





from "%rGui/globals/ui_library.nut" import *
from "sound_wt" import playSound
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/components/unseenIcon.nut" import mkUnseenIcon
import "%rGui/components/button.nut" as button
import "%rGui/style/teamColors.nut" as teamColors
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normalBold")
let dpPx = cssConst("dp")
let btnH = cssConst("buttonHeight")
let iconSize = cssConst("cIco")
let minWidth = px("0.27@sf")
let pageGap = px("2@blockInterval")
let textPos = freeze([0, 1])
let rowH = calc_str_box("0", { font })[1] + 2
let underlineH = px("(@sf/@pf_outdated*0.75) $max 1")
let noState = freeze({ page = -1, sf = 0 })

function [pure] getPageItems(cur, last, my = null) {
  local lastShown = min(max(cur + 1, 2), last)
  if (my != null && my > lastShown && my <= last)
    lastShown = my
  let res = []
  for (local i = 0; i <= lastShown; i++) {
    if ((i >= cur - 1 && i <= cur + 1) || i == my || i < 3) {
      res.append(i)
      continue
    }
    res.append(null)
    if (my != null && i < my && (my < cur || i > cur))
      i = my - 1
    else if (i < cur)
      i = cur - 2
  }
  return res
}


function pageText(text, color, underlineColor = null, frame = null) {
  let [w, h] = calc_str_box(text, { font })
  return {
    size = [w, h + 2]
    children = [
      { pos = textPos, rendObj = ROBJ_TEXT, font, color, text }
      underlineColor == null ? null
        : { pos = [-(dpPx / 2), h + 2 - underlineH], size = [w + dpPx, underlineH], rendObj = ROBJ_SOLID,
            color = underlineColor }
      frame
    ]
  }
}
let gapText = pageText("...", cssColors.activeTextColor)


function mkArrow(id, hotkey, rotate, place, onClick) {
  let arrowImage = Picture($"ui/gameuiskin#spinnerListBox_arrow_up.svg:{iconSize}:{iconSize}:K")
  let content = @(sf, _isEnabled, color) showConsoleButtons.get()
    ? mkImageCompByDargKey(hotkey, sf, { height = btnH, vplace = ALIGN_CENTER })
    : { size = iconSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = arrowImage, color,
        transform = { rotate } }
  return {
    vplace = ALIGN_CENTER
    children = button({ id, size = [btnH, btnH], minWidth = btnH, margin = 0, hotkey, hintInContent = true, content },
      onClick)
  }.__update(place)
}

function mkPaginator(pageW, onPage) {
  let stateW = Watched(noState)
  let focusFrame = mkFocusFrame()
  function onStep(delta) {
    let { cur = 0, last = 0 } = pageW.get()
    onPage(min(max(cur + delta, 0), last))
  }
  let prevArrow = mkArrow("paginatorPrev", "J:LB", 270, { pos = [-btnH, 0] }, @() onStep(-1))
  let nextArrow = mkArrow("paginatorNext", "J:RB", 90, { pos = [btnH, 0], hplace = ALIGN_RIGHT }, @() onStep(1))

  let badgeOffset = btnH + cssConst("blockInterval")
  let arrowBadge = @(count, right) count <= 0 ? null : {
    size = [0, FLEX], pos = [right ? badgeOffset : -badgeOffset, 0], hplace = right ? ALIGN_RIGHT : ALIGN_LEFT,
    children = mkUnseenIcon(count, { hplace = right ? ALIGN_LEFT : ALIGN_RIGHT, vplace = ALIGN_CENTER })
  }
  let mkPageButton = @(page, isMy) function() {
    let { sf } = stateW.get().page == page ? stateW.get() : noState
    let stateColor = (sf & S_ACTIVE) != 0 ? cssColors.pushedMenuButtonColor
      : (sf & S_HOVER) != 0 ? cssColors.hoverMenuButtonColor
      : cssColors.commonMenuButtonColor
    
    let frame = showConsoleButtons.get() && (sf & S_HOVER) != 0 ? focusFrame : null
    return pageText($"{page + 1}", isMy ? teamColors.get().hudColorHero : stateColor, stateColor, frame).__update({
      watch = [stateW, showConsoleButtons]
      key = $"paginatorPage{page}"
      behavior = Behaviors.Button
      
      function onElemState(s) {
        let cur = stateW.get()
        if (s != 0 && (cur.page != page || cur.sf != s))
          stateW.set({ page, sf = s })
        else if (s == 0 && cur.page == page)
          stateW.set(noState)
      }
      onDetach = @() stateW.get().page == page ? stateW.set(noState) : null
      function onClick() {
        playSound("click")
        onPage(page)
      }
    })
  }

  return function() {
    let { cur = 0, last = 0, my = null, prevUnseen = 0, nextUnseen = 0 } = pageW.get()
    if (last < 1)
      return { watch = pageW }
    let heroColor = teamColors.get().hudColorHero
    let items = getPageItems(cur, last, my)
    
    let padLeft = items[0] == cur ? 0 : pageGap
    let padRight = items.top() == cur ? 0 : pageGap
    let rowW = items.reduce(@(w, page) w + calc_str_box(page == null ? "..." : $"{page + 1}", { font })[0],
      pageGap * (items.len() - 1) + padLeft + padRight)
    return {
      watch = [pageW, teamColors]
      size = [max(minWidth, rowW), FLEX]
      minHeight = btnH
      children = [
        
        {
          size = [rowW - 1, rowH - 1]
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          children = {
            padding = [0, padRight, 0, padLeft]
            flow = FLOW_HORIZONTAL
            gap = pageGap
            children = items.map(@(page) page == null ? gapText
              : page != cur ? mkPageButton(page, page == my)
              : pageText($"{page + 1}", page == my ? heroColor : cssColors.activeTextColor))
          }
        }
        cur > 0 ? prevArrow : null
        last > cur ? nextArrow : null
        arrowBadge(prevUnseen, false)
        arrowBadge(nextUnseen, true)
      ]
    }
  }
}

return freeze({ mkPaginator, getPageItems })
