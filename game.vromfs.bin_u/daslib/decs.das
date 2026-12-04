options gen2
options indenting = 4
options multiple_contexts
options strict_smart_pointers = true
options no_aliasing = false
options no_global_variables = false

module decs shared public








require daslib/templates

require daslib/rtti public
require daslib/algorithm

require daslib/functional
require daslib/archive public
require daslib/contracts
require math
require strings
require daslib/defer
require daslib/cmp

typedef ComponentHash = uint64  
typedef TypeHash = uint64       

struct CTypeInfo {
    
    
    basicType : Type        
    mangledName : string    
    fullName : string       
    hash : TypeHash         
    size : uint             
    eraser     : function<(var arr : array<uint8>) : void> 
    clonner    : function<(var dst : array<uint8>; src : array<uint8>) : void> 
    serializer : function<(var arch : Archive; var arr : array<uint8>; name : string) : void> 
    dumper     : function<(elem : void?) : string> 
    mkTypeInfo : function<() : TypeInfo const?> 
    gc         : function<(var src : array<uint8>) : lambda> 
}

struct public Component {
    
    name : string           
    hash : ComponentHash    
    stride : int            
    data : array<uint8>     
    info : CTypeInfo        
    gc_dummy : lambda       
}

struct public EntityId {
    
    id : uint               
    generation : int
}

struct public Archetype {
    
    hash : ComponentHash            
    components : array<Component>   
    size : int64                    
    eidIndex : int                  
}

struct public ComponentValue {
    
    name : string                   
    info : CTypeInfo                
    data : float4[4]                
}

typedef DeferEval = lambda<(var act : DeferAction) : void>

struct private DeferAction {
    
    eid : EntityId              
    action : DeferEval          
}

typedef ComponentMap = array<ComponentValue> 

struct EcsRequestPos {
    
    file : string           
    line : uint             
}

def private normalize_file_name(name : string) : string {
    
    let s = replace(name, "\\", "/")
    var lastSlash = -1
    var pos = 0
    while (true) {
        let idx = find(s, "/", pos)
        if (idx < 0) break
        lastSlash = idx
        pos = idx + 1
    }
    if (lastSlash >= 0) return slice(s, lastSlash + 1)
    return s
}

def EcsRequestPos(at : rtti::LineInfo) : EcsRequestPos {
    
    return EcsRequestPos(file = at.fileInfo != null ? normalize_file_name(string(at.fileInfo.name)) : "", line = at.line)
}

struct public EcsRequest {
    
    
    hash : ComponentHash        
    req : array<string>         
    reqn : array<string>        
    archetypes : array<int>     
    at : EcsRequestPos          
}

struct public DecsState {
    
    
    archetypeLookup : table<ComponentHash; int>     
    allArchetypes : array<Archetype>                
    entityFreeList : array<EntityId>                
    entityLookup : array<tuple<generation : int; archetype : ComponentHash; index : int64>>   
    componentTypeCheck : table<string; CTypeInfo>   
    ecsQueries : array<EcsRequest>                  
    queryLookup : table<ComponentHash; int>         
}

typedef PassFunction = function<() : void>  

struct public DecsPass {
    
    
    name : string               
    calls : array<PassFunction> 
}

var public decsState : DecsState    
var private deferActions : array<DeferAction>
var private decsPasses : array<DecsPass>
var private insideQuery : int

let INVALID_ENTITY_ID = decs::EntityId()  

let private MAX_ENTITY_ID = int64(0xFFFF_FFFF_l)

def operator ==(a, b : decs::EntityId implicit) {
    
    return a.id == b.id && a.generation == b.generation
}

def operator !=(a, b : decs::EntityId implicit) {
    
    return a.id != b.id || a.generation != b.generation
}

def public describe(info : CTypeInfo) {
    
    return "{info.fullName} {info.basicType} MNH={info.mangledName} hash={info.hash} size={info.size}"
}

def public operator .(var cmp : ComponentMap; name : string) : ComponentValue& {
    
    let idx = lower_bound(cmp, ComponentValue(name = name)) <| cmp_by(_.name)
    if (!(idx < length(cmp) && cmp[idx].name == name)) {
        cmp |> push(ComponentValue(name = name), idx)
    }
    unsafe {
        return cmp[idx]
    }
}

def private release_moved(var value : auto(TT)) {
    static_if (!typeinfo can_copy(value)) {
        memzero(value)
    }
}

def public set(var cv : ComponentValue; val : auto(TT) ==const) {
    
    concept_assert(typeinfo can_copy(val),
        "a component that can't be copied moves in; pass a mutable value")
    set_value(cv, val)
}

def public set(var cv : ComponentValue; var val : auto(TT) ==const) {
    
    
    set_value(cv, val)
    release_moved(val)
}

def private set_value(var cv : ComponentValue; val : auto) {
    concept_assert(typeinfo sizeof(val) <= typeinfo sizeof(cv.data), "component type {typeinfo typename(val)} is too big for ComponentValue.data, which holds float4[4]")
    let cval = make_component(cv.name, val)
    assert(cv.info.hash == 0ul || cv.info.hash == cval.info.hash)
    cv = cval
}

def public operator :=(var cv : ComponentValue; val : EntityId) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : bool) {
    
    set(cv, val);
}

def public operator :=(var cv : ComponentValue; val : range) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : urange) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : range64) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : urange64) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : string) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int8) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int16) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int64) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int2) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int3) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : int4) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint8) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint16) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint64) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint2) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint3) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : uint4) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float2) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float3) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float4) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float3x3) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float3x4) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : float4x4) {
    
    set(cv, val)
}

def public operator :=(var cv : ComponentValue; val : double) {
    
    set(cv, val)
}

def public clone(var dst : Component; src : Component) {
    
    dst.name := src.name
    dst.hash = src.hash
    dst.stride = src.stride
    dst.info := src.info
    if (src.info.clonner != null) {
        invoke(src.info.clonner, dst.data, src.data)
    } else {
        dst.data := src.data
    }
}

def public serialize(var arch : Archive; var src : Component) {
    
    arch |> serialize(src.name)
    arch |> serialize(src.hash)
    arch |> serialize(src.stride)
    arch |> serialize(src.info)
    if (src.info.serializer != null) {
        invoke(src.info.serializer, arch, src.data, src.name)
    } else {
        panic("decs: unable to serialize component '{src.name}'")
    }
}

def public register_decs_stage_call(name : string; pcall : PassFunction) {
    
    var dpass <- DecsPass(name = name)
    let idx = lower_bound(decsPasses, dpass) <| cmp_by(_.name)
    if (idx < length(decsPasses) && decsPasses[idx].name == name) {
        decsPasses[idx].calls |> push(pcall)
    } else {
        dpass.calls |> push(pcall)
        decsPasses |> emplace(dpass, idx)
    }
}

def public decs_stage(name : string) {
    
    
    commit()
    let idx = lower_bound(decsPasses, DecsPass(name = name)) <| cmp_by(_.name)
    if (idx < length(decsPasses) && decsPasses[idx].name == name) {
        for (cll in decsPasses[idx].calls) {
            invoke(cll)
        }
    }
    commit()
}

def operator delete(var cmp : Component) {
    
    if (cmp.info.eraser != null) {
        invoke(cmp.info.eraser, cmp.data)
    }
    delete cmp.data
    delete cmp.info
}

def public restart {
    
    if (insideQuery != 0) {
        panic("decs: can't call `restart` from inside query")
    }
    unsafe {
        delete deferActions
        delete decsState
    }
}

def private new_entity_id() {
    
    var eid : EntityId
    if (!empty(decsState.entityFreeList)) {
        eid = decsState.entityFreeList[long_length(decsState.entityFreeList) - 1_l]
        decsState.entityFreeList |> pop
    } else {
        let next_id = long_length(decsState.entityLookup)
        if (next_id > MAX_ENTITY_ID) {
            panic("decs: entityLookup reached UINT_MAX entries ({next_id}); EntityId.id (uint) widening is required to allocate more")
        }
        eid.id = uint(next_id)
        decsState.entityLookup |> push((generation = 0, archetype = 0ul, index = 0_l))
    }
    eid.generation ++
    return eid
}

def public before_gc {
    
    
    if (insideQuery != 0) {
        panic("decs: can't call 'before_gc' from inside query")
    }
    for (arch in decsState.allArchetypes) {
        if (arch.size > 0_l) {
            for (comp in arch.components) {
                if (comp.info.gc != null) {
                    comp.gc_dummy <- invoke(comp.info.gc, comp.data)
                }
            }
        }
    }
}

def public after_gc {
    
    
    if (insideQuery != 0) {
        panic("decs: can't call 'after_gc' from inside query")
    }
    for (arch in decsState.allArchetypes) {
        if (arch.size > 0_l) {
            for (comp in arch.components) {
                if (comp.gc_dummy != null) {
                    unsafe { delete comp.gc_dummy; }
                }
            }
        }
    }
}

def public debug_dump_string : string {
    
    return build_string() $(var writer) {
        debug_dump_writer(writer)
    }
}

def public debug_dump_writer(var writer : StringBuilderWriter) {
    
    for (arch in decsState.allArchetypes) {
        writer |> write("archetype {arch.hash} : {arch.size}\n")
        for (index in range64(0_l, arch.size)) {
            writer |> write("\tentity[{index}]\n")
            for (c in arch.components) {
                if (c.info.dumper != null) {
                    let offset = index * int64(c.stride)
                    let dump = invoke(c.info.dumper, unsafe(addr(c.data[offset])))
                    writer |> write("\t\t{c.name} : {describe(c.info)} = {dump}\n")
                } else {
                    writer |> write("\t\t{c.name} : {describe(c.info)}\n")
                }
            }
        }
    }
    for (erq in decsState.ecsQueries) {
        writer |> write("query {erq.hash}\n")
        writer |> write("\treq = {erq.req}\n\treqn = {erq.reqn}\n\tarchetypes = {erq.archetypes}\n\tat = {erq.at.file}:{int(erq.at.line)}\n")
    }
}

def public debug_dump {
    
    to_log(LOG_DEBUG, debug_dump_string())
}

def private with_archetype(hash : ComponentHash; blk : block<(var arch : Archetype; idx : int; isNew : bool) : void>) {
    
    var afound & = unsafe(decsState.archetypeLookup[hash])
    if (afound == 0) {
        decsState.allArchetypes |> emplace(Archetype(hash = hash))
        afound = length(decsState.allArchetypes)
        ++insideQuery; invoke(blk, decsState.allArchetypes[afound - 1], afound - 1, true); --insideQuery
    } else {
        ++insideQuery; invoke(blk, decsState.allArchetypes[afound - 1], afound - 1, false); --insideQuery
    }
}

def private create_archetype(var arch : Archetype; cmp : ComponentMap; idx : int) {
    
    assert(empty(arch.components))
    arch.eidIndex = -1
    for (kv, kvi in cmp, count()) {
        var ct & = unsafe(decsState.componentTypeCheck[kv.name])
        if (ct.hash != 0ul) {
            if (kv.info.hash != ct.hash) {
                panic("decs: component {kv.name} type mismatch {ct} vs {kv.info}")
            }
        } else {
            ct = kv.info
        }
        let chash = hash(kv.name)
        arch.components |> emplace <| Component(
            name = kv.name,
            hash = chash,
            stride = int(kv.info.size),
            info = kv.info
        )
        if (kv.name == "eid") {
            assert(arch.eidIndex == -1)
            arch.eidIndex = kvi
        }
    }
    assert(arch.eidIndex != -1)
    for (erq in decsState.ecsQueries) {
        if (erq |> can_process_request(arch)) {
            erq.archetypes |> push(idx)
        }
    }
}

def private get_eid(var arch : Archetype; index : int64) : EntityId& {
    
    unsafe {
        var ceid & = arch.components[arch.eidIndex]
        return *(addr<EntityId?>(ceid.data[index * int64(ceid.stride)]))
    }
}

[unused_argument(eid)]
def private create_entity(var arch : Archetype; eid : EntityId; cmp : ComponentMap) {
    
    let eidx = arch.size++
    for (c, comp in arch.components, cmp) {
        let newSize = long_length(c.data) + int64(c.stride)
        c.data |> ensure_capacity(newSize)
        c.data |> resize(newSize)
        unsafe {
            memcpy(addr(c.data[eidx * int64(c.stride)]), addr(comp.data), c.stride)
        }
    }
    return eidx
}


def private owns_values(info : CTypeInfo) : bool {
    return false if (info.eraser == null || info.mkTypeInfo == null)
    let tinfo = invoke(info.mkTypeInfo)
    return tinfo.firstType != null && !tinfo.firstType.canCopy
}

def private release_value(var comp : Component; index : int64) {
    var one : array<uint8>
    unsafe {
        _builtin_make_temp_array(one, addr(comp.data[index * int64(comp.stride)]), comp.stride)
    }
    invoke(comp.info.eraser, one)
}


def private release_dropped(var arch : Archetype; index : int64; cmp : ComponentMap) {
    for (c in arch.components) {
        continue if (!owns_values(c.info))
        let at = lower_bound(cmp, ComponentValue(name = c.name)) <| cmp_by(_.name)
        var kept = at < length(cmp) && cmp[at].name == c.name
        if (kept) {
            unsafe {
                let held = addr(c.data[index * int64(c.stride)])
                kept = memcmp(held, addr(cmp[at].data), c.stride) == 0
            }
        }
        if (!kept) {
            release_value(c, index)
        }
    }
}

def private remove_entity(var arch : Archetype; di : int64) {
    
    arch.size --
    if (di != arch.size) {
        let eid_last_id = get_eid(arch, arch.size).id
        decsState.entityLookup[eid_last_id].index = di
        for (c in arch.components) {
            unsafe {
                memcpy(addr(c.data[di * int64(c.stride)]), addr(c.data[arch.size * int64(c.stride)]), c.stride)
            }
        }
    }
    for (c in arch.components) {
        c.data |> resize(arch.size * int64(c.stride))
    }
}

def private cmp_archetype_hash(cmp : ComponentMap) {
    
    var ahash : ComponentHash
    for (kv in cmp) {
        ahash = (ahash <<< 2ul) ^ hash(kv.name)
    }
    return ahash
}

def private req_hash(erq : EcsRequest) {
    var ahash : ComponentHash
    for (kv in erq.req) {
        ahash = (ahash <<< 2ul) ^ hash(kv)
    }
    for (kv in erq.reqn) {
        ahash = (ahash <<< 2ul) ^ ~hash(kv)
    }
    return ahash
}

def public has(arch : Archetype; name : string) {
    
    return arch.components |> binary_search(Component(name = name)) <| cmp_by(_.name)
}

def private can_process_request(var erq : EcsRequest; arch : Archetype) {
    if (erq.hash == arch.hash) return true
    for (r in erq.req) {
        if (!arch |> has(r)) return false
    }
    for (r in erq.reqn) {
        if (arch |> has(r)) return false
    }
    return true
}

def public verify_request(var erq : EcsRequest) : tuple<ok : bool; error : string> {
    
    if (erq.hash == 0ul || (empty(erq.req) && empty(erq.reqn))) return (ok = true, error = "")
    for (N in erq.reqn) {
        if (erq.req |> binary_search(N)) return (ok = false, error = "duplicate req and neq {N}")
    }
    return (ok = true, error = "")
}

def public compile_request(var erq : EcsRequest) {
    
    sort_unique(erq.req)
    sort_unique(erq.reqn)
    erq.hash = req_hash(erq)
}

def public lookup_request(var erq : EcsRequest) {
    
    if (erq.hash == 0ul) {
        compile_request(erq)
    }
    var ql & = unsafe(decsState.queryLookup[erq.hash])
    if (ql == 0) {
        for (arch, archi in decsState.allArchetypes, count()) {
            if (erq |> can_process_request(arch)) {
                erq.archetypes |> push(archi)
            }
        }
        decsState.ecsQueries |> push_clone(erq)
        ql = length(decsState.ecsQueries)
    }
    return ql - 1
}

def public for_each_archetype(var erq : EcsRequest; blk : block<(arch : Archetype) : void>) {
    
    let qi = lookup_request(erq)
    var inscope aclone := decsState.ecsQueries[qi].archetypes
    for (aidx in aclone) {
        var arch & = unsafe(decsState.allArchetypes[aidx])
        if (arch.size > 0_l) {
            ++insideQuery; invoke(blk, arch); --insideQuery
        }
    }
}

def public for_eid_archetype(eid : EntityId implicit; hash : ComponentHash; var erq : function<() : EcsRequest>; blk : block<(arch : Archetype; index : int) : void>) {
    
    
    let lookup = decsState.entityLookup[eid.id]
    if (lookup.generation != eid.generation) return false
    var qi = -1
    decsState.queryLookup |> get(hash) $(ql) {
        qi = ql - 1
    }
    if (qi == -1) {
        qi = lookup_request(invoke(erq))
    }
    let aidx = decsState.archetypeLookup[lookup.archetype]
    if (aidx == 0) return false
    if (binary_search(decsState.ecsQueries[qi].archetypes, aidx - 1)) {
        var arch & = unsafe(decsState.allArchetypes[aidx - 1])
        assert(arch.size > 0_l)
        if (lookup.index > int64(INT_MAX)) {
            panic("decs: for_eid_archetype index {lookup.index} exceeds INT_MAX (blk takes int); widening blk to int64 is a follow-up")
        }
        ++insideQuery; invoke(blk, arch, int(lookup.index)); -- insideQuery
        return true
    } else {
        return false
    }
}

def public for_each_archetype(hash : ComponentHash; var erq : function<() : EcsRequest>; blk : block<(arch : Archetype) : void>) {
    
    
    var qi = -1
    decsState.queryLookup |> get(hash) $(ql) {
        qi = ql - 1
    }
    if (qi == -1) {
        qi = lookup_request(invoke(erq))
    }
    var inscope aclone := decsState.ecsQueries[qi].archetypes
    for (aidx in aclone) {
        var arch & = unsafe(decsState.allArchetypes[aidx])
        if (arch.size > 0_l) {
            ++insideQuery; invoke(blk, arch); --insideQuery
        }
    }
}

def public for_each_archetype_find(hash : ComponentHash; var erq : function<() : EcsRequest>; blk : block<(arch : Archetype) : bool>) {
    
    
    
    var qi = -1
    decsState.queryLookup |> get(hash) $(ql) {
        qi = ql - 1
    }
    if (qi == -1) {
        qi = lookup_request(invoke(erq))
    }
    var inscope aclone := decsState.ecsQueries[qi].archetypes
    for (aidx in aclone) {
        var arch & = unsafe(decsState.allArchetypes[aidx])
        if (arch.size > 0_l) {
            ++insideQuery; let res = invoke(blk, arch); --insideQuery
            if (res) return true
        }
    }
    return false
}

[unsafe_operation]
def decs_array(atype : auto(TT); src : array<uint8>; capacity : int64) {
    
    
    assert(!empty(src))
    var dest : array<TT -const -& -#>
    unsafe {
        _builtin_make_temp_array_i64(dest, addr(src[0]), capacity)
        return <- dest
    }
}

[unsafe_outside_of_for]
def public get(arch : Archetype; name : string; value : auto(TT)) {
    
    
    let idx = arch.components |> lower_bound(Component(name = name)) <| $(x, y) => x.name < y.name
    if (idx < length(arch.components)) {
        let comp & = unsafe(arch.components[idx])
        if (comp.name == name) {
            unsafe {
                let cvinfo = addr(typeinfo rtti_typeinfo(type<TT -const -& -#>))
                if (comp.info.hash != cvinfo.hash) {
                    panic("decs: component array {name} type mismatch, expecting {describe(comp.info)} vs {describe(cvinfo)} MNH={get_mangled_name(cvinfo)} hash={cvinfo.hash} size={cvinfo.size}")
                }
                return <- decs_array(type<TT>, comp.data, arch.size)
            }
        }
    }
    panic("decs: component array {name} not found")
}

[expect_dim(value), unsafe_outside_of_for]
def public get_ro(arch : Archetype; name : string; value : auto(TT)[]) : array<TT[typeinfo dim(value)] -const -& -#> const {
    
    unsafe {
        return <- get(arch, name, value)
    }
}

[!expect_dim(value), unsafe_outside_of_for]
def public get_ro(arch : Archetype; name : string; value : auto(TT)) : array<TT -const -& -#> const {
    
    unsafe {
        return <- get(arch, name, value)
    }
}

def public get_default_ro(arch : Archetype; name : string; value : auto(TT)) : iterator<TT const&> {
    
    
    let idx = arch.components |> lower_bound(Component(name = name)) <| $(x, y) => x.name < y.name
    if (idx < length(arch.components)) {
        let comp & = unsafe(arch.components[idx])
        if (comp.name == name) {
            unsafe {
                let cvinfo = addr(typeinfo rtti_typeinfo(type<TT -const -& -#>))
                if (comp.info.hash != cvinfo.hash) {
                    panic("decs: component array {name} type mismatch, expecting {describe(comp.info)} vs {describe(cvinfo)} MNH={get_mangled_name(cvinfo)} hash={cvinfo.hash} size={cvinfo.size}")
                }
                var it : iterator<TT const&>
                _builtin_make_fixed_array_iterator(it, addr(comp.data[0]), arch.size, comp.stride)
                return <- it
            }
        }
    }
    if (arch.size > int64(INT_MAX)) {
        panic("decs: get_default_ro fallback over {arch.size} entities exceeds INT_MAX (repeat_ref int64 widening is a follow-up)")
    }
    return <- repeat_ref(value, int(arch.size))
}

def public get_optional(arch : Archetype; name : string; value : auto(TT)?) : iterator<TT -const -& -#?> {
    
    
    let idx = arch.components |> lower_bound(Component(name = name)) <| $(x, y) => x.name < y.name
    if (idx < length(arch.components)) {
        let comp & = unsafe(arch.components[idx])
        if (comp.name == name) {
            unsafe {
                let cvinfo = addr(typeinfo rtti_typeinfo(type<TT -const -& -#>))
                if (comp.info.hash != cvinfo.hash) {
                    panic("decs: component array {name} type mismatch, expecting {describe(comp.info)} vs {describe(cvinfo)} MNH={get_mangled_name(cvinfo)} hash={cvinfo.hash} size={cvinfo.size}")
                }
            }
            var it : iterator<TT -const -& -#?>
            unsafe {
                _builtin_make_fixed_array_iterator(it, addr(comp.data[0]), arch.size, comp.stride)
            }
            return <- it
        }
    }
    if (arch.size > int64(INT_MAX)) {
        panic("decs: get_optional fallback over {arch.size} entities exceeds INT_MAX (repeat int64 widening is a follow-up)")
    }
    return <- repeat(default<TT -const -& -#?>, int(arch.size))
}

def private update_entity_imm(eid : EntityId; blk : lambda<(eid : EntityId; var cmp : ComponentMap) : void>) {
    let lookup = decsState.entityLookup[eid.id]
    if (lookup.generation != eid.generation) return
    var cmp : ComponentMap
    let arch_index = unsafe(decsState.archetypeLookup[lookup.archetype]) - 1
    let eidx = decsState.entityLookup[eid.id].index
    var old_ahash = 0ul    
    {
        var arch & = unsafe(decsState.allArchetypes[arch_index])
        cmp |> reserve(length(arch.components))
        for (c in arch.components) {
            var value = ComponentValue(name = c.name, info = c.info)
            unsafe {
                memcpy(addr(value.data), addr(c.data[eidx * int64(c.stride)]), c.stride)
            }
            cmp |> push(value)
        }
        old_ahash = arch.hash
    }
    invoke(blk, eid, cmp)
    cmp |> set("eid", eid)
    release_dropped(decsState.allArchetypes[arch_index], eidx, cmp)
    let new_ahash = cmp_archetype_hash(cmp)
    if (old_ahash == new_ahash) {
        for (c, comp in decsState.allArchetypes[arch_index].components, cmp) {
            unsafe {
                memcpy(addr(c.data[eidx * int64(c.stride)]), addr(comp.data), c.stride)
            }
        }
    } else {
        remove_entity(decsState.allArchetypes[arch_index], eidx)
        with_archetype(new_ahash) $(var narch; idx; isNew) {
            if (isNew) {
                narch |> create_archetype(cmp, idx)
            }
            let neidx = narch |> create_entity(eid, cmp)
            decsState.entityLookup[eid.id] = (generation = eid.generation, archetype = new_ahash, index = neidx)
        }
    }
    delete cmp
}

def private create_entity_imm(eid : EntityId; blk : lambda<(eid : EntityId; var cmp : ComponentMap) : void>) {
    var cmp : ComponentMap
    cmp |> push <| make_component("eid", eid)
    invoke(blk, eid, cmp)
    cmp |> set("eid", eid)
    let ahash = cmp_archetype_hash(cmp)
    with_archetype(ahash) $(var arch; idx; isNew) {
        if (isNew) {
            arch |> create_archetype(cmp, idx)
        }
        let eidx = arch |> create_entity(eid, cmp)
        decsState.entityLookup[eid.id] = (generation = eid.generation, archetype = ahash, index = eidx)
    }
    delete cmp
}

def private delete_entity_imm(eid : EntityId) {
    let lookup = decsState.entityLookup[eid.id]
    if (lookup.generation == eid.generation) {
        let di = decsState.entityLookup[eid.id].index
        decsState.entityLookup[eid.id].generation = 0
        decsState.entityFreeList |> push(eid)
        let arch_index = unsafe(decsState.archetypeLookup[lookup.archetype]) - 1
        var arch & = unsafe(decsState.allArchetypes[arch_index])
        for (c in arch.components) {
            if (owns_values(c.info)) {
                release_value(c, di)
            }
        }
        remove_entity(arch, di)
    }
}

def public update_entity(entityid : EntityId implicit; var blk : lambda<(eid : EntityId; var cmp : ComponentMap) : void>) {
    
    var deval <- @  capture(<- blk) (var act : DeferAction) {
        update_entity_imm(act.eid, blk)
    }
    deferActions |> emplace(DeferAction(action <- deval, eid = entityid))
}

def public create_entity(var blk : lambda<(eid : EntityId; var cmp : ComponentMap) : void>) {
    
    var deval <- @  capture(<- blk) (var act : DeferAction) {
        create_entity_imm(act.eid, blk)
    }
    let eid = new_entity_id()
    deferActions |> emplace(DeferAction(action <- deval, eid = eid))
    return eid
}

def private store_entity_row(var arch : Archetype; var cmp : ComponentMap; index : int64;
                             eid : EntityId; ahash : uint64) {
    for (c, comp in arch.components, cmp) {
        unsafe {
            memcpy(addr(c.data[index * int64(c.stride)]), addr(comp.data), c.stride)
        }
    }
    decsState.entityLookup[eid.id] = (generation = eid.generation, archetype = ahash, index = index)
}

def private grow_components(var arch : Archetype; entity_count : int) {
    for (c in arch.components) {
        let newSize = long_length(c.data) + int64(c.stride) * int64(entity_count)
        c.data |> ensure_capacity(newSize)
        c.data |> resize(newSize)
    }
}

def public create_entities(count : int; blk : block<(eid : EntityId; i : int; var cmp : ComponentMap) : void>) {
    
    if (count <= 0) return
    if (insideQuery != 0) {
        panic("decs: can't call `create_entities` from inside query")
    }
    var cmp : ComponentMap
    var first_eid = new_entity_id()
    cmp |> push <| make_component("eid", first_eid)
    invoke(blk, first_eid, 0, cmp)
    cmp |> set("eid", first_eid)
    let ahash = cmp_archetype_hash(cmp)
    with_archetype(ahash) $(var arch; arch_idx; isNew) {
        if (isNew) {
            arch |> create_archetype(cmp, arch_idx)
        }
        let base = arch.size
        arch |> grow_components(count)
        store_entity_row(arch, cmp, base, first_eid, ahash)
        for (i in range(1, count)) {
            var eid = new_entity_id()
            cmp |> set("eid", eid)
            invoke(blk, eid, i, cmp)
            cmp |> set("eid", eid)
            if (cmp_archetype_hash(cmp) != ahash) {
                panic("decs: create_entities - all entities must have the same components (entity {i} differs from entity 0)")
            }
            let eidx = base + int64(i)
            store_entity_row(arch, cmp, eidx, eid, ahash)
        }
        arch.size += int64(count)
    }
    delete cmp
}

def public create_entities_from_cmp(count : int; var cmp : ComponentMap;
                                    fill_blk : block<(var arch : Archetype; eidx : int; eid : EntityId; i : int) : void>) {
    
    if (count <= 0) return
    if (insideQuery != 0) {
        panic("decs: can't call `create_entities_from_cmp` from inside query")
    }
    cmp |> set("eid", INVALID_ENTITY_ID)
    let ahash = cmp_archetype_hash(cmp)
    with_archetype(ahash) $(var arch; arch_idx; isNew) {
        if (isNew) {
            arch |> create_archetype(cmp, arch_idx)
        }
        let base = arch.size
        arch |> grow_components(count)
        let id_base_long = long_length(decsState.entityLookup)
        if (id_base_long + int64(count) - 1_l > MAX_ENTITY_ID) {
            panic("decs: create_entities_from_cmp would push entityLookup past UINT_MAX (current = {id_base_long}, count = {count}); EntityId.id (uint) widening is required")
        }
        let id_base = uint(id_base_long)
        decsState.entityLookup |> ensure_capacity(id_base_long + int64(count))
        decsState.entityLookup |> resize(id_base_long + int64(count))
        if (base + int64(count) - 1_l > int64(INT_MAX)) {
            panic("decs: create_entities_from_cmp eidx range [{base} .. {base + int64(count)}) exceeds INT_MAX (fill_blk takes int); widening fill_blk to int64 is a follow-up")
        }
        for (i in range(count)) {
            let eid = EntityId(id = id_base + uint(i), generation = 1)
            let eidx = base + int64(i)
            invoke(fill_blk, arch, int(eidx), eid, i)
            decsState.entityLookup[eid.id] = (generation = eid.generation, archetype = ahash, index = eidx)
        }
        arch.size += int64(count)
    }
}

def public delete_entity(entityid : EntityId implicit) {
    
    var deval <- @(var act : DeferAction) {
        delete_entity_imm(act.eid)
    }
    deferActions |> emplace(DeferAction(action <- deval, eid = entityid))
}

def public commit {
    
    if (insideQuery != 0) {
        panic("decs: can't call `commit` from inside query")
    }
    var actions <- deferActions
    for (da in actions) {
        da.action |> invoke(da)
    }
    unsafe { delete actions; }
}

def public is_alive(eid : EntityId) : bool {
    
    
    if (eid == INVALID_ENTITY_ID || int64(eid.id) >= long_length(decsState.entityLookup)) return false
    return decsState.entityLookup[eid.id].generation == eid.generation
}

def public entity_count() : int {
    
    
    
    var total = 0_l
    for (arch in decsState.allArchetypes) {
        total += arch.size
    }
    if (total > int64(INT_MAX)) {
        panic("decs: entity_count() overflows INT_MAX (total = {total}); use long_entity_count() for int64-safe access")
    }
    return int(total)
}

def public long_entity_count() : int64 {
    
    
    var total = 0_l
    for (arch in decsState.allArchetypes) {
        total += arch.size
    }
    return total
}

def public get_component(eid : EntityId; name : string; defval : auto(TT)) : TT -const -& -# {
    
    if (!is_alive(eid)) return defval
    let lookup = decsState.entityLookup[eid.id]
    let arch_index = unsafe(decsState.archetypeLookup[lookup.archetype]) - 1
    var arch & = unsafe(decsState.allArchetypes[arch_index])
    let cidx = arch.components |> lower_bound(Component(name = name)) <| $(x, y) => x.name < y.name
    if (cidx < length(arch.components)) {
        var comp & = unsafe(arch.components[cidx])
        if (comp.name == name) {
            unsafe {
                let cvinfo = addr(typeinfo rtti_typeinfo(type<TT -const -& -#>))
                if (comp.info.hash != cvinfo.hash) {
                    panic("decs: get_component {name} type mismatch, expecting {describe(comp.info)} vs {describe(cvinfo)} MNH={get_mangled_name(cvinfo)} hash={cvinfo.hash} size={cvinfo.size}")
                }
                var result : TT -const -& -#
                memcpy(addr(result), addr(comp.data[lookup.index * int64(comp.stride)]), comp.stride)
                return result
            }
        }
    }
    return defval
}

def public get(var cmp : ComponentMap; name : string; var value : auto(TT)) {
    
    
    let idx = lower_bound(cmp, ComponentValue(name = name)) <| $(x, y) => x.name < y.name
    if (idx < length(cmp) && cmp[idx].name == name) {
        unsafe {
            let cvinfo = addr(typeinfo rtti_typeinfo(type<TT -const -& -#>))
            if (cmp[idx].info.hash != cvinfo.hash) {
                panic("decs: get component {name} type mismatch, expecting {describe(cmp[idx].info)} vs {describe(cvinfo)} MNH={get_mangled_name(cvinfo)} hash={cvinfo.hash} size={cvinfo.size}")
            }
            memcpy(addr(value), addr(cmp[idx].data), typeinfo sizeof(type<TT const -&>))
        }
    }
    return value
}

def private make_callbacks(var cv : ComponentValue; value : auto(TT)) {
    cv.info.mkTypeInfo = @@() : TypeInfo const? {
        return unsafe(addr(typeinfo rtti_typeinfo(type<array<TT -const -& -#>>)))
    }
    cv.info.dumper = @@(elem : void?) {
        if (elem == null) return ""
        var pTT = unsafe(reinterpret<TT -const -& -#?>(elem))
        return "{*pTT}"
    }
    cv.info.gc = @@(var src : array<uint8>) : lambda {
        var gc_dummy : array<TT -const -& -#>
        let stride = typeinfo sizeof(type<TT -const -& -#>)
        let size = length(src) / stride
        unsafe {
            _builtin_make_temp_array(gc_dummy, addr(src[0]), size)
        }
        return <- @  capture(<- gc_dummy) {
            pass
        } finally {
            memzero(gc_dummy)
        }
    }
    cv.info.clonner = @@(var dst : array<uint8>; src : array<uint8>) {
        if (empty(src)) return
        let stride = typeinfo sizeof(type<TT -const -& -#>)
        dst |> resize(length(src))
        let size = length(src) / stride
        var dsrc, ssrc : array<TT -const -& -#>
        unsafe {
            _builtin_make_temp_array(dsrc, addr(dst[0]), size)
            _builtin_make_temp_array(ssrc, addr(src[0]), size)
        }
        for (d, s in dsrc, ssrc) {
            d := s
        }
    }
    cv.info.serializer = @@(var arch : Archive; var src : array<uint8>; name : string) {
        var stride : int = typeinfo sizeof(type<TT -const -& -#>)
        if (arch.reading) {
            var wasStride : int
            arch |> _::serialize(wasStride)
            if (wasStride != stride) {
                panic("decs: component '{name}' stride mismatch, expecting {stride}, got {wasStride}")
            } else {
                var temp : array<TT -const -& -#>
                arch |> _::serialize(temp)
                let size = length(temp)
                src |> resize(size * stride)
                if (size > 0) {
                    unsafe {
                        memcpy(addr(src[0]), addr(temp[0]), size * stride)
                    }
                }
            }
        } else {
            arch |> _::serialize(stride)
            var ssrc : array<TT -const -& -#>
            let size = length(src) / stride
            unsafe {
                if (!empty(src)) {
                    _builtin_make_temp_array(ssrc, addr(src[0]), size)
                }
            }
            arch |> serialize(ssrc)
        }
    }
    static_if (typeinfo can_delete(type<TT -const -& -#>)) {
        cv.info.eraser = @@(var arr : array<uint8>) {
            if (empty(arr)) return
            let stride = typeinfo sizeof(type<TT -const -& -#>)
            for (i in range(length(arr) / stride)) {
                let offset = i * stride
                unsafe {
                    var adel = addr<TT -const -& -#?>(arr[offset])
                    delete * adel
                }
            }
        }
    }
}

def private make_component(name : string; value : auto(TT)) {
    var cv = ComponentValue(name = name)
    unsafe {
        let tinfo = addr(typeinfo rtti_typeinfo(type<TT -const -& -#>))
        let tname = typeinfo fulltypename(type<TT -const -& -#>)
        cv.info = CTypeInfo(basicType = tinfo.basicType, mangledName = get_mangled_name(tinfo),
            fullName = tname, hash = tinfo.hash, size = tinfo.size)
        make_callbacks(cv, value)
        memcpy(addr(cv.data), addr(value), typeinfo sizeof(value))
    }
    return cv
}

def public set(var cmp : ComponentMap; name : string; value : auto(TT) ==const) {
    
    
    concept_assert(typeinfo can_copy(value),
        "a component that can't be copied moves in; pass a mutable value")
    set_named(cmp, name, value)
}

def public set(var cmp : ComponentMap; name : string; var value : auto(TT) ==const) {
    
    
    
    set_named(cmp, name, value)
    release_moved(value)
}

def private set_named(var cmp : ComponentMap; name : string; value : auto(TT)) {
    concept_assert(typeinfo sizeof(value) <= typeinfo sizeof(cmp[0].data), "component type {typeinfo typename(value)} is too big for ComponentValue.data, which holds float4[4]")
    let cv = make_component(name, value)
    let idx = lower_bound(cmp, ComponentValue(name = name)) <| cmp_by(_.name)
    if (idx < length(cmp) && cmp[idx].name == name) {
        if (cmp[idx].info.hash != cv.info.hash) {
            panic("decs: set component {name} type mismatch, expecting {describe(cmp[idx].info)} vs vs {describe(cv.info)} MNH={cv.info.mangledName} hash={cv.info.hash} size={cv.info.size}")
        }
        cmp[idx] = cv
    } else {
        cmp |> push(cv, idx)
    }
}

def public find_component_index(arch : Archetype; name : string) : int {
    
    
    for (i in range(length(arch.components))) {
        if (arch.components[i].name == name) return i
    }
    panic("decs: find_component_index - component '{name}' not found in archetype")
}

def public set_direct_at(var arch : Archetype; comp_idx : int; eidx : int;
                         value : auto(TT) ==const) {
    
    
    concept_assert(typeinfo can_copy(value),
        "a component that can't be copied moves in; pass a mutable value")
    write_direct_at(arch, comp_idx, eidx, value)
}

def public set_direct_at(var arch : Archetype; comp_idx : int; eidx : int;
                         var value : auto(TT) ==const) {
    
    
    
    write_direct_at(arch, comp_idx, eidx, value)
    release_moved(value)
}

def private write_direct_at(var arch : Archetype; comp_idx : int; eidx : int; value : auto(TT)) {
    
    let offset = eidx * arch.components[comp_idx].stride
    unsafe {
        static_if (!typeinfo can_copy(value) && typeinfo can_delete(type<TT -const -& -#>)) {
            var held = addr<TT -const -& -#?>(arch.components[comp_idx].data[offset])
            delete * held
        }
        memcpy(addr(arch.components[comp_idx].data[offset]), addr(value), typeinfo sizeof(value))
    }
}

def public set_direct(var arch : Archetype; name : string; eidx : int; value : auto(TT) ==const) {
    
    
    
    set_direct_at(arch, find_component_index(arch, name), eidx, value)
}

def public set_direct(var arch : Archetype; name : string; eidx : int;
                      var value : auto(TT) ==const) {
    
    
    
    set_direct_at(arch, find_component_index(arch, name), eidx, value)
}

def public has(cmp : ComponentMap; name : string) {
    
    return binary_search(cmp, ComponentValue(name = name)) <| cmp_by(_.name)
}

def public remove(var cmp : ComponentMap; name : string) {
    
    let idx = lower_bound(cmp, ComponentValue(name = name)) <| cmp_by(_.name)
    if (idx < length(cmp) && cmp[idx].name == name) {
        cmp |> erase(idx)
    }
}

