from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "dagor.time" import get_time_msec
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/components/text.nut" import textArea
import "%rGui/style/fontsState.nut" as fontsState
from "%appGlobals/debriefing/debriefScreenState.nut" import debriefScreen, AwardGroupId
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/debriefing/debriefAwardsTab.nut" import mkDebriefAwardTooltip

let fontNormal = fontsState.get("normal")
let awardSize = cssConst("debriefingUnlockIconSize")
let awardPad = px("1*@sf/@pf_outdated")
let columnBottom = px("0.2@debriefingUnlockIconSize")
let giftButtonHeight = cssConst("navBarBattleButtonHeight")

function mkDebriefFlyIn(startMsec, duration, fromRect, toRect, now = get_time_msec) {
  if (duration <= 0 || startMsec == null || toRect[2] <= 0 || toRect[3] <= 0)
    return null
  let elapsed = clamp((now() - startMsec) / (1000.0 * duration), 0.0, 1.0)
  if (elapsed >= 1.0)
    return null
  let anim = {
    duration = (1.0 - elapsed) * duration
    play = true
    easing = function(t) {
      let p = elapsed + (1.0 - elapsed) * t
      return p * p * p
    }
  }
  return [
    anim.__merge({ prop = AnimProp.translate, from = [fromRect[0] - toRect[0], fromRect[1] - toRect[1]], to = [0, 0] })
    anim.__merge({ prop = AnimProp.scale, from = [fromRect[2].tofloat() / toRect[2], fromRect[3].tofloat() / toRect[3]],
      to = [1, 1] })
  ]
}

function awardIcon(award, size, pos, rect, onClick, onLand, state) {
  let { id, amount, tooltipAward = null, needFrame = false } = award
  let side = size - 2 * awardPad
  let imgSize = side - (needFrame ? 4 : 0)
  let streak = award?.groupId == AwardGroupId.streaks
  let sourceSize = (streak ? 5 : 10) * awardSize
  let fly = rect == null ? null : mkDebriefFlyIn(award?.startMsec, award?.flyTime ?? 0,
    [streak ? sw(100) : -sourceSize, streak ? sh(100) : -sourceSize, sourceSize, sourceSize],
    [rect[0] + pos[0] + awardPad, rect[1] + pos[1] + awardPad, side, side])
  if (fly != null)
    fly[0].onFinish <- onLand
  let icon = {
    size = side
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    transform = const { pivot = 0 }
    animations = fly
    zOrder = fly == null ? null : Layers.Upper
    rendObj = needFrame ? ROBJ_9RECT : null
    image = needFrame ? Picture("ui/gameuiskin#button_") : null
    texOffs = 6
    screenOffs = 6
    children = [
      mkMarkupIcon(tooltipAward?.image, [imgSize, imgSize])
      amount <= 1 ? null : {
        hplace = ALIGN_RIGHT
        vplace = ALIGN_BOTTOM
        pos = [0, 0.2 * side]
        rendObj = ROBJ_IMAGE
        image = Picture("ui/gameuiskin#window_body_shadow")
        children = textArea($"x{amount}", fontNormal, cssColors.userlogColoredText)
      }
    ]
  }
  local content = null
  return watchElemState(@(sf) {
    key = id
    watch = showConsoleButtons
    pos
    size
    behavior = Behaviors.Button
    onClick
    children = [
      rect == null && (award?.flyTime ?? 0) > 0 ? null : icon
      showConsoleButtons.get() && (sf & S_HOVER) != 0 ? state.focus : null
    ]
    function onHover(on, evt) {
      if (!on)
        hideTooltip(id)
      else if (tooltipAward != null && debriefScreen.get()?.canShowAwardTooltips) {
        content = content ?? mkDebriefAwardTooltip(tooltipAward)
        showTooltip({ key = id, rect = evt.targetRect, content })
      }
    }
    onDetach = @() hideTooltip(id)
  }, state)
}

function mkDebriefRect() {
  let rect = Watched(null)
  function onRecalcLayout(_, elem) {
    let bounds = [elem.getScreenPosX(), elem.getScreenPosY(), elem.getWidth(), elem.getHeight()]
    if (bounds.findindex(@(value, i) value != rect.get()?[i]) != null)
      rect.set(bounds)
  }
  return { rect, onRecalcLayout }
}

function awardGroup(paneW, groupId, onClick, hasGiftsW) {
  let { rect, onRecalcLayout } = mkDebriefRect()
  let states = {}
  function stateFor(id) {
    if (id not in states)
      states[id] <- { stateFlags = Watched(0), focus = mkFocusFrame() }
    return states[id]
  }
  let onLand = @() rect.trigger()
  let horizontal = groupId == AwardGroupId.challenges
  return function() {
    let all = paneW.get() ?? []
    let awards = all.filter(@(a) (a?.groupId ?? AwardGroupId.unlocks) == groupId)
    let watch = [paneW, rect, hasGiftsW]
    if (awards.len() == 0)
      return { watch, size = !horizontal && all?[0].hasBothColumns ? FLEX : 0 }
    let bounds = rect.get()
    let size = (awards[0]?.isLarge ? 2 : 1) * awardSize
    let total = awards[0]?.groupTotal ?? awards.len()
    let width = bounds?[2] ?? 0
    let span = horizontal ? width : (bounds?[3] ?? 0) - columnBottom - (hasGiftsW.get() ? giftButtonHeight : 0)
    let step = total > 1 && total * size > span ? size + ((span - size * total) / (total - 1) - 1).tointeger() : size
    let left = horizontal ? max(0, (width - total * size) / 2) : (width - size) / 2
    return {
      key = groupId
      watch
      size = horizontal ? [flex(), size] : FLEX
      behavior = Behaviors.RecalcHandler
      onRecalcLayout
      function onDetach() {
        states.clear()
        rect.set(null)
      }
      children = awards.map(@(award, i) awardIcon(award, size, horizontal ? [left + step * i, 0] : [left, step * i],
        bounds, onClick, onLand, stateFor(award.id)))
    }
  }
}

function mkDebriefAwards(paneW, onClick, challengeButton, hasGiftsW) {
  return {
    size = FLEX
    flow = FLOW_VERTICAL
    children = [
      awardGroup(paneW, AwardGroupId.challenges, onClick, hasGiftsW)
      challengeButton
      {
        size = FLEX
        flow = FLOW_HORIZONTAL
        children = [
          awardGroup(paneW, AwardGroupId.unlocks, onClick, hasGiftsW)
          awardGroup(paneW, AwardGroupId.streaks, onClick, hasGiftsW)
        ]
      }
    ]
  }
}

return { mkDebriefAwards, mkDebriefFlyIn, mkDebriefRect }
