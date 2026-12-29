from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/gamercard/gamercard.nut" import mkHeaderBalance
from "%rGui/user/profileHeader.nut" import headerBgH, profileHeaderBoxH
from "%rGui/user/profileFrame.nut" import mkProfileFrame, mkUserCardPage, frameW, pageW, pageNoHeaderH
from "%rGui/user/recordsPage.nut" import mkRecordsPage, setRecordsView
from "%rGui/user/medalPage.nut" import mkMedalPage
from "%rGui/user/statisticsPage.nut" import mkStatisticsPage, closeStatisticsPage
from "%rGui/user/skinsPage.nut" import mkSkinsPage, resetSkinsPage, setSkinsPageShown
from "%rGui/user/collectionsPage.nut" import mkCollectionsPage, resetCollectionsPage, setCollectionsPageShown
from "%rGui/user/profileAchievements.nut" import mkAchievementsPage
from "%rGui/user/decalsPage.nut" import mkDecalsPage, resetDecalsPage, setDecalsPageShown
from "%rGui/user/headerBgPicker.nut" import mkHeaderBgPicker, mkChangeBgButton
from "%rGui/user/showcaseEdit.nut" import mkShowcaseEditTitle
from "%rGui/user/showcase.nut" import mkShowcase
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
import "%appGlobals/user/profileWndState.nut" as state
import "%rGui/user/profileImagePicker.nut" as mkImagePicker
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/control/gui_buttons.nut" as JB

let emptyCard = { records = {}, header = { name = "", avatar = null, background = null }, showcaseTitle = null, title = "", scale = 1 }

let card = Computed(@() state.get()?.card ?? emptyCard)
let backName = Computed(@() state.get()?.backName ?? "")
let showNew = Computed(@() { UnlockAchievement = state.get()?.achievementsNew ?? false })
let recordsMode = Watched(0)
let inputBlocked = Computed(@() state.get()?.inputBlocked ?? true)
let active = Watched(null)
let changeBgPos = [-(sw(100) - frameW) / 2 - px("5@sf/@pf"), headerBgH + px("3@sf/@pf") - (profileHeaderBoxH + cssConst("buttonHeight")) / 2]
let bgPickerPos = [-(sw(100) - frameW) / 2 - px("1@framePadding + 4@blockInterval"), headerBgH + px("73@sf/@pf + 1@bhInVr")]
let editor = Computed(@() state.get()?.editor)
let editorProp = @(key) Computed(@() editor.get()?[key])
let types = editorProp("types")
let typeIdx = editorProp("typeIdx")
let gameModes = editorProp("gameModes")
let gameModeIdx = editorProp("gameModeIdx")
let titleView = Computed(@() editor.get() ?? { secondTitle = "" })
let image = Computed(@() state.get()?.imagePicker)

function onRecordsMode(diffCode) {
  if (inputBlocked.get())
    return
  recordsMode.set(diffCode)
  eventbus_send("userCardWnd.mode", { diffCode })
}

function editPage(view, send, editTitle) {
  let edit = editor.get()
  if (edit == null)
    return mkUserCardPage(view, @(idx) send("unit", { idx }))
  return {
    size = [cssConst("accountHeaderWidth"), SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    hplace = ALIGN_CENTER
    children = [
      { size = [FLEX, view.scale * cssConst(view.showcaseTitle?.isSmallSize ? "smallProfileHeaderH" : "profileHeaderH")],
        valign = ALIGN_CENTER, children = editTitle }
      mkShowcase(view.showcase, { edit = true, allAceUnits = edit.allAceUnits, unit = @(idx, remove = false) send("unit", { idx, remove }),
        custom = @(op, params) send("custom", { op, ...params }) })
    ]
  }
}

function mkProfile(openId, sheets) {
  let send = @(action, params = {}) eventbus_send("profileWnd.action", { ...params, action, openId })
  let back = @() send("back")
  let closePicker = @() send("closePicker")
  let imageAction = @(op, params = {}) send("image", { op, ...params })
  let medal = mkMedalPage(pageW, pageNoHeaderH, back, openId, inputBlocked, state.get()?.medalCountry)
  let stats = mkStatisticsPage(pageW, pageNoHeaderH, back, openId, inputBlocked)
  let skins = mkSkinsPage(pageW, pageNoHeaderH, back)
  let decals = mkDecalsPage(pageW, pageNoHeaderH, back)
  let collections = mkCollectionsPage(pageW, pageNoHeaderH, back)
  let achievements = mkAchievementsPage(pageW, pageNoHeaderH,
    @(op, data) send("achievement", { op, ...data }), back)
  let edits = Computed(@() editor.get() != null)
  let scale = Computed(@() card.get().scale)
  let smallTitle = Computed(@() card.get().showcaseTitle?.isSmallSize ?? false)
  let editTitle = @() { watch = [edits, scale, smallTitle], size = FLEX_H, children = !edits.get() ? null
    : mkShowcaseEditTitle({ scale = scale.get(), isSmallSize = smallTitle.get(),
        types, typeIdx, gameModes, gameModeIdx, titleView, onSelectType = @(idx) send("showcase", { idx }),
        onSelectGameMode = @(idx) send("mode", { idx }) }) }
  let pages = {
    UserCard = { hasHeader = true, onWidgetClick = @() send("nav", { id = "btn_editPage" }),
      content = @(v, _h) editPage(v, send, editTitle) }
    Records = { hasHeader = true, content = @(v, h) mkRecordsPage(v.records, recordsMode, onRecordsMode, h) }
    Statistics = { content = @(_v, _h) stats.page, navMiddle = stats.paginator }
    Medal = { content = @(_v, _h) medal }
    UnlockSkin = { content = @(_v, _h) skins }
    UnlockDecal = { content = @(_v, _h) decals }
    Collections = { content = @(_v, _h) collections }
    UnlockAchievement = { content = @(_v, _h) achievements }
  }
  let tabs = sheets.map(@(s) { id = s.id, locId = s.locId, hasHeader = false }.__update(pages[s.page]))
  let curPage = Computed(@() sheets.findindex(@(s) state.get()?.sheet == s.id) ?? 0)
  let { textButton, linkButton } = mkNavButtons(@(id) Computed(@() state.get()?.buttons?[id] ?? { shown = false }),
    @(id) send("nav", { id }))
  let ownKeys = { hotkeys = [[$"^Esc | {JB.B}", back]] }
  let selectedBg = Computed(@() state.get()?.selectedBg ?? "")
  let changeBg = mkChangeBgButton(@() send("pickBackground"))
  let bgItems = Computed(@() state.get()?.backgrounds)
  let imageOpen = Computed(@() image.get() != null)
  let bgOpen = Computed(@() bgItems.get() != null)
  let overlay = @() { watch = [bgOpen, imageOpen, edits], size = FLEX, children = [
    !edits.get() ? null : { hplace = ALIGN_RIGHT,
      pos = changeBgPos, children = changeBg }
    !bgOpen.get() ? null : { hplace = ALIGN_RIGHT,
      pos = bgPickerPos,
      children = mkHeaderBgPicker({ items = bgItems, selectedId = selectedBg,
        onSelect = @(id) send("background", { id }), onClose = closePicker }) }
    !imageOpen.get() ? null : mkImagePicker(image, imageAction, closePicker)
  ] }
  return mkProfileFrame({ key = "ownProfile", cardView = card, backName, curPage, pages = tabs, onTab = @(idx) send("sheet", { id = sheets[idx].id }),
    onClose = @() send("close"), onDetach = null, closeKeys = ownKeys, newTabs = showNew, overlay, insetFooter = true,
    headerActions = { onAvatar = @() send("avatar"), onTitle = @() send("title") },
    balance = mkHeaderBalance().__update({ hplace = ALIGN_RIGHT }),
    navRight = [
      textButton("btn_changeName", loc("mainmenu/btnChangeName"), "J:RB")
      textButton("btn_editPage", loc("msgbox/btn_edit"), "J:LT")
      textButton("btn_applyEditPage", loc("msgbox/btn_apply"), "J:LT")
      textButton("btn_cancelEditPage", loc("msgbox/btn_cancel"), "J:L.Thumb")
      textButton("btn_changeAccount", loc("mainmenu/btnChangePlayer"), "J:LB")
      textButton("btn_getLink", loc("mainmenu/btnGetLink"), "J:L.Thumb")
      linkButton("btn_codeApp", loc("mainmenu/2step/getPass", { passName = getCurCircuitOverride("passName", "Gaijin Pass") }),
        { hotkey = "J:R.Thumb" })
      textButton("btn_leaderboard", loc("mainmenu/btnLeaderboards"), "J:RB")
      linkButton("btn_achievements_url", loc("mainmenu/showAchievements", { name = getCurCircuitOverride("operatorName", "Gaijin.Net") }),
        { hotkey = "J:R.Thumb" })
      textButton("btn_EmailRegistration", loc("mainmenu/binding"), "J:L.Thumb", { visualStyle = "secondary" })
    ] })
}

function selectPage(id) {
  setSkinsPageShown(id == "UnlockSkin")
  setDecalsPageShown(id == "UnlockDecal")
  setCollectionsPageShown(id == "Collections")
}

local lastJump = null
local lastRecords = null
function updateProfile(v) {
  if (v == null) {
    closeStatisticsPage(active.get()?.openId)
    selectPage(null)
    lastJump = null
    lastRecords = null
    return active.set(null)
  }
  let opened = active.get()?.openId != v.openId
  if (opened) {
    resetSkinsPage(v.openId)
    resetDecalsPage(v.openId)
    recordsMode.set(v.card.records.curMode)
  }
  if (v.sheet == "Collections" && (opened || v.collectionJump != lastJump)) {
    lastJump = v.collectionJump
    resetCollectionsPage(v.openId, v.selectedDecoratorId)
  }
  if (opened || v.card.records != lastRecords) {
    lastRecords = v.card.records
    setRecordsView(lastRecords, opened)
  }
  selectPage(v.sheets.findvalue(@(s) s.id == v.sheet)?.page)
  if (opened)
    active.set({ openId = v.openId, comp = mkProfile(v.openId, v.sheets) })
}
state.subscribe(updateProfile)
updateProfile(state.get())

return @() { watch = active, size = FLEX, children = active.get()?.comp }
