module composit_spawn shared

require ecs
require EcsUtils
require math
require math.base
require daslib/strings_boost
require strings
require AssetsImport
require DagorEditor
require DagorDataBlock

def create_rendinst(name : string; transform : float3x4; template_name : string)
  return createEntity(template_name) <| $(init)
    set(init, "transform", transform)
    set(init, "ri_extra__name", name)

def create_gameobj(transform : float3x4; template_name : string)
  if getTemplateByName(template_name) == null
    return INVALID_ENTITY_ID

  let finalTemplateName = add_sub_template_name(template_name, "game_object")
  let eid = createEntity(finalTemplateName) <| $(init)
    set(init, "transform", transform)

  return eid


def composit_tree(asset__manager : DagorAssetMgr; var entities : EidList; node : DataBlock; transform : float3x4)
  
  if datablock_getBlockName(node) == "node" && datablock_getBool(node, "disabled", false)
    return

  let nodeName = datablock_getStr(node, "name", "")
  let localTransform = datablock_getTm(node, "tm", IDENT_TM)
  let nodeTransform = transform * localTransform

  if nodeName != ""
    let typeParsed <- nodeName |> split(":")
    let assetName = typeParsed[0]
    let assetType = length(typeParsed) > 1 ? typeParsed[1] : ""
    let typeIdx = asset__manager |> getAssetTypeId(assetType)

    let asset = typeIdx >= 0 ? asset__manager |> findAsset(assetName, typeIdx) : asset__manager |> findAsset(assetName)
    if asset != null 

      let nodeType = (*asset).typeName
      if nodeType == "rendInst"
        entities |> push(create_rendinst(assetName, nodeTransform, "composit_child_rendinst"))
      elif nodeType == "composit"
        entities |> push(create_composit_entity(assetName, nodeTransform, true))
      elif nodeType == "gameObj"
        let eid = create_gameobj(nodeTransform, assetName)
        if eid != INVALID_ENTITY_ID
          entities |> push(eid)


  datablock_for_each_block(node, "node") <| $(blk)
    composit_tree(asset__manager, entities, blk, nodeTransform)



def create_composit_entity(name : string; transform : float3x4; nested : bool = false)
  let initList = $ <| (var init : ComponentsInitializer)
    set(init, "transform", transform)
    set(init, "composit__name", name)

  if nested
    return createEntity("composit_rendinst", initList)
  else
    init_entity_object_editor()
    
    let eid = createEntitySync("composit_rendinst", initList)
    scene_insert_empty_entity_record(get_active_scene(), eid, "composit_rendinst")
    entity_object_editor_addEntityWithUndo(eid)
    entity_obj_editor_saveComponent(eid, "transform")
    entity_obj_editor_saveComponent(eid, "composit__name")
    return eid
