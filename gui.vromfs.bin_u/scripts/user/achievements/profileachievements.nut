import "%scripts/seen/seenList.nut" as seenList
import "%scripts/unlocks/unlockUnitListWnd.nut" as openUnlockUnitListWnd
import "%appGlobals/user/profileAchievementsState.nut" as achievementsView
from "%scripts/user/skins/decoratorGroupsTree.nut" import getTreeSelection, getTreeRows
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/unlocks/unlocksModule.nut" import isUnlockComplete, isUnlockVisible, getUnlockCost, canOpenUnlockManually,
  findUnusableUnitForManualUnlock, canClaimUnlockRewardForUnit, canClaimUnlockReward, isUnlockOpened
from "%scripts/unlocks/favoriteUnlocks.nut" import toggleUnlockFav, isUnlockFav
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/unlocks/unlocksState.nut" import buildConditionsConfig, getUnlockNameText,
  getUnlockDesc, getUnlockMainCondDescByCfg, getUnlockCondsDescByCfg, getUnlockMultDescByCfg
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockTitle, buildUnlockDesc, getUnlockImageConfig, needShowLockIcon, getProgressBarViewData,
  getProfileUnlockConditions, canPurchaseConditionUnlock,
  getRewardCfgByUnlockCfg, getUnlockStagesView, canPreviewUnlockPrize, doPreviewUnlockPrize
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById, getAllUnlocksWithBlkOrder
from "%scripts/unlocks/battleTasksState.nut" import isBattleTask
from "%scripts/shop/shopDifficulty.nut" import getShopDiffCode
from "%scripts/unlocks/unlockMarkers.nut" import getUnlockIds, hasActiveUnlock, getUnitListByUnlockId
from "%scripts/unlocks/personalUnlocks.nut" import getManualUnlocks
from "%scripts/unlocks/commandersHandbookState.nut" import CMH_CHAPTER
from "%scripts/unlocks/specEventsState.nut" import isSpecEventsChapter
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/unlocks/unlocksAction.nut" import openUnlockManually, buyUnlock
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/items/trophyRewardList.nut" import openUnlockPrizesList
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "dagor.workcycle" import defer, deferOnce, resetTimeout, clearTimer
from "%sqstd/string.nut" import utf8ToLower
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_unlock_type
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%scripts/seen/seenIds.nut" import SEEN
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipIdOfMarkup
from "%scripts/dagui_library.nut" import *

const SAVE_ID = "wnd/selectedAchievement"
let markers = seenList.get(SEEN.UNLOCK_MARKERS)
let manual = seenList.get(SEEN.MANUAL_UNLOCKS)
let unlockTypesToShow = [
  UNLOCKABLE_ACHIEVEMENT,
  UNLOCKABLE_CHALLENGE,
  UNLOCKABLE_TROPHY,
  UNLOCKABLE_TROPHY_PSN,
  UNLOCKABLE_TROPHY_XBOXONE,
  UNLOCKABLE_TROPHY_STEAM
]

let countedTypes = [
  "trophy_steam"
  "trophy_psn"
  "trophy_xboxone"
]

let countedChapters = [
  "challenges"
  "achievements"
]

function isSuitable(unlock) {
  let unlockTypeId = get_unlock_type(unlock?.type ?? "")
  let isForceVisibleInTree = unlock?.isForceVisibleInTree ?? false
  if (!unlockTypesToShow.contains(unlockTypeId) && !isForceVisibleInTree)
    return false
  if (unlock?.isRevenueShare || (!isUnlockVisible(unlock) && !canOpenUnlockManually(unlock))
      || isBattleTask(unlock))
    return false
  if (unlock?.chapter == CMH_CHAPTER)
    return false

  let mode = unlock?.mode
  if(mode != null) {
    if(mode.getAllByName("condition").findindex(@(v) v?.type == "battlepassSeason") != null)
      return false
    if(mode.getAllByName("hostCondition").findindex(@(v) v?.type == "battlepassSeason") != null)
      return false
  }
  return true
}


function prepareAchievements() {
  let entries = []
  let chapters = {}
  local count = 0
  let unlocks = getAllUnlocksWithBlkOrder()
  local chapter = ""
  local group = ""
  foreach (_idx, unlockBlk in unlocks) {
    if (!isSuitable(unlockBlk))
      continue

    let newChapter = unlockBlk?.chapter ?? ""
    let newGroup = unlockBlk?.group ?? ""
    if (newChapter != "") {
      chapter = newChapter
      group = newGroup
    }
    else if (newGroup != "")
      group = newGroup

    if (isSpecEventsChapter(chapter, group))
      continue

    if (chapter not in chapters)
      chapters[chapter] <- {}
    if (group != "")
      chapters[chapter][group] <- true

    entries.append({
      id = unlockBlk.id
      category = chapter
      group
      searchName = utf8ToLower(getUnlockTitle(buildConditionsConfig(unlockBlk)))
      searchId = utf8ToLower(unlockBlk.id)
    })

    if ((countedTypes.contains(unlockBlk.type) || countedChapters.contains(chapter)) && isUnlockOpened(unlockBlk.id))
      count++
  }
  let tree = []
  foreach (id, groups in chapters) {
    tree.append({ id, text = locByVendor($"unlocks/chapter/{id}"), hidden = false, isNoGroups = groups.len() == 0 })
    foreach (name, _ in groups)
      tree.append({ id = $"{id}/{name}", text = loc($"unlocks/group/{name}"), hidden = false, isNoGroups = true })
  }
  return { entries, count, tree }
}


let pathOf = @(entry) entry.group == "" ? entry.category : $"{entry.category}/{entry.group}"

function mkCard(id) {
  let blk = getUnlockById(id)
  let cfg = buildConditionsConfig(blk)
  buildUnlockDesc(cfg)
  let icon = getUnlockImageConfig(cfg)
  let progress = cfg.getProgressBarData()
  let complete = isUnlockComplete(cfg) || isUnlockOpened(id)
  let claim = cfg.manualOpen && canClaimUnlockReward(id)
  let reward = getRewardCfgByUnlockCfg(cfg)
  return { id, title = getUnlockTitle(cfg), desc = getUnlockDesc(cfg), mainCond = getUnlockMainCondDescByCfg(cfg),
    multDesc = getUnlockMultDescByCfg(cfg), conditions = getUnlockCondsDescByCfg(cfg),
    icon = cfg?.iconData ?? LayersIcon.getIconData(icon.style, icon.image, icon.ratio, null, icon.params), effect = icon.effect,
    isLocked = needShowLockIcon(cfg), progress = !progress.show ? null : complete ? 1000 : progress.value,
    discount = progress.show && !complete ? getProgressBarViewData(cfg) : null,
    subunlocks = getProfileUnlockConditions(cfg).map(@(c) { id = c.unlockId, title = c.conditionDescription,
      isUnlocked = c.isUnlocked, canJump = c.isShowAsButton, tooltipId = getTooltipIdOfMarkup(c.tooltipMarkup) }),
    stages = getUnlockStagesView(cfg), reward = reward.rewardText,
    rewardTooltip = reward.tooltipId, isFav = isUnlockFav(id), claim, unseen = claim && canClaimUnlockRewardForUnit(id)
      && manual.hasUnseenItems([id]),
    buyText = canPurchaseConditionUnlock(cfg) ? $"{loc("mainmenu/btnBuyInstantly")} {getUnlockCost(id).getUncoloredText()}" : null,
    trophyId = cfg?.trophyId, preview = canPreviewUnlockPrize(cfg),
    units = hasActiveUnlock(id, getShopDiffCode()) && getUnitListByUnlockId(id).len() > 0 }
}

function mkProfileAchievements(owner, initialCategory, initialId) {
  let saved = loadLocalAccountSettings(SAVE_ID)
  local selected = initialCategory != "" ? "" : saved?.achievement ?? ""
  local category = initialCategory != "" ? initialCategory : saved?.category ?? ""
  local filterText = ""
  local cache = null
  local shown = false
  let save = @() saveLocalAccountSettings(SAVE_ID, { category, achievement = selected })

  function publish() {
    if (!shown)
      return
    cache = cache ?? prepareAchievements()
    let filter = utf8ToLower(filterText)
    let filtered = filter == "" ? cache.entries : cache.entries.filter(@(e) e.searchName.contains(filter) || e.searchId.contains(filter))
    if (filtered.len() == 0) {
      achievementsView.set({ openId = owner.openId, count = cache.count, rows = [], cards = [], category, selected, filterText })
      return
    }
    let visibleIds = {}
    foreach (e in filtered) {
      visibleIds[e.category] <- true
      visibleIds[pathOf(e)] <- true
    }
    let tree = cache.tree.filter(@(r) r.id in visibleIds)
    let { openedGroup, index } = getTreeSelection(tree, category, true)
    category = index == null ? "" : tree[index].id
    let entries = filtered.filter(@(e) pathOf(e) == category)
    let seen = getUnlockIds(getCurrentGameModeEdiff()).filter(@(id) entries.findvalue(@(e) e.id == id) != null)
    if (markers.hasUnseenItems(seen))
      markers.markSeen(seen)
    let unseenIds = {}
    let markerIds = getUnlockIds(getShopDiffCode())
    let manualIds = getManualUnlocks().map(@(u) u.id)
    foreach (e in cache.entries) {
      if ((markerIds.contains(e.id) && markers.hasUnseenItems([e.id])) || (manualIds.contains(e.id)
          && canClaimUnlockRewardForUnit(e.id) && manual.hasUnseenItems([e.id]))) {
        unseenIds[e.category] <- true
        unseenIds[pathOf(e)] <- true
      }
    }
    let cards = entries.map(@(e) mkCard(e.id))
    selected = entries.findvalue(@(e) e.id == selected || canOpenUnlockManually(getUnlockById(e.id)))?.id
      ?? entries?[0].id ?? ""
    let visibleRows = getTreeRows(tree, openedGroup)
    foreach (row in visibleRows)
      row.unseen = row.id in unseenIds
    achievementsView.set({ openId = owner.openId, count = cache.count, rows = visibleRows, cards, category, selected, filterText })
    if (category != "")
      save()
  }

  function jump(id) {
    let entry = cache?.entries.findvalue(@(e) e.id == id)
    if (entry == null)
      return
    category = pathOf(entry)
    selected = id
    publish()
  }

  function act(p) {
    if (!shown || achievementsView.get()?.openId != owner.openId)
      return
    if (p.op == "filter") {
      clearTimer(publish)
      filterText = p.text
      if (filterText == "")
        publish()
      else
        resetTimeout(0.8, publish)
      return
    }
    if (p.op == "category") {
      category = p.id
      publish()
      return
    }
    if (p.op == "jump")
      return jump(p.id)
    let item = achievementsView.get()?.cards.findvalue(@(card) card.id == p.id)
    if (item == null)
      return
    selected = p.id
    save()
    if (p.op == "select") {
      achievementsView.set(achievementsView.get().__merge({ selected }))
      return
    }
    let id = p.id
    if (p.op == "favorite") {
      let isFav = toggleUnlockFav(id)
      let view = achievementsView.get()
      let cards = view.cards.map(@(card) card.id == id ? card.__merge({ isFav }) : card)
      achievementsView.set(view.__merge({ cards, selected }))
    }
    else if (p.op == "buy" && item.buyText != null) {
      let cost = getUnlockCost(id)
      let text = warningIfGold(loc("onlineShop/needMoneyQuestion",
        { purchase = colorize("unlockHeaderColor", getUnlockNameText(-1, id)), cost = cost.getTextAccordingToBalance() }), cost)
      purchaseConfirmation({ id = "question_buy_unlock", text,
        callbackYes = @() buyUnlock(id, Callback(publish, owner), Callback(publish, owner)) })
    }
    else if (p.op == "claim" && item.claim) {
      let unit = findUnusableUnitForManualUnlock(id)
      if (unit)
        owner.msgBox("cantClaimReward", loc("msgbox/cantClaimManualUnlockPrize", { unitname = getUnitName(unit) }), [["ok"]], "ok")
      else
        openUnlockManually(id, Callback(publish, owner))
    }
    else if (p.op == "prizes" && item.trophyId != null)
      openUnlockPrizesList(item.trophyId)
    else if (p.op == "preview" && item.preview)
      deferOnce(@() doPreviewUnlockPrize(buildConditionsConfig(getUnlockById(id))))
    else if (p.op == "units" && item.units)
      openUnlockUnitListWnd(id, Callback(function(unitName) {
        if ((unitName ?? "") == "")
          return
        broadcastEvent("ShowUnitInShop", { unitName })
        defer(@() owner.isValid() ? owner.goBack() : null)
      }, owner))
  }

  return {
    act
    function show() {
      if (cache == null) {
        cache = prepareAchievements()
        let entry = cache.entries.findvalue(@(e) e.id == initialId)
        if (entry != null) {
          category = pathOf(entry)
          selected = initialId
        }
        initialId = ""
      }
      shown = true
      publish()
    }
    function hide() {
      shown = false
      clearTimer(publish)
      if (achievementsView.get()?.openId == owner.openId)
        achievementsView.set(null)
    }
    function refresh() {
      cache = null
      if (isProfileReceived.get())
        publish()
    }
  }
}

return freeze({ mkProfileAchievements })
