options gen2
options indenting = 4
options strict_smart_pointers = true

module strings_boost shared public










require math
require strings public

def wide(text : string implicit; width : int) {
    
    let extra = width - length(text)
    if (extra > 0) {
        return text + repeat(" ", extra)
    } else {
        return text
    }
}


[temp_string_result]
def join(it; separator : string implicit) {
    
    static_if (!typeinfo is_iterable(it)) {
        concept_assert(false, "can't join non-iterable type")
        return ""
    } else {
        let st = build_string() $(var writer) {
            var skip_first = true
            for (elem in it) {
                if (skip_first) {
                    skip_first = false
                } else {
                    write(writer, separator)
                }
                static_if (typeinfo is_string(it)) {
                    write_char(writer, elem)
                } else {
                    write(writer, elem)
                }
            }
        }
        return st
    }
}

[temp_string_result]
def join(var it : iterator<auto(TT)>; separator : string implicit) {
    
    let st = build_string() $(var writer) {
        var skip_first = true
        for (elem in it) {
            if (skip_first) {
                skip_first = false
            } else {
                write(writer, separator)
            }
            write(writer, elem)
        }
    }
    return st
}

[temp_string_result]
def private join_implement(iterable; separator : string; blk) : string {
    
    let st = build_string() $(var writer) {
        var skip_first = true
        for (elem in iterable) {
            if (skip_first) {
                skip_first = false
            } else {
                write(writer, separator)
            }
            blk |> invoke(writer, elem)
        }
    }
    return st
}

[temp_string_result]
def private join_implement_iterator(var iterable : iterator<auto(TT)>; separator : string; blk) : string {
    let st = build_string() $(var writer) {
        var skip_first = true
        for (elem in iterable) {
            if (skip_first) {
                skip_first = false
            } else {
                write(writer, separator)
            }
            blk |> invoke(writer, elem)
        }
    }
    return st
}

def join(iterable : array<auto(TT)>; separator : string; blk : block<(var writer : StringBuilderWriter; elem : TT) : void>) : string {
    
    return join_implement(iterable, separator, blk)
}

def join(var iterable : iterator<auto(TT)>; separator : string; blk : block<(var writer : StringBuilderWriter; elem : TT) : void>) : string {
    
    return join_implement_iterator(iterable, separator, blk)
}

def join(iterable : auto(TT)[]; separator : string; blk : block<(var writer : StringBuilderWriter; elem : TT) : void>) : string {
    
    return join_implement(iterable, separator, blk)
}

def split(text, delim : string implicit; blk : block< (arg : array<string>#) >) {
    
    builtin_string_split(text, delim, blk)
}

def split(text, delim : string implicit) : array<string> {
    
    var res : array<string>
    builtin_string_split(text, delim) $(arr : array<string>#) : void {
        res := arr
    }
    return <- res
}

def split_by_chars(text, delim : string implicit; blk : block< (arg : array<string>#) >) {
    
    builtin_string_split_by_char(text, delim, blk)
}

def split_by_chars(text, delim : string implicit) : array<string> {
    
    var res : array<string>
    builtin_string_split_by_char(text, delim) $(arr : array<string>#) : void {
        res := arr
    }
    return <- res
}

[generic]
def is_character_at(foo : array<uint8> implicit; idx : int; ch : int) {
    
    return int(foo[idx]) == ch
}

[generic]
def eq(a : string implicit; b : das_string) {
    
    return a == b
}

[generic]
def eq(b : das_string; a : string implicit) {
    
    return b == a
}


def levenshtein_distance(s, t : string implicit) : int {
    
    let sLen = length(s)
    let tLen = length(t)
    var inscope d : array<array<int>>
    d |> resize(sLen + 1)
    for (i in range(sLen + 1)) {
        d[i] |> resize(tLen + 1)
        d[i][0] = i
    }
    for (j in range(tLen + 1)) {
        d[0][j] = j
    }

    for (i in range(1, sLen + 1)) {
        for (j in range(1, tLen + 1)) {
            let substitutionCost = unsafe(character_uat(s, i - 1)) == unsafe(character_uat(t, j - 1)) ? 0 : 1
            d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1)
            d[i][j] = min(d[i][j], d[i - 1][j - 1] + substitutionCost)
        }
    }

    return d[sLen][tLen]
}

def levenshtein_distance_fast(s, t : string implicit) : int {
    
    let sLen = length(s)
    let tLen = length(t)
    var inscope v0 : array<int>
    v0 |> resize(tLen + 1)
    var inscope v1 : array<int>
    v1 |> resize(tLen + 1)
    for (i in range(tLen + 1)) {
        v0[i] = i
    }

    for (i in range(0, sLen)) {
        v1[0] = i + 1
        for (j in range(0, tLen)) {
            let deletionCost = v0[j + 1] + 1
            let insertionCost = v1[j] + 1
            let substitutionCost = v0[j] + (unsafe(character_uat(s, i)) == unsafe(character_uat(t, j)) ? 0 : 1)
            v1[j + 1] = min(deletionCost, insertionCost)
            v1[j + 1] = min(v1[j + 1], substitutionCost)
        }

        swap(v0, v1)
    }

    return v0[tLen]
}

def public jaccard(a : table<string>; b : table<string>) : float {
    
    
    
    if (empty(a) || empty(b)) return 0.0f
    var intersect = 0_l
    for (k in keys(a)) {
        if (key_exists(b, k)) {
            intersect ++
        }
    }
    let unionSize = long_length(a) + long_length(b) - intersect
    return float(intersect) / float(unionSize)
}

def public jaccard(a, b : array<string>) : float {
    
    
    var sa : table<string>
    for (x in a) {
        sa |> insert(x)
    }
    var sb : table<string>
    for (x in b) {
        sb |> insert(x)
    }
    return jaccard(sa, sb)
}

def replace_multiple(source : string; replaces : array<tuple<text : string; replacement : string>>) {
    
    if (empty(source) || empty(replaces)) return source
    
    return build_string() $(writer) {
        var index = 0
        let len = source |> length
        while (index < len) {
            var found = false
            for (replace in replaces) {
                if (source |> starts_with(index, replace.text)) {
                    writer |> write(replace.replacement)
                    index += replace.text |> length
                    found = true
                    break
                }
            }
            if (!found) {
                writer |> write_char(unsafe(source |> character_uat(index)))
                index ++
            }
        }
    }
}

def public contains(str, sub : string | string#) : bool {
    
    return find(str, sub) >= 0
}

def public count(str, sub : string) : int {
    
    
    if (sub |> empty()) return 0
    var n = 0
    var pos = find(str, sub)
    let subLen = sub |> length()
    while (pos >= 0) {
        n ++
        pos = find(str, sub, pos + subLen)
    }
    return n
}

def public last_index_of(str, sub : string) : int {
    
    if (sub |> empty() || str |> empty()) return -1
    var lastPos = -1
    var pos = find(str, sub)
    while (pos >= 0) {
        lastPos = pos
        pos = find(str, sub, pos + 1)
    }
    return lastPos
}

def public last_index_of(str, sub : string; start : int) : int {
    
    if (sub |> empty() || str |> empty()) return -1
    var lastPos = -1
    var pos = find(str, sub)
    while (pos >= 0 && pos < start) {
        lastPos = pos
        pos = find(str, sub, pos + 1)
    }
    return lastPos
}

def public pad_right(str : string; width : int; ch : int = ' ') : string {
    
    
    let l = str |> length()
    if (l >= width) return str
    return build_string() $(writer) {
        writer |> write(str)
        writer |> write_chars(ch, width - l)
    }
}

def public pad_left(str : string; width : int; ch : int = ' ') : string {
    
    
    let l = str |> length()
    if (l >= width) return str
    return build_string() $(writer) {
        writer |> write_chars(ch, width - l)
        writer |> write(str)
    }
}

def public trim_prefix(str, prefix : string) : string {
    
    
    if (str |> starts_with(prefix)) return str |> slice(prefix |> length())
    return str
}

def public trim_suffix(str, suffix : string) : string {
    
    
    if (str |> ends_with(suffix)) return str |> slice(0, (str |> length()) - (suffix |> length()))
    return str
}

def public capitalize(str : string) : string {
    
    
    if (str |> empty()) return str
    let first = first_character(str)
    if (first >= 'a' && first <= 'z') return build_string() $(writer) {  
            writer |> write_char(first - 'a' + 'A')
            if (str |> length() > 1) {
                writer |> write(str |> slice(1))
            }
        }
    return str
}

def public is_null_or_whitespace(str : string) : bool {
    
    if (str |> empty()) return true
    var result = true
    peek_data(str) $(data) {
        for (i in range(length(data))) {
            if (!is_white_space(int(data[i]))) {
                result = false
                return
            }
        }
    }
    return result
}

def public glob_match(pattern, text : string) : bool {
    
    if (empty(pattern)) return empty(text)
    if (empty(text)) {
        unsafe {
            var pp = reinterpret<uint8?>(pattern)
            while (*pp == uint8('*')) {
                pp++
            }
            return *pp == 0u8
        }
    }
    unsafe {
        var pp = reinterpret<uint8?>(pattern)
        var tp = reinterpret<uint8?>(text)
        var star_pp, star_tp : uint8?
        while (*tp != 0u8) {
            if (*pp == uint8('?')) {
                pp++
                tp++
            } elif (*pp == uint8('*')) {
                star_pp = pp
                star_tp = tp
                pp++
            } elif (*pp == *tp) {
                pp++
                tp++
            } elif (star_pp != null) {
                pp = star_pp + 1
                star_tp++
                tp = star_tp
            } else {
                return false
            }
        }
        while (*pp == uint8('*')) {
            pp++
        }
        return *pp == 0u8
    }
}

let public FNV1A_SEED = 0xcbf29ce484222325ul 

def public fnv1a(text : string; seed : uint64 = FNV1A_SEED) : uint64 {
    
    
    
    var h = seed
    peek_data(text) $(d) {
        for (b in d) {
            h = (h ^ uint64(b)) * 0x100000001b3ul
        }
    }
    return h
}
