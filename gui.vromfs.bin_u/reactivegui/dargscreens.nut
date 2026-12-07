from "%rGui/clans/squadrons.nut" import squadrons, squadronsModal, clanDetail
from "%appGlobals/clans/squadronsState.nut" import SQUADRONS_SCREEN, SQUADRONS_MODAL_SCREEN, CLAN_DETAIL_SCREEN
import "%rGui/wishlist/addWishWnd.nut" as addWish
import "%rGui/controls/controlsConsoleScreen.nut" as mkControlsConsoleScreen
import "%rGui/controls/controlsScreen.nut" as controlsScreen
import "%rGui/convertExp/convertExpWnd.nut" as convertExpWnd
import "%rGui/dmViewer/hitsAnalysisScreen.nut" as hitsAnalysisScreen
import "%rGui/dynCampaign/campaignPreviewScreen.nut" as mkCampaignPreviewScreen
import "%rGui/dynCampaign/campaignResultsScreen.nut" as mkCampaignResultsScreen
from "%rGui/encyclopedia/encyclopediaWnd.nut" import mkEncyclopediaScreen
import "%rGui/events/eSportListScreen.nut" as eSportListScreen
import "%rGui/events/eSportTournamentScreen.nut" as eSportTournamentScreen
import "%rGui/gameModes/gameModeSelectScreen.nut" as gameModeSelectScreen
from "%rGui/help/helpScreen.nut" import helpScreenComp
from "%rGui/hud/mpScore/mpScore.nut" import mpScoreLine
from "%rGui/leaderboard/leaderboardWnd.nut" import leaderboardScreen
import "%rGui/loading/loadingBrief.nut" as loadingBriefScreen
from "%rGui/loading/loadingScreen.nut" import loadingScreenComp
import "%rGui/login/loginScreen.nut" as loginScreen
from "%rGui/login/platformLoginScreen.nut" import platformLoginScreen
from "%rGui/login/twoStepWindow.nut" import twoStepScreenComp
from "%rGui/login/updaterWindow.nut" import updaterWindow
import "%rGui/login/waitForLoginScreen.nut" as waitForLoginScreen
import "%rGui/missions/missionsScreen.nut" as mkMissionsScreen
import "%rGui/onlineShop/currencyShopScreen.nut" as currencyShopScreen
from "%rGui/options/addRadioWindow.nut" import mkAddRadioWindow
import "%rGui/options/cameraCycleWindow.nut" as mkCameraCycleWindow
import "%rGui/options/customDifficultyWindow.nut" as mkCustomDifficultyWindow
import "%rGui/options/testFlightScreen.nut" as testFlightScreen
import "%rGui/options/hdrSettingsWindow.nut" as mkHdrSettingsWindow
import "%rGui/options/optionsScreen.nut" as optionsScreen
import "%rGui/options/postFxWindow.nut" as mkPostFxWindow
from "%rGui/options/shipHitIconsMenu.nut" import mkShipHitIconsMenu
from "%rGui/options/tankSightSettingsScreen.nut" import mkTankSightSettingsScreen, mkTankSightPresetNameWnd
import "%rGui/protectionAnalysis/protectionAnalysisScreen.nut" as protectionAnalysisScreen
import "%rGui/replays/replayNameWnd.nut" as replayName
import "%rGui/replays/replaysScreen.nut" as mkReplaysScreen
from "%rGui/respawn/respawnSlotbar.nut" import slotbarRow as respawnSlotbar
import "%rGui/sessions/sessionsScreen.nut" as mkSessionsScreen
import "%rGui/unlocks/specEventsScreen.nut" as specEventsScreen
import "%rGui/unlocks/unlockGroupWnd.nut" as unlockGroupWnd
import "%rGui/weapons/graphCompareBulletsScreen.nut" as graphCompareBulletsScreen
import "%rGui/user/profileWnd.nut" as profileScreen
import "%rGui/wishlist/wishlistScreen.nut" as wishlistScreen
import "%rGui/user/titlePicker.nut" as chooseTitle
import "%rGui/wndLib/qrWindow.nut" as qrWindow


return freeze({
  addRadio = mkAddRadioWindow,
  addWish,
  cameraCycle = mkCameraCycleWindow,
  campaignPreview = mkCampaignPreviewScreen,
  campaignResults = mkCampaignResultsScreen,
  chooseTitle,
  [CLAN_DETAIL_SCREEN] = clanDetail,
  controls = controlsScreen,
  controlsConsole = mkControlsConsoleScreen,
  convertExp = convertExpWnd,
  currencyShop = currencyShopScreen,
  customDifficulty = mkCustomDifficultyWindow,
  testFlight = testFlightScreen,
  
  debriefScreen = @() require("%rGui/debriefing/debriefScreen.nut"),
  encyclopedia = mkEncyclopediaScreen,
  eSportList = eSportListScreen,
  eSportTournament = eSportTournamentScreen,
  gameModeSelect = gameModeSelectScreen,
  graphCompareBullets = graphCompareBulletsScreen,
  hdrSettings = mkHdrSettingsWindow,
  help = helpScreenComp,
  hitsAnalysis = hitsAnalysisScreen,
  leaderboard = leaderboardScreen,
  loading = loadingScreenComp,
  loadingBrief = loadingBriefScreen,
  login = loginScreen,
  missions = mkMissionsScreen,
  mpScore = mpScoreLine,
  options = optionsScreen,
  platformLogin = platformLoginScreen,
  postFx = mkPostFxWindow,
  profile = profileScreen,
  protectionAnalysis = protectionAnalysisScreen,
  qrWindow,
  replayName,
  replays = mkReplaysScreen,
  respawnSlotbar,
  sessions = mkSessionsScreen,
  shipHitIcons = mkShipHitIconsMenu,
  specEvents = specEventsScreen,
  [SQUADRONS_SCREEN] = squadrons,
  [SQUADRONS_MODAL_SCREEN] = squadronsModal,
  tankSightPresetName = mkTankSightPresetNameWnd,
  tankSightSettings = mkTankSightSettingsScreen,
  twoStep = twoStepScreenComp,
  unlockGroup = unlockGroupWnd,
  updater = updaterWindow,
  waitForLogin = waitForLoginScreen,
  wishlist = wishlistScreen,
})
