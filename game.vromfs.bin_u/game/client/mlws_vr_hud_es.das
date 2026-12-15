require ecs
require DagorStdGuiRender
require DagorMath
require RadarHud
require %rGui.mlwsSymbols_common

[cpp_event(broadcast)]
struct RenderMlwsVrHud
  context : GuiContext?
  targets : MlwsScreenTargetsTab const?
  color : uint

[es(tag=gameClient)]
def draw_mlws_vr_hud_es(evt : RenderMlwsVrHud)
  var ctx = evt.context
  if ctx != null && evt.targets != null
    draw_mlws_symbols(*ctx, *evt.targets, fade_color(E3DCOLOR(evt.color), 255))
