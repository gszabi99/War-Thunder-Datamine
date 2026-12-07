

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/wndFrame.nut" import frameHeader
from "%rGui/user/profileHeader.nut" import mkProfileHeader, mkProfileHeaderBg, headerBgH, profileHeaderBoxH
from "%rGui/user/showcase.nut" import mkTitle, mkShowcase
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/navBar.nut" as mkNavBar
import "%appGlobals/style/cssColors.nut" as cssColors
from "%globalScripts/loc_helpers.nut" import locByVendor

let dpPx = cssConst("dp")
let headerH = cssConst("frameHeaderHeight")
let framePadding = cssConst("framePadding")
let headerPad = cssConst("frameHeaderPad")
let profileCloseMargin = freeze([cssConst("frameProfileTopOffset") + headerPad, framePadding + headerPad, 0, 0])
let navBarH = cssConst("frameFooterHeight")

let footerH = navBarH + px("8@sf/@pf")
let bhInVr = px("1@bhInVr")
let frameW = min(px("1@rw"), px("1@maxProfileFrameWidth"))
let frameH = px("1@rh")
let headerW = cssConst("accountHeaderWidth")
let smokeH = px("392@sf/@pf")
let pagePadTop = px("6@sf/@pf")

let separatorH = px("1@frameSeparatorHeight")

let needShortSeparators = sw(100) > px("1@maxProfileFrameWidth + 2@framePadding")
let separatorExtraW = px("1@profileSeparatorExtraWidth")
let separator = @(w) !needShortSeparators
  ? { size = [w, separatorH], hplace = ALIGN_CENTER, rendObj = ROBJ_SOLID, color = cssColors.separatorColor }
  : { size = [min(w, px("1@maxProfileFrameWidth")) + separatorExtraW, separatorH], hplace = ALIGN_CENTER,
      rendObj = ROBJ_9RECT, image = Picture("!ui/images/profile/separator_gradient.svg:256:2"),
      texOffs = [0, 64], screenOffs = [0, 64] }

let widgetBgSize = freeze([headerW, sh(100) - px("1@bh + 9@sf/@pf") - navBarH - headerBgH])
let widgetBgPos = freeze([0, headerBgH + px("3@sf/@pf") + bhInVr])
let widgetImageMaxH = px("(sh - @frameFooterHeight - @maxAccountHeaderHeight) $min 924@sf/@pf")

let mkWidgetBg = @(scale, image, onClick) {
  behavior = onClick == null ? null : Behaviors.Button
  skipDirPadNav = true
  onClick
  size = widgetBgSize
  pos = widgetBgPos
  hplace = ALIGN_CENTER
  clipChildren = true
  children = {
    size = [FLEX, roundPx(scale * widgetImageMaxH)]
    rendObj = ROBJ_IMAGE
    image
  }
}

function mkUserCardPage(view, onUnit = null) {
  let { scale = 1, showcaseTitle = null, showcase = null } = view
  return {
    size = [headerW, SIZE_TO_CONTENT]
    hplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    children = [
      {
        size = [FLEX, roundPx(scale * cssConst(showcaseTitle?.isSmallSize ? "smallProfileHeaderH"
          : "profileHeaderH"))]
        valign = ALIGN_CENTER
        children = showcaseTitle == null ? null : mkTitle(showcaseTitle)
      }
      mkShowcase(showcase, onUnit == null ? null : { unit = onUnit })
    ]
  }
}


let pageW = min(frameW - 2 * framePadding, px("1@maxProfileContentWidth"))

let pageBoxH = frameH - 2 * headerH - dpPx - footerH

function mkProfileFrame(p) {
  let { key, cardView, pages, curPage, onTab, onClose, onDetach, navRight, closeKeys = null, headerActions = null,
    balance = null, newTabs = null, overlay = null } = p
  let tabsList = pages.map(@(pg) { id = pg.id, tabName = locByVendor(pg.locId) })
  let backName = p?.backName ?? Watched(loc("mainmenu/btnBack"))
  let tabsRow = {
    size = [FLEX, headerH]
    margin = [dpPx, 0, 0, 0]
    padding = [0, framePadding]
    children = [
      headerTabs({ tabs = tabsList, prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right", hintsAtCurrent = true, newTabs },
        curPage, onTab)
      balance
      separator(frameW - 2 * framePadding).__update({ vplace = ALIGN_BOTTOM })
    ]
  }
  let headerSeparator = separator(sw(100)).__update({ pos = [0, headerBgH] })
  let smokeBg = {
    size = [min(sw(100), px("1@maxProfileFrameWidth")), smokeH]
    hplace = ALIGN_CENTER
    vplace = ALIGN_BOTTOM
    rendObj = ROBJ_IMAGE
    image = Picture("!ui/images/profile/smoke_bg")
  }
  let widgetImage = Picture("!ui/images/profile/widget_bg")
  let navBar = [
    separator(frameW - 2 * framePadding)
    mkNavBar({ height = footerH - separatorH, hasSeparator = false,
      navMiddle = [@() { watch = curPage, children = pages[curPage.get()]?.navMiddle }], navRight })
      .__update(p?.insetFooter ? { margin = [0, framePadding], pos = [0, -dpPx] } : {})
  ]
  let wndSize = [sw(100), sh(100)]
  return function() {
    let view = cardView.get()
    let { hasHeader, content, padTop = pagePadTop, onWidgetClick = null } = pages[curPage.get()]
    return {
      watch = [cardView, curPage]
      key
      onDetach
      size = wndSize
      rendObj = ROBJ_SOLID
      color = 0xFF111821
      children = [
        smokeBg
        { pos = [0, bhInVr], children = mkProfileHeaderBg(view.header, hasHeader) }
        hasHeader ? mkWidgetBg(view.scale, widgetImage, onWidgetClick) : null
        hasHeader ? headerSeparator : null
        {
          size = [frameW, frameH]
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          flow = FLOW_VERTICAL
          children = [
            frameHeader(view.title, backName, onClose, "", profileCloseMargin)
            tabsRow
            hasHeader ? mkProfileHeader(view.header, headerActions) : null
            { size = FLEX, halign = ALIGN_CENTER, padding = [padTop, 0, 0, 0],
              children = content(view, pageBoxH - padTop - (hasHeader ? profileHeaderBoxH : 0)) }
            ...navBar
          ]
        }
        closeKeys
        overlay
      ]
    }
  }
}

return freeze({ mkProfileFrame, mkUserCardPage, frameW, pageW, pageNoHeaderH = pageBoxH - pagePadTop })
