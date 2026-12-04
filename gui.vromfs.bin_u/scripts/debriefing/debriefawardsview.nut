from "%scripts/dagui_library.nut" import colorize, loc, to_pixels
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/unlocks/unlocksModule.nut" import hasSpecialMultiStageLocId, isUnlockOpened
from "%scripts/unlocks/unlocksState.nut" import getUnlockDesc, getUnlockMainCondDescByCfg, getUnlockMultDesc,
  getUnlockMultDescByCfg, getUnlockCondsDescByCfg
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockIconConfig, getSubunlocksView
from "%globalScripts/unlockConsts.nut" import UNLOCKABLE_STREAK, UNLOCKABLE_FRAME, UNLOCKABLE_PILOT
from "string" import format
from "dagor.time" import get_time_msec

let text = @(value) resolveColorTags(value ?? "")

function iconMarkup(award, isForTooltip) {
  let { iconStyle, image, ratio, iconParams, iconConfig } = getUnlockIconConfig(award, isForTooltip)
  return iconConfig == null && iconStyle == "" && image == "" ? ""
    : LayersIcon.getIconData(iconStyle, image, ratio, null, iconParams, iconConfig)
}

function textLines(award) {
  if (award?.isUnlockDesc) {
    let cfg = award.unlockCfg
    return [getUnlockDesc(cfg), getUnlockMainCondDescByCfg(cfg), getUnlockMultDescByCfg(cfg),
      getUnlockCondsDescByCfg(cfg), award?.obtainInfo].map(text)
  }
  if (award.type == UNLOCKABLE_STREAK) {
    let { minVal = null, maxVal = null } = award
    let limit = minVal && maxVal ? format(loc("streaks/min_max_limit"), minVal, maxVal)
      : minVal ? format(loc("streaks/min_limit"), minVal)
      : maxVal ? format(loc("streaks/max_limit"), maxVal) : ""
    return [text("\n".join([award?.desc ?? "", limit, getUnlockMultDesc(award)], true))]
  }
  return [text(award?.desc)]
}

function repeatText(award, amount) {
  let similar = award?.similarAwardNamesList
  if (similar == null)
    return ""
  let maxStreak = similar?.maxStreak ?? 1
  let count = loc("streaks/rewarded_count", { count = colorize("activeTextColor", amount) })
  return text(hasSpecialMultiStageLocId(award.id, maxStreak) ? count
    : "\n".concat(format(loc("streaks/max_streak_amount"), maxStreak.tostring()), count))
}

function mkDebriefAwardView(award) {
  let amount = award?.amount ?? 1
  let rewardText = award?.rewardText ?? ""
  let hideAward = award?.hideAward ?? false
  let image = iconMarkup(award, false)
  let tooltipImage = award?.tooltipImage == null ? image : iconMarkup(award, true)
  let progress = award?.progressBar?.show ? award.progressBar.value : null
  let unlocked = award?.showAsTrophyContent ? isUnlockOpened(award.id) : null
  let state = unlocked == null ? null : {
    icon = unlocked ? "#ui/gameuiskin#favorite" : "#ui/gameuiskin#locked.svg"
    text = text(!unlocked ? loc("mainmenu/itemCanBeReceived")
      : "\n".concat(loc("mainmenu/itemReceived"), colorize("badTextColor", loc("mainmenu/receiveOnlyOnce"))))
  }
  let subunlocks = !award?.isUnlockDesc ? [] : (getSubunlocksView(award.unlockCfg)?.subunlocks ?? [])
    .map(@(sub) { title = text(sub.title), isUnlocked = sub.isUnlocked })
  return {
    id = award?.id ?? ""
    image
    isLocked = award?.isLocked ?? false
    title = award.type == UNLOCKABLE_PILOT || award.type == UNLOCKABLE_FRAME ? text(award?.title) : ""
    name = text(award?.name)
    allowActionText = text(award?.allowActionText)
    lines = textLines(award)
    progress
    repeatText = repeatText(award, amount)
    rewardText = hideAward || rewardText == "" ? "" : text($"{loc("challenge/reward")} {rewardText}")
    amount = hideAward ? 1 : amount
    state
    tooltip = {
      image = tooltipImage
      iconSize = award?.tooltipImageSize?.split(",").map(@(expr) to_pixels(expr))
      subunlocks
    }
  }
}

let mkDebriefAwardsView = @(challengesAwardsList, unlocksAwardsList, streakAwardsList)
  [...challengesAwardsList, ...unlocksAwardsList, ...streakAwardsList].map(mkDebriefAwardView)

function mkDebriefAward(config, idx, group) {
  return {
    ...group
    id = $"award_{idx}"
    startMsec = group.flyTime > 0 ? get_time_msec() : null
    needFrame = config?.needFrame ?? false
    amount = config?.amount ?? 1
    tooltipAward = mkDebriefAwardView(config)
  }
}

return freeze({ mkDebriefAwardsView, mkDebriefAward })
