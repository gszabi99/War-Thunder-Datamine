



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import pictureName, mulAlpha
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const FADE = 128

let fadedColorTable = cssColorTable.map(@(c) mulAlpha(c, FADE))

let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let unlockIconSize = cssConst("unlockIconSize")
let subunlockIconSize = (0.6 * unlockIconSize + 0.5).tointeger()
let smallBtnH = cssConst("smallButtonHeight")
let newIconH = cssConst("newWidgetIconHeight")
let selImgPad = [px("1@selImgBottomPadding"), px("1@selImgRightPadding"), px("1@selImgBottomPadding"),
  px("1@selImgLeftPadding")]
let selImgOverW = px("2*@sf/@pf_outdated")
let expandImgH = px("0.01@scrn_tgt")


let boxKeys = { size = true, margin = true, hplace = true, vplace = true }


function mkTextArea(text, font, color, ovr = {}) { 
  let { size = FLEX_H, margin = null, hplace = null, vplace = null } = ovr
  return {
    size
    margin
    hplace
    vplace
    padding = text == "" ? null : const [1, 0]
    children = text == "" ? null : {
      size
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      text
      font
      color
      colorTable = cssColorTable
      lineSpacing = 2
      parSpacing = 2
    }.__update(ovr.filter(@(_, k) k not in boxKeys))
  }
}

let mkImage = @(image, size, color = 0xFFFFFFFF, ovr = {}) (image ?? "") == "" ? null
  : { size, rendObj = ROBJ_IMAGE, image = Picture(pictureName(image)), color, keepAspect = KEEP_ASPECT_FIT }.__update(ovr)


let mkProgress = @(value, size, ovr = {}) { 
  size
  rendObj = ROBJ_SOLID
  color = cssColors.cardProgressBGColor
  children = { size = [pw(clamp(value / 10.0, 0.0, 100.0)), FLEX], rendObj = ROBJ_SOLID,
    color = cssColors.cardProgressFGColor }
}.__update(ovr)

let mkTaskProgress = @(value, width) mkProgress(value, [width, cssConst("progressHeight")],
  { rendObj = ROBJ_BOX, fillColor = cssColors.cardProgressBGColor, borderColor = cssColors.gray60, borderWidth = dpPx })

let statusImages = {
  complete = "#ui/gameuiskin#new_reward_icon.svg"
  done = "#ui/gameuiskin#icon_primary_ok.svg"
  expired = "#ui/gameuiskin#icon_primary_fail.svg"
  failed = "#ui/gameuiskin#icon_primary_fail.svg"
}

function mkTaskCardParts(sendAction, withTooltip, p = {}) {
  let { hasRequirements = true, getTimerW = null, getIsSeenW = null, fontNormal = fontsState.get("normal") } = p

  let mkItemRow = @(item, key, colors, halign) withTooltip(item.tooltipId, key, {
    size = FLEX_H
    halign
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      mkImage(item.icon, cssConst("dIco"))
      item.title == null ? null : mkTextArea(item.title, fontNormal, colors.common,
        { size = SIZE_TO_CONTENT, margin = [0, 0, 0, cssConst("itemPadding")], colorTable = colors.tags })
      item.count == null ? null
        : mkTextArea(item.count, fontNormal, colors.common, { size = SIZE_TO_CONTENT, colorTable = colors.tags })
    ]
  })

  function mkReward(task, colors) {
    let { text, items, isOnTop } = task.reward
    return {
      size = FLEX_H
      margin = isOnTop ? [0, 0, blockInterval, 0] : null
      flow = FLOW_VERTICAL
      children = [mkTextArea(text, fontNormal, colors.active, { halign = isOnTop ? null : ALIGN_RIGHT, colorTable = colors.tags })]
        .extend(items.map(@(item, i) mkItemRow(item, $"task_{task.id}_reward_{i}", colors,
          isOnTop ? null : ALIGN_RIGHT)))
    }
  }

  
  let mkUnlockRow = @(unlock, idx, taskId, colors) withTooltip(unlock.tooltipId, $"task_{taskId}_unlock_{idx}", {
    size = FLEX_H
    rendObj = unlock.isEven ? ROBJ_SOLID : null
    color = cssColors.evenTrColor
    children = {
      size = FLEX_H
      margin = [cssConst("unlockBlockInterval") / 2, 0, cssConst("unlockBlockInterval") - cssConst("unlockBlockInterval") / 2, 0]
      minHeight = subunlockIconSize
      children = [
        {
          size = FLEX_H
          padding = [0, 0, 0, unlockIconSize + px("0.5*@scrn_tgt/100.0")]
          flow = FLOW_VERTICAL
          children = [
            mkTextArea(unlock.text, fontNormal, colors.common, { colorTable = colors.tags })
            unlock.progress == null ? null : mkTaskProgress(unlock.progress, cssConst("subUnlockProgressBarWidth"))
          ]
        }
        
        !unlock.isUnlocked ? null : {
          size = [unlockIconSize, ph(80)]
          children = mkImage("#ui/gameuiskin#favorite", unlockIconSize, 0xFFFFFFFF, { vplace = ALIGN_CENTER })
        }
      ]
    }
  })

  function mkTaskDesc(task, colors) {
    let { text, unlocksPrefix, unlocks, streaks, timerText } = task.desc
    let helpImage = unlocksPrefix == null || !hasRequirements ? null
      : mkImage("#ui/gameuiskin#btn_help.svg", cssConst("sIco"), 0xFFFFFFFF, { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
    let mkTimer = @(t) mkTextArea(t, fontNormal, colors.common, { margin = [px("0.03@scrn_tgt"), 0, 0, 0], colorTable = colors.tags })
    
    let timerW = timerText == "" ? null : getTimerW?(task.id)
    return {
      size = FLEX_H
      flow = FLOW_VERTICAL
      children = [
        mkTextArea(text, fontNormal, colors.common, { colorTable = colors.tags })
        unlocksPrefix == null ? null : {
          size = FLEX_H
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          children = [
            !hasRequirements ? null
              : button({ id = $"task_{task.id}_requirements", size = [smallBtnH, smallBtnH], minWidth = smallBtnH,
                  margin = cssConst("smallButtonMargin"), content = @(_, _, _) helpImage },
                @() sendAction("requirements", { taskId = task.id }))
            mkTextArea(unlocksPrefix, fontNormal, colors.common,
              { margin = [0, 0, 0, px("0.005@scrn_tgt")], colorTable = colors.tags })
          ]
        }
        unlocksPrefix == null ? null : {
          size = FLEX_H
          padding = [0, 0, 0, px("0.02@scrn_tgt")]
          flow = FLOW_VERTICAL
          children = unlocks.map(@(u, i) mkUnlockRow(u, i, task.id, colors))
            .extend(streaks.map(@(s, i) withTooltip(s.tooltipId, $"task_{task.id}_streak_{i}",
              mkTextArea(s.text, fontNormal, s.isUnlocked ? colors.userlog : colors.active, { colorTable = colors.tags }))))
        }
        timerW == null ? mkTimer(timerText)
          : @() { watch = timerW, size = FLEX_H, children = mkTimer(timerW.get() ?? timerText) }
      ]
    }
  }

  function mkNewIcon(taskId) {
    let isSeenW = getIsSeenW?(taskId)
    let icon = mkImage("#ui/gameuiskin#new_icon.svg", newIconH)
    return isSeenW == null ? icon : @() { watch = isSeenW, children = isSeenW.get() ? null : icon }
  }

  
  function mkTaskButtons(task) {
    let { id, rerollText = null, canGetReward = false } = task
    if (rerollText == null && !canGetReward)
      return null
    let rerollContent = @(_, _, color) mkTextArea(rerollText, fontNormal, color,
      { size = SIZE_TO_CONTENT, vplace = ALIGN_CENTER })
    return {
      size = FLEX_H
      children = [
        rerollText == null ? null : button({ id = $"task_{id}_reroll", visualStyle = "purchase", hasGlance = true,
          hotkey = "J:Y", content = rerollContent }, @() sendAction("reroll", { taskId = id }))
        !canGetReward ? null : {
          hplace = ALIGN_RIGHT
          children = button({ id = $"task_{id}_reward", visualStyle = "secondary", hotkey = "J:Y",
            text = loc("mainmenu/battleTasks/receiveReward") }, @() sendAction("reward", { taskId = id }))
        }
      ]
    }
  }

  function mkTaskCardContent(task, isSelected, innerW, isFaded) {
    let alpha = isFaded ? FADE : 255
    let colors = {
      common = mulAlpha(cssColors.commonTextColor, alpha)
      active = mulAlpha(cssColors.activeTextColor, alpha)
      userlog = mulAlpha(cssColors.userlogColoredText, alpha)
      tags = isFaded ? fadedColorTable : cssColorTable
    }
    let header = {
      size = FLEX_H
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        task?.isNew ? mkNewIcon(task.id) : null
        mkImage(task.difficultyImage, cssConst("mIco"))
        mkTextArea(task.title, fontNormal, colors.active, { size = FLEX_H, colorTable = colors.tags })
        task.headerCondition == null ? null
          : mkTextArea(task.headerCondition, fontNormal, colors.active, { size = SIZE_TO_CONTENT, colorTable = colors.tags })
        mkImage(statusImages?[task.status], cssConst("modStatusHeight"))
      ]
    }
    if (!isSelected)
      return header
    let isRewardOnTop = task.reward?.isOnTop ?? false
    return [
      header
      {
        size = FLEX_H
        padding = [blockInterval, 0, 0, 0]
        flow = FLOW_VERTICAL
        children = [
          
          task.image == null ? null : {
            padding = [px("0.005@scrn_tgt"), 0, 0, 0]
            children = mkImage(task.image, [innerW, (0.33 * innerW + 0.5).tointeger()], 0xFFFFFFFF, { keepAspect = null })
          }
          isRewardOnTop ? mkReward(task, colors) : null
          task.desc == null ? null : mkTaskDesc(task, colors)
          task.reward == null || isRewardOnTop ? null : mkReward(task, colors)
          mkTaskButtons(task)
        ]
      }
    ]
  }

  return { withTooltip, mkTaskCardContent }
}

let mkCardExpandImg = @() mkImage("#ui/gameuiskin#expand_info", [2 * expandImgH, expandImgH], cssColors.premiumColor,
  { hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM, keepAspect = null })


function mkListCard(p) {
  let { key, width, isSelectedW, mkContent, onSelect, onSelectedLayout, pos = null, margin = null, isFaded = false,
    isUnlock = false } = p
  let expandImg = p?.expandImg ?? mkCardExpandImg()
  let sf = p?.sf ?? Watched(0)
  
  let selectedLine = {
    size = [FLEX, 2 * dpPx]
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkLineColor
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(initial, _) initial ? onSelectedLayout() : null
  }
  let innerW = width + selImgOverW - selImgPad[1] - selImgPad[3]
  
  let content = function() {
    let isSelected = isSelectedW.get()
    return {
      watch = isSelectedW
      size = [width + selImgOverW, SIZE_TO_CONTENT]
      padding = selImgPad
      flow = FLOW_VERTICAL
      children = mkContent(isSelected, innerW)
    }
  }
  return function() {
    let isSelected = isSelectedW.get()
    let isHover = (sf.get() & S_HOVER) != 0
    return {
      watch = [isSelectedW, sf]
      key
      size = [width, SIZE_TO_CONTENT]
      pos
      margin
      rendObj = ROBJ_BOX
      fillColor = isFaded ? cssColors.frameDarkBackgroundColor
        : isSelected ? cssColors.listboxSelOptionColor
        : isHover ? cssColors.buttonColor
        : cssColors.bottomBarBackgroundColor
      borderColor = isFaded ? cssColors.frameDarkBorderColor
        : isUnlock ? cssColors.expandableFocusBorderColor
        : cssColors.frameDarkLineColor
      borderWidth = isSelected || isFaded ? dpPx : 0
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onClick = @() isSelected ? null : onSelect()
      skipDirPadNav = true
      children = [content, isSelected ? selectedLine : expandImg]
    }
  }
}

return freeze({
  mkTextArea
  mkImage
  mkProgress
  mkTaskCardParts
  mkListCard
  mkCardExpandImg
})
