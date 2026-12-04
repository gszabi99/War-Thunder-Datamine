options gen2
options indenting = 4
options strict_smart_pointers = true

module option shared public

require daslib/templates
require daslib/templates_boost
require daslib/typemacro_boost





















[template_variant(T)]
struct template Option {
    none : void
    @safe_when_uninitialized some : T
}




def some(v : auto(TT)) {
    typedef OT = $Option<TT -const>
    static_if (typeinfo can_copy(v)) {
        return <- OT(some = v)
    } else {
        return <- OT(some <- clone_to_move(v))
    }
}







def move_some(var v : auto(TT)) {
    typedef OT = $Option<TT -const>
    return <- OT(some <- v)
}




[template(t)]
def none(t : auto(TT)) => default<$Option<TT -const> >


def is_some(o : $Option<auto(TT)>) : bool => o is some


def is_none(o : $Option<auto(TT)>) : bool => o is none


def map(o : $Option<auto(TT)>; f : block<(v : TT) : auto(UU)>) {
    typedef UT = $Option<UU -const>
    if (o is none) {
        return <- default<UT>
    }
    static_if (typeinfo can_copy(type<UU>)) {
        return <- UT(some = invoke(f, o as some))
    } else {
        return <- UT(some <- invoke(f, o as some))
    }
}


def and_then(o : $Option<auto(TT)>; f : block<(v : TT) : $Option<auto(UU)> >) {
    if (o is some) return invoke(f, o as some)
    return default<$Option<UU -const> >
}


def filter(o : $Option<auto(TT)>; p : block<(v : TT) : bool>) {
    if (o is some && invoke(p, o as some)) {
        static_if (typeinfo can_copy(o)) {
            return o
        } else {
            return <- clone_to_move(o)
        }
    }
    return default<$Option<TT -const> >
}


def or_else(o : $Option<auto(TT)>; f : block<() : $Option<TT> >) {
    if (o is some) {
        static_if (typeinfo can_copy(o)) {
            return o
        } else {
            return <- clone_to_move(o)
        }
    }
    return invoke(f)
}


def or_value(o : $Option<auto(TT)>; v : TT) {
    if (o is some) {
        static_if (typeinfo can_copy(o)) {
            return o
        } else {
            return <- clone_to_move(o)
        }
    }
    return some(v)
}


def unwrap(o : $Option<auto(TT)>) : TT {
    if (o is none) {
        panic("unwrap called on none")
    }
    static_if (typeinfo can_copy(o as some)) {
        return o as some
    } else {
        return <- clone_to_move(o as some)
    }
}






def move_unwrap(var o : $Option<auto(TT)>) : TT {
    if (o is none) {
        panic("move_unwrap called on none")
    }
    typedef OT = $Option<TT -const>
    var value <- o as some
    var empty : OT
    swap(o, empty)
    return <- value
}


def unwrap_or(o : $Option<auto(TT)>; d : TT) : TT {
    static_if (typeinfo can_copy(d)) {
        return o is some ? o as some : d
    } else {
        return <- clone_to_move(o is some ? o as some : d)
    }
}


def unwrap_or_else(o : $Option<auto(TT)>; f : block<() : TT>) : TT {
    static_if (typeinfo can_copy(o)) {
        return o is some ? o as some : invoke(f)
    } else {
        return <- clone_to_move(o is some ? o as some : invoke(f))
    }
}


def unwrap_or_default(o : $Option<auto(TT)>) : TT {
    static_if (typeinfo can_copy(o)) {
        return o is some ? o as some : default<TT>
    } else {
        return <- clone_to_move(o is some ? o as some : default<TT>)
    }
}



def expect_value(o : $Option<auto(TT)>; msg : string) : TT {
    if (o is none) {
        panic(msg)
    }
    static_if (typeinfo can_copy(o)) {
        return o as some
    } else {
        return <- clone_to_move(o as some)
    }
}


def if_some(o : $Option<auto(TT)>; f : block<(v : TT) : void>) : void {
    if (o is some) {
        invoke(f, o as some)
    }
}


def if_none(o : $Option<auto(TT)>; f : block<() : void>) : void {
    if (o is none) {
        invoke(f)
    }
}


def zip(a : $Option<auto(TT)>; b : $Option<auto(UU)>) {
    typedef ZT = $Option<tuple<TT -const; UU -const> >
    if (a is none || b is none) {
        return <- default<ZT>
    }
    var pair : tuple<TT -const; UU -const>
    static_if (typeinfo can_copy(a)) {
        pair._0 = a as some
    } else {
        pair._0 := a as some
    }
    static_if (typeinfo can_copy(b)) {
        pair._1 = b as some
    } else {
        pair._1 := b as some
    }
    return <- ZT(some <- pair)
}


def operator ??(o : $Option<auto(TT)>; d : TT) : TT {
    static_if (typeinfo can_copy(d)) {
        return o is some ? o as some : d
    } else {
        return <- clone_to_move(o is some ? o as some : d)
    }
}


def operator ==(a, b : $Option<auto(TT)> implicit) : bool {
    if ((a is some) != (b is some)) return false
    return a is none || (a as some) == (b as some)
}


def operator ==(o : $Option<auto(TT)>; v : TT) : bool => o is some && (o as some) == v

def operator ==(v : auto(TT); o : $Option<TT>) : bool => o is some && (o as some) == v

def operator !=(o : $Option<auto(TT)>; v : TT) : bool => !(o == v)

def operator !=(v : auto(TT); o : $Option<TT>) : bool => !(o == v)
