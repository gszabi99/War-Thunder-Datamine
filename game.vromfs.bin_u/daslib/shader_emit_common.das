options gen2
options indenting = 4



module shader_emit_common shared public

require daslib/ast
require daslib/ast_boost
require daslib/rtti
require daslib/shader_block_layout
require daslib/strings_boost
require daslib/templates_boost
require strings




def public shader_scalar_name(t : TypeDecl?) : string {
    if (t == null) {
        return ""
    }
    let bt = t.baseType
    if (bt == Type.tBool) {
        return "bool"
    }
    if (scalar_class(bt) < 0) {
        return ""
    }
    let w = scalar_width(bt)
    if (is_float_class(bt)) {
        return w == 32 ? "float" : "half"
    } elif (is_signed_class(bt)) {
        return w == 32 ? "int" : (w == 16 ? "short" : "char")
    }
    return w == 32 ? "uint" : (w == 16 ? "ushort" : "uchar")
}



def public shader_type_name(t : TypeDecl?) : string {
    let base = shader_scalar_name(t)
    if (empty(base)) {
        return ""
    }
    let cc = component_count(t.baseType)
    return cc > 1 ? "{base}{cc}" : base
}



def public census_class(t : TypeDecl?) : string {
    if (t == null) {
        return "?"
    }
    let bt = t.baseType
    if (bt == Type.tBool) {
        return "bool"
    }
    if (scalar_class(bt) < 0) {
        return "?"
    }
    let prefix = is_signed_class(bt) ? "i" : (is_float_class(bt) ? "f" : "u")
    let suffix = component_count(bt) > 1 ? "v" : ""
    return "{prefix}{scalar_width(bt)}{suffix}"
}


def public is_vec_class(cls : string) : bool => cls |> ends_with("v")



def public op2_census_name(op : string) : string {
    if (op == "+") {
        return "add"
    } elif (op == "-") {
        return "sub"
    } elif (op == "*") {
        return "mul"
    } elif (op == "/") {
        return "div"
    } elif (op == "%") {
        return "mod"
    } elif (op == "&") {
        return "band"
    } elif (op == "|") {
        return "bor"
    } elif (op == "^") {
        return "bxor"
    } elif (op == "<<") {
        return "shl"
    } elif (op == ">>") {
        return "shr"
    }
    return ""
}


def public cmp_census_name(op : string) : string {
    if (op == "==") {
        return "eq"
    } elif (op == "!=") {
        return "ne"
    } elif (op == "<") {
        return "lt"
    } elif (op == "<=") {
        return "le"
    } elif (op == ">") {
        return "gt"
    } elif (op == ">=") {
        return "ge"
    }
    return ""
}



def public compound_base(op : string) : string {
    if (op == "+=") {
        return "+"
    } elif (op == "-=") {
        return "-"
    } elif (op == "*=") {
        return "*"
    } elif (op == "/=") {
        return "/"
    } elif (op == "%=") {
        return "%"
    } elif (op == "&=") {
        return "&"
    } elif (op == "|=") {
        return "|"
    } elif (op == "^=") {
        return "^"
    } elif (op == "<<=") {
        return "<<"
    } elif (op == ">>=") {
        return ">>"
    }
    return ""
}




def public das_type_spelling(bt : Type) : string {
    if (scalar_class(bt) < 0) {
        return ""
    }
    let w = scalar_width(bt)
    let cc = component_count(bt)
    var base = ""
    if (is_float_class(bt)) {
        base = w == 32 ? "float" : (cc > 1 ? "half" : "float16")
    } elif (is_signed_class(bt)) {
        base = w == 32 ? "int" : (w == 16 ? (cc > 1 ? "short" : "int16")
            : (cc > 1 ? "byte" : "int8"))
    } else {
        base = w == 32 ? "uint" : (w == 16 ? (cc > 1 ? "ushort" : "uint16")
            : (cc > 1 ? "ubyte" : "uint8"))
    }
    return cc > 1 ? "{base}{cc}" : base
}



def public uint_literal(v : uint) : string => "{int64(uint64(v))}u"



def private is_hash_segment(s : string) : bool {
    return true if (s |> starts_with("0x"))
    var digits = true
    peek_data(s) $(d) {
        for (c in d) {
            digits = digits && is_number(int(c))
        }
    }
    return digits
}



def public call_base_name(cname : string) : string {
    if ((cname |> find("`")) < 0) {
        return cname
    }
    var parts <- split(cname, "`")
    var base = cname
    for (k in range(length(parts))) {
        let i = length(parts) - 1 - k
        continue if (empty(parts[i]) || is_hash_segment(parts[i]))
        base = parts[i]
        break
    }
    delete parts
    return base
}




def public user_fn_key(fn : FunctionPtr) : string {
    return build_string() $(var w) {
        w |> write(fn._module != null ? string(fn._module.name) : "")
        w |> write("::")
        w |> write(fn.name)
        for (v in fn.arguments) {
            w |> write("|")
            w |> write(v._type != null ? describe(v._type) : "?")
        }
    }
}




def public param_is_written(pt : TypeDecl?) : bool {
    if (pt == null) {
        return false
    }
    if (pt.baseType == Type.tPointer) {
        return pt.firstType != null && !pt.firstType.flags.constant
    }
    return (pt.baseType == Type.tArray || pt.baseType == Type.tFixedArray
        || pt.flags.ref) && !pt.flags.constant
}




def public invoke_method_field(e : Expression?) : ExprField? {
    if (e == null) {
        return null
    }
    if (e is ExprRef2Value) {
        return invoke_method_field((e as ExprRef2Value).subexpr)
    }
    return e ?as ExprField
}



def public shader_error(var ctx : auto(CT); at : LineInfo; msg : string) {
    ctx.errors |> push("{msg} at line {int(at.line)}")
}



def public shader_safe_name(reserved : table<string>; name : string) : string =>
    key_exists(reserved, name) ? "{name}_" : name



def public reject_cpu_only_width(var ctx : auto(CT); at : LineInfo; t : TypeDecl?) : bool {
    if (t != null && cpu_only_lattice_width(t.baseType)) {
        shader_error(ctx, at, "type {t.baseType} is CPU-only (8/16-lane lattice forms do not " +
            "exist in shaders - vectors cap at 4 lanes)")
        return true
    }
    return false
}




def public scalar_args_struct(var ctx : auto(CT); st : StructurePtr; at : LineInfo;
                              reserved : table<string>;
                              annotation_name, target_name, struct_keyword : string) : string {
    if (st == null) {
        shader_error(ctx, at, "{annotation_name} struct member has no structure type")
        return ""
    }
    let sname = shader_safe_name(reserved, string(st.name))
    return sname if (key_exists(ctx.arg_structs, sname))
    var lines : array<string>
    var bad = false
    for (f in st.fields) {
        let ft = f._type
        let tn = ft == null ? "" : shader_type_name(ft)
        if (empty(tn) || !(tn == "int" || tn == "uint" || tn == "float")) {
            shader_error(ctx, at, "{annotation_name} struct `{st.name}` field `{f.name}` is " +
                "{ft == null ? "?" : describe(ft)} - only int/uint/float fields lower (a " +
                "4-byte-scalar struct is the same bytes in das and {target_name})")
            bad = true
            continue
        }
        lines |> push("    {tn} {shader_safe_name(reserved, string(f.name))};")
    }
    if (empty(lines) && !bad) {
        shader_error(ctx, at, "{annotation_name} struct `{st.name}` has no fields")
        bad = true
    }
    if (bad) {
        delete lines
        return ""
    }
    ctx.arg_structs[sname] = "{struct_keyword} {sname} \{\n{join(lines, "\n")}\n\};"
    delete lines
    return sname
}


def public is_self_ref(ctx : auto(CT); e : Expression?) : bool {
    if (e == null) {
        return false
    }
    if (e is ExprRef2Value) {
        return is_self_ref(ctx, (e as ExprRef2Value).subexpr)
    }
    if (e is ExprCast) {
        return is_self_ref(ctx, (e as ExprCast).subexpr)
    }
    let ev = e ?as ExprVar
    return ev != null && ev.name == ctx.self_name
}




struct public SelfCall {
    mname : string
    base : int = -1
    direct : Function const?   
}

def public self_call_of(ctx : auto(CT); e : Expression?) : SelfCall {
    if (e is ExprInvoke) {
        let ei = e as ExprInvoke
        let mf = length(ei.arguments) >= 2 ? invoke_method_field(ei.arguments[0]) : null
        let method = ei.isInvokeMethod && mf != null
        if (method && is_self_ref(ctx, ei.arguments[1])) {
            return SelfCall(mname = string(mf.name), base = 2)
        }
    } elif (e is ExprCall) {
        let ec = e as ExprCall
        let f = ec.func
        let method = f != null && f.flags.isClassMethod && !f.moreFlags.isStaticClassMethod
        if (method && !empty(ec.arguments) && is_self_ref(ctx, ec.arguments[0])) {
            return SelfCall(mname = call_base_name("{f.name}"), base = 1, direct = f)
        }
    }
    return SelfCall()
}




def public self_call_reaches(sc : SelfCall; mfn : FunctionPtr) : bool
    => sc.direct == null || mfn == null || intptr(mfn) == intptr(sc.direct)

let public SELF_CALL_BASE_REFUSAL = "names a base class's method the kernel class overrides"




def public unique_fn_name(ctx : auto(CT); reserved : table<string>; base_name : string) : string {
    let base = shader_safe_name(reserved, base_name)
    var taken = ctx.kcls != null && ctx.kcls.name == base
    for (u in ctx.user_fns) {
        if (u.name == base) {
            taken = true
        }
    }
    return taken ? "{base}_{length(ctx.user_fns)}" : base
}



def public scalar_operand_ok(var ctx : auto(CT); ec : ExprCall?; cname : string) : bool {
    let t = ec.arguments[0]._type
    let bt = t != null ? t.baseType : Type.none
    if (bt != Type.tFloat && bt != Type.tInt && bt != Type.tUInt) {
        shader_error(ctx, ec.arguments[0].at, "{cname}: the operand is a float, int or uint " +
            "scalar, not {t != null ? describe(t) : "an untyped value"}")
        return false
    }
    return true
}



def public shader_entry_name(fn : FunctionPtr; kernel_name : string;
                             reserved : table<string>) : string {
    if (!empty(kernel_name)) {
        return kernel_name
    }
    let name = "{fn.name}"
    let tick = name |> rfind("`")
    return shader_safe_name(reserved, tick >= 0 ? (name |> slice(tick + 1)) : name)
}




[macro_function]
def public add_typed_global(name : string; bt : Type; at : LineInfo;
                            var errors : das_string) : bool {
    if (!add_global_var(compiling_module(), name, new TypeDecl(at = at, baseType = bt),
            at, false)) {
        errors := "can't add global variable {name}"
        return false
    }
    return true
}




def public kernel_derived_name(func : FunctionPtr) : string => "{func.name}" |> replace("`", "_")




def public kernel_global_name(func : FunctionPtr; args : AnnotationArgumentList;
                              suffix : string) : string {
    let named = args |> find_arg("name") ?as tString ?? ""
    return !empty(named) ? named : "{kernel_derived_name(func)}{suffix}"
}



[arch(at="ARCHITECTURE_EMIT.md#shader-emit-common")]
def public kernel_global_name(func : FunctionPtr; annotation : string; suffix : string) : string {
    for (ann in func.annotations) {
        if (ann.annotation.name == annotation) {
            return kernel_global_name(func, ann.arguments, suffix)
        }
    }
    return "{kernel_derived_name(func)}{suffix}"
}



[macro_function]
def public set_const_string_init(name : string; value : string; at : LineInfo) {
    var glob = find_variable(compiling_module(), name)
    if (glob != null && glob.init == null) {
        glob.init = new ExprConstString(at = at, value := value,
            _type = new TypeDecl(at = at, baseType = Type.tString))
        glob._type.flags.constant = true
    }
}




[macro_function, arch(at="ARCHITECTURE_EMIT.md#shader-emit-common")]
def public pin_reachable_never_inline(func : FunctionPtr) {
    collect_dependencies(func) $(vfun, _vvar) {
        for (dfn in vfun) {
            if (dfn._module == compiling_module()) {
                dfn.moreFlags.neverInline = true
            }
        }
    }
}
