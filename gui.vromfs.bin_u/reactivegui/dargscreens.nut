import "%rGui/wishlist/addWishWnd.nut" as addWish
import "%rGui/controls/controlsConsoleScreen.nut" as mkControlsConsoleScreen
import "%rGui/controls/controlsScreen.nut" as controlsScreen
import "%rGui/dmViewer/hitsAnalysisScreen.nut" as hitsAnalysisScreen
import "%rGui/dynCampaign/campaignPreviewScreen.nut" as mkCampaignPreviewScreen
import "%rGui/dynCampaign/campaignResultsScreen.nut" as mkCampaignResultsScreen
import "%rGui/events/eSportListScreen.nut" as eSportListScreen
import "%rGui/gameModes/gameModeSelectScreen.nut" as gameModeSelectScreen
from "%rGui/help/helpScreen.nut" import helpScreenComp
from "%rGui/hud/mpScore/mpScore.nut" import mpScoreLine
import "%rGui/loading/loadingBrief.nut" as loadingBriefScreen
from "%rGui/loading/loadingScreen.nut" import loadingScreenComp
import "%rGui/login/loginScreen.nut" as loginScreen
from "%rGui/login/platformLoginScreen.nut" import platformLoginScreen
from "%rGui/login/twoStepWindow.nut" import twoStepScreenComp
from "%rGui/login/updaterWindow.nut" import updaterWindow
import "%rGui/login/waitForLoginScreen.nut" as waitForLoginScreen
import "%rGui/missions/missionsScreen.nut" as mkMissionsScreen
from "%rGui/options/addRadioWindow.nut" import mkAddRadioWindow
import "%rGui/options/cameraCycleWindow.nut" as mkCameraCycleWindow
import "%rGui/options/customDifficultyWindow.nut" as mkCustomDifficultyWindow
import "%rGui/options/hdrSettingsWindow.nut" as mkHdrSettingsWindow
import "%rGui/options/optionsScreen.nut" as optionsScreen
import "%rGui/options/postFxWindow.nut" as mkPostFxWindow
from "%rGui/options/shipHitIconsMenu.nut" import mkShipHitIconsMenu
from "%rGui/options/tankSightSettingsScreen.nut" import mkTankSightSettingsScreen, mkTankSightPresetNameWnd
import "%rGui/protectionAnalysis/protectionAnalysisScreen.nut" as protectionAnalysisScreen
import "%rGui/replays/replayNameWnd.nut" as replayName
from "%rGui/respawn/respawnSlotbar.nut" import slotbarRow as respawnSlotbar
import "%rGui/sessions/sessionsScreen.nut" as mkSessionsScreen
import "%rGui/unlocks/specEventsScreen.nut" as specEventsScreen
import "%rGui/unlocks/unlockGroupWnd.nut" as unlockGroupWnd
import "%rGui/weapons/graphCompareBulletsScreen.nut" as graphCompareBulletsScreen
import "%rGui/wishlist/wishlistScreen.nut" as wishlistScreen
import "%rGui/wndLib/qrWindow.nut" as qrWindow


return freeze({
  addRadio = mkAddRadioWindow,
  addWish,
  cameraCycle = mkCameraCycleWindow,
  campaignPreview = mkCampaignPreviewScreen,
  campaignResults = mkCampaignResultsScreen,
  controls = controlsScreen,
  controlsConsole = mkControlsConsoleScreen,
  customDifficulty = mkCustomDifficultyWindow,
  
  debriefScreen = @() require("%rGui/debriefing/debriefScreen.nut"),
  eSportList = eSportListScreen,
  gameModeSelect = gameModeSelectScreen,
  graphCompareBullets = graphCompareBulletsScreen,
  hdrSettings = mkHdrSettingsWindow,
  help = helpScreenComp,
  hitsAnalysis = hitsAnalysisScreen,
  loading = loadingScreenComp,
  loadingBrief = loadingBriefScreen,
  login = loginScreen,
  missions = mkMissionsScreen,
  mpScore = mpScoreLine,
  options = optionsScreen,
  platformLogin = platformLoginScreen,
  postFx = mkPostFxWindow,
  protectionAnalysis = protectionAnalysisScreen,
  qrWindow,
  replayName,
  respawnSlotbar,
  sessions = mkSessionsScreen,
  shipHitIcons = mkShipHitIconsMenu,
  specEvents = specEventsScreen,
  tankSightPresetName = mkTankSightPresetNameWnd,
  tankSightSettings = mkTankSightSettingsScreen,
  twoStep = twoStepScreenComp,
  unlockGroup = unlockGroupWnd,
  updater = updaterWindow,
  waitForLogin = waitForLoginScreen,
  wishlist = wishlistScreen,
})
