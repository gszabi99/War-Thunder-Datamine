module rendinst_ui shared

require ecs
require ecs.extra_set
require EcsUtils
require math
require imgui/imgui_boost
require daslib/static_let
require daslib/safe_addr
require strings
require gameLibs.assets_import.main.import_rendinst_common
require gameLibs.assets_import.das_includes.utility
require gameLibs.assets_import.das_includes.dag_ui
require gameLibs.assets_import.das_includes.composit_spawn
require DagorEditor
require stddlg

def spawn_rendinst(rendinst_template : string)
  view_dag_assets("rendInst") <| $(assetName)
    init_entity_object_editor()
    let callback <- @ <| (eid : EntityId)
      scene_insert_empty_entity_record(get_active_scene(), eid, "rendinst")
      entity_object_editor_addEntityWithUndo(eid)
      entity_obj_editor_saveComponent(eid, "transform")
      entity_obj_editor_saveComponent(eid, "ri_extra__name")
    createEntity(rendinst_template, callback) <| $(init)
      set(init, "transform", find_transform())
      set(init, "ri_extra__name", assetName)

def create_new_rendinst_asset()
  query() <| $ [es] (asset__baseFolderAbsPath : string;
                     var activeRI__lodDistances : FloatList;
                     var activeRI__lodFiles : StringList)
    var removeLod = -1
    let lodsCount = length(activeRI__lodDistances)

    for lodDist, lodFile, lodNo in activeRI__lodDistances, activeRI__lodFiles, range(lodsCount)
      imgui::Text("lod {lodNo}")
      if empty(lodFile)
        imgui::TextColored(float4(1.0, 0.0, 0.0, 1.0), "empty path")
      
      else
        imgui::Text("{lodFile}")
      imgui::SameLine()
      if imgui::Button("change source file##{lodNo}")
        get_local_path_to_dag(asset__baseFolderAbsPath, lodFile)

      if lodNo == lodsCount - 1
        imgui::SameLine()
        if imgui::Button("remove LOD##{lodNo}")
          removeLod = lodNo

      var tmpValue = lodDist
      imgui::InputFloat("LOD distance##{lodNo}", safe_addr(tmpValue))
      lodDist = tmpValue

    if removeLod >= 0
      activeRI__lodDistances |> erase(removeLod)
      activeRI__lodFiles |> erase(removeLod)

    if imgui::Button("add LOD")
      using() <| $(var lodFile : das_string)
        if get_local_path_to_dag(asset__baseFolderAbsPath, lodFile)
          activeRI__lodDistances |> push(100f)
          activeRI__lodFiles |> push(lodFile)

    imgui::NewLine()
    var importedRI = false

    if length(activeRI__lodDistances) > 0
      if imgui::Button("save asset")
        let assetPath = get_dlg_save_file("", "", "rendinst.blk")
        if !empty(assetPath)
          importedRI = true
          import_rendinst(assetPath, activeRI__lodDistances, activeRI__lodFiles)
      imgui::NewLine()

    if imgui::Button("clear") || importedRI
      activeRI__lodDistances |> clear()
      activeRI__lodFiles |> clear()


def spawn_composit()
  view_dag_assets("composit") <| $(assetName)

    create_composit_entity(assetName, find_transform())

