options gen2
options indenting = 4

module lint_fixups shared private





require daslib/ast_boost
require daslib/strings_boost
require daslib/cmp
require daslib/lint_config



def public lint_fix_message(text : string; fix : LintFix) : string =>
    fix.line > 0 ? "{text} (fixable: run lint with --fix)" : text


def public lint_fix(at : LineInfo; replacement : string) : LintFix =>
    LintFix(line = int(at.line), column = int(at.column), last_line = int(at.last_line),
            last_column = int(at.last_column), replacement = replacement)



def public lint_range(first, last : LineInfo) : LineInfo {
    var at = first
    at.last_line = last.last_line
    at.last_column = last.last_column
    return at
}


def public lint_span_text(at : LineInfo) : string {
    return build_string() $(var w) {
        for (ln in range(int(at.line), int(at.last_line) + 1)) {
            let line = lint_source_line(at, ln)
            let from = ln == int(at.line) ? int(at.column) : 0
            let to = ln == int(at.last_line) ? int(at.last_column) : length(line)
            w |> write(slice(line, from, to))
            if (ln != int(at.last_line)) {
                w |> write("\n")
            }
        }
    }
}


def public lint_expr_text(e : Expression?) : string =>
    e == null || e.genFlags.generated ? "" : lint_span_text(e.at)



def public lint_has_comment(text : string) : bool => find(text, "//") >= 0 || find(text, "/*") >= 0




def public lint_replace_fix(e : Expression?; replacement : string) : LintFix {
    let text = lint_expr_text(e)
    if (empty(text) || empty(replacement) || lint_has_comment(text)) return LintFix()
    return lint_fix(e.at, replacement)
}



def public lint_span_fix(at : LineInfo; replacement : string) : LintFix {
    if (empty(replacement) || lint_has_comment(lint_span_text(at))) return LintFix()
    return lint_fix(at, replacement)
}



def public lint_call_fix(e : Expression?; name : string; args : array<string>) : LintFix =>
    has_value(args, "") ? LintFix() : lint_replace_fix(e, "{name}({join(args, ", ")})")




def public lint_fix_site_ok(e : Expression?; fn : Function?; generic_safe : bool) : bool =>
    e != null && !e.genFlags.generated && (fn == null || generic_safe || fn.fromGeneric == null)




def public lint_merge_fixes(at : LineInfo; edits : array<LintFix>) : LintFix {
    if (empty(edits)) return LintFix()
    if (length(edits) == 1) return edits[0]
    var sorted := edits
    sort(sorted) <| cmp_by(_.line, _.column)
    for (k in range(length(sorted))) {
        return LintFix() if (sorted[k].line <= 0)
        if (k > 0) {
            let p = sorted[k - 1]
            let q = sorted[k]
            return LintFix() if (q.line < p.last_line
                                 || (q.line == p.last_line && q.column < p.last_column))
        }
    }
    let replacement = build_string() $(var w) {
        for (k in range(length(sorted))) {
            if (k > 0) {
                var gap = at
                gap.line = uint(sorted[k - 1].last_line)
                gap.column = uint(sorted[k - 1].last_column)
                gap.last_line = uint(sorted[k].line)
                gap.last_column = uint(sorted[k].column)
                w |> write(lint_span_text(gap))
            }
            w |> write(sorted[k].replacement)
        }
    }
    let last = sorted |> back()
    return LintFix(line = sorted[0].line, column = sorted[0].column, last_line = last.last_line,
                   last_column = last.last_column, replacement = replacement)
}




def public lint_is_operand(e : Expression?) : bool {
    if (e is ExprCall) {
        let enc = (e as ExprCall).atEnclosure
        return (enc.line == e.at.line && enc.column == e.at.column
                && enc.last_line == e.at.last_line && enc.last_column == e.at.last_column)
    }
    return (e is ExprVar || is_expr_const(e) || e is ExprField || e is ExprSafeField
        || e is ExprSwizzle || e is ExprAt || e is ExprSafeAt || e is ExprStringBuilder)
}



def public lint_operand_text(e : Expression?) : string {
    let text = lint_expr_text(e)
    return empty(text) || lint_is_operand(e) ? text : "({text})"
}


def public lint_indent_of(line : string) : int => length(line) - length(strip_left(line))



def public lint_fills_lines(e : Expression?; one_line : bool) : bool {
    if (empty(lint_expr_text(e)) || (one_line && e.at.line != e.at.last_line)) return false
    let head = slice(lint_source_line(e.at, int(e.at.line)), 0, int(e.at.column))
    let tail = slice(lint_source_line(e.at, int(e.at.last_line)), int(e.at.last_column))
    return empty(strip(head)) && empty(strip(tail))
}



def public lint_token_fix(at : LineInfo; ln, col : int; token, replacement : string) : LintFix {
    if (col < 0
        || slice(lint_source_line(at, ln), col, col + length(token)) != token) return LintFix()
    return LintFix(line = ln, column = col, last_line = ln, last_column = col + length(token),
                   replacement = replacement)
}

class private LintNameVisitor : AstVisitor {
    counts : table<string; int>
    def bump(name : string) : void {
        counts[name] = (counts?[name] ?? 0) + 1
    }
    def override preVisitExprVar(expr : ExprVar?) : void {
        bump(string(expr.name))
    }
    def override preVisitExprCall(expr : ExprCall?) : void {
        bump(string(expr.name))
    }
    def override preVisitExprLetVariable(expr : ExprLet?; arg : VariablePtr;
                                         lastArg : bool) : void {
        bump(string(arg.name))
    }
    def override preVisitExprForVariable(expr : ExprFor?; svar : VariablePtr; last : bool) : void {
        bump(string(svar.name))
    }
    def override preVisitExprBlockArgument(blk : ExprBlock?; arg : VariablePtr;
                                           lastArg : bool) : void {
        bump(string(arg.name))
    }
}



def public lint_name_counts(var e : Expression?) : table<string; int> {
    var astVisitor = new LintNameVisitor()
    if (e != null) {
        make_visitor(*astVisitor) $(adapter) {
            visit(e, adapter)
        }
    }
    var counts <- astVisitor.counts
    unsafe {
        delete astVisitor
    }
    return <- counts
}



def public lint_function_names(var fn : Function?) : table<string> {
    var names : table<string>
    for (arg in fn.arguments) {
        names |> insert(string(arg.name))
    }
    if (fn.classParent != null) {
        for (fld in fn.classParent.fields) {
            names |> insert(string(fld.name))
        }
    }
    for (name in keys(lint_name_counts(fn.body))) {
        names |> insert(name)
    }
    return <- names
}




def public lint_unwritten_arg(call : ExprCall?; k : int) : bool {
    let arg = call.arguments[k]
    if (arg.genFlags.generated) return true
    if (call.func == null || k >= length(call.func.arguments)
        || call.func.arguments[k].init == null) return false
    let at = call.at
    return (arg.at.fileInfo != at.fileInfo || arg.at.line < at.line || arg.at.line > at.last_line
            || (arg.at.line == at.line && arg.at.column <= at.column))
}



def public lint_module_visible(fn : Function?; name : string) : bool {
    if (fn == null || fn._module == null) return false
    let m = find_module(compiling_program(), name)
    return m != null && is_visible_directly(fn._module, m)
}




def public lint_int_literal_as(cast_name : string; value : int64; digits : string) : string {
    let FLOAT_EXACT = 16777216l
    let float_exact = value >= -FLOAT_EXACT && value <= FLOAT_EXACT
    if (cast_name == "float") return float_exact ? "{digits}.0" : ""
    if (cast_name == "double") return "{digits}.0lf"
    if (cast_name == "int64") return "{digits}l"
    if (value < 0l) return ""
    if (cast_name == "uint") return "{digits}u"
    if (cast_name == "uint64") return "{digits}ul"
    if (cast_name == "uint8") return value <= 255l ? "{digits}u8" : ""
    return ""
}

def public lint_has_annotation(annotations; name : string) : bool {
    
    
    for (a in annotations) {
        return true if (a.name == name)
    }
    return false
}
