from "%appGlobals/login/loginState.nut" import isAuthorized
from "%globalScripts/clientState/initialState.nut" import disableNetwork
from "%scripts/dagui_library.nut" import *

log($"onScriptLoadAfterLogin: wt")


require("%scripts/controls/shortcutsList/updateShortcutsModulesList.nut")
require("%scripts/slotInfoPanel/updateSlotInfoPanelButtons.nut")
require("%scripts/mainmenu/instantActionHandler.nut")
require("%scripts/mainmenu/mainMenuHandler.nut")
require("%scripts/flightMenu/updateFlightMenuButtonTypes.nut")
require("%scripts/mainmenu/autoStartBattleHandler.nut")
require("%scripts/items/itemsClasses/itemsClasses.nut")
require("%scripts/weaponry/initWeaponryTypes.nut")
require("%scripts/customization/damageDecalsTooltip.nut")

foreach (fn in [
  "%scripts/money.nut"
  "%scripts/ranks.nut"
  "%scripts/difficulty.nut"
  "%scripts/teams.nut"
  "%scripts/airInfo.nut"
  "%scripts/options/optionsExt.nut"
  "%scripts/customization/initCustomizationOptions.nut"

  "%scripts/gamercard/gamercard.nut"
  "%scripts/popups/popups.nut"

  "%scripts/guiTutorial.nut"
  "%scripts/wndLib/multiSelectMenu.nut"
  "%scripts/showImage.nut"
  "%scripts/user/userCard/userCard.nut"
  "%scripts/wndLib/infoWnd.nut"
  "%scripts/wndLib/skipableMsgBox.nut"
  "%scripts/wndWidgets/navigationPanel.nut"

  "%scripts/postFxSettings.nut"
  "%scripts/artilleryMap.nut"

  "%scripts/firstChoice/unitTypeChoiceHandler.nut"
  "%scripts/firstChoice/countryChoiceHandler.nut"

  "%scripts/measureType.nut"
  "%scripts/genericOptions.nut"
  "%scripts/options/framedOptionsWnd.nut"
  "%scripts/options/optionsCustomDifficulty.nut"
  "%scripts/options/fontChoiceWnd.nut"

  "%scripts/leaderboard/leaderboardCategoryType.nut"
  "%scripts/leaderboard/leaderboardTable.nut"
  "%scripts/leaderboard/leaderboard.nut"
  "%scripts/leaderboard/leaderboardWndView.nut"

  "%scripts/events/eventDisplayType.nut"
  "%scripts/events/eventsManager.nut"
  "%scripts/events/eventsHandler.nut"
  "%scripts/events/eventRoomsHandler.nut"
  "%scripts/events/eventRewardsWnd.nut"
  "%scripts/events/eventDescriptionWindow.nut"

  "%scripts/gameModes/gameModeSelect.nut"
  "%scripts/changeCountry.nut"
  "%scripts/unlocks/battleTasks.nut"
  "%scripts/mainmenu/topMenuSectionsConfigs.nut"
  "%scripts/mainmenu/topMenuButtonsHandler.nut"

  "%scripts/slotbar/crewsList.nut"
  "%scripts/weaponry/weaponryPresetsRepair.nut"
  "%scripts/slotbar/slotbarWidget.nut"
  "%scripts/slotbar/selectCrew.nut"

  "%scripts/user/presenceType.nut"
  "%scripts/squads/squadManager.nut"
  "%scripts/squads/squadInviteListWnd.nut"
  "%scripts/squads/squadWidgetCustomHandler.nut"
  "%scripts/squads/squadWidgetView.nut"
  "%scripts/gamercard/topMenuView.nut"

  "%scripts/chat/chatRoomType.nut"
  "%scripts/chat/chat.nut"
  "%scripts/chat/chatCategories.nut"
  "%scripts/chat/menuChatHandler.nut"
  "%scripts/chat/menuChatDarg.nut"
  "%scripts/wndLib/daguiModalOverBattle.nut"
  "%scripts/chat/createRoomDarg.nut"
  "%scripts/chat/createRoomWnd.nut"
  "%scripts/chat/chatThreadInfoTags.nut"
  "%scripts/chat/chatThreadInfo.nut"
  "%scripts/chat/modifyThreadDarg.nut"
  "%scripts/chat/chatThreadsListView.nut"
  "%scripts/chat/chatThreadHeader.nut"
  "%scripts/chat/modifyThreadWnd.nut"
  "%scripts/chat/mpChatMode.nut"
  "%scripts/chat/mpChat.nut"
  "%scripts/chat/voiceDirectPeers.nut"

  "%scripts/invites/inviteChatRoom.nut"
  "%scripts/invites/inviteSessionRoom.nut"
  "%scripts/invites/inviteTournamentBattle.nut"
  "%scripts/invites/inviteSquad.nut"
  "%scripts/invites/inviteFriend.nut"
  "%scripts/invites/invitesWnd.nut"

  "%scripts/controls/controls.nut"
  "%scripts/controls/controlsConsole.nut"
  "%scripts/controls/input/combination.nut"
  "%scripts/controls/input/axis.nut"
  "%scripts/controls/input/doubleAxis.nut"
  "%scripts/controls/input/image.nut"
  "%scripts/controls/input/keyboardAxis.nut"
  "%scripts/controls/controlsWizard.nut"
  "%scripts/controls/controlsType.nut"
  "%scripts/controls/aircraftHelpers.nut"
  "%scripts/controls/gamepadCursorControlsSplash.nut"
  "%scripts/help/helpInfoHandlerModal.nut"

  "%scripts/loading/loadingHangar.nut"
  "%scripts/loading/loadingBrief.nut"
  "%scripts/missions/missionType.nut"
  "%scripts/missions/missionsUtils.nut"
  "%scripts/missions/loadingUrlMissionModal.nut"
  "%scripts/missions/urlMissionsList.nut"
  "%scripts/missions/misListType.nut"
  "%scripts/missions/missionDescription.nut"
  "%scripts/tutorialsManager.nut"
  "%scripts/missions/campaignChapter.nut"
  "%scripts/missions/modifyUrlMissionWnd.nut"
  "%scripts/missions/chooseMissionsListWnd.nut"
  "%scripts/dynCampaign/dynamicChapter.nut"
  "%scripts/dynCampaign/campaignPreview.nut"
  "%scripts/dynCampaign/campaignResults.nut"
  "%scripts/briefing.nut"
  "%scripts/missionBuilder/testFlight.nut"
  "%scripts/missionBuilder/missionBuilder.nut"
  "%scripts/missionBuilder/missionBuilderTuner.nut"
  "%scripts/missionBuilder/changeAircraftForBuilder.nut"

  "%scripts/events/createEventRoomWnd.nut"

  "%scripts/replays/replayPlayer.nut"

  "%scripts/customization/checkDecoratorTypes.nut"
  "%scripts/customization/customizationWnd.nut"
  "%scripts/customization/infantryCamouflageWnd.nut"

  "%scripts/myStats.nut"
  "%scripts/user/chooseTitle.nut"

  "%scripts/contacts/contacts.nut"

  "%scripts/unlocks/unlocks.nut"
  "%scripts/debriefing/rankUpModal.nut"
  "%scripts/unlocks/showUnlockHandler.nut"
  "%scripts/promo/battleTasksPromoHandler.nut"
  "%scripts/promo/commandersHandbookPromoHandler.nut"
  "%scripts/unlocks/battleTasksHandler.nut"
  "%scripts/unlocks/battleTasksSelectNewTask.nut"
  "%scripts/unlocks/favoriteUnlocksListView.nut"

  "%scripts/onlineShop/onlineShopModel.nut"
  "%scripts/onlineShop/onlineShop.nut"
  "%scripts/onlineShop/reqPurchaseWnd.nut"

  "%scripts/shop/shop.nut"
  "%scripts/shop/shopCheckResearch.nut"
  "%scripts/shop/shopViewWnd.nut"
  "%scripts/convertExp/convertExpHandler.nut"

  "%scripts/weaponry/weaponrySelectModal.nut"
  "%scripts/weaponry/weaponryPresetsWnd.nut"

  "%scripts/weaponry/unitWeaponsHandler.nut"
  "%scripts/weaponry/weapons.nut"
  "%scripts/weaponry/weaponWarningHandler.nut"
  "%scripts/researches/finishedResearches.nut"
  "%scripts/modificationsTierResearched.nut"

  "%scripts/matchingRooms/sessionsListHandler.nut"
  "%scripts/mplayerParamType.nut"
  "%scripts/matchingRooms/mRoomPlayersListWidget.nut"
  "%scripts/matchingRooms/mpLobby.nut"
  "%scripts/matchingRooms/mRoomMembersWnd.nut"

  "%scripts/flightMenu/flightMenu.nut"
  "%scripts/statistics/mpStatistics.nut"
  "%scripts/statistics/mpStatisticsRoute.nut"
  "%scripts/respawn/misLoadingState.nut"
  "%scripts/respawn/respawn.nut"
  "%scripts/misObjectives/objectiveStatus.nut"
  "%scripts/tacticalMap.nut"

  "%scripts/debriefing/debriefingModal.nut"
  "%scripts/debriefing/tournamentRewardReceivedModal.nut"
  "%scripts/mainmenu/benchmarkResultModal.nut"

  "%scripts/clans/clanType.nut"
  "%scripts/clans/clanLogType.nut"
  "%scripts/clans/clanTagDecorator.nut"
  "%scripts/clans/modify/modifyClanModalHandler.nut"
  "%scripts/clans/clanChangeMembershipReqWnd.nut"
  "%scripts/clans/clanPageModal.nut"
  "%scripts/clans/clanPageDargView.nut"
  "%scripts/clans/clansModalHandler.nut"
  "%scripts/clans/clanChangeRoleModal.nut"
  "%scripts/clans/clanActivityModal.nut"
  "%scripts/clans/clanAverageActivityModal.nut"
  "%scripts/clans/clanSquadsModal.nut"
  "%scripts/clans/clanSquadInfoWnd.nut"
  "%scripts/clans/clanRequestsModal.nut"

  "%scripts/penitentiary/tribunal.nut"

  "%scripts/gamercard/gamercardDrawer.nut"

  "%scripts/items/itemsManager.nut"
  "%scripts/items/prizesView.nut"
  "%scripts/items/recentItems.nut"
  "%scripts/items/recentItemsHandler.nut"
  "%scripts/items/ticketBuyWindow.nut"
  "%scripts/items/itemsShop.nut"
  "%scripts/items/trophyGroupShopWnd.nut"
  "%scripts/items/trophyRewardWnd.nut"
  "%scripts/items/trophyRewardList.nut"
  "%scripts/items/orderAwardMode.nut"
  "%scripts/items/orderType.nut"
  "%scripts/items/orderUseResult.nut"

  "%scripts/userLog/userlogData.nut"
  "%scripts/userLog/userlogViewData.nut"
  "%scripts/userLog/userLog.nut"

  "%scripts/crew/crewWndHandler.nut"
  "%scripts/crew/crewShortCache.nut"
  "%scripts/crew/skillParametersRequestType.nut"
  "%scripts/crew/skillsPageStatus.nut"
  "%scripts/crew/crewPointsBuyActions.nut"
  "%scripts/crew/crewBuyPointsHandler.nut"
  "%scripts/crew/crewSpecType.nut"
  "%scripts/crew/crew.nut"
  "%scripts/crew/skillParametersType.nut"

  "%scripts/vehicleRequireFeatureWindow.nut"
  "%scripts/unit/unitInfoExporter.nut"

  "%scripts/hud/hudEventManager.nut"
  "%scripts/hud/hudVisMode.nut"
  "%scripts/battle/battleBase.nut"
  "%scripts/hud/hudActionBarType.nut"
  "%scripts/hud/actionBarTimers.nut"
  "%scripts/replays/spectator.nut"
  "%scripts/hud/hudRewardMessage.nut"
  "%scripts/hud/hudMessages.nut"
  "%scripts/hud/hudMessageStack.nut"
  "%scripts/hud/hudBattleLog.nut"
  "%scripts/hud/hudLiveStats.nut"
  "%scripts/hud/hudTutorialElements.nut"
  "%scripts/streaks.nut"
  "%scripts/wheelmenu/multifuncmenu.nut"
  "%scripts/hud/hudHintTypes.nut"
  "%scripts/hud/hudHints.nut"

  "%scripts/warbonds/warbondsManager.nut"
  "%scripts/warbonds/warbondShop.nut"

  "%scripts/fileDialog/fileDialog.nut"
  "%scripts/fileDialog/saveDataDialog.nut"
  "%scripts/controls/controlsBackupManager.nut"

  "%scripts/matching/serviceNotifications/mlogin.nut"
  "%scripts/matching/serviceNotifications/mrpc.nut"
  "%scripts/matching/serviceNotifications/msquad.nut"

  "%scripts/items/buyAndOpenChestWnd.nut"
  "%scripts/gamepadSceneSettings.nut"

  "%scripts/user/profileOpener.nut"
  "%scripts/limitBuyUnits/limitBuyUnitsHandler.nut"
]) {
  require(fn)
}

require("%scripts/hud/miningWallState.nut")
require("%scripts/hud/plantSiteState.nut")
require("%scripts/hud/supplyTransportState.nut")
require("%scripts/hud/capzoneSectorState.nut")
require("%scripts/hud/reanimationState.nut")
require("%scripts/hud/medkitsUseState.nut")
require("%scripts/hud/firePutOutState.nut")
require("%scripts/hud/humanPhysState.nut")

require("%scripts/queue/queue/queueEvent.nut")
require("%scripts/queue/queue/queueWwBattle.nut") 
require("%scripts/queue/queueInfo/qiHandlerBase.nut")
require("%scripts/queue/queueInfo/qiHandlerByTeams.nut")
require("%scripts/queue/queueInfo/qiHandlerByCountries.nut")
require("%scripts/queue/queueInfo/qiHandlerTeamBalanced.nut")
require("%scripts/queue/queueTable.nut")

require("%scripts/slotbar/elems/unlockMarkerElem.nut")
require("%scripts/slotbar/elems/nationBonusMarkerElem.nut")
require("%scripts/slotbar/elems/newsMarkerElement.nut")
require("%scripts/slotbar/elems/eventMarkerElement.nut")
require("%scripts/slotbar/elems/discountIconElem.nut")
require("%scripts/items/trophyShowTime.nut")
require("%scripts/dlcontent/dlContent.nut")
require("%scripts/dynamic/mainMissionGenerator.nut")
require("%scripts/mainmenu/hideMainMenuUi.nut")
require("%scripts/wheelmenu/chooseVehicleWheelMenu.nut")
require("%scripts/login/loginContacts.nut")
require("%scripts/mainmenu/onMainMenuReturn.nut")
require("%scripts/options/firstGpuBenchmarkWnd.nut")
require("%scripts/unlocks/regionalUnlocksPromo.nut")
require("%scripts/user/suggestionEmailRegistrationPromo.nut")
require("%scripts/promo/profilePromoAction.nut")
require("%scripts/statsd/missionStats.nut")
require("%scripts/misCustomRules/ruleSharedPool.nut")
require("%scripts/misCustomRules/ruleActiveUnitsPool.nut")
require("%scripts/misCustomRules/ruleEnduringConfrontation.nut")
require("%scripts/misCustomRules/ruleNumSpawnsByUnitType.nut")
require("%scripts/misCustomRules/ruleUnitsDeck.nut")
require("%scripts/misCustomRules/ruleAdditionalUnits.nut")
require("%scripts/items/roulette/bhvRoulette.nut")
require("%scripts/items/discountItemSortMethod.nut")
require("%scripts/items/trophyMultiAward.nut")
require("%scripts/items/listPopupWnd/itemsListWndBase.nut")
require("%scripts/items/listPopupWnd/universalSpareApplyWnd.nut")
require("%scripts/items/listPopupWnd/modUpgradeApplyWnd.nut")
require("%scripts/items/roulette/itemsRoulette.nut")
require("%scripts/matchingRooms/joiningGameWaitBox.nut")
require("%scripts/matching/serviceNotifications/mroomsNotifications.nut")
require("%scripts/hangar/backgroundModelActions.nut")

require("%scripts/debugTools/dbgCheckContent.nut")
require("%scripts/debugTools/dbgUnlocks.nut")
require("%scripts/debugTools/dbgClans.nut")
require("%scripts/debugTools/dbgHudObjects.nut")
require("%scripts/debugTools/dbgVoiceChat.nut")
require("%scripts/debugTools/dbgDumpTools.nut")
require("%scripts/debugTools/dbgUnitsDump.nut")
require("%scripts/debugTools/dbgUtilsAfterLogin.nut")
require("%scripts/debugTools/dbgMarketplace.nut")
require("%scripts/debugTools/dbgWeaponryPresetsRepair.nut")
require("%scripts/dmViewer/modeXrayDebugExport.nut")

require("%scripts/exportInfo/skinsLocExporter.nut")
require("%scripts/exportInfo/weaponsInfoExporter.nut")
require("%scripts/exportInfo/eventRewardsInfoExporter.nut")
require("%scripts/exportInfo/historyPagesLocExporter.nut")
require("%scripts/exportInfo/tssDataExporter.nut")
require("%scripts/onlineShop/buyPremiumHandler.nut")
require("%scripts/unlocks/requestInventoryUnlocks.nut")
require("%scripts/countries/chooseCountryView.nut")
require("%scripts/hud/antiAirComplexMenuState.nut")
require("%scripts/options/tankSightMigrate.nut")
require("%scripts/hangar/initHangarSceneOption.nut")
require("%scripts/weaponry/graphCompareBullets/missileTrajectoryWnd.nut")

if (isAuthorized.get() || disableNetwork) 
  require("%scripts/worldWar/worldWar.nut")
