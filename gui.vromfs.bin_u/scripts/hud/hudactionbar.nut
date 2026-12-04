from "dagor.workcycle" import defer
import "%scripts/global/updateExtWatched.nut" as updateExtWatched
import "%globalScripts/iconRender/forceRealTimeRenderIcon.nut" as forceRealTimeRenderIcon
import "%sqstd/ecs.nut" as ecs
from "%appGlobals/hud/wheelMenuState.nut" import actionBarWheelView, setWheelMenuView, closeCurWheelmenu, wheelMenuPageKey
from "%appGlobals/hud/hudState.nut" import isWheelMenuActive
from "%scripts/controls/gamepadIcons.nut" import getButtonNameByIdx
from "%globalScripts/inputDeviceConsts.nut" import JOYSTICK_DEVICE_0_ID
from "%scripts/hud/hudActionBarInfo.nut" import curHeroTemplates
from "%scripts/hud/hudActionBarStreakWheel.nut" import arrangeStreakWheelActions
from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE, hudTypeByHudUnitType
from "%scripts/hud/actionBarState.nut" import actionBarItems, updateActionBar, hasAAComplexMenuItem
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_SHOW_ACTION_BAR
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/wheelmenu/voiceMessages.nut" import closeCurVoicemenu
from "%appGlobals/hud/airWeaponSelectorState.nut" import isAirWeaponSelectorOpened, isAirWeaponSelectorOpenedAndPinned,
  isAirWeaponSelectorAttachedToActionBar, airWeaponSelectorBox
from "%scripts/hud/hudActionBarExtraActions.nut" import getExtraActionItemsView, WEAPON_SELECTOR_SHORTCUT_ID
from "%scripts/options/options.nut" import get_gui_option_in_mode
from "%scripts/matchingRooms/sessionLobbyMembersInfo.nut" import isPlayerDedicatedSpectator
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, add_event_listener, subscribe_handler, removeAllListenersByEnv
from "%globalScripts/controls/shortcutActions.nut" import toggleShortcut
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "controls" import hasXInputDevice, emulateShortcut
from "dagor.debug" import debug_dump_stack
from "hudActionBar" import getWheelBarItems, activateActionBarAction, getActionBarUnitName
from "hudActionBarConst" import EII_ARTILLERY_TARGET
from "replays" import is_replay_playing
from "hudState" import getHudUnitType
from "mission" import get_game_type, get_mission_time
from "dagor.workcycle" import setTimeout, setInterval, clearTimer
from "eventbus" import eventbus_send, eventbus_subscribe
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/hud/actionBarItemsView.nut" import getSecondActionShortcut, getSecondActionShortName,
  mkActionBarItemView, mkSecondActionItemView
from "%appGlobals/hud/actionBarTimersState.nut" import actionBarTimersPlace
from "%appGlobals/hud/actionBarViewState.nut" import actionBarView, isActionBarViewMocked, getActionItemStatus
let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")
let { g_hud_live_stats } = require("%scripts/hud/hudLiveStats.nut")
let { g_hud_action_bar_type, getHudKillStreakShortcutId } = require("%scripts/hud/hudActionBarType.nut")
let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

ecs.register_es("current_weapons_templates_init_es", {
  [["onInit", "onChange"]] = function(_eid, comp){
    curHeroTemplates.set(comp["human_weap__weapTemplates"]?.getAll())
  },
  [["onDestroy"]] = function(_, _) {
    curHeroTemplates.set({})
  }
},
{
  comps_track=[["human_weap__weapTemplates", ecs.TYPE_OBJECT, {}]],
  comps_rq=["controlledHero"]
})

curHeroTemplates.subscribe(@(_) broadcastEvent("ChangedCurHeroTemplates"))
forceRealTimeRenderIcon.subscribe(@(_v) broadcastEvent("UpdateForceRender3dIcon"))

let isLbInput = @(input) input.getDeviceId() == JOYSTICK_DEVICE_0_ID
  && (input?.elements ?? [input]).findvalue(@(btn) getButtonNameByIdx(btn.buttonId) == "l_shoulder") != null


isWheelMenuActive.subscribe(function(isActive) {
  if (!isActive)
    return
  let shortcutId = getHudKillStreakShortcutId()
  let input = g_shortcut_type.getShortcutTypeByShortcutId(shortcutId).getFirstInput(shortcutId)
  wheelMenuPageKey.set(hasXInputDevice() && isLbInput(input) ? "J:LT" : "J:LB")
})

function activateShortcutActionBarAction(action) {
  let { shortcutIdx } = action
  if (shortcutIdx != -1) {
    activateActionBarAction(action.shortcutIdx)
    return
  }
  let shortcut = g_hud_action_bar_type.getByActionItem(action).getShortcut(action, getHudUnitType())
  if (shortcut == null)
    return
  toggleShortcut(shortcut)
  closeCurWheelmenu()
}

const KILL_STREAK_WHEEL = "killStreak"
const SELECT_WEAPON_WHEEL = "selectWeapon"
const COLLAPSE_ACTION_BAR_SH_ID = "ID_COLLAPSE_ACTION_BAR"
const SECOND_ACTIONS_MENU_LIFETIME = 15
const ITEMS_POLL_SEC = 0.3

const READY_DELAY_SEC = 0.5

const AUTO_COLLAPSE_DELAY_SEC = 20
let unitTypesWithDelayedCollapse = ["aircraft", "helicopter"]

enum ActionBarVsisbility {
  COLLAPSED,
  EXPANDED,
  HIDDEN
}

local isCollapseBtnHidden = false
local activeActionBar = null

let setActionBarView = @(view) isActionBarViewMocked.get() ? null : actionBarView.set(view)

function pollActiveActionBar() {
  if (activeActionBar?.ref()?.isValid() ?? false)
    updateActionBar()
  else
    clearTimer(pollActiveActionBar)
}

function getCollapseShText() {
  let shType = g_shortcut_type.getShortcutTypeByShortcutId(COLLAPSE_ACTION_BAR_SH_ID)
  return shType.getFirstInput(COLLAPSE_ACTION_BAR_SH_ID)
}

function getVisibilityStateProfilePath() {
  let hudType = hudTypeByHudUnitType?[getHudUnitType()]
  if (hudType == null)
    return null
  return $"actionBar/isCollapsed/{hudType}"
}


class ActionBar {
  actionItems             = null
  rawActionItems          = null
  isAlive                 = true
  onItemsChanged          = null

  canControl              = true
  useWheelmenu            = false
  killStreaksActions      = null
  killStreaksActionsOrdered = null
  weaponActions           = null

  artillery_target_mode = false

  isFootballMission = false
  itemStyle = "unit"

  isCollapsed = false
  isVisible = false
  hasSavedVisibilityState = false
  autoCollapseTimer = null
  hasXInputSh = false
  closeSecondActionsTimer = null
  readyTimer = null

  currentActionWithMenu = null
  extraActions = null
  isWeaponSelectorMode = false

  shouldForceUpdateItems = false
  expandedMenuActionId = -1

  itemViews = null
  secondActionsView = null
  increments = null
  lastIncrementId = 0

  getActionBarVisibility = @() isCollapseBtnHidden ? ActionBarVsisbility.HIDDEN
    : this.isCollapsed ? ActionBarVsisbility.COLLAPSED
    : ActionBarVsisbility.EXPANDED

  notifyActionBarStateChanged = @() defer(function() {
    if (this == null)
      return
    eventbus_send("setActionBarState", this.getState())
  }.bindenv(this))

  constructor(itemStyle = "unit") {
    this.itemStyle = itemStyle
    this.actionItems = []
    this.rawActionItems = []
    this.killStreaksActions = []
    this.weaponActions = []
    this.extraActions = []
    this.itemViews = []
    this.increments = {}

    this.canControl = !isPlayerDedicatedSpectator() && !is_replay_playing()

    this.isFootballMission = (get_game_type() & GT_FOOTBALL) != 0

    let savedVisibilityPath = getVisibilityStateProfilePath()
    if (isProfileReceived.get() && savedVisibilityPath != null) {
      let savedVisibility = loadLocalByAccount(savedVisibilityPath)
      let visibilityState = savedVisibility ?? ActionBarVsisbility.EXPANDED
      this.isCollapsed = visibilityState != ActionBarVsisbility.EXPANDED
      this.hasSavedVisibilityState = savedVisibility != null
      updateExtWatched({ isActionBarCollapseBtnHidden = visibilityState == ActionBarVsisbility.HIDDEN })
    }

    this.updateVisibility()

    g_hud_event_manager.subscribe("ToggleKillStreakWheel", function (eventData) {
      if ("open" in eventData)
        this.toggleKillStreakWheel(eventData.open)
    }, this)
    g_hud_event_manager.subscribe("ToggleSelectWeaponWheel", function (eventData) {
      if ("open" in eventData)
        this.toggleSelectWeaponWheel(eventData.open)
    }, this)
    g_hud_event_manager.subscribe("LiveStatsVisibilityToggled", function (_eventData) {
      this.updateVisibility()
      this.updateTimersPlace()
    }, this)
    g_hud_event_manager.subscribe("LocalPlayerAlive", function (_data) {
      updateActionBar()
      this.scheduleAutoCollapseIfNeeded()
    }, this)
    add_event_listener("ChangedShowActionBar", function (_eventData) {
      this.updateVisibility()
      if (this.isWeaponSelectorMode)
        this.notifyActionBarStateChanged()
    }, this)
    add_event_listener("ControlsChangedShortcuts", function (_eventData) {
      this.shouldForceUpdateItems = true
    }, this)
    add_event_listener("ControlsPresetChanged", function (_eventData) {
      this.shouldForceUpdateItems = true
    }, this)
    add_event_listener("ChangedCurHeroTemplates", function (_eventData) {
      this.shouldForceUpdateItems = true
      this.reinit()
    }, this)
    add_event_listener("UpdateForceRender3dIcon", function (_eventData) {
      this.shouldForceUpdateItems = true
      this.reinit()
    }, this)

    subscribe_handler(this)
    activeActionBar = this.weakref()

    this.updateParams()
    updateActionBar()
    this.updateExtraActionsAndMode()
    this.scheduleAutoCollapseIfNeeded()
    clearTimer(pollActiveActionBar)
    setInterval(ITEMS_POLL_SEC, pollActiveActionBar)
    this.onItemsChanged = this.updateActionBarItems.bindenv(this)
    actionBarItems.subscribe(this.onItemsChanged)
    this.updateActionBarItems(actionBarItems.get())
  }

  function destroy() {
    if (!this.isAlive)
      return
    this.isAlive = false
    actionBarItems.unsubscribe(this.onItemsChanged)
    removeAllListenersByEnv(this)
    clearTimer(this.readyTimer)
    clearTimer(this.closeSecondActionsTimer)
    if (actionBarWheelView.get() != null)
      setWheelMenuView(actionBarWheelView, null)
    actionBarTimersPlace.set(null)
    setActionBarView(null)
  }

  isCollapsable = @() this.canControl && ((this.actionItems.len() + this.extraActions.len()) > 0)
    && (getHudUnitType() != HUD_UNIT_TYPE.HUMAN)

  function collapse() {
    if (this.isWeaponSelectorMode && this.isCollapsed && isAirWeaponSelectorOpened.get())
      return
    this.setCollapsedState(!this.isCollapsed)
    this.clearAutoCollapseTimer()
  }

  function setCollapsedState(needCollapse, needSave = true) {
    if (!this.isValid())
      return
    if (!this.isCollapsable())
      return
    if (this.isCollapsed == needCollapse)
      return

    this.isCollapsed = needCollapse
    if (!this.isCollapsed)
      isCollapseBtnHidden = false
    else
      this.setExpandedMenu(-1)

    if (needSave && isProfileReceived.get()) {
      let visibilityPath = getVisibilityStateProfilePath()
      if (visibilityPath != null) {
        saveLocalByAccount(visibilityPath, this.getActionBarVisibility())
        this.hasSavedVisibilityState = true
      }
    }

    if (!this.isCollapsed)
      updateActionBar()

    eventbus_send("setIsActionBarCollapsed", this.isCollapsed)
    this.updateViewState()
    this.syncWithWeaponSelector()
  }

  function scheduleAutoCollapseIfNeeded() {
    if (this.hasSavedVisibilityState)
      return
    if (!this.isCollapsable())
      return
    let unitType = getHudUnitType()
    if (!unitTypesWithDelayedCollapse.contains(unitType))
      return
    let hasToggleCollapseSh = getCollapseShText().getText() != ""
    if (!hasToggleCollapseSh)
      return

    this.setCollapsedState(false, false)
    this.clearAutoCollapseTimer()
    if (this.isWeaponSelectorMode && isAirWeaponSelectorOpenedAndPinned.get())
      return

    let cb = Callback(function autoCollapse() {
      if (!this?.isValid())
        return

      this.autoCollapseTimer = null

      if (this.isCollapsed)
        return

      this.setCollapsedState(true, false)
      eventbus_send("actionBarAutoCollapse")
    }, this)
    this.autoCollapseTimer = setTimeout(AUTO_COLLAPSE_DELAY_SEC, @() cb())
  }

  function clearAutoCollapseTimer() {
    if (this.autoCollapseTimer == null)
      return
    clearTimer(this.autoCollapseTimer)
    this.autoCollapseTimer = null
  }

  
  function getActionBarAABB() {
    return this.isValid() && this.isWeaponSelectorMode ? airWeaponSelectorBox.get() : null
  }

  function getState() {
    if (!this.isValid())
      return null

    let { pos = null, size = null } = this.getActionBarAABB() ?? {}
    let isCollapsable = this.isCollapsable()
    return {
      isCollapsable
      isCollapsed = this.isCollapsed
      isVisible = this.isVisible
      pos
      size
      shortcutText = getCollapseShText().getTextShort()
      actionsCount = this.actionItems.len()
    }
  }

  function setExpandedMenu(actionId) {
    if (this.expandedMenuActionId == actionId)
      return
    this.expandedMenuActionId = actionId
    this.updateViewState()
  }

  function toggleExpandedMenu(actionId) {
    this.clearAutoCollapseTimer()
    this.setExpandedMenu(actionId == this.expandedMenuActionId ? -1 : actionId)
  }

  function syncWithWeaponSelector() {
    if (!this.isValid())
      return
    let shouldAttach = this.isWeaponSelectorMode && this.canControl
      && !this.isCollapsed && this.isVisible
    isAirWeaponSelectorAttachedToActionBar.set(shouldAttach)
  }

  function reinit() {
    this.updateParams()
    updateActionBar()
    this.updateActionBarItems(actionBarItems.get())
  }

  function updateParams() {
    this.useWheelmenu = hasXInputDevice()
  }

  isValid = @() this.isAlive

  function updateTimersPlace() {
    actionBarTimersPlace.set(hasAAComplexMenuItem() && !g_hud_live_stats.isVisible()
      ? this.hasXInputSh
      : null)
  }

  function getActionBarUnit() {
    return getAircraftByName(getActionBarUnitName())
  }

  function updateActionBarItems(items) {
    let prevActionItems = this.actionItems
    this.actionItems = items.filter(@(action)
      !g_hud_action_bar_type.getByActionItem(action).isHidden())
    this.rawActionItems = items
    this.updateKillStreakWheel()

    let openedActionId = this.expandedMenuActionId
    if (openedActionId != -1
        && (this.actionItems.findvalue(@(a) a.id == openedActionId)?.expandableMenuName ?? "") == "")
      this.setExpandedMenu(-1)

    let isCountChanged = prevActionItems.len() != this.actionItems.len()
    if (isCountChanged || this.shouldForceUpdateItems)
      this.updateExtraActionsAndMode()
    this.updateItemEvents(prevActionItems)
    this.updateView(prevActionItems)
    
    if (isCountChanged || this.actionItems.len() == 0)
      this.notifyActionBarStateChanged()
    this.shouldForceUpdateItems = false
  }

  function getIncrementDelta(item, prevItem) {
    if (!((prevItem.countEx == item.countEx && prevItem.count < item.count)
        || prevItem.countEx < item.countEx || prevItem.ammoLost < item.ammoLost))
      return 0
    return item.countEx - prevItem.countEx || item.count - prevItem.count
  }

  function updateItemEvents(prevActionItems) {
    if (prevActionItems.len() != this.actionItems.len())
      return
    foreach (idx, item in this.actionItems) {
      let prevItem = prevActionItems[idx]
      if (item == prevItem || item.id != prevItem.id)
        continue
      if (item.type == EII_ARTILLERY_TARGET && item.active != this.artillery_target_mode) {
        this.artillery_target_mode = item.active
        broadcastEvent("ArtilleryTarget", { active = this.artillery_target_mode })
      }
      if (!g_hud_action_bar_type.getByActionItem(item).needAnimOnIncrementCount)
        continue
      if (prevItem.ammoLost < item.ammoLost)
        g_hud_event_manager.onHudEvent("hint:ammoDestroyed:show")
      let delta = this.getIncrementDelta(item, prevItem)
      if (delta != 0) {
        this.lastIncrementId++
        this.increments[item.id] <- { id = this.lastIncrementId, delta, time = get_mission_time() }
      }
    }
  }

  function updateView(prevActionItems) {
    let isCountChanged = prevActionItems.len() != this.actionItems.len()
    let ctx = { hudUnitType = getHudUnitType(), unit = this.getActionBarUnit(), isFootballMission = this.isFootballMission }
    let isForced = this.shouldForceUpdateItems || isCountChanged
    let now = get_mission_time()
    local readyTime = -1
    let views = []
    foreach (idx, item in this.actionItems) {
      let { cooldownEndTime = 0 } = item
      if (cooldownEndTime > now && (readyTime < 0 || cooldownEndTime < readyTime))
        readyTime = cooldownEndTime
      let prevView = isForced || item != prevActionItems[idx] ? null : this.itemViews[idx]
      let view = prevView != null && prevView.isReady == getActionItemStatus(item).isReady ? prevView
        : mkActionBarItemView(item, ctx)
      let increment = this.increments?[item.id]
      views.append(increment == null || view?.increment == increment ? view : view.__merge({ increment }))
    }
    this.itemViews = views
    this.hasXInputSh = this.itemViews.findindex(@(v) v.shortcut?.isXinput ?? false) != null
      || this.extraActions.findindex(@(v) v.shortcut?.isXinput ?? false) != null

    clearTimer(this.readyTimer)
    if (readyTime > 0) {
      let cb = Callback(function() {
        this.shouldForceUpdateItems = true
        this.updateActionBarItems(actionBarItems.get())
      }, this)
      this.readyTimer = setTimeout(readyTime - now + READY_DELAY_SEC, @() cb())
    }

    if (isCountChanged)
      broadcastEvent("HudActionbarInited", { actionBarItemsAmount = this.actionItems.len() + this.extraActions.len() })
    this.updateTimersPlace()
    this.updateVisibility()
    this.syncWithWeaponSelector()
    this.openSecondActionsMenu(this.actionItems.findvalue(@(a) a?.isWaitSelectSecondAction ?? false))
  }

  function updateViewState() {
    if (!this.isValid())
      return
    setActionBarView({
      itemStyle = this.itemStyle
      isVisible = this.isVisible
      isCollapsed = this.isCollapsable() && this.isCollapsed
      isSelectorMode = this.isWeaponSelectorMode
      hasXInputSh = this.hasXInputSh
      expandedMenuActionId = this.expandedMenuActionId
      items = [].extend(this.itemViews, this.extraActions)
      secondActions = this.secondActionsView
    })
  }

  function updateExtraActionsAndMode() {
    this.extraActions = getExtraActionItemsView()
    this.isWeaponSelectorMode = this.actionItems.len() == 0
      && this.extraActions.len() == 1
      && this.extraActions[0].clickShortcutId == WEAPON_SELECTOR_SHORTCUT_ID
  }

  function updateVisibility() {
    if (!this.isValid())
      return

    let showActionBarOption = get_gui_option_in_mode(USEROPT_SHOW_ACTION_BAR, OPTIONS_MODE_GAMEPLAY, true)
    let canShowWithSelector = this.isWeaponSelectorMode && this.canControl && !this.isCollapsed
    let needHideSelector = isAirWeaponSelectorOpened.get() && !canShowWithSelector
    this.isVisible = showActionBarOption && !g_hud_live_stats.isVisible() && !needHideSelector
    if (!this.isVisible)
      this.setExpandedMenu(-1)
    this.updateViewState()
    eventbus_send("setIsActionBarVisible", this.isVisible)
  }

  function activateActionById(actionId) {
    this.clearAutoCollapseTimer()
    let action = this.actionItems.findvalue(@(item) item.id == actionId)
    if (action == null)
      return
    if (this.currentActionWithMenu && this.currentActionWithMenu.isWaitSelectSecondAction) {
      foreach (idx, secondAction in this.currentActionWithMenu.additionalBulletInfo) {
        if (secondAction.selected) {
          emulateShortcut(g_hud_action_bar_type.BULLET.getShortcut({shortcutIdx = idx}))
          if (this.currentActionWithMenu == action) {
            updateActionBar()
            return
          }
          break
        }
      }
    }

    let shortcut = g_hud_action_bar_type.getByActionItem(action).getShortcut(action, getHudUnitType())
    if (shortcut)
      toggleShortcut(shortcut)

    if (action?.additionalBulletInfo)
      updateActionBar()
  }

  function activateExtraAction(shortcutId) {
    this.clearAutoCollapseTimer()
    toggleShortcut(shortcutId)
  }

  function openSecondActionsMenu(action) {
    if (action == this.currentActionWithMenu)
      return

    if (action == null) {
      this.closeSecondActionsMenu()
      return
    }
    this.currentActionWithMenu = action
    if ((action?.additionalBulletInfo.len() ?? 0) == 0)
      return
    this.showSecondActions(action)
    clearTimer(this.closeSecondActionsTimer)
    let cb = Callback(@() this.emulateCloseSecondActions(), this)
    this.closeSecondActionsTimer = setTimeout(SECOND_ACTIONS_MENU_LIFETIME, @() cb())
  }

  function closeSecondActionsMenu() {
    if (!this.currentActionWithMenu)
      return

    this.hideSecondActions()
    this.currentActionWithMenu = null
    clearTimer(this.closeSecondActionsTimer)
  }

  function emulateCloseSecondActions() {
    if (!this.currentActionWithMenu?.isWaitSelectSecondAction)
      return
    foreach (idx, secondAction in this.currentActionWithMenu.additionalBulletInfo)
      if (secondAction.selected) {
        emulateShortcut(g_hud_action_bar_type.BULLET.getShortcut({shortcutIdx = idx}))
        break
      }
  }

  function activateSecondAction(idx) {
    emulateShortcut(g_hud_action_bar_type.BULLET.getShortcut({shortcutIdx = idx}))
    updateActionBar()
  }

  function getSecondActionsHeader(triggerGroupNo) {
    if (triggerGroupNo == 0)
      return loc("controls/help/ship/manual-targeting-primary")
    if (triggerGroupNo == 1)
      return loc("controls/help/ship/manual-targeting-secondary")
    return loc("HUD/ALL_ADDITIONAL_GUNS")
  }

  function showSecondActions(action) {
    let unit = this.getActionBarUnit()
    this.secondActionsView = {
      actionId = action.id
      header = this.getSecondActionsHeader(action.triggerGroupNo)
      items = action.additionalBulletInfo.map(@(second, idx) {
        view = mkSecondActionItemView(second, idx, unit)
        shortcut = getSecondActionShortcut(idx)
        shortName = getSecondActionShortName(second, unit)
      })
    }
    this.updateViewState()
  }

  function hideSecondActions() {
    this.secondActionsView = null
    this.updateViewState()
  }

  
  function activateStreak(streakId) {
    let action = this.killStreaksActionsOrdered?[streakId]
    if (action)
      return activateShortcutActionBarAction(action)

    if (streakId >= 0) { 
      debugTableData(this.killStreaksActionsOrdered)
      debug_dump_stack()
      assert(false, "Error: killStreak id out of range.")
    }
  }

  function activateWeapon(streakId) {
    let action = this.weaponActions?[streakId]
    if (action) {
      let shortcut = g_hud_action_bar_type.getByActionItem(action).getShortcut(action, getHudUnitType())
      toggleShortcut(shortcut)
    }
  }

  function showWheel(sectionId, actions) {
    let ctx = { hudUnitType = getHudUnitType(), unit = this.getActionBarUnit(), isFootballMission = this.isFootballMission }
    setWheelMenuView(actionBarWheelView, {
      sectionId
      isShaded = true
      items = actions.map(function(action) {
        if (action == null)
          return null
        let view = mkActionBarItemView(action, ctx)
        return { name = view.title, actionView = view.__merge({ shortcut = null }) }
      })
    })
  }

  function onEventActionBarWheelApply(p) {
    let { sectionId } = p
    if (sectionId == KILL_STREAK_WHEEL)
      this.activateStreak(p.index)
    else if (sectionId == SELECT_WEAPON_WHEEL)
      this.activateWeapon(p.index)
  }

  function toggleKillStreakWheel(open) {
    if (!this.isAlive)
      return

    if (!open) {
      closeCurWheelmenu()
      return
    }

    if (!this.useWheelmenu)
      return

    updateActionBar()
    this.updateKillStreaksActions()
    if (this.killStreaksActions.len() == 0)
      return

    if (this.killStreaksActions.len() == 1) {
      defer(function() {
        if (this == null)
          return
        activateShortcutActionBarAction(this.killStreaksActions[0])
        closeCurWheelmenu()
      }.bindenv(this))
      return
    }

    closeCurVoicemenu()
    closeCurWheelmenu()
    this.fillKillStreakWheel()
  }

  function fillKillStreakWheel() {
    this.killStreaksActionsOrdered = arrangeStreakWheelActions(getActionBarUnitName(),
      getHudUnitType(), this.killStreaksActions)
    this.showWheel(KILL_STREAK_WHEEL, this.killStreaksActionsOrdered)
  }

  function updateKillStreaksActions() {
    this.killStreaksActions = []
    foreach (item in this.rawActionItems)
      if (g_hud_action_bar_type.getByActionItem(item).isForWheelMenu())
        this.killStreaksActions.append(item)
  }

  function updateKillStreakWheel() {
    if (actionBarWheelView.get()?.sectionId != KILL_STREAK_WHEEL)
      return

    let prevActions = this.killStreaksActions
    this.updateKillStreaksActions()

    local update = false
    if (this.killStreaksActions.len() != prevActions.len())
      update = true
    else {
      for (local i = this.killStreaksActions.len() - 1; i >= 0; i--)
        if (this.killStreaksActions[i].active != prevActions[i].active
          || getActionItemStatus(this.killStreaksActions[i]).isReady != getActionItemStatus(prevActions[i]).isReady
          || this.killStreaksActions[i].count != prevActions[i].count
          || this.killStreaksActions[i].countEx != prevActions[i].countEx) {
          update = true
          break
        }
    }

    if (update)
      this.fillKillStreakWheel()
  }

  function updateWeaponActions() {
    this.weaponActions = []
    if (getHudUnitType() == "")
      return
    let rawWheelItem = getWheelBarItems()
    foreach (item in rawWheelItem)
      if (g_hud_action_bar_type.getByActionItem(item).isForSelectWeaponMenu())
        this.weaponActions.append(item)
  }

  function toggleSelectWeaponWheel(open) {
    if (!this.isAlive)
      return

    closeCurWheelmenu()
    if (!open)
      return
    this.updateWeaponActions()
    this.showWheel(SELECT_WEAPON_WHEEL, this.weaponActions)
  }

  onEventWeaponSelectorInit = @(_) defer(function() { this?.syncWithWeaponSelector() }.bindenv(this))

  onEventWeaponSelectorUserInteraction = @(_) this.clearAutoCollapseTimer()
}

let mkActionBarAir = @() ActionBar("air")

eventbus_subscribe("actionBarWheelApply", @(p) broadcastEvent("ActionBarWheelApply", p))

eventbus_subscribe("ActionBarCollapseBtnHidden", function(isHidden) {
  isCollapseBtnHidden = isHidden
  let path = getVisibilityStateProfilePath()
  if (path == null)
    return
  saveLocalByAccount(path, isHidden ? ActionBarVsisbility.HIDDEN : ActionBarVsisbility.EXPANDED)
})

eventbus_subscribe("actionBarItemClick", @(p) activeActionBar?.ref()?.activateActionById(p.actionId))
eventbus_subscribe("actionBarExtraClick", @(p) activeActionBar?.ref()?.activateExtraAction(p.shortcutId))
eventbus_subscribe("actionBarSecondClick", @(p) activeActionBar?.ref()?.activateSecondAction(p.idx))
eventbus_subscribe("actionBarExpandClick", @(p) activeActionBar?.ref()?.toggleExpandedMenu(p.actionId))

return freeze({
  ActionBar
  mkActionBarAir
  isLbInput
})
