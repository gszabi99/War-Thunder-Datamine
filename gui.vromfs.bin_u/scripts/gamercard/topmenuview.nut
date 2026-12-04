


from "%scripts/mainmenu/topMenuSections.nut" import topMenuRightSideSections, getTopMenuSectionsOrder
from "%scripts/mainmenu/topMenuButtons.nut" import getButtonConfigById
from "%scripts/gamercard/gamercard.nut" import getGamercardOwner
from "%scripts/dargScreenBridge.nut" import locText
from "%scripts/queue/queueState.nut" import isAnyQueuesActive
from "%scripts/discounts/discountsState.nut" import getDiscount
from "%scripts/seen/bhvUnseen.nut" import getUnseenInfo
from "%appGlobals/gamercard/gamercardState.nut" import topMenuRightView
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%sqStdLibs/helpers/u.nut" import isEqual
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import defer, deferOnce
import "%scripts/seen/seenListEvents.nut" as seenListEvents
from "%scripts/dagui_library.nut" import *

let subscribedSeenLists = {}

let callOrValue = @(v) type(v) == "function" ? v() : v


function mkButtonView(button, ctx) {
  let isVisualDisabled = button.isVisualDisabled()
  if (button.isHidden(ctx.handler) || (isVisualDisabled && ctx.needHideVisDisabled))
    return null
  let unseen = button.unseenIcon?()
  let { hasUnseen = false, listIds = [] } = unseen == null ? null : getUnseenInfo(unseen)
  ctx.seenLists.extend(listIds)
  return {
    id = button.id
    text = locText(button.text())
    tooltip = locText(button.tooltip())
    image = button.image()
    isLink = button.isLink() && callOrValue(button.isFeatured)
    isInactive = isVisualDisabled || (button.isInactiveInQueue && ctx.isInQueue)
    hasDiscount = button.needDiscountIcon && getDiscount(button.id)
    hasUnseen
  }
}

function mkSectionView(section, ctx) {
  let columns = section.buttons
    .map(@(column) column.map(@(b) mkButtonView(b, ctx)).filter(@(b) b != null))
    .filter(@(column) column.len() > 0)
  let hasMark = @(field) columns.findvalue(@(column) column.findvalue(@(b) b[field]) != null) != null
  return {
    id = section.getTopMenuButtonDivId()
    text = locText(section.getText())
    image = section.getImage()
    winkImage = section.getWinkImage()
    isGold = section.visualStyle == "noFrameGold"
    isWide = section.isWide
    hasDiscount = section.haveTmDiscount && hasMark("hasDiscount")
    hasUnseen = hasMark("hasUnseen")
    columns
  }
}

function updateTopMenuRightView() {
  if (!hasFullLoginState.get()) {
    topMenuRightView.set([])
    return
  }
  let ctx = { handler = getGamercardOwner(), needHideVisDisabled = hasFeature("HideDisabledTopMenuActions"),
    isInQueue = isAnyQueuesActive(), seenLists = [] }
  let view = getTopMenuSectionsOrder(topMenuRightSideSections, 1)
    .map(@(s) mkSectionView(s, ctx))
    .filter(@(s) s.columns.len() > 0)
  foreach (listId in ctx.seenLists)
    if (listId not in subscribedSeenLists) {
      subscribedSeenLists[listId] <- true
      seenListEvents.subscribe(listId, null, Callback(updateTopMenuRightView))
    }
  if (!isEqual(view, topMenuRightView.get()))
    topMenuRightView.set(view)
}

let requestUpdate = @(_ = null) deferOnce(updateTopMenuRightView)

addListenersWithoutEnv({
  QueueChangeState = requestUpdate
  UpdateGamercard = requestUpdate
  XboxMultiplayerPrivilegeUpdated = requestUpdate
  CrossPlayOptionChanged = requestUpdate
  DevFeatureChanged = requestUpdate
  ActiveHandlersChanged = requestUpdate
  DiscountsDataUpdated = requestUpdate
})
hasFullLoginState.subscribe(requestUpdate)

eventbus_subscribe("topMenu.action", function(p) {
  let handler = getGamercardOwner()
  let button = getButtonConfigById(p.id)
  if (handler == null || button.isHidden(handler))
    return
  if (button.isDelayed)
    defer(@() handler?.isValid() ? button.onClickFunc(null, handler) : null)
  else
    
    button.onClickFunc({ link = button.link(), isValid = @() true }, handler)
})

requestUpdate()

return {}
