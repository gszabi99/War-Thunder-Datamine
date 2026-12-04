require darg
require %rGui.planeCockpit.instrumentsPage.mfdF35Input_common
require DagorStdGuiRender
require DagorMath
require DagorTime
require FlightModelWrap
require FlightControl
require HeroManager
require Unit
require math
require strings
require app
require WTCamera
require hud
require GuidanceLock
require Weapon
require Mission

let borderBlue = E3DCOLOR(Color4(float4(0.2, 0.4, 0.8, 1.)))
let white = E3DCOLOR(0xFFFFFFFF)
let green = E3DCOLOR(0xFF00DD00)
let cyan = E3DCOLOR(0xFF00C8FF)
let red = E3DCOLOR(0xFFFF2020)

struct CanvasParams
  fontId : int = -1
  fontSize : int = 20
  lineWidth : float = 1.5

[export]
def handle_page_click(click_x, click_y, page_width, page_height : float; display_index : int)
  handle_f35_page_click(click_x, click_y, page_width, page_height, display_index)

[export]
def get_page_nav_anchor(page_width, page_height : float; font_size : int; vertical : bool; display_index : int) : float
  return get_f35_page_nav_anchor(page_width, page_height, font_size, vertical, display_index)

[export]
def setup(props : Properties&; var storage : CanvasParams&)
  storage.fontId = props |> getFontId()
  storage.fontSize = props |> getInt("fontSize", 20)
  storage.lineWidth = props |> getFloat("lineWidth", 1.5)

def draw_dashed_border(var ctx : GuiContext&; pos : float2; size : float2; lw : float)
  ctx |> set_color(borderBlue)
  ctx |> render_frame(pos.x, pos.y, pos.x + size.x, pos.y + size.y, lw)

[export, unused_argument(rstate)]
def render(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  let hero = get_watched_not_delayed_hero()
  if hero == null
    return
  let fmw = hero |> as_fmw()
  if fmw == null
    return
  let appRef = get_app()
  if appRef == null
    return
  let fcm = appRef.flightControlMode
  if fcm == null
    return

  assume pos = rdata.pos
  assume size = rdata.size
  assume lw = data.lineWidth
  draw_dashed_border(ctx, pos, size, lw)
  let center = pos + size * 0.5
  let isCompact = size.y < 350.0

  var targetPos : float3
  var hasLock = get_point_of_interest(targetPos)
  if !hasLock && fcm.ctrlMap.isAimLockEnabled
    targetPos = fcm.ctrlMap.aimLockPos
    hasLock = true
  if !hasLock
    let agmLock = get_agm_guidance_lock_state()
    let bombLock = get_bomb_guidance_lock_state()
    let aamLock = get_aam_guidance_lock_state()
    let tracking = int(GuidanceLockState.RESULT_TRACKING)
    hasLock = int(agmLock) >= tracking || int(bombLock) >= tracking || int(aamLock) >= tracking
  var hasDistSource = targetPos != float3(0.0)
  if !hasDistSource
    hasDistSource = hud::get_target_point_on_ground(targetPos)
  let targetDist = hasDistSource ? length(targetPos - hero.unitTm[3]) : 0.0

  let scale = isCompact ? 2.0 : 1.0
  draw_crosshair(ctx, center, size, lw, scale)
  if hasLock
    draw_lock_triangle(ctx, center, size, lw, scale)

  if !isCompact
    let isLaser = fcm.ctrlMap.isLaserDesignatorEnabled
    let cockpitRef = fmw.cockpit
    let isNaro = cockpitRef != null ? cockpitRef.mfdZoom > 0.5 : false
    var isAa = true
    let sightMode = fmw.sightMode
    if sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_BOMBS_AUTO) || sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_BOMBS) || sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_ROCKET) || sightMode == int(CockpitSightMode.HUD_SIGHT_MODE_GROUND_CANNONS)
      isAa = false
    draw_labels(ctx, pos, size, data, isLaser, targetDist, isNaro, isAa)
    let wc = hero.weap
    if wc != null
      draw_toi(ctx, pos, size, data, *wc, float(get_total_time()))


def draw_gapped_edge(var ctx : GuiContext&; pt_a : float2; pt_b : float2; mid_k : float; end_k : float; line_w : float; col : E3DCOLOR)
  let dir = pt_b - pt_a
  let seg1 <- to_array_move(fixed_array<float2>(pt_a, pt_a + dir * mid_k))
  ctx |> render_line_aa(seg1, false, line_w, float2(0., 0.), col)
  let seg2 <- to_array_move(fixed_array<float2>(pt_a + dir * end_k, pt_b))
  ctx |> render_line_aa(seg2, false, line_w, float2(0., 0.), col)

def draw_crosshair(var ctx : GuiContext&; center : float2; size : float2; lw : float; scale : float)
  let armLen = size.y * 0.15 * scale
  let gap = size.y * 0.03 * scale
  let clw = lw * 1.5

  let cl <- to_array_move(fixed_array<float2>(center - float2(armLen, 0.), center - float2(gap, 0.)))
  ctx |> render_line_aa(cl, false, clw, float2(0., 0.), white)
  let cr <- to_array_move(fixed_array<float2>(center + float2(gap, 0.), center + float2(armLen, 0.)))
  ctx |> render_line_aa(cr, false, clw, float2(0., 0.), white)
  let ct <- to_array_move(fixed_array<float2>(center - float2(0., armLen), center - float2(0., gap)))
  ctx |> render_line_aa(ct, false, clw, float2(0., 0.), white)
  let cb <- to_array_move(fixed_array<float2>(center + float2(0., gap), center + float2(0., armLen)))
  ctx |> render_line_aa(cb, false, clw, float2(0., 0.), white)


def draw_lock_triangle(var ctx : GuiContext&; center : float2; size : float2; lw : float; scale : float)
  let triH = size.y * 0.118 * scale
  let triW = size.y * 0.062 * scale
  let clw = lw * 1.5
  let top = center - float2(0., triH * 0.667)
  let bl = top + float2(-triW, triH)
  let br = top + float2(triW, triH)
  draw_gapped_edge(ctx, top, bl, 0.3, 0.7, clw, red)
  draw_gapped_edge(ctx, top, br, 0.3, 0.7, clw, red)
  draw_gapped_edge(ctx, bl, br, 0.3, 0.7, clw, red)


def draw_labels(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; isLaser : bool; targetDist : float; isNaro : bool; isAa : bool)
  let smallFs = data.fontSize - 2
  let lineH = float(smallFs) * 1.3
  let lx = pos.x + size.x * 0.02
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(smallFs)

  ctx |> set_color(green)
  ctx |> goto_xy(lx, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "TFLIR", "TFLIR" |> length())
  ctx |> goto_xy(lx, pos.y + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, "AAI", "AAI" |> length())

  let modeStr = isAa ? "A-A" : "A-G"
  ctx |> set_color(white)
  ctx |> goto_xy(pos.x + size.x * 0.30, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, modeStr, modeStr |> length())

  ctx |> set_font_ht(data.fontSize)
  var fctx : StdGuiFontContext
  get_font_context(fctx, data.fontId, 0, 0, data.fontSize)
  let topLabel = isLaser ? "LASER" : "TV"
  let topBox = get_str_bbox(topLabel, topLabel |> length(), fctx)
  ctx |> set_color(cyan)
  ctx |> goto_xy(pos.x + size.x * 0.5 - topBox.width.x * 0.5, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, topLabel, topLabel |> length())
  ctx |> set_font_ht(smallFs)

  let systemX = pos.x + size.x * 0.675
  ctx |> goto_xy(systemX, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "SYSTEM", "SYSTEM" |> length())
  ctx |> goto_xy(systemX + size.x * 0.2, pos.y + lineH)
  ctx |> draw_str_scaled(1.0, "CNTL>", "CNTL>" |> length())

  ctx |> set_color(green)
  ctx |> goto_xy(pos.x + size.x * 0.90, pos.y + lineH * 3.0)
  ctx |> draw_str_scaled(1.0, "E 4", "E 4" |> length())

  ctx |> set_color(white)
  let fovStr = isNaro ? "NARO" : "WIDE"
  ctx |> goto_xy(pos.x + size.x * 0.88, pos.y + size.y * 0.25)
  ctx |> draw_str_scaled(1.0, fovStr, fovStr |> length())
  ctx |> goto_xy(pos.x + size.x * 0.88, pos.y + size.y * 0.45)
  ctx |> draw_str_scaled(1.0, "WHOT", "WHOT" |> length())
  ctx |> goto_xy(pos.x + size.x * 0.92, pos.y + size.y * 0.55)
  ctx |> draw_str_scaled(1.0, "HT", "HT" |> length())

  ctx |> goto_xy(lx, pos.y + size.y * 0.35)
  ctx |> draw_str_scaled(1.0, "IRST", "IRST" |> length())

  ctx |> set_color(cyan)
  ctx |> goto_xy(lx, pos.y + size.y * 0.55)
  ctx |> draw_str_scaled(1.0, "VIEW", "VIEW" |> length())
  ctx |> goto_xy(lx, pos.y + size.y * 0.55 + lineH)
  ctx |> draw_str_scaled(1.0, "AUTO", "AUTO" |> length())

  ctx |> set_color(white)
  let distStr = targetDist > 10.0 ? "{roundi(targetDist)}" : "----"
  ctx |> goto_xy(lx, pos.y + size.y * 0.82)
  ctx |> draw_str_scaled(1.0, distStr, distStr |> length())

  let now = get_local_time()
  let timeStr = "{fmt(":02d", now.x)}:{fmt(":02d", now.y)}:{fmt(":02d", now.z)}"
  ctx |> goto_xy(lx, pos.y + size.y * 0.82 + lineH)
  ctx |> draw_str_scaled(1.0, timeStr, timeStr |> length())

  ctx |> set_color(cyan)
  ctx |> goto_xy(pos.x + size.x * 0.85, pos.y + size.y * 0.82)
  ctx |> draw_str_scaled(1.0, "CAPTR", "CAPTR" |> length())


def draw_toi(var ctx : GuiContext&; pos : float2; size : float2; data : CanvasParams&; wc : WeaponController; totalTime : float)
  let lineH = float(data.fontSize - 2) * 1.3
  ctx |> set_font(data.fontId, 0, 0)
  ctx |> set_font_ht(data.fontSize - 2)
  ctx |> set_color(green)

  let toi = wc.getLastGuidedWeaponHitTime(int(WeaponTriggerType.GUIDED_BOMBS_TRIGGER))
  var toiStr = "TOI --:--"
  if toi >= 0.0
    let timeToShowZeroValue = 1.5
    if toi > totalTime - timeToShowZeroValue
      let time = clamp(roundi(toi - totalTime), 0, 99)
      toiStr = "TOI {fmt(":02d", time / 60)}:{fmt(":02d", time % 60)}"

  ctx |> goto_xy(pos.x + size.x * 0.02, pos.y + size.y * 0.82 + lineH * 2.0)
  ctx |> draw_str_scaled(1.0, toiStr, toiStr |> length())
