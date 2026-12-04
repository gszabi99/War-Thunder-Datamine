options gen2
options indenting = 4
options strict_smart_pointers = true

module result shared public

require daslib/templates
require daslib/templates_boost
require daslib/typemacro_boost
require daslib/option public























[template_variant(T, E)]
struct template Result {
    @safe_when_uninitialized err : E
    @safe_when_uninitialized ok : T
}







[template(etype)]
def ok(v : auto(TT); etype : auto(EE)) {
    typedef RT = $Result<TT -const; EE -const>
    static_if (typeinfo can_copy(v)) {
        return <- RT(ok = v)
    } else {
        return <- RT(ok <- clone_to_move(v))
    }
}





[template(etype)]
def move_ok(var v : auto(TT); etype : auto(EE)) {
    typedef RT = $Result<TT -const; EE -const>
    return <- RT(ok <- v)
}







[template(ttype)]
def err(e : auto(EE); ttype : auto(TT)) {
    typedef RT = $Result<TT -const; EE -const>
    static_if (typeinfo can_copy(e)) {
        return <- RT(err = e)
    } else {
        return <- RT(err <- clone_to_move(e))
    }
}





[template(ttype)]
def move_err(var e : auto(EE); ttype : auto(TT)) {
    typedef RT = $Result<TT -const; EE -const>
    return <- RT(err <- e)
}


def is_ok(r : $Result<auto(TT); auto(EE)>) : bool => r is ok


def is_err(r : $Result<auto(TT); auto(EE)>) : bool => r is err


def map(r : $Result<auto(TT); auto(EE)>; f : block<(v : TT) : auto(UU)>) {
    typedef OT = $Result<UU -const; EE -const>
    if (r is err) {
        static_if (typeinfo can_copy(type<EE>)) {
            return <- OT(err = r as err)
        } else {
            return <- OT(err <- clone_to_move(r as err))
        }
    }
    static_if (typeinfo can_copy(type<UU>)) {
        return <- OT(ok = invoke(f, r as ok))
    } else {
        return <- OT(ok <- invoke(f, r as ok))
    }
}


def map_err(r : $Result<auto(TT); auto(EE)>; f : block<(e : EE) : auto(FF)>) {
    typedef OT = $Result<TT -const; FF -const>
    if (r is ok) {
        static_if (typeinfo can_copy(type<TT>)) {
            return <- OT(ok = r as ok)
        } else {
            return <- OT(ok <- clone_to_move(r as ok))
        }
    }
    static_if (typeinfo can_copy(type<FF>)) {
        return <- OT(err = invoke(f, r as err))
    } else {
        return <- OT(err <- invoke(f, r as err))
    }
}


def and_then(r : $Result<auto(TT); auto(EE)>; f : block<(v : TT) : $Result<auto(UU); EE> >) {
    if (r is ok) return <- invoke(f, r as ok)
    typedef OT = $Result<UU -const; EE -const>
    static_if (typeinfo can_copy(type<EE>)) {
        return <- OT(err = r as err)
    } else {
        return <- OT(err <- clone_to_move(r as err))
    }
}


def or_else(r : $Result<auto(TT); auto(EE)>; f : block<(e : EE) : $Result<TT; auto(FF)> >) {
    if (r is err) return <- invoke(f, r as err)
    typedef OT = $Result<TT -const; FF -const>
    static_if (typeinfo can_copy(type<TT>)) {
        return <- OT(ok = r as ok)
    } else {
        return <- OT(ok <- clone_to_move(r as ok))
    }
}


def unwrap(r : $Result<auto(TT); auto(EE)>) : TT {
    if (r is err) {
        panic("unwrap called on err")
    }
    static_if (typeinfo can_copy(type<TT>)) {
        return r as ok
    } else {
        return <- clone_to_move(r as ok)
    }
}






def move_unwrap(var r : $Result<auto(TT); auto(EE)>) : TT {
    if (r is err) {
        panic("move_unwrap called on err")
    }
    typedef RT = $Result<TT -const; EE -const>
    var value <- r as ok
    var empty : RT
    swap(r, empty)
    return <- value
}


def unwrap_or(r : $Result<auto(TT); auto(EE)>; d : TT) : TT {
    static_if (typeinfo can_copy(type<TT>)) {
        return r is ok ? r as ok : d
    } else {
        return <- clone_to_move(r is ok ? r as ok : d)
    }
}


def unwrap_or_else(r : $Result<auto(TT); auto(EE)>; f : block<(e : EE) : TT>) : TT {
    static_if (typeinfo can_copy(type<TT>)) {
        return r is ok ? r as ok : invoke(f, r as err)
    } else {
        return <- clone_to_move(r is ok ? r as ok : invoke(f, r as err))
    }
}


def unwrap_or_default(r : $Result<auto(TT); auto(EE)>) : TT {
    static_if (typeinfo can_copy(type<TT>)) {
        return r is ok ? r as ok : default<TT>
    } else {
        return <- clone_to_move(r is ok ? r as ok : default<TT>)
    }
}


def unwrap_err(r : $Result<auto(TT); auto(EE)>) : EE {
    if (r is ok) {
        panic("unwrap_err called on ok")
    }
    static_if (typeinfo can_copy(type<EE>)) {
        return r as err
    } else {
        return <- clone_to_move(r as err)
    }
}




def move_unwrap_err(var r : $Result<auto(TT); auto(EE)>) : EE {
    if (r is ok) {
        panic("move_unwrap_err called on ok")
    }
    typedef RT = $Result<TT -const; EE -const>
    var error <- r as err
    var value : TT -const
    var fresh <- RT(ok <- value)
    swap(r, fresh)
    return <- error
}



def expect_value(r : $Result<auto(TT); auto(EE)>; msg : string) : TT {
    if (r is err) {
        panic(msg)
    }
    static_if (typeinfo can_copy(type<TT>)) {
        return r as ok
    } else {
        return <- clone_to_move(r as ok)
    }
}


def expect_err(r : $Result<auto(TT); auto(EE)>; msg : string) : EE {
    if (r is ok) {
        panic(msg)
    }
    static_if (typeinfo can_copy(type<EE>)) {
        return r as err
    } else {
        return <- clone_to_move(r as err)
    }
}


def if_ok(r : $Result<auto(TT); auto(EE)>; f : block<(v : TT) : void>) : void {
    if (r is ok) {
        invoke(f, r as ok)
    }
}


def if_err(r : $Result<auto(TT); auto(EE)>; f : block<(e : EE) : void>) : void {
    if (r is err) {
        invoke(f, r as err)
    }
}


def to_option(r : $Result<auto(TT); auto(EE)>) {
    if (r is err) {
        return <- none(type<TT>)
    }
    return <- some(r as ok)
}


def err_to_option(r : $Result<auto(TT); auto(EE)>) {
    if (r is ok) {
        return <- none(type<EE>)
    }
    return <- some(r as err)
}


def operator ??(r : $Result<auto(TT); auto(EE)>; d : TT) : TT {
    static_if (typeinfo can_copy(type<TT>)) {
        return r is ok ? r as ok : d
    } else {
        return <- clone_to_move(r is ok ? r as ok : d)
    }
}


def operator ==(a, b : $Result<auto(TT); auto(EE)> implicit) : bool {
    if ((a is ok) != (b is ok)) return false
    return a is ok ? (a as ok) == (b as ok) : (a as err) == (b as err)
}


def operator ==(r : $Result<auto(TT); auto(EE)>; v : TT) : bool => r is ok && (r as ok) == v

def operator ==(v : auto(TT); r : $Result<TT; auto(EE)>) : bool => r is ok && (r as ok) == v

def operator !=(r : $Result<auto(TT); auto(EE)>; v : TT) : bool => !(r == v)

def operator !=(v : auto(TT); r : $Result<TT; auto(EE)>) : bool => !(r == v)
