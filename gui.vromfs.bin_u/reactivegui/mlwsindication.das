require darg
require DagorStdGuiRender
require DagorMath
require RadarHud
require WTVr
require app
require %rGui.mlwsSymbols_common

struct CanvasParams
  color : E3DCOLOR = E3DCOLOR(0xFFFFFFFF)

[export]
def setup_data(props : Properties&; var storage : CanvasParams&)
  storage.color = fade_color(props |> getColor("color", E3DCOLOR(0xFFFFFFFF)), 255)

[export, unused_argument(rdata, rstate)]
def draw_mlws_indication(var ctx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; data : CanvasParams&)
  if (is_hmd_enabled() && !is_in_optic_rendering()) || get_app().isSensorViewMode
    return
  get_mlws_hud_screen_targets() <| $(targets : array<MlwsScreenTarget> const#)
    draw_mlws_symbols(ctx, targets, data.color)
