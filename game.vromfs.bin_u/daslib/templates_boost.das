options gen2
options indenting = 4
options strict_smart_pointers
options unsafe_table_lookup = false

module templates_boost shared public









require daslib/ast
require daslib/ast_boost
require daslib/algorithm
require daslib/strings_boost


require daslib/quote public

struct Template {
    
    kaboomVar : table<string; tuple<prefix : string; suffix : string> >         
    call2name : table<string; string>                                           
    field2name : table<string; string>                                          
    var2name : table<string; string>                                            
    var2expr : table<string; Expression?>                                        
    var2exprList : table<string; array<Expression?>>                             
    type2type : table<string; string>                                           
    type2etype : table<string; TypeDeclPtr>                                     
    struct2etype : table<Structure?; TypeDeclPtr>                               
    blockArgName : table<string; string>                                        
    annArg : table<string; lambda<(var ann : AnnotationDeclaration) : void> >   
    blkArg : table<string; array<VariablePtr>>                                  
    tag2expr : table<string; Expression?>                                        
}

def private stamp_type_missing_at(var typ : TypeDeclPtr; at : LineInfo) {
    if (typ == null) {
        return
    }
    if (typ.at.fileInfo == null) {
        typ.at = at
    }
    if (typ.firstType != null) {
        stamp_type_missing_at(typ.firstType, at)
    }
    if (typ.secondType != null) {
        stamp_type_missing_at(typ.secondType, at)
    }
    for (arg in typ.argTypes) {
        stamp_type_missing_at(arg, at)
    }
}

def kaboomVarField(var self : Template; name, prefix, suffix : string) {
    
    
    self.kaboomVar |> emplace(name,  (prefix = prefix, suffix = suffix))
}

def replaceVariable(var self : Template; name : string; var expr : ast::Expression?) {
    
    self.var2expr |> emplace(name, expr)
}

def replaceVarTag(var self : Template; name : string; var expr : ast::Expression?) {
    
    self.tag2expr |> emplace(name, expr)
}

def replaceArgumentWithList(var self : Template; name : string; blka : array<VariablePtr>) {
    
    self.blkArg[name] := blka
}

def replaceVariableWithList(var self : Template; name : string; expr : array<Expression?>) {
    
    self.var2exprList[name] := expr
}

def replaceVariableWithList(var self : Template; name : string; expr : dasvector`ptr`Expression) {
    
    var vec <- [for (e in expr); unsafe(reinterpret<Expression?>(e))]
    swap(self.var2exprList[name], vec)
}

def renameVariable(var self : Template; name, newName : string) {
    
    self.var2name |> insert(name, newName)
}

def renameVariable(var self : Template; name : string; newName : das_string) {
    
    self.var2name |> insert(name, string(newName))
}

def renameField(var self : Template; name, newName : string) {
    
    self.field2name |> insert(name, newName)
}

def renameField(var self : Template; name : string; newName : das_string) {
    
    self.field2name |> insert(name, string(newName))
}

def replaceType(var self : Template; name, newName : string) {
    
    self.type2type |> insert(name, newName)
}

def replaceStructWithTypeDecl(var self : Template; pstruct : Structure?; var expr : TypeDeclPtr) {
    
    self.struct2etype |> emplace(pstruct, expr)
}

def replaceTypeWithTypeDecl(var self : Template; name : string; var expr : TypeDeclPtr) {
    
    self.type2etype |> emplace(name, expr)
}

def replaceAnnotationArgument(var self : Template; name : string; var cb : lambda<(var ann : AnnotationDeclaration) : void>) {
    
    self.annArg |> emplace(name, cb)
}

def replaceBlockArgument(var self : Template; name, newName : string) {
    
    self.blockArgName |> insert(name, newName)
}

def renameCall(var self : Template; name, newName : string) {
    
    self.call2name |> insert(name, newName)
}

def renameCall(var self : Template; name : string; newName : das_string) {
    
    self.call2name |> insert(name, string(newName))
}

class private TemplateVisitor : AstVisitor {
    
    @do_not_delete rules : Template?
    def TemplateVisitor(var r : Template?) {
        
        rules = r
    }
    def override visitExprTag(var expr : ExprTag?) : Expression? {
        
        if (expr.name == "v") {
            if (expr.subexpr is ExprVar) {
                let tn = string((expr.subexpr as ExprVar).name)
                if (key_exists(rules.tag2expr, tn)) {
                    var rexpr = clone_expression(unsafe(rules.tag2expr[tn]))
                    rexpr.at = expr.at
                    stamp_missing_at(rexpr, expr.at)
                    return rexpr
                }
            }
        }
        return expr
    }
    def override preVisitExprMakeStructField(expr : ExprMakeStruct?; index : int; var decl : MakeFieldDeclPtr; last : bool) : void {
        
        let fname = string(decl.name)
        if (rules.field2name |> key_exists(fname)) {
            decl.name := rules.field2name |> get_value(fname)
        }
    }
    def override visitExprIsVariant(var expr : ExprIsVariant?) : Expression? {
        
        let fname = string(expr.name)
        if (rules.field2name |> key_exists(fname)) {
            expr.name := rules.field2name |> get_value(fname)
        }
        return expr
    }
    def override visitExprAsVariant(var expr : ExprAsVariant?) : Expression? {
        
        let fname = string(expr.name)
        if (rules.field2name |> key_exists(fname)) {
            expr.name := rules.field2name |> get_value(fname)
        }
        return expr
    }
    def override visitExprSafeAsVariant(var expr : ExprSafeAsVariant?) : Expression? {
        
        let fname = string(expr.name)
        if (rules.field2name |> key_exists(fname)) {
            expr.name := rules.field2name |> get_value(fname)
        }
        return expr
    }
    def override visitExprSafeField(var expr : ExprSafeField?) : Expression? {
        
        let fname = string(expr.name)
        if (rules.field2name |> key_exists(fname)) {
            expr.name := rules.field2name |> get_value(fname)
        }
        return expr
    }
    def override visitExprField(var expr : ExprField?) : Expression? {
        
        let fname = string(expr.name)
        if (rules.field2name |> key_exists(fname)) {
            expr.name := rules.field2name |> get_value(fname)
        }
        var ev = expr.value ?as ExprVar
        if (ev == null) {
            ev = (expr.value ?as ExprRef2Value) ?as ExprVar
        }
        if (ev != null) {
            let kv = string(ev.name)
            if (rules.kaboomVar |> key_exists(kv)) {
                let ps = rules.kaboomVar[kv]
                return new ExprVar(at = expr.at, name := "{ps.prefix}{expr.name}{ps.suffix}")
            }
        }
        return expr
    }
    def override visitExprAddr(var expr : ExprAddr?) : Expression? {
        
        let vn = string(expr.target)
        if (key_exists(rules.var2name, vn)) {
            expr.target := rules.var2name |> get_value(vn)
        }
        return expr
    }
    def override visitExprLet(var expr : ExprLet?) : Expression? {
        
        for (v in expr.variables) {
            let vn = string(v.name)
            if (key_exists(rules.var2name, vn)) {
                v.name := rules.var2name |> get_value(vn)
            }
        }
        return expr
    }
    in_r2v_direct_var : int = 0  
    def override preVisitExprRef2Value(expr : ExprRef2Value?) : void {
        
        if (expr.subexpr is ExprVar) {
            in_r2v_direct_var++
        }
    }
    def override visitExprVar(var expr : ExprVar?) : Expression? {
        
        let vn = string(expr.name)
        if (key_exists(rules.var2name, vn)) {
            expr.name := rules.var2name |> get_value(vn)
        }
        if (in_r2v_direct_var == 0 && key_exists(rules.var2expr, vn)) {
            var rexpr = clone_expression(unsafe(rules.var2expr[vn]))
            stamp_missing_at(rexpr, expr.at)
            rexpr.at = expr.at
            return rexpr
        }
        return expr
    }
    def override visitExprRef2Value(var expr : ExprRef2Value?) : Expression? {
        
        if (expr.subexpr is ExprVar) {
            in_r2v_direct_var--
            let vvar = expr.subexpr as ExprVar
            let vn = string(vvar.name)
            if (key_exists(rules.var2expr, vn)) {
                var rexpr = clone_expression(unsafe(rules.var2expr[vn]))
                stamp_missing_at(rexpr, expr.at)
                rexpr.at = expr.at
                return rexpr
            }
        }
        return expr
    }
    def replaceAlias(var typ : TypeDeclPtr&) {
        
        if (typ.baseType == Type.alias) {
            let ta = string(typ.alias)
            if (key_exists(rules.type2etype, ta)) {
                let oldAt = typ.at
                typ = clone_type(unsafe(rules.type2etype[ta]))
                stamp_type_missing_at(typ, oldAt)
            } elif (key_exists(rules.type2type, ta)) {
                typ.alias := rules.type2type |> get_value(ta)
            }
        } elif (typ.baseType == Type.tStructure && typ.structType != null) {
            let st = typ.structType
            if (key_exists(rules.struct2etype, st)) {
                let oldFlags = typ.flags
                let oldAt = typ.at
                typ = clone_type(unsafe(rules.struct2etype[st]))
                typ.flags = oldFlags
                stamp_type_missing_at(typ, oldAt)
            }
        }
        if (typ.firstType != null) {
            replaceAlias(typ.firstType)
        }
        if (typ.secondType != null) {
            replaceAlias(typ.secondType)
        }
        for (arg in typ.argTypes) {
            replaceAlias(arg)
        }
    }
    def override visitTypeDecl(var typ : TypeDeclPtr) : TypeDeclPtr {
        
        var tyyp = clone_type(typ)
        replaceAlias(tyyp)
        return <- tyyp
    }
    def override preVisitExprFor(var expr : ExprFor?) : void {
        
        for (it in expr.iterators) {
            let itn = string(it)
            if (key_exists(rules.var2name, itn)) {
                it := rules.var2name |> get_value(itn)
            }
        }
    }
    def override preVisitExprBlock(var blk : ExprBlock?) {
        
        if (!blk.blockFlags.isClosure) return
        for (arg in blk.arguments) {
            let vn = "{arg.name}"
            if (key_exists(rules.blockArgName, vn)) {
                arg.name := rules.blockArgName |> get_value(vn)
            }
        }
        for (ann in blk.annotations) {
            rules.annArg |> get("{ann.annotation.name}") $(cb) {
                cb |> invoke(*ann)
            }
        }
        let nargs = blk.arguments |> length
        for (ai in range(nargs)) {
            let rai = nargs - ai - 1
            assume arg = blk.arguments[rai]
            let vname = string(arg.name)
            if (key_exists(rules.blkArg, vname)) {
                var new_args : array<VariablePtr>
                for (a in rules.blkArg[vname]) {
                    new_args |> emplace_new <| new Variable(
                            at = arg.at,
                            name := a.name,
                            _type = clone_type(a._type),
                            init = clone_expression(a.init)
                        )
                }
                new_args |> reverse
                blk.arguments |> erase(rai)
                for (na in new_args) {
                    blk.arguments |> emplace(na, rai)
                }
            } elif (key_exists(rules.var2name, vname)) {
                arg.name := rules.var2name |> get_value(vname)
            }
        }
    }
    def preVisitAnythingCall(var arguments : dasvector`ptr`Expression) : void {
        
        if (empty(rules.var2exprList)) return
        let nargs = arguments |> length
        if (nargs == 0) return
        for (ai in range(nargs)) {
            let rai = nargs - ai - 1
            assume arg = arguments[rai]
            if (arg is ExprVar) {
                let vname = string((arg as ExprVar).name)
                if (key_exists(rules.var2exprList, vname)) {
                    var new_args : array<Expression?>
                    new_args |> reserve(length(rules.var2exprList[vname]))
                    for (a in rules.var2exprList[vname]) {
                        new_args |> push(clone_expression(a))
                    }
                    new_args |> reverse
                    arguments |> erase(rai)
                    for (na in new_args) {
                        arguments |> emplace(na, rai)
                    }
                }
            }
        }
    }
    def override preVisitExprLooksLikeCall(var expr : ExprLooksLikeCall?) : void {
        
        let cname = string(expr.name)
        if (rules.call2name |> key_exists(cname)) {
            expr.name := rules.call2name |> get_value(cname)
        }
        preVisitAnythingCall(expr.arguments)
    }
    def override preVisitExprCall(var expr : ExprCall?) : void {
        
        let cname = string(expr.name)
        if (rules.call2name |> key_exists(cname)) {
            expr.name := rules.call2name |> get_value(cname)
        }
        preVisitAnythingCall(expr.arguments)
    }
    def override preVisitExprAddr(var expr : ExprAddr?) : void {
        
        let cname = string(expr.target)
        if (rules.call2name |> key_exists(cname)) {
            expr.target := rules.call2name |> get_value(cname)
        }
    }
    def override preVisitExprMakeArray(var expr : ExprMakeArray?) : void {
        
        preVisitAnythingCall(expr.values)
    }
}

def visit_expression(var expr : Expression?&; var adapter : VisitorAdapter?) {
    
    var newExpr = expr |> visit(adapter)
    expr = newExpr
}

def apply_template(var rules : Template; at : LineInfo; var expr : Expression?; forceAt : bool = true) : Expression? {
    
    var astVisitor = new TemplateVisitor(unsafe(addr(rules)))
    make_visitor(*astVisitor) $(astVisitorAdapter) {
        visit_expression(expr, astVisitorAdapter)
    }
    if (forceAt) {
        expr |> force_at(at)
    }
    unsafe {
        delete astVisitor
    }
    return expr
}

def private visit_type(var typ : TypeDeclPtr&; var adapter : VisitorAdapter?) {
    
    var newType <- typ |> visit(adapter)
    if (typ != newType) {
        typ := null
    }
    typ <- newType
}

[unused_argument(at)]
def apply_template(var rules : Template; at : LineInfo; var typ : TypeDecl?; forceAt : bool = true) : TypeDeclPtr {
    
    var astVisitor = new TemplateVisitor(unsafe(addr(rules)))
    make_visitor(*astVisitor) $(astVisitorAdapter) {
        visit_type(typ, astVisitorAdapter)
    }
    unsafe {
        delete astVisitor
    }
    return <- typ
}

def unquote_block(expr : Expression?) : ExprBlock? {
    
    assert(expr is ExprMakeBlock)
    unsafe {
        let mkb = reinterpret<ExprMakeBlock?>(expr)
        let blk = mkb._block
        return reinterpret<ExprBlock?>(blk)
    }
}

def move_unquote_block(var expr : Expression?&) : ExprBlock? {
    
    assert(expr is ExprMakeBlock)
    unsafe {
        let mkb = reinterpret<ExprMakeBlock?>(expr)
        let blk = mkb._block
        var res = reinterpret<ExprBlock?>(blk)
        return res
    }
}

def make_expression_block(var exprs : array<Expression?>) : ExprBlock? {
    
    var blk = new ExprBlock(uninitialized)
    if (!empty(exprs) && exprs[0] != null) {
        blk.at = exprs[0].at
    }
    for (e in exprs) {
        blk.list |> emplace_new <| clone_to_move(e)
    }
    return blk
}

def make_expression_block(var exprs : dasvector`ptr`Expression) : ExprBlock? {
    
    var blk = new ExprBlock(uninitialized)
    if (!empty(exprs) && exprs[0] != null) {
        blk.at = exprs[0].at
    }
    for (e in exprs) {
        blk.list |> emplace_new <| clone_expression(e)
    }
    return blk
}

def private add_global_var_any(mod : Module?; vname : string; vat : LineInfo; vflag : TypeDeclFlags; var value : Expression?; priv : bool) : bool {
    
    var vvar <- new Variable(at = vat,
        name := vname,
        _type = new TypeDecl(at = vat,
            baseType = Type.autoinfer,
            flags = vflag
        ),
        init = value
    )
    vvar.flags.generated = true
    if (priv) {
        vvar.flags.private_variable = true
    }
    return add_variable(mod, vvar)
}

def add_global_var(mod : Module?; vname : string; vat : LineInfo; var value : Expression?) {
    
    
    
    return add_global_var_any(mod, vname, vat, TypeDeclFlags.removeConstant, value, false)
}

def add_global_var(mod : Module?; vname : string; var typ : TypeDeclPtr; vat : LineInfo; priv : bool; blk : block<(var v : VariablePtr) : void>) {
    
    
    var vvar <- new Variable(at = vat,
        name := vname,
        _type <- typ
    )
    vvar.flags.generated = true
    if (priv) {
        vvar.flags.private_variable = true
    }
    invoke(blk, vvar)
    return add_variable(mod, vvar)
}

def add_global_var(mod : Module?; vname : string; var typ : TypeDeclPtr; vat : LineInfo; priv : bool) {
    
    return add_global_var(mod, vname, typ, vat, priv) $ [unused_argument(v)] (var v) {
        pass
    }
}

def add_global_let(mod : Module?; vname : string; vat : LineInfo; var value : Expression?) {
    
    
    return add_global_var_any(mod, vname, vat, TypeDeclFlags.constant, value, false)
}

def add_global_private_var(mod : Module?; vname : string; vat : LineInfo; var value : Expression?) {
    
    
    return add_global_var_any(mod, vname, vat, TypeDeclFlags.removeConstant, value, true)
}

def add_global_private_let(mod : Module?; vname : string; vat : LineInfo; var value : Expression?) {
    
    
    return add_global_var_any(mod, vname, vat, TypeDeclFlags.constant, value, true)
}

def make_unique_private_name(prefix : string; vat : LineInfo) {
    
    return "{prefix}_{vat.line}_{vat.column}"
}

def apply_template(at : LineInfo; var typ : TypeDecl?&; blk : block<(var rules : Template) : void>) : TypeDeclPtr {
    
    unsafe {
        var rules : Template
        invoke(blk, rules)
        var res <- apply_template(rules, at, typ, true)
        delete rules
        return <- res
    }
}

def apply_template(at : LineInfo; var expr : Expression?&; blk : block<(var rules : Template) : void>) : Expression? {
    
    unsafe {
        var rules : Template
        invoke(blk, rules)
        var res = apply_template(rules, at, expr, true)
        delete rules
        return res
    }
}

def apply_template(var expr : Expression?&; blk : block<(var rules : Template) : void>) : Expression? {
    
    unsafe {
        var rules : Template
        invoke(blk, rules)
        var res = apply_template(rules, expr.at, expr, false)
        delete rules
        return res
    }
}

def clone_and_rename_var(src : Expression?; from_name, to_name : string) : Expression? {
    
    
    
    if (src == null) return null
    var res = clone_expression(src)
    var rules : Template
    rules |> renameVariable(from_name, to_name)
    apply_template(rules, res.at, res)
    return res
}

class private RemoveDerefVisitor : AstVisitor {
    
    vname : string 
    def RemoveDerefVisitor(n : string) {
        
        vname = n
    }
    def override visitExprRef2Value(var expr : ExprRef2Value?) : Expression? {
        
        if (expr.subexpr is ExprVar) {
            let vvar = expr.subexpr as ExprVar
            if ("{vvar.name}" == vname) return clone_expression(expr.subexpr)
        }
        return expr
    }
}

def public remove_deref(varname : string; var expr : Expression?) {
    
    
    var astVisitor = new RemoveDerefVisitor(varname)
    make_visitor(*astVisitor) $(astVisitorAdapter) {
        visit_expression(expr, astVisitorAdapter)
    }
    unsafe {
        delete astVisitor
    }
}

def public bind_block_argument(blk : ExprBlock?; argname : string; var bound : Expression?; at : LineInfo) : Expression? {
    
    
    var body = clone_expression(blk)
    var bblk = body as ExprBlock
    while (!empty(bblk.arguments)) {
        bblk.arguments |> erase(0)
    }
    remove_deref(argname, body)
    var inscope rules : Template
    rules |> replaceVariable(argname, bound)
    return rules |> apply_template(at, body, false)
}

def public add_array_ptr_ref(var a : array<smart_ptr<auto(TT)>>) : array<smart_ptr<TT>> {
    
    var q := a
    return <- q
}

def public add_type_ptr_ref(a : TypeDeclPtr; flags : TypeDeclFlags) : TypeDeclPtr {
    
    
    var q = clone_type(a)
    q.flags |= flags & (
            TypeDeclFlags.ref | TypeDeclFlags.removeRef
        |   TypeDeclFlags.temporary | TypeDeclFlags.removeTemporary
        |   TypeDeclFlags._implicit | TypeDeclFlags.explicitConst
        |   TypeDeclFlags.removeConstant | TypeDeclFlags.removeDim
        )
    return <- q
}

def public enum_class_type(st) {
    
    if (st.baseType == Type.tInt8 || st.baseType == Type.tUInt8) {
        return Type.tEnumeration8
    } elif (st.baseType == Type.tInt16 || st.baseType == Type.tUInt16) {
        return Type.tEnumeration16
    } elif (st.baseType == Type.tInt64 || st.baseType == Type.tUInt64) {
        return Type.tEnumeration64
    } else {
        return Type.tEnumeration
    }
}

def public add_type_ptr_ref(var st : Structure?; flags : TypeDeclFlags) : TypeDeclPtr {
    
    return new TypeDecl(at = st.at, baseType = Type.tStructure, structType = st, flags = flags)
}

def public add_type_ptr_ref(var st : Enumeration?; flags : TypeDeclFlags) : TypeDeclPtr {
    
    return new TypeDecl(at = st.at, baseType = enum_class_type(st), enumType = st, flags = flags)
}

[unused_argument(anything), unused_argument(flags)]
def public add_type_ptr_ref(anything : auto(TT); flags : TypeDeclFlags) : TypeDeclPtr {
    
    concept_assert(false, "$t reification expected type `TypeDeclPtr`, `StructurePtr`, or `Structure?`, but received {typeinfo typename(type<TT>)}")
    var decl : TypeDeclPtr
    return <- decl
}

def private generatedExpr(var expr : Expression?) : Expression? {
    
    expr.genFlags.generated = true
    return expr
}

def private generatedVariable(var svar : VariablePtr) : VariablePtr {
    
    svar.flags.generated = true
    return <- svar
}

def private carry_tag_safe_flags(var node : ExpressionPtr; tag : ExprTag?) {
    if (tag.genFlags.alwaysSafe) { node.genFlags.alwaysSafe = true }
    if (tag.genFlags.userSaidItsSafe) { node.genFlags.userSaidItsSafe = true }
}

class private QRulesVisitor : AstVisitor {
    
    tag_index : int = 0                 
    failed : bool = false               
    @do_not_delete rblock : ExprBlock?  
    def QRulesVisitor(var rb : ExprBlock?) {
        
        rblock = rb
    }
    def visitTD(var typ : TypeDeclPtr&) : void {
        
        var newTyp <- visitTypeDecl(typ)
        if (newTyp != typ) {
            typ := null
        }
        typ <- newTyp
    }
    def override visitTypeDecl(var typ : TypeDeclPtr) : TypeDeclPtr {
        
        if ((typ.baseType == Type.alias) && (typ.flags.isTag)) {
            if (typ.firstType == null || typ.firstType.typeMacroExpr |> length != 1) {
                compiling_program() |> macro_error(typ.at, "unsupported type tag")
                failed = true
                return <- typ
            }
            let new_tag_name = "temp`type`{tag_index++}`{typ.at.line}`{typ.at.column}"
            var ntyp = new TypeDecl(at = typ.at,
                baseType = Type.alias,
                alias := new_tag_name
            )
            ntyp.flags |= typ.flags & ~TypeDeclFlags.isTag
            rblock.list |> emplace_new <| new ExprCall(at = typ.at,
                name := "replaceTypeWithTypeDecl",
                arguments := array<Expression?>(
                    new ExprVar(at = typ.at, name := "rules"),
                    new ExprConstString(at = typ.at, value := new_tag_name) |> generatedExpr(),
                    new ExprCall(at = typ.at, name := "add_type_ptr_ref",
                        arguments := array<Expression?>(
                            clone_expression(typ.firstType.typeMacroExpr[0]),
                            new ExprConstBitfield(at = typ.at, value := ntyp.flags)
                        )
                    )
                )
            )
            return <- ntyp
        }
        if (typ.firstType != null) {
            visitTD(typ.firstType)
        }
        if (typ.secondType != null) {
            visitTD(typ.secondType)
        }
        for (arg in typ.argTypes) {
            visitTD(arg)
        }
        return <- typ
    }
    def override preVisitExprBlockArgument(blk : ExprBlock?; var arg : VariablePtr; lastArg : bool) : void {
        
        if (arg.flags.tag) {
            if (arg.source == null) {
                compiling_program() |> macro_error(arg.at, "argument '{arg.name}' of block must have tag source")
                failed = true
                return
            }
            let new_tag_name = "temp`var`{tag_index++}`{arg.at.line}`{arg.at.column}"
            rblock.list |> emplace_new <| new ExprCall(at = arg.at,
                name := "renameVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = arg.at, name := "rules"),
                    new ExprConstString(at = arg.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(arg.source) |> generatedExpr()
                ))
            arg.name := new_tag_name
            arg.flags ^= VariableFlags.tag
            arg.source := null
        } elif (arg._type.flags.isTag && arg._type.baseType == Type.none) {
            if (arg.init == null) {
                compiling_program() |> macro_error(arg.at, "argument '{arg.name}' of block must have initializer")
                failed = true
                return
            }
            let new_tag_name = "temp`var`{tag_index++}`{arg.at.line}`{arg.at.column}"
            rblock.list |> emplace_new <| new ExprCall(at = arg.at,
                name := "replaceArgumentWithList",
                arguments := array<Expression?>(
                    new ExprVar(at = arg.at, name := "rules"),
                    new ExprConstString(at = arg.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(arg.init) |> generatedExpr()
                ))
            arg.name := new_tag_name
        }
    }
    def override preVisitFunctionArgument(fun : FunctionPtr; var arg : VariablePtr; lastArg : bool) : void {
        
        if (arg.flags.tag) {
            if (arg.source == null) {
                compiling_program() |> macro_error(arg.at, "argument '{arg.name}' of function must have tag source")
                failed = true
                return
            }
            let new_tag_name = "temp`var`{tag_index++}`{arg.at.line}`{arg.at.column}"
            rblock.list |> emplace_new <| new ExprCall(at = arg.at,
                name := "renameVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = arg.at, name := "rules"),
                    new ExprConstString(at = arg.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(arg.source) |> generatedExpr()
                ))
            arg.name := new_tag_name
            arg.flags ^= VariableFlags.tag
            arg.source := null
        } elif (arg._type.flags.isTag && arg._type.baseType == Type.none) {
            if (arg.init == null) {
                compiling_program() |> macro_error(arg.at, "argument '{arg.name}' of function must have initializer")
                failed = true
                return
            }
            let new_tag_name = "temp`var`{tag_index++}`{arg.at.line}`{arg.at.column}"
            rblock.list |> emplace_new <| new ExprCall(at = arg.at,
                name := "replaceArgumentWithList",
                arguments := array<Expression?>(
                    new ExprVar(at = arg.at, name := "rules"),
                    new ExprConstString(at = arg.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(arg.init) |> generatedExpr()
                ))
            arg.name := new_tag_name
        }
    }
    def override preVisitExprLetVariable(expr : ExprLet?; var arg : VariablePtr; lastArg : bool) : void {
        
        if (arg.flags.tag) {
            if (arg.source == null) {
                compiling_program() |> macro_error(arg.at, "variable '{arg.name}' of let must have tag source")
                failed = true
                return
            }
            let new_tag_name = "temp`var`{tag_index++}`{arg.at.line}`{arg.at.column}"
            rblock.list |> emplace_new <| new ExprCall(at = arg.at,
                name := "renameVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = arg.at, name := "rules"),
                    new ExprConstString(at = arg.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(arg.source) |> generatedExpr()
                ))
            arg.name := new_tag_name
            arg.flags ^= VariableFlags.tag
            arg.source := null
        }
    }
    def override preVisitExprFor(var expr : ExprFor?) : void {
        
        for (itn, tag in expr.iterators, expr.iteratorsTags) {
            if (tag != null) {
                let new_tag_name = "temp`var`{tag_index++}`{expr.at.line}`{expr.at.column}"
                rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                    name := "renameVariable",
                    arguments := array<Expression?>(
                        new ExprVar(at = expr.at, name := "rules"),
                        new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                        clone_expression(tag) |> generatedExpr()
                    ))
                itn := new_tag_name
                tag := null
            }
        }
    }
    def override preVisitExprMakeStructField(expr : ExprMakeStruct?; index : int; var decl : MakeFieldDeclPtr; last : bool) : void {
        
        if (decl.tag != null) {
            let new_tag_name = "temp`make`field`{tag_index++}`{expr.at.line}`{expr.at.column}"
            decl.name := new_tag_name
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "renameField",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(decl.tag) |> generatedExpr()
                ))
        }
    }
    def override visitExprTag(var expr : ExprTag?) : Expression? { 
        
        var new_tag_name = ""
        if (expr.name == "c") {
            new_tag_name = "temp`call`{tag_index++}`{expr.at.line}`{expr.at.column}"
        } elif (expr.name == "f") {
            new_tag_name = "temp`field`{tag_index++}`{expr.at.line}`{expr.at.column}"
        } else {
            new_tag_name = "temp`var`{tag_index++}`{expr.at.line}`{expr.at.column}"
        }
        if (expr.name == "v") {
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "replaceVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    new ExprCall(at = expr.at, name := "convert_to_expression",
                        arguments := array<Expression?>(clone_expression(expr.subexpr))
                    )
                ))
        } elif (expr.name == "" || expr.name == "e") {
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "replaceVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    new ExprCall(at = expr.at, name := "add_ptr_ref",
                        arguments := array<Expression?>(clone_expression(expr.subexpr))
                    )
                ))
        } elif (expr.name == "a") {
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "replaceVariableWithList",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(expr.subexpr) |> generatedExpr()
                ))
        } elif (expr.name == "b") {
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "replaceVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    new ExprCall(at = expr.at, name := "make_expression_block", arguments := array<Expression?>(clone_expression(expr.subexpr)))
                ))
        } elif (expr.name == "i") {
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "renameVariable",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(expr.subexpr) |> generatedExpr()
                ))
            if (expr.value != null) {
                if (expr.value is ExprLet) {
                    (expr.value as ExprLet).variables[0].name := new_tag_name
                    return clone_expression(expr.value)
                } elif (expr.value is ExprAddr) {
                    (expr.value as ExprAddr).target := new_tag_name
                    return clone_expression(expr.value)
                } else {
                    compiling_program() |> macro_error(expr.at, "unexpected $i(name)({expr.value.__rtti})")
                    failed = true
                    return expr
                }
            }
        } elif (expr.name == "f") {
            rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                name := "renameField",
                arguments := array<Expression?>(
                    new ExprVar(at = expr.at, name := "rules"),
                    new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                    clone_expression(expr.subexpr) |> generatedExpr()
                ))
            var fexpr = clone_expression(expr.value)
            if (fexpr is ExprField) {
                (fexpr as ExprField).name := new_tag_name
            } elif (fexpr is ExprSafeField) {
                (fexpr as ExprSafeField).name := new_tag_name
            } elif (fexpr is ExprAsVariant) {
                (fexpr as ExprAsVariant).name := new_tag_name
            } elif (fexpr is ExprSafeAsVariant) {
                (fexpr as ExprSafeAsVariant).name := new_tag_name
            } elif (fexpr is ExprIsVariant) {
                (fexpr as ExprIsVariant).name := new_tag_name
            } else {
                compiling_program() |> macro_error(expr.at, "unexpected $f(name)({fexpr.__rtti})")
                failed = true
                return expr
            }
            return fexpr
        } elif (expr.name == "c") {
            if (expr.value == null) {
                compiling_program() |> macro_error(expr.at, "expecting $c(name)(...), got null")
                failed = true
            } elif (expr.value is ExprCall) {
                rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                    name := "renameCall",
                    arguments := array<Expression?>(
                        new ExprVar(at = expr.at, name := "rules"),
                        new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                        clone_expression(expr.subexpr) |> generatedExpr()
                    ))
                var ccall = clone_expression(expr.value)
                (ccall as ExprCall).name := new_tag_name
                carry_tag_safe_flags(ccall, expr)
                return ccall
            } elif (expr.value is ExprAddr) {
                rblock.list |> emplace_new <| new ExprCall(at = expr.at,
                    name := "renameCall",
                    arguments := array<Expression?>(
                        new ExprVar(at = expr.at, name := "rules"),
                        new ExprConstString(at = expr.at, value := new_tag_name) |> generatedExpr(),
                        clone_expression(expr.subexpr) |> generatedExpr()
                    ))
                var ccall = clone_expression(expr.value)
                (ccall as ExprAddr).target := new_tag_name
                carry_tag_safe_flags(ccall, expr)
                return ccall
            } else {
                compiling_program() |> macro_error(expr.at, "expecting $c(name)(...), got {expr.value.__rtti}")
                failed = true
            }
        } else {
            compiling_program() |> macro_error(expr.at, "unsupported ExprTag {expr.name}")
            failed = true
        }
        return new ExprVar(at = expr.at, name := new_tag_name)
    }
}

[macro_function]
def private apply_qrules(var expr : Expression?&) : ExprBlock? {
    
    var eblk = new ExprBlock(at = expr.at,
        returnType <- new TypeDecl(at = expr.at, baseType = Type.tVoid),
        arguments := array<VariablePtr>(
            new Variable(at = expr.at, name := "rules", _type <- typeinfo ast_typedecl(type<Template>)) |> generatedVariable()
        ),
        blockFlags = ExprBlockFlags.isClosure
    )
    var astVisitor = new QRulesVisitor(eblk)
    make_visitor(*astVisitor) $(astVisitorAdapter) {
        visit_expression(expr, astVisitorAdapter)
    }
    if (astVisitor.failed) {
        eblk = null
    } else {
        let annot_rules =  (argname = "rules", argvalue = RttiValue(tBool = true))
        eblk |> append_annotation("$", "unused_argument", [ annot_rules ])
    }
    unsafe { delete astVisitor; }
    return eblk
}

[macro_function]
def private apply_function_qrules(var func : FunctionPtr) : ExprBlock? {
    
    var eblk = new ExprBlock(at = func.at,
        returnType <- new TypeDecl(at = func.at, baseType = Type.tVoid),
        arguments := array<VariablePtr>(
            new Variable(at = func.at, name := "rules", _type <- typeinfo ast_typedecl(type<Template>)) |> generatedVariable()
        ),
        blockFlags = ExprBlockFlags.isClosure
    )
    var astVisitor = new QRulesVisitor(eblk)
    make_visitor(*astVisitor) $(astVisitorAdapter) {
        visit(func, astVisitorAdapter)
    }
    if (astVisitor.failed) {
        eblk = null
    } else {
        let annot_rules =  (argname = "rules", argvalue = RttiValue(tBool = true))
        eblk |> append_annotation("$", "unused_argument", [ annot_rules ])
    }
    unsafe { delete astVisitor; }
    return eblk
}

[macro_function]
def private apply_template_qrules(prog : ProgramPtr; var template_structure : Structure?) : ExprBlock? {
    
    var eblk = new ExprBlock(at = template_structure.at,
        returnType <- new TypeDecl(at = template_structure.at, baseType = Type.tVoid),
        arguments := array<VariablePtr>(
            new Variable(at = template_structure.at, name := "rules", _type <- typeinfo ast_typedecl(type<Template>)) |> generatedVariable()
        ),
        blockFlags = ExprBlockFlags.isClosure
    )
    var astVisitor = new QRulesVisitor(eblk)
    make_visitor(*astVisitor) $(astVisitorAdapter) {
        var mod = template_structure._module
        var vis_structure = template_structure
        prog.visit_structure(vis_structure, astVisitorAdapter)
        if (!astVisitor.failed) {
            for_each_function(mod, "", $(func){
                return if (astVisitor.failed)
                if (func.flags.isClassMethod) {
                    if (func.classParent == template_structure) {
                        visit(func, astVisitorAdapter)
                    }
                }
            })
        }
    }

    if (astVisitor.failed) {
        eblk = null
    } else {
        let annot_rules =  (argname = "rules", argvalue = RttiValue(tBool = true))
        eblk |> append_annotation("$", "unused_argument", [ annot_rules ])
    }
    unsafe { delete astVisitor; }
    return eblk
}

def public apply_qmacro(var expr : Expression?; blk : block<(var rules : Template) : void>) : Expression? {
    
    return apply_template(expr, blk)
}

def public apply_qblock(var expr : Expression?; blk : block<(var rules : Template) : void>) : Expression? {
    
    var res = apply_template(expr, blk)
    assert(res is ExprMakeBlock)
    var qblk = move_unquote_block(res)
    qblk.blockFlags ^= ExprBlockFlags.isClosure
    return qblk
}

def public apply_qblock_to_array(var expr : Expression?; blk : block<(var rules : Template) : void>) : array<Expression?> {
    
    var res = apply_template(expr, blk)
    assert(res is ExprMakeBlock)
    var qblk = move_unquote_block(res)
    return <- [for (e in qblk.list); clone_expression(e)]
}

def public apply_qblock_expr(var expr : Expression?; blk : block<(var rules : Template) : void>) : Expression? {
    
    var res = apply_template(expr, blk)
    assert(res is ExprMakeBlock)
    var qblk = move_unquote_block(res)
    assert(qblk.list |> length == 1)
    return clone_to_move(qblk.list[0])
}

[clone(blockExpr)]
def public push_block_list(var stmts : array<Expression?>; var blockExpr : Expression?) {
    
    if (blockExpr == null) return
    assert(blockExpr is ExprBlock, "push_block_list: expected ExprBlock from qmacro_block")
    var blk = blockExpr as ExprBlock
    stmts |> reserve(long_length(stmts) + int64(blk.list |> length))
    for (e in blk.list) {
        stmts |> push(clone_expression(e))
    }
}

def public apply_qtype(var expr : Expression?; blk : block<(var rules : Template) : void>) : TypeDeclPtr {
    
    var res = apply_template(expr, blk)
    assert(res is ExprTypeDecl)
    return clone_type((res as ExprTypeDecl).typeexpr)
}

def public expression_at(var expr : Expression?; at : LineInfo) : Expression? {
    
    expr |> force_at(at)
    return expr
}

class private AstQCallMacro : AstCallMacro {
    
    apply_call = "apply_qmacro" 
    macro_call = "qmacro"       
    def override canVisitArgument(call : ExprCallMacro?; argIndex : int) : bool {
        
        return false
    }
    def override visit(prog : ProgramPtr; mod : Module?; var call : ExprCallMacro?) : Expression? {
        
        if (call.arguments |> length != 1) {
            macro_error(prog, call.at, "expecting 1 argument, {macro_call}(expression)")
            return null
        }
        var qclone = clone_expression(call.arguments[0])
        var qblk = apply_qrules(qclone)
        if (qblk == null) return null
        var acall = new ExprCall(at = call.at,
            name := apply_call,
            arguments := array<Expression?>(
                new ExprQuote(
                    at = call.at,
                    arguments := array<Expression?>(qclone)
                ),
                new ExprMakeBlock(_block = qblk, at = call.at)
            )
        )
        return acall
    }
}

[call_macro(name="qmacro")]
class private QMacro : AstQCallMacro {
    
}

[call_macro(name="qmacro_block")]
class private QBlockMacro : AstQCallMacro {
    
    override apply_call = "apply_qblock"
    override macro_call = "qmacro_block"
}

[call_macro(name="qmacro_block_to_array")]
class private QBlockToArrayMacro : AstQCallMacro {
    
    override apply_call = "apply_qblock_to_array"
    override macro_call = "qmacro_block_to_array"
}

[call_macro(name="qmacro_expr")]
class private QBlockExprMacro : AstQCallMacro {
    
    override apply_call = "apply_qblock_expr"
    override macro_call = "qmacro_expr"
}

[call_macro(name="qmacro_type")]
class private QTypeMacro : AstQCallMacro {
    
    override apply_call = "apply_qtype"
    override macro_call = "qmacro_type"
}

def public apply_qmacro_function(fname : string; var expr : Expression?; blk : block<(var rules : Template) : void>) : FunctionPtr {
    
    var func = new Function(at = expr.at, atDecl = expr.at, name := fname, flags = FunctionFlags.generated)
    var res = apply_template(expr, blk)
    assert(res is ExprMakeBlock)
    var qblk = move_unquote_block(res)
    for (arg in qblk.arguments) {
        func.arguments |> emplace_new <| clone_variable(arg)
    }
    func.result = clone_type(qblk.returnType)
    qblk.arguments |> clear
    qblk.blockFlags ^= ExprBlockFlags.isClosure
    func.body = qblk
    return <- func
}

def public apply_qmacro_method(fname : string; var parent : StructurePtr; var expr : Expression?; blk : block<(var rules : Template) : void>) : FunctionPtr {
    
    var func = apply_qmacro_function(fname, expr, blk)
    func.flags.isClassMethod = true
    func.classParent = parent
    return <- func
}

def public apply_qmacro_variable(vname : string; var expr : Expression?; blk : block<(var rules : Template) : void>) : VariablePtr {
    
    var vvar <- new Variable(at = expr.at, name := vname, flags = VariableFlags.generated)
    var res = apply_template(expr, blk)
    assert(res is ExprTypeDecl)
    vvar._type = clone_type((res as ExprTypeDecl).typeexpr)
    return <- vvar
}

class private AstQNamedMacro : AstCallMacro {
    
    apply_call = "apply_qmacro_function"
    macro_call = "qmacro_function"
    def override canVisitArgument(call : ExprCallMacro?; argIndex : int) : bool {
        
        return argIndex == 0
    }
    def override visit(prog : ProgramPtr; mod : Module?; var call : ExprCallMacro?) : Expression? {
        
        if (call.arguments |> length != 2) {
            macro_error(prog, call.at, "expecting 2 arguments, {macro_call}(name,expression)")
            return null
        }
        if (call.arguments[0]._type == null || !(call.arguments[0]._type.isString)) {
            macro_error(prog, call.at, "expecting function name, {macro_call}(NAME,expression)")
            return null
        }
        var qclone = clone_expression(call.arguments[1])
        var qblk = apply_qrules(qclone)
        if (qblk == null) return null
        return new ExprCall(at = call.at,
            name := apply_call,
            arguments := array<Expression?>(
                clone_expression(call.arguments[0]),
                new ExprQuote(
                    at = call.at,
                    arguments := array<Expression?>(qclone)
                ),
                new ExprMakeBlock(_block = qblk, at = call.at)
            )
        )
    }
}

[call_macro(name="qmacro_function")]
class private AstQFunctionMacro : AstQNamedMacro {
    
}

[call_macro(name="qmacro_variable")]
class private AstQVariableMacro : AstQNamedMacro {
    
    override apply_call = "apply_qmacro_variable"
    override macro_call = "qmacro_variable"
}

class private AstQNamedClassMacro : AstCallMacro {
    
    apply_call = "apply_qmacro_method"
    macro_call = "qmacro_method"
    def override canVisitArgument(call : ExprCallMacro?; argIndex : int) : bool {
        
        return argIndex == 0 || argIndex == 1
    }
    
    def override visit(prog : ProgramPtr; mod : Module?; var call : ExprCallMacro?) : Expression? {
        
        if (call.arguments |> length != 3) {
            macro_error(prog, call.at, "expecting 3 arguments, {macro_call}(name,class,expression)")
            return null
        }
        if (call.arguments[0]._type == null || !(call.arguments[0]._type.isString)) {
            macro_error(prog, call.at, "expecting function name, {macro_call}(NAME,class,expression)")
            return null
        }
        var qclone = clone_expression(call.arguments[2])
        var qblk = apply_qrules(qclone)
        if (qblk == null) return null
        return new ExprCall(at = call.at,
            name := apply_call,
            arguments := array<Expression?>(
                clone_expression(call.arguments[0]),
                clone_expression(call.arguments[1]),
                new ExprQuote(
                    at = call.at,
                    arguments := array<Expression?>(qclone)
                ),
                new ExprMakeBlock(_block = qblk, at = call.at)
            )
        )
    }
}

[call_macro(name="qmacro_method")]
class private AstQMethodMacro : AstQNamedClassMacro {
    
    override apply_call = "apply_qmacro_method"
}

def public apply_qmacro_template_class(instance_name : string; var template_type : TypeDecl?; blk : block<(var rules : Template) : void>) : TypeDeclPtr { 
    
    var mod = compiling_module()
    var template_structure = template_type.structType
    let template_name = string(template_structure.name)
    var instance_structure <- clone_structure(template_structure)
    instance_structure.parent = template_structure.parent
    instance_structure.name := instance_name
    instance_structure.flags.isTemplate = false
    var instance_type = new TypeDecl(at = template_structure.at,
        baseType = Type.tStructure,
        structType = instance_structure
    )
    var method_renames : table<string, string>
    var template_module = template_structure._module
    for_each_function(template_module, "", $(func){
        if (func.classParent == template_structure) {
            let func_name = string(func.name)
            var func_clone_name : string
            if (func_name == "{template_name}'__finalize") {
                func_clone_name = "{instance_name}'__finalize"
            } else {
                var method_name_parts = split(func_name, "`")
                if (method_name_parts[0] == template_name) {
                    method_name_parts[0] = instance_name
                }
                if (length(method_name_parts) == 2) {
                    if (method_name_parts[1] == template_name) {
                        method_name_parts[1] = instance_name
                    } elif (method_name_parts[1] == "clone" || method_name_parts[1] == "finalize" || method_name_parts[1] == "each") {
                        method_name_parts.erase(0)
                    }
                }
                func_clone_name = join(method_name_parts, "`")
            }
            method_renames.insert(func_name, func_clone_name)
        }
    })
    var inscope rules : Template
    invoke(blk, rules)
    rules |> replaceTypeWithTypeDecl(template_name) <| clone_type(instance_type)
    rules |> replaceStructWithTypeDecl(template_structure) <| clone_type(instance_type)
    rules |> renameCall("{template_name}`{template_name}") <| "{instance_name}`{instance_name}"
    for (t_method, i_method in keys(method_renames), values(method_renames)) {
        rules |> renameVariable(t_method, i_method)
        rules |> renameVariable("_::{t_method}", "_::{i_method}")
    }
    for_each_function(template_module, "", $(func){
        if (func.classParent == template_structure) {
            let func_clone_name = method_renames[string(func.name)]
            var func_clone = clone_function(func)
            func_clone.name := func_clone_name
            func_clone.moreFlags.isTemplate = false
            func_clone.classParent = instance_structure
            func_clone.result  = apply_template(rules, func.at, clone_type(func.result))
            if (!empty(rules.blkArg)) {
                let nfargs = func_clone.arguments |> length
                for (ai in range(nfargs)) {
                    let rai = nfargs - ai - 1
                    assume farg = func_clone.arguments[rai]
                    let vname = string(farg.name)
                    if (key_exists(rules.blkArg, vname)) {
                        var new_args : array<VariablePtr>
                        for (a in rules.blkArg[vname]) {
                            new_args |> emplace_new <| new Variable(
                                at = farg.at,
                                name := a.name,
                                _type = clone_type(a._type),
                                init = clone_expression(a.init)
                            )
                        }
                        new_args |> reverse
                        func_clone.arguments |> erase(rai)
                        for (na in new_args) {
                            func_clone.arguments |> emplace(na, rai)
                        }
                    }
                }
                var body_block = func_clone.body as ExprBlock
                if (body_block != null) {
                    body_block.arguments |> clear
                    for (farg in func_clone.arguments) {
                        body_block.arguments |> emplace_new <| new Variable(
                            at = farg.at,
                            name := farg.name,
                            _type = clone_type(farg._type),
                            init = clone_expression(farg.init)
                        )
                    }
                }
            }
            for (arg in func_clone.arguments) {
                arg._type  = apply_template(rules, arg.at, clone_type(arg._type))
            }
            func_clone.body = apply_template(rules, func.at, clone_expression(func.body), false)
            mod |> add_function(func_clone)
        }
    })
    for (fld in instance_structure.fields) {
        fld._type  = apply_template(rules, fld.at, clone_type(fld._type))
        if (fld.init != null) {
            fld.init = apply_template(rules, fld.at, clone_expression(fld.init))
        }
    }
    mod |> add_structure(instance_structure)
    return instance_type
}

[clone(func)]
def public apply_qmacro_template_function(func : FunctionPtr; blk : block<(var rules : Template) : void>) : FunctionPtr {
    
    var inscope rules : Template
    invoke(blk, rules)
    var func_clone = clone_function(func)
    func_clone.moreFlags.isTemplate = false
    func_clone.result  = apply_template(rules, func.at, clone_type(func.result))
    for (arg in func_clone.arguments) {
        arg._type  = apply_template(rules, arg.at, clone_type(arg._type))
    }
    return <- func_clone
}

[call_macro(name="qmacro_template_function")]
class private AstQNamedTemplateFunctionMacro : AstCallMacro {
    
    apply_call = "apply_qmacro_template_function"
    macro_call = "qmacro_template_function"
   
    def override visit(prog : ProgramPtr; mod : Module?; var call : ExprCallMacro?) : Expression? {
        
        if (call.arguments |> length != 1) {
            macro_error(prog, call.at, "expecting {macro_call}(@@TEMPLATE_FUNCTION_NAME)")
            return null
        }
        if (!(call.arguments[0] is ExprAddr)) {
            macro_error(prog, call.at, "expecting @@TEMPLATE_FUNCTION_NAME")
            return null
        }
        var expr_func = call.arguments[0] as ExprAddr
        if (expr_func.func == null) {
            macro_error(prog, call.at, "expecting @@TEMPLATE_FUNCTION_NAME to refer to a function")
            return null
        }
        var qfunc = expr_func.func
        var qblk = apply_function_qrules(qfunc)
        var mod_name = string(expr_func.func._module.name)
        if (mod_name.empty()) {
            mod_name = "_"
        }
        return new ExprCall(at = call.at,
            name := apply_call,
            arguments := array<Expression?>(
                new ExprCall(at = call.at,
                    name := "find_compiling_function_by_mangled_name_hash",
                    arguments := array<Expression?>(
                        new ExprConstString(at = call.at, value := mod_name)
                    ,   new ExprConstUInt64(at = call.at, value := expr_func.func.getMangledNameHash)
                    )
                ),
                new ExprMakeBlock(_block = qblk, at = call.at)
            )
        )
    }
}

[call_macro(name="qmacro_template_class")]
class private AstQNamedTemplateClassMacro : AstCallMacro {
    
    apply_call = "apply_qmacro_template_class"
    macro_call = "qmacro_template_class"
    
    def override visit(prog : ProgramPtr; mod : Module?; var call : ExprCallMacro?) : Expression? {
        
        if (call.arguments |> length != 2) {
            macro_error(prog, call.at, "expecting {macro_call}(NAME,type<TemplateClassOrStructType>)")
            return null
        }
        if (call.arguments[0]._type == null || !(call.arguments[0]._type.isString)) {
            macro_error(prog, call.at, "expecting function name, {macro_call}(NAME,type<TemplateClassOrStructType>)")
            return null
        }
        if (call.arguments[1]._type == null) {
            macro_error(prog, call.at, "expecting type")
            return null
        }
        if (!(call.arguments[1]._type.baseType == Type.tStructure
            && call.arguments[1]._type.structType != null
            && call.arguments[1]._type.structType.flags.isTemplate)) {
            macro_error(prog, call.at, "expecting template structure or class type, {macro_call}(NAME,type<TemplateClassOrStructType>), got {describe(call.arguments[1]._type)} which is {call.arguments[1]._type.baseType}")
            return null
        }
        var qclone = clone_expression(call.arguments[1])
        var qblk = apply_template_qrules(prog, (qclone as ExprTypeDecl).typeexpr.structType)
        if (qblk == null) return null
        return new ExprCall(at = call.at,
            name := apply_call,
            arguments := array<Expression?>(
                clone_expression(call.arguments[0]),
                new ExprTypeInfo(
                    at = call.at,
                    trait := "ast_typedecl",
                    typeexpr <- clone_type(call.arguments[1]._type)
                ),
                new ExprMakeBlock(_block = qblk, at = call.at)
            )
        )
    }
}

def public add_structure_field(var cls : StructurePtr; name : string; var t : TypeDeclPtr; var init : Expression?) {
    
    let fi = length(cls.fields)
    cls.fields |> resize(fi + 1)
    cls.fields[fi].name := name
    cls.fields[fi]._type = t
    cls.fields[fi].init = init
    cls.fields[fi].at = t != null && t.at.fileInfo != null ? t.at : cls.at
    return fi
}

def public make_class(name : string; mod : Module?) {
    
    var st <- new Structure(name := name, flags = bitfield(1))
    unsafe(builtin_ast_make_class_rtti(st))
    var virt_fin = unsafe(builtin_ast_make_class_finalize(st))
    add_function(mod, virt_fin)
    return <- st
}

def public make_class(name : string; var baseClass : Structure?; mod : Module?) {
    
    if (mod == null) {
        panic("expecting module")
    }
    var st <- clone_structure(baseClass)
    st.name := name
    st.parent = baseClass
    unsafe(builtin_ast_make_class_rtti(st))
    var virt_fin = unsafe(builtin_ast_make_class_finalize(st))
    add_function(mod, virt_fin)
    return <- st
}

def public make_class_constructor(cls : StructurePtr; ctor : FunctionPtr) {
    
    if (cls == null) {
        panic("expecting class")
    }
    if (ctor == null) {
        panic("expecting constructor function")
    }
    return unsafe(builtin_ast_make_class_constructor(cls, ctor))
}

def public modify_to_class_member(cls : StructurePtr; fun : FunctionPtr; isExplicit : bool; Constant : bool) {
    
    if (cls == null) {
        panic("expecting class")
    }
    if (fun == null) {
        panic("expecting function")
    }
    unsafe(builtin_ast_modify_to_class_member(fun, cls, isExplicit, Constant))
}
