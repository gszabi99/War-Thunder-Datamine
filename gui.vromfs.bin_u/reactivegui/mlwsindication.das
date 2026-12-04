require darg
require DagorStdGuiRender
require math
require DagorMath
require RadarHud
require app

struct CanvasParams
  color : E3DCOLOR = E3DCOLOR(0xFFFFFFFF)

[export]
def setup_data(props : Properties&; var storage : CanvasParams&)
  storage.color = fade_color(props |> getColor("color", E3DCOLOR(0xFFFFFFFF)), 255)

def draw_aircraft_frame(var ctx : GuiContext&; center : float2; halfSize : float; lineWidth : float; e3dColor : E3DCOLOR)
  let top = center + float2(0., -halfSize)
  let right = center + float2(halfSize, 0.)
  let bottom = center + float2(0., halfSize)
  let left = center + float2(-halfSize, 0.)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(top, right, bottom, left)), true, lineWidth, float2(0, 0), e3dColor)

def draw_rocket_frame(var ctx : GuiContext&; center : float2; halfSize : float; lineWidth : float; e3dColor : E3DCOLOR)
  // central dot
  ctx |> render_ellipse_aa(center, float2(halfSize * 0.12), lineWidth, e3dColor, e3dColor)
  // X petals with a gap from the dot
  let gap = halfSize * 0.25 / 1.5
  let outer = gap + (halfSize - gap) * 0.5
  let s = 0.70710678
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(s * gap, -s * gap), center + float2(s * outer, -s * outer))), false, lineWidth, float2(0, 0), e3dColor)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(-s * gap, -s * gap), center + float2(-s * outer, -s * outer))), false, lineWidth, float2(0, 0), e3dColor)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(-s * gap, s * gap), center + float2(-s * outer, s * outer))), false, lineWidth, float2(0, 0), e3dColor)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(center + float2(s * gap, s * gap), center + float2(s * outer, s * outer))), false, lineWidth, float2(0, 0), e3dColor)

def draw_friend_frame(var ctx : GuiContext&; center : float2; halfSize : float; lineWidth : float; e3dColor : E3DCOLOR)
  ctx |> render_ellipse_aa(center, float2(halfSize * 0.8), lineWidth, e3dColor, E3DCOLOR(0x00000000))

def draw_chevron(var ctx : GuiContext&; center : float2; dir : float2; size : float; lineWidth : float; e3dColor : E3DCOLOR)
  let h = size * 0.5
  let tip = center + float2(dir.x * h, dir.y * h)
  let backL = center + float2(-dir.x * h - dir.y * h, -dir.y * h + dir.x * h)
  let backR = center + float2(-dir.x * h + dir.y * h, -dir.y * h - dir.x * h)
  ctx |> render_line_aa(to_array_move(fixed_array<float2>(backL, tip, backR)), false, lineWidth, float2(0, 0), e3dColor)

[export, unused_argument(rdata, rstate)]
def draw_mlws_indication(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  if get_app().isSensorViewMode
    return
  let halfSize = ctx |> hdpx(16.)
  let lineWidth = ctx |> hdpx(2.4)
  let chevronSize = ctx |> hdpx(18.)
  get_mlws_hud_screen_targets() <| $(targets : array<MlwsScreenTarget> const#)
    for t in targets
      let isAllyAircraft = !t.isRocket && !t.isEnemy
      if t.isOffScreen && isAllyAircraft
        continue
      var center = t.pos
      if t.isOffScreen
        draw_chevron(ctx, t.pos, t.screenDir, chevronSize, lineWidth, data.color)
        let offset = chevronSize + halfSize
        center = t.pos - float2(t.screenDir.x * offset, t.screenDir.y * offset)
      if t.isRocket
        draw_rocket_frame(ctx, center, halfSize, lineWidth, data.color)
      elif t.isEnemy
        draw_aircraft_frame(ctx, center, halfSize, lineWidth, data.color)
      else
        draw_friend_frame(ctx, center, halfSize, lineWidth, data.color)
