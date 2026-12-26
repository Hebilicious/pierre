(module
  (import "../emitter.wat")
  (import "@pierre/wat-tools/lexer-state.wat")
  (memory-region $mem.dalariWords 512)
  ;; a word copied for the keyword lookup, which reads 16 bytes from it
  (memory-region $mem.dalariWord 64)
  ;; the state a scan range leaves to the next one of the same run
  (memory-region $mem.dalariState 96)

  (import "@pierre/wat-tools/common.wat")

  ;; Dalari (`.dal`): the reserved words of its specification, grouped by
  ;; what they say about the next token. $hlDalari dispatches on the group.
  (keyword-table $dalariWords $mem.dalariWords $mem.dalariWords+512
    (group ;; 1: a keyword
      "adopt" "and" "asOf" "at" "bound" "ci" "derived" "during" "eventually"
      "exclude" "expects" "forbids" "if" "implies" "in" "kind" "match"
      "motivatedBy" "not" "open" "or" "per" "permits" "requires" "say" "since"
      "spread" "under" "when" "where" "withdraw" "within" "wordings")
    (group ;; 2: the next path is the ID the item declares
      "calendar" "claim" "context" "corpus" "couple" "edition"
      "external" "fn" "machine" "measurement" "migration" "narrative" "norm"
      "override" "page" "priority" "quantity" "query" "question"
      "rule" "term" "text")
    (group "scale")               ;; 3: declares a name, then a block of members
    (group "enum")                ;; 4: a type, then a block of members
    (group "unit")                ;; 5: the next word is a unit
    (group "exists" "forall")     ;; 6: binds the next name
    (group "for")                 ;; 7: binds in `[for`, else names a member
    (group "as")                  ;; 8: the next name is a field
    (group "reading")             ;; 9: a keyword before `.field`
    (group "passage")             ;; 10: a key string, then a raw literal
    (group "false" "true")        ;; 11
    (group "null" "unknown")      ;; 12
    (group "project")             ;; 13: a keyword at the start of an item
    (group "source")              ;; 14: a keyword at the start of an item
    (group "view")                ;; 15: declares a name; begins a member
    (group "expect")              ;; 16: a keyword; begins a member
    (group "axis")                ;; 17: declares an axis and a block of axis member definitions
    (group "on")                  ;; 18: transition header at line start, or property target mid-line
    (group "table")               ;; 19: binds in a prose hole `{table ...}`
    (group "by"))                 ;; 20: sort keyword in a prose hole `{table/for ... by ...}`

  ;; Frames and blocks are stacks of 3-bit kinds in an i64: 21 levels. A
  ;; deeper level is counted but not recorded.
  (const $dalariLevels 21)

  ;; The byte at $p, or 0 at or after the scan boundary. No load passes $end.
  (func $dalariByte (param $p i32) (result i32)
    (if (result i32) (i32.lt_u (local.get $p) (global.get $end))
      (then (i32.load8_u (local.get $p)))
      (else (i32.const 0))))

  (func $dalariIsLetter (param $c i32) (result i32)
    (i32.le_u (i32.sub (i32.or (local.get $c) (i32.const 32)) (i32.const "a")) (i32.const 25)))

  (func $dalariIsLower (param $c i32) (result i32)
    (i32.le_u (i32.sub (local.get $c) (i32.const "a")) (i32.const 25)))

  (func $dalariIsAlnum (param $c i32) (result i32)
    (i32.or (call $dalariIsLetter (local.get $c)) (call $lexIsDigit (local.get $c))))

  (func $dalariIsDigitAt (param $p i32) (result i32)
    (call $lexIsDigit (call $dalariByte (local.get $p))))

  ;; The end of the run of letters and digits at $p.
  (func $dalariWordEnd (param $p i32) (result i32)
    (block $done
      (loop $l
        (br_if $done (i32.eqz (call $dalariIsAlnum (call $dalariByte (local.get $p)))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $l)))
    (local.get $p))

  ;; The end of a dotted path whose first word ends at $p. A segment starts
  ;; with a lowercase letter, or with any letter when $anyCase is set.
  (func $dalariPathEnd (param $p i32) (param $anyCase i32) (result i32)
    (local $c i32)
    (block $done
      (loop $l
        (br_if $done (i32.ne (call $dalariByte (local.get $p)) (i32.const ".")))
        (local.set $c (call $dalariByte (i32.add (local.get $p) (i32.const 1))))
        (br_if $done
          (i32.eqz
            (select
              (call $dalariIsLetter (local.get $c))
              (call $dalariIsLower (local.get $c))
              (local.get $anyCase))))
        (local.set $p (call $dalariWordEnd (i32.add (local.get $p) (i32.const 1))))
        (br $l)))
    (local.get $p))

  ;; The end of a unit from its first letter at $p: atoms joined by `.`, `/`
  ;; or `*`, each with an optional power, `m/s^2`, `km/s/Mpc`, `yr.civil`.
  (func $dalariUnitEnd (param $p i32) (result i32)
    (local $c i32)
    (block $done
      (loop $l
        (local.set $p (call $dalariWordEnd (local.get $p)))
        (if (i32.eq (call $dalariByte (local.get $p)) (i32.const "^"))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.eq (call $dalariByte (local.get $p)) (i32.const "-"))
              (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))
            (block $digits
              (loop $d
                (br_if $digits (i32.eqz (call $dalariIsDigitAt (local.get $p))))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $d)))))
        (local.set $c (call $dalariByte (local.get $p)))
        (br_if $done (i32.eqz (byteset.get "./*" (local.get $c))))
        (br_if $done
          (i32.eqz (call $dalariIsLetter (call $dalariByte (i32.add (local.get $p) (i32.const 1))))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $l)))
    (local.get $p))

  ;; [$lhs, $rhs) is the word of $n bytes (at most 4) packed in $word, as
  ;; `(i32.const "Num")` packs it. Each byte is read inside the scan range.
  (func $dalariIs (param $lhs i32) (param $rhs i32) (param $word i32) (param $n i32) (result i32)
    (local $i i32)
    (if (i32.ne (i32.sub (local.get $rhs) (local.get $lhs)) (local.get $n))
      (then (return (i32.const 0))))
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (if
          (i32.ne
            (call $dalariByte (i32.add (local.get $lhs) (local.get $i)))
            (i32.and (i32.shr_u (local.get $word) (i32.shl (local.get $i) (i32.const 3))) (i32.const 0xff)))
          (then (return (i32.const 0))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $l)))
    (i32.const 1))

  ;; Advance $ptr over blanks and line breaks.
  (func $dalariBlanks
    (local $c i32)
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (global.get $ptr) (global.get $end)))
        (local.set $c (i32.load8_u (global.get $ptr)))
        (br_if $done (i32.eqz (call $lexIsSpace (local.get $c))))
        (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
        (br $l))))

  ;; The next line break at or after $p, or $end.
  (func $dalariLineEnd (param $p i32) (result i32)
    (local $c i32)
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (local.get $p) (global.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (br_if $done (byteset.get "\0a\0d" (local.get $c)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $l)))
    (local.get $p))

  ;; The keyword group of the word [$lhs, $rhs), 0 for a name. The word is
  ;; copied first: the table's lookup reads 16 bytes, which may pass $end.
  ;; Its hash cannot tell `excuses` from `expects`, `export` from `expect`,
  ;; `property` from `priority`, `test` from `text`, or `scope` from `scale`,
  ;; so the first of each pair is matched here.
  (func $dalariWord (param $lhs i32) (param $rhs i32) (result i32)
    (local $n i32)
    (local.set $n (i32.sub (local.get $rhs) (local.get $lhs)))
    (if (i32.gt_u (i32.sub (local.get $n) (i32.const 2)) (i32.const 29))
      (then (return (i32.const 0))))
    (memory.fill (i32.const $mem.dalariWord) (i32.const 0) (i32.const 64))
    (memory.copy (i32.const $mem.dalariWord) (local.get $lhs) (local.get $n))
    (local.set $lhs (i32.const $mem.dalariWord))
    (local.set $rhs (i32.add (i32.const $mem.dalariWord) (local.get $n)))
    (if (i32.eq (local.get $n) (i32.const 4))
      (then
        (if (i32.eq (i32.load (local.get $lhs)) (i32.const "test"))
          (then (return (i32.const 2))))))
    (if (i32.eq (local.get $n) (i32.const 5))
      (then
        (if
          (i32.and
            (i32.eq (i32.load (local.get $lhs)) (i32.const "scop"))
            (i32.eq (i32.load8_u offset=4 (local.get $lhs)) (i32.const "e")))
          (then (return (i32.const 9))))))
    (if (i32.eq (local.get $n) (i32.const 6))
      (then
        (if
          (i32.and
            (i32.eq (i32.load (local.get $lhs)) (i32.const "expo"))
            (i32.eq (i32.load16_u offset=4 (local.get $lhs)) (i32.const "rt")))
          (then (return (i32.const 2))))))
    (if (i32.eq (local.get $n) (i32.const 7))
      (then
        (if
          (i32.and
            (i32.eq (i32.load (local.get $lhs)) (i32.const "excu"))
            (i32.eq (i32.load offset=3 (local.get $lhs)) (i32.const "uses")))
          (then (return (i32.const 1))))))
    (if (i32.eq (local.get $n) (i32.const 8))
      (then
        (if
          (i32.and
            (i32.eq (i32.load (local.get $lhs)) (i32.const "prop"))
            (i32.eq (i32.load offset=4 (local.get $lhs)) (i32.const "erty")))
          (then (return (i32.const 2))))))
    (keyword-table.get $dalariWords (local.get $lhs) (local.get $rhs)))

  ;; A unit follows a number or `Num` ending at $p: one space, then a word
  ;; that starts with a letter and is not a keyword (spec §4.3).
  (func $dalariUnitFollows (param $p i32) (result i32)
    (if (i32.ne (call $dalariByte (local.get $p)) (i32.const 32))
      (then (return (i32.const 0))))
    (local.set $p (i32.add (local.get $p) (i32.const 1)))
    (if (i32.eqz (call $dalariIsLetter (call $dalariByte (local.get $p))))
      (then (return (i32.const 0))))
    (i32.eqz (call $dalariWord (local.get $p) (call $dalariWordEnd (local.get $p)))))

  ;; `:` follows on this line, and is not `::`: the word before it is a key.
  (func $dalariColonFollows (param $p i32) (result i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (if (i32.ne (call $dalariByte (local.get $p)) (i32.const ":"))
      (then (return (i32.const 0))))
    (i32.ne (call $dalariByte (i32.add (local.get $p) (i32.const 1))) (i32.const ":")))

  ;; Only blanks or a comment follow $p on this line.
  (func $dalariLineRestEmpty (param $p i32) (result i32)
    (local $c i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (if (i32.ge_u (local.get $p) (global.get $end))
      (then (return (i32.const 1))))
    (local.set $c (i32.load8_u (local.get $p)))
    (if (byteset.get "\0a\0d" (local.get $c))
      (then (return (i32.const 1))))
    (i32.and
      (i32.eq (local.get $c) (i32.const "/"))
      (i32.eq (call $dalariByte (i32.add (local.get $p) (i32.const 1))) (i32.const "/"))))

  ;; `=` follows on this line, and is not `==` or `=>`: a fact's ID ends here.
  (func $dalariAssignFollows (param $p i32) (result i32)
    (local $c i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (if (i32.ne (call $dalariByte (local.get $p)) (i32.const "="))
      (then (return (i32.const 0))))
    (local.set $c (call $dalariByte (i32.add (local.get $p) (i32.const 1))))
    (i32.and (i32.ne (local.get $c) (i32.const "=")) (i32.ne (local.get $c) (i32.const ">"))))

  (func $dalariTriple (param $p i32) (result i32)
    (if (i32.ne (call $dalariByte (local.get $p)) (i32.const 34))
      (then (return (i32.const 0))))
    (if (i32.ne (call $dalariByte (i32.add (local.get $p) (i32.const 1))) (i32.const 34))
      (then (return (i32.const 0))))
    (i32.eq (call $dalariByte (i32.add (local.get $p) (i32.const 2))) (i32.const 34)))

  ;; Only spaces follow $p up to a line feed: a `"""` there opens a block.
  (func $dalariOpensBlock (param $p i32) (result i32)
    (local $c i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (local.set $c (call $dalariByte (local.get $p)))
    (if (i32.eq (local.get $c) (i32.const 13))
      (then (local.set $c (call $dalariByte (i32.add (local.get $p) (i32.const 1))))))
    (i32.eq (local.get $c) (i32.const 10)))

  ;; At a `{` of prose, $p after it, the matching `}` decides (prose.rs,
  ;; `matching_brace`): 0 a span when `[` directly follows it, 1 a hole, 2 no
  ;; brace (the `{` is text) when the literal ends first. The search stops at
  ;; the end of the line: inline ($inline), the literal ends there too, and a
  ;; block's later lines cannot be read in a line-fed scan, so the `{` opens a
  ;; span there. There is no length limit. `\` skips the next character,
  ;; unless that is a line break or a `"`.
  (func $dalariBrace (param $p i32) (param $inline i32) (result i32)
    (local $depth i32)
    (local $c i32)
    ;; `{for var in Kind ... : body}` opens a for-loop header (frame kind 6) in code mode
    ;; until its top-level `:` switches the frame to prose body (kind 0).
    (local.set $c (call $dalariByte (i32.add (local.get $p) (i32.const 3))))
    (if
      (i32.and
        (call $dalariIs (local.get $p) (i32.add (local.get $p) (i32.const 3)) (i32.const "for") (i32.const 3))
        (byteset.get " \09" (local.get $c)))
      (then (return (i32.const 6))))
    (local.set $depth (i32.const 1))
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (local.get $p) (global.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (br_if $done (byteset.get "\0a\0d" (local.get $c)))
        (if (i32.and (local.get $inline) (call $dalariTriple (local.get $p)))
          (then (return (i32.const 2))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (if (i32.eq (local.get $c) (i32.const 92))
          (then
            (local.set $c (call $dalariByte (local.get $p)))
            (if (i32.and (i32.lt_u (local.get $p) (global.get $end)) (i32.eqz (byteset.get "\0a\0d\22" (local.get $c))))
              (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))
            (br $l)))
        (if (i32.eq (local.get $c) (i32.const "{"))
          (then (local.set $depth (i32.add (local.get $depth) (i32.const 1)))))
        (if (i32.eq (local.get $c) (i32.const "}"))
          (then
            (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
            (if (i32.eqz (local.get $depth))
              (then (return (i32.ne (call $dalariByte (local.get $p)) (i32.const "[")))))))
        (br $l)))
    (select (i32.const 2) (i32.const 0) (local.get $inline)))

  ;; A string from its `"` at $ptr to its closing `"` or the end of its line.
  ;; Escapes (`\"`, `\\`, `\n`, `\u{…}`) are string.escape.
  (func $dalariString
    (local $seg i32)
    (local $c i32)
    (local $e i32)
    (local.set $seg (global.get $ptr))
    (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (global.get $ptr) (global.get $end)))
        (local.set $c (i32.load8_u (global.get $ptr)))
        (br_if $done (byteset.get "\0a\0d" (local.get $c)))
        (if (i32.eq (local.get $c) (i32.const 34))
          (then
            (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
            (br $done)))
        (if (i32.eq (local.get $c) (i32.const 92))
          (then
            (call $emitTok (enum.get $Token.string) (local.get $seg) (global.get $ptr))
            (local.set $e (i32.add (global.get $ptr) (i32.const 1)))
            (if (i32.gt_u (call $dalariByte (local.get $e)) (i32.const 13))
              (then (local.set $e (call $utf8SpanEnd (i32.add (local.get $e) (i32.const 1)) (global.get $end)))))
            (if (i32.eq (call $dalariByte (i32.add (global.get $ptr) (i32.const 1))) (i32.const "u"))
              (then
                (if (i32.eq (call $dalariByte (local.get $e)) (i32.const "{"))
                  (then
                    (local.set $e (i32.add (local.get $e) (i32.const 1)))
                    (block $hex
                      (loop $h
                        (br_if $hex (i32.eqz (call $lexIsHex (call $dalariByte (local.get $e)))))
                        (local.set $e (i32.add (local.get $e) (i32.const 1)))
                        (br $h)))
                    (local.set $e
                      (i32.add (local.get $e) (i32.eq (call $dalariByte (local.get $e)) (i32.const "}"))))))))
            (call $emitTok (enum.get $Token.string.escape) (global.get $ptr) (local.get $e))
            (global.set $ptr (local.get $e))
            (local.set $seg (local.get $e))
            (br $l)))
        (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
        (br $l)))
    (call $emitTok (enum.get $Token.string) (local.get $seg) (global.get $ptr)))

  ;; Advance over the text of a prose literal up to its next markup, escape,
  ;; line end, or `"` in an inline literal ($inline).
  (func $dalariProseText (param $inline i32)
    (local $c i32)
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (global.get $ptr) (global.get $end)))
        (local.set $c (i32.load8_u (global.get $ptr)))
        (br_if $done (byteset.get "{}\5c\0a\0d" (local.get $c)))
        (br_if $done (i32.and (local.get $inline) (i32.eq (local.get $c) (i32.const 34))))
        (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
        (br $l))))

  ;; The kind on top of a stack of $depth levels; -1 when empty, 0 past the
  ;; levels a stack records.
  (func $dalariTop (param $stack i64) (param $depth i32) (result i32)
    (if (i32.eqz (local.get $depth))
      (then (return (i32.const -1))))
    (if (i32.gt_u (local.get $depth) (i32.const $dalariLevels))
      (then (return (i32.const 0))))
    (i32.wrap_i64
      (i64.and
        (i64.shr_u
          (local.get $stack)
          (i64.extend_i32_u (i32.mul (i32.sub (local.get $depth) (i32.const 1)) (i32.const 3))))
        (i64.const 7))))

  ;; The stack with $kind recorded as level $depth + 1, when it fits.
  (func $dalariPush (param $stack i64) (param $depth i32) (param $kind i32) (result i64)
    (if (i32.ge_u (local.get $depth) (i32.const $dalariLevels))
      (then (return (local.get $stack))))
    (i64.or
      (local.get $stack)
      (i64.shl
        (i64.extend_i32_u (local.get $kind))
        (i64.extend_i32_u (i32.mul (local.get $depth) (i32.const 3))))))

  ;; The stack cut to its first $depth levels.
  (func $dalariCut (param $stack i64) (param $depth i32) (result i64)
    (if (i32.ge_u (local.get $depth) (i32.const $dalariLevels))
      (then (return (local.get $stack))))
    (i64.and
      (local.get $stack)
      (i64.sub
        (i64.shl (i64.const 1) (i64.extend_i32_u (i32.mul (local.get $depth) (i32.const 3))))
        (i64.const 1))))

  ;; The level (from 1) of the innermost literal frame, 0 for none.
  (func $dalariLiteralLevel (param $frames i64) (param $depth i32) (result i32)
    (local $kind i32)
    (if (i32.gt_u (local.get $depth) (i32.const $dalariLevels))
      (then (local.set $depth (i32.const $dalariLevels))))
    (block $done
      (loop $l
        (br_if $done (i32.eqz (local.get $depth)))
        (local.set $kind (call $dalariTop (local.get $frames) (local.get $depth)))
        (br_if $done (i32.or (i32.eq (local.get $kind) (i32.const 4)) (i32.eq (local.get $kind) (i32.const 5))))
        (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
        (br $l)))
    (local.get $depth))

  ;; Dalari, the language of `.dal` files (spec §4 to §6). Classes follow
  ;; the Zed grammar, tree-sitter-dalari, and are checked against one corpus.
  ;;
  ;; State between lines and scan ranges:
  ;; $mode: 0 code, 1 inline prose, 2 block prose, 3 block raw literal.
  ;; $frames, $depth: what is open inside prose: 0 a span (its content is
  ;; prose), 1 a hole (code), 2 a `{` in a hole, 3 a tag `[…]`, 4 an inline
  ;; and 5 a block literal opened in a hole.
  ;; $blocks, $blockDepth: the open brackets of code: 1 a block of fields, 2
  ;; of items (`in`), 3 of arms (`match`), 4 of members (enum, scale), 5 `(`,
  ;; 6 `[`, 7 a parameter list. $blockNext: the kind of the next `{`.
  ;; $binding: a quantifier or comprehension waits for its `:`.
  ;; $midLine: a token stands before the cursor on this line.
  ;; $expect, after the token that sets it: 1 the next path is a declared
  ;; ID, 2 the next word is a unit, 3 a parameter, 4 a member, 5 a field,
  ;; 6 a format. $prev: 1 after `[`, 2 after a declared ID, 3 after a type
  ;; that starts an item, 4 after `{` or `,` of code. $passage: 1 after
  ;; `passage`, 2 after its key. $ends: the token before ends an expression,
  ;; so a `.` after it reads a field.
  ;;
  ;; A run that starts past the start of its document and is not a stream
  ;; continues the previous scan range: it loads the state that range saved.
  ;; A range that ends before the input ends stops before its last line when
  ;; that line is not complete, and the next range lexes the line.
  (func $hlDalari
    (local $c i32)
    (local $c2 i32)
    (local $lhs i32)
    (local $gap i32)
    (local $p i32)
    (local $hl i32)
    (local $top i32)
    (local $level i32)
    (local $literal i32)
    (local $group i32)
    (local $start i32)
    (local $block i32)
    (local $wasExpect i32)
    (local $wasPrev i32)
    (local $wasPassage i32)
    (local $wasEnds i32)
    (local $mode i32)
    (local $frames i64)
    (local $depth i32)
    (local $blocks i64)
    (local $blockDepth i32)
    (local $blockNext i32)
    (local $binding i32)
    (local $midLine i32)
    (local $expect i32)
    (local $prev i32)
    (local $passage i32)
    (local $ends i32)
    (local $axisNext i32)
    (local $axisDepth i32)
    (call $lexEmitLeadingContinuation)
    (if
      (i32.and
        (i32.eqz (global.get $streaming))
        (i32.ne (global.get $ptr) (global.get $docStart)))
      (then
        (local.set $mode (i32.load (i32.const $mem.dalariState)))
        (local.set $frames (i64.load offset=8 (i32.const $mem.dalariState)))
        (local.set $depth (i32.load offset=16 (i32.const $mem.dalariState)))
        (local.set $blocks (i64.load offset=24 (i32.const $mem.dalariState)))
        (local.set $blockDepth (i32.load offset=32 (i32.const $mem.dalariState)))
        (local.set $blockNext (i32.load offset=36 (i32.const $mem.dalariState)))
        (local.set $binding (i32.load offset=40 (i32.const $mem.dalariState)))
        (local.set $midLine (i32.load offset=44 (i32.const $mem.dalariState)))
        (local.set $expect (i32.load offset=48 (i32.const $mem.dalariState)))
        (local.set $prev (i32.load offset=52 (i32.const $mem.dalariState)))
        (local.set $passage (i32.load offset=56 (i32.const $mem.dalariState)))
        (local.set $ends (i32.load offset=60 (i32.const $mem.dalariState)))
        (local.set $axisNext (i32.load offset=64 (i32.const $mem.dalariState)))
        (local.set $axisDepth (i32.load offset=68 (i32.const $mem.dalariState)))))
    (block $done
      (loop $next
        (local.set $gap (global.get $ptr))
        (call $dalariBlanks)
        (if (call $lexGapHasBreak (local.get $gap) (global.get $ptr))
          (then
            (local.set $midLine (i32.const 0))
            (local.set $blockNext (i32.const 0))
            (local.set $axisNext (i32.const 0))
            ;; inline literals end with their line, inner ones first
            (block $lines
              (loop $inline
                (br_if $lines (i32.eqz (local.get $mode)))
                (br_if $lines (i32.eq (local.get $mode) (i32.const 3)))
                (local.set $level (call $dalariLiteralLevel (local.get $frames) (local.get $depth)))
                (if (local.get $level)
                  (then
                    (br_if $lines
                      (i32.ne (call $dalariTop (local.get $frames) (local.get $level)) (i32.const 4)))
                    (local.set $depth (i32.sub (local.get $level) (i32.const 1)))
                    (local.set $frames (call $dalariCut (local.get $frames) (local.get $depth)))
                    (local.set $expect (i32.const 0))
                    (br $inline)))
                (br_if $lines (i32.ne (local.get $mode) (i32.const 1)))
                (local.set $mode (i32.const 0))
                (local.set $frames (i64.const 0))
                (local.set $depth (i32.const 0))
                (local.set $expect (i32.const 0))))))
        (call $emitGap (local.get $gap) (global.get $ptr))
        (br_if $done (i32.ge_u (global.get $ptr) (global.get $end)))
        ;; a range cut inside a line leaves the line to the next range
        (if (i32.lt_u (global.get $end) (global.get $eof))
          (then
            (br_if $done
              (i32.ge_u
                (call $dalariLineEnd (global.get $ptr))
                (global.get $end)))))
        (local.set $lhs (global.get $ptr))
        (local.set $c (i32.load8_u (local.get $lhs)))
        (local.set $c2 (call $dalariByte (i32.add (local.get $lhs) (i32.const 1))))
        (local.set $start (i32.eqz (local.get $midLine)))
        (local.set $midLine (i32.const 1))
        (local.set $wasExpect (local.get $expect))
        (local.set $wasPrev (local.get $prev))
        (local.set $wasPassage (local.get $passage))
        (local.set $wasEnds (local.get $ends))
        (local.set $expect (i32.const 0))
        (local.set $prev (i32.const 0))
        (local.set $passage (i32.const 0))
        (local.set $ends (i32.const 0))
        (local.set $block (call $dalariTop (local.get $blocks) (local.get $blockDepth)))
        (global.set $ptr (i32.add (local.get $lhs) (i32.const 1)))
        (block $emit
          ;; the lines of a raw block literal, up to the line that starts with `"""`
          (if (i32.eq (local.get $mode) (i32.const 3))
            (then
              (local.set $hl (enum.get $Token.string))
              (if (i32.and (local.get $start) (call $dalariTriple (local.get $lhs)))
                (then
                  (local.set $mode (i32.const 0))
                  (global.set $ptr (i32.add (local.get $lhs) (i32.const 3)))
                  (br $emit)))
              (global.set $ptr (call $dalariLineEnd (global.get $ptr)))
              (br $emit)))

          (if (local.get $mode)
            (then
              (local.set $top (call $dalariTop (local.get $frames) (local.get $depth)))
              (local.set $level (call $dalariLiteralLevel (local.get $frames) (local.get $depth)))
              ;; 1 inline, 2 block: the innermost literal
              (local.set $literal
                (select
                  (i32.sub (call $dalariTop (local.get $frames) (local.get $level)) (i32.const 3))
                  (local.get $mode)
                  (local.get $level)))
              ;; the closing `"""`: in a block, first on its line; inline, the first one
              (if
                (i32.and
                  (call $dalariTriple (local.get $lhs))
                  (select
                    (local.get $start)
                    (i32.ne (local.get $top) (i32.const 3))
                    (i32.eq (local.get $literal) (i32.const 2))))
                (then
                  (local.set $hl (enum.get $Token.punctuation.special))
                  (global.set $ptr (i32.add (local.get $lhs) (i32.const 3)))
                  ;; a literal opened in a hole returns to the hole
                  (if (local.get $level)
                    (then
                      (local.set $depth (i32.sub (local.get $level) (i32.const 1)))
                      (local.set $frames (call $dalariCut (local.get $frames) (local.get $depth)))
                      (br $emit)))
                  (local.set $mode (i32.const 0))
                  (local.set $frames (i64.const 0))
                  (local.set $depth (i32.const 0))
                  (br $emit)))

              ;; prose: its text, escapes, and the braces of spans and holes
              (if
                (i32.or
                  (i32.le_s (local.get $top) (i32.const 0))
                  (i32.or (i32.eq (local.get $top) (i32.const 4)) (i32.eq (local.get $top) (i32.const 5))))
                (then
                  (local.set $hl (enum.get $Token.punctuation.special))
                  (if (i32.eq (local.get $c) (i32.const "{"))
                    (then
                      (local.set $p
                        (call $dalariBrace (global.get $ptr) (i32.eq (local.get $literal) (i32.const 1))))
                      ;; a brace its literal never closes is text, and so is the rest of
                      ;; the literal (prose.rs, `inlines`)
                      (if (i32.eq (local.get $p) (i32.const 2))
                        (then
                          (local.set $hl (enum.get $Token.primary))
                          (block $rest
                            (loop $l
                              (br_if $rest (i32.ge_u (global.get $ptr) (global.get $end)))
                              (local.set $c (i32.load8_u (global.get $ptr)))
                              (br_if $rest (byteset.get "\0a\0d" (local.get $c)))
                              (br_if $rest (call $dalariTriple (global.get $ptr)))
                              (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
                              (br $l)))
                          (br $emit)))
                      (local.set $frames (call $dalariPush (local.get $frames) (local.get $depth) (local.get $p)))
                      (local.set $depth (i32.add (local.get $depth) (i32.const 1)))
                      (br $emit)))
                  (if (i32.eq (local.get $c) (i32.const "}"))
                    (then
                      ;; it closes a span; outside every span it is text
                      (if (i32.ne (local.get $top) (i32.const 0))
                        (then
                          (local.set $hl (enum.get $Token.primary))
                          (br $emit)))
                      (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
                      (local.set $frames (call $dalariCut (local.get $frames) (local.get $depth)))
                      ;; a span's tag; past the recorded levels it is prose
                      (if
                        (i32.and
                          (i32.eq (local.get $c2) (i32.const "["))
                          (i32.lt_u (local.get $depth) (i32.const $dalariLevels)))
                        (then
                          (local.set $frames (call $dalariPush (local.get $frames) (local.get $depth) (i32.const 3)))
                          (local.set $depth (i32.add (local.get $depth) (i32.const 1)))))
                      (br $emit)))
                  (if (i32.eq (local.get $c) (i32.const 92))
                    (then
                      (local.set $hl (enum.get $Token.string.escape))
                      ;; one character after it, never a line break, nor the first quote of
                      ;; the `"""` that closes an inline literal (lexer.rs, `inline_prose`)
                      (if
                        (i32.and
                          (i32.eq (local.get $literal) (i32.const 1))
                          (call $dalariTriple (i32.add (local.get $lhs) (i32.const 1))))
                        (then (br $emit)))
                      (if (i32.gt_u (local.get $c2) (i32.const 13))
                        (then
                          (global.set $ptr
                            (call $utf8SpanEnd (i32.add (local.get $lhs) (i32.const 2)) (global.get $end)))))
                      (br $emit)))
                  ;; Typst-style `= `..`====== ` heading and `- ` list markers at line start in block prose
                  (if (i32.and (i32.eq (local.get $literal) (i32.const 2)) (local.get $start))
                    (then
                      (if (i32.and (i32.eq (local.get $c) (i32.const "-")) (i32.eq (local.get $c2) (i32.const 32)))
                        (then
                          (local.set $hl (enum.get $Token.punctuation.special))
                          (br $emit)))
                      (if (i32.eq (local.get $c) (i32.const "="))
                        (then
                          (local.set $p (global.get $ptr))
                          (block $eqs
                            (loop $e
                              (br_if $eqs (i32.ne (call $dalariByte (local.get $p)) (i32.const "=")))
                              (local.set $p (i32.add (local.get $p) (i32.const 1)))
                              (br $e)))
                          (if
                            (i32.and
                              (i32.le_u (i32.sub (local.get $p) (local.get $lhs)) (i32.const 6))
                              (i32.eq (call $dalariByte (local.get $p)) (i32.const 32)))
                            (then
                              (local.set $hl (enum.get $Token.punctuation.special))
                              (global.set $ptr (local.get $p))
                              (br $emit)))))))
                  (local.set $hl (enum.get $Token.primary))
                  (call $dalariProseText (i32.eq (local.get $literal) (i32.const 1)))
                  (br $emit)))

              ;; a tag: `[`, `~`, IDs and words are tag; `=`, `at`, strings and numbers keep their class
              (if (i32.eq (local.get $top) (i32.const 3))
                (then
                  (local.set $hl (enum.get $Token.tag))
                  (if (i32.eq (local.get $c) (i32.const "]"))
                    (then
                      (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
                      (local.set $frames (call $dalariCut (local.get $frames) (local.get $depth)))
                      (br $emit)))
                  (if (i32.eq (local.get $c) (i32.const "="))
                    (then
                      (local.set $hl (enum.get $Token.operator))
                      (br $emit)))
                  (if (byteset.get ",:" (local.get $c))
                    (then
                      (local.set $hl (enum.get $Token.punctuation.delimiter))
                      (br $emit)))
                  (if (i32.eq (local.get $c) (i32.const 34))
                    (then
                      (global.set $ptr (local.get $lhs))
                      (call $dalariString)
                      (br $next)))
                  (if (call $lexIsDigit (local.get $c))
                    (then
                      (local.set $hl (enum.get $Token.number))
                      (global.set $ptr (call $dalariWordEnd (local.get $lhs)))
                      (br $emit)))
                  ;; raw triple-quoted literal `r"""..."""`
          (if (i32.and (i32.eq (local.get $c) (i32.const "r")) (call $dalariTriple (i32.add (local.get $lhs) (i32.const 1))))
            (then
              (global.set $ptr (i32.add (local.get $lhs) (i32.const 4)))
              (local.set $hl (enum.get $Token.string))
              (local.set $ends (i32.const 1))
              (if (call $dalariOpensBlock (global.get $ptr))
                (then
                  (local.set $mode (i32.const 3))
                  (br $emit)))
              (block $rawClosed
                (loop $l
                  (br_if $rawClosed (i32.ge_u (global.get $ptr) (global.get $end)))
                  (local.set $c (i32.load8_u (global.get $ptr)))
                  (br_if $rawClosed (byteset.get "\0a\0d" (local.get $c)))
                  (if (call $dalariTriple (global.get $ptr))
                    (then
                      (global.set $ptr (i32.add (global.get $ptr) (i32.const 3)))
                      (br $rawClosed)))
                  (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
                  (br $l)))
              (br $emit)))

          (if (call $dalariIsLetter (local.get $c))
                    (then
                      (local.set $p (call $dalariWordEnd (local.get $lhs)))
                      (global.set $ptr (call $dalariPathEnd (local.get $p) (i32.const 0)))
                      (if
                        (i32.and
                          (i32.eq (i32.sub (local.get $p) (local.get $lhs)) (i32.const 2))
                          (i32.and
                            (i32.eq (local.get $c) (i32.const "a"))
                            (i32.eq (local.get $c2) (i32.const "t"))))
                        (then (local.set $hl (enum.get $Token.keyword))))
                      (br $emit)))
                  (global.set $ptr (call $utf8SpanEnd (global.get $ptr) (global.get $end)))
                  (br $emit)))))

          ;; code: items, members and expressions; also the inside of a hole
          (if (i32.and (i32.eq (local.get $c) (i32.const "/")) (i32.eq (local.get $c2) (i32.const "/")))
            (then
              ;; a comment changes nothing about the tokens around it
              (local.set $midLine (i32.eqz (local.get $start)))
              (local.set $expect (local.get $wasExpect))
              (local.set $prev (local.get $wasPrev))
              (local.set $passage (local.get $wasPassage))
              (local.set $ends (local.get $wasEnds))
              (local.set $hl (enum.get $Token.comment))
              (global.set $ptr (call $dalariLineEnd (local.get $lhs)))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const 34))
            (then
              (if (call $dalariTriple (local.get $lhs))
                (then
                  (global.set $ptr (i32.add (local.get $lhs) (i32.const 3)))
                  (local.set $p (call $dalariOpensBlock (global.get $ptr)))
                  (local.set $hl (enum.get $Token.punctuation.special))
                  ;; in a hole, a literal of its own
                  (if (local.get $mode)
                    (then
                      (local.set $frames
                        (call $dalariPush
                          (local.get $frames)
                          (local.get $depth)
                          (i32.add (i32.const 4) (local.get $p))))
                      (if (i32.lt_u (local.get $depth) (i32.const $dalariLevels))
                        (then (local.set $depth (i32.add (local.get $depth) (i32.const 1)))))
                      (br $emit)))
                  ;; the received text of a passage
                  (if (i32.eq (local.get $wasPassage) (i32.const 2))
                    (then
                      (local.set $hl (enum.get $Token.string))
                      (if (local.get $p)
                        (then
                          (local.set $mode (i32.const 3))
                          (br $emit)))
                      (block $closed
                        (loop $l
                          (br_if $closed (i32.ge_u (global.get $ptr) (global.get $end)))
                          (local.set $c (i32.load8_u (global.get $ptr)))
                          (br_if $closed (byteset.get "\0a\0d" (local.get $c)))
                          (if (call $dalariTriple (global.get $ptr))
                            (then
                              (global.set $ptr (i32.add (global.get $ptr) (i32.const 3)))
                              (br $closed)))
                          (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
                          (br $l)))
                      (br $emit)))
                  ;; A standalone `"""` on its own line in code mode cannot open a block literal
                  ;; (block literals follow an expression opener on the same line); it is a stray
                  ;; closing `"""` from a diff hunk that started mid-prose. Stay in code mode.
                  (if (i32.and (i32.eqz (local.get $mode)) (i32.and (local.get $start) (local.get $p)))
                    (then (br $emit)))
                  ;; a prose literal
                  (local.set $mode (select (i32.const 2) (i32.const 1) (local.get $p)))
                  (br $emit)))
              (global.set $ptr (local.get $lhs))
              (call $dalariString)
              (local.set $ends (i32.const 1))
              (if (i32.eq (local.get $wasPassage) (i32.const 1))
                (then (local.set $passage (i32.const 2))))
              (br $next)))

          (if (call $lexIsDigit (local.get $c))
            (then
              ;; a hole's format may start with digits
              (if (i32.eq (local.get $wasExpect) (i32.const 6))
                (then
                  (local.set $hl (enum.get $Token.attribute))
                  (global.set $ptr (call $dalariWordEnd (local.get $lhs)))
                  (br $emit)))
              (local.set $ends (i32.const 1))
              (local.set $p (local.get $lhs))
              (block $digits
                (loop $d
                  (br_if $digits (i32.eqz (call $dalariIsDigitAt (local.get $p))))
                  (local.set $p (i32.add (local.get $p) (i32.const 1)))
                  (br $d)))
              ;; a date `2027-03-21` or a month `1998-09`; `1000-245` is a subtraction (lexer.rs, `try_date`)
              (if
                (i32.and
                  (i32.eq (i32.sub (local.get $p) (local.get $lhs)) (i32.const 4))
                  (i32.and
                    (i32.eq (call $dalariByte (local.get $p)) (i32.const "-"))
                    (i32.and
                      (call $dalariIsDigitAt (i32.add (local.get $p) (i32.const 1)))
                      (call $dalariIsDigitAt (i32.add (local.get $p) (i32.const 2))))))
                (then
                  (local.set $p (i32.add (local.get $p) (i32.const 3)))
                  (if
                    (i32.and
                      (i32.eq (call $dalariByte (local.get $p)) (i32.const "-"))
                      (i32.and
                        (call $dalariIsDigitAt (i32.add (local.get $p) (i32.const 1)))
                        (call $dalariIsDigitAt (i32.add (local.get $p) (i32.const 2)))))
                    (then
                      (local.set $hl (enum.get $Token.string.special))
                      (global.set $ptr (i32.add (local.get $p) (i32.const 3)))
                      (br $emit)))
                  (if (i32.eqz (call $dalariIsDigitAt (local.get $p)))
                    (then
                      (local.set $hl (enum.get $Token.string.special))
                      (global.set $ptr (local.get $p))
                      (br $emit)))
                  (local.set $p (i32.sub (local.get $p) (i32.const 3)))))
              ;; digits with `_`, a fraction, an exponent
              (block $number
                (loop $d
                  (local.set $c (call $dalariByte (local.get $p)))
                  (if (i32.or (call $lexIsDigit (local.get $c)) (i32.eq (local.get $c) (i32.const "_")))
                    (then
                      (local.set $p (i32.add (local.get $p) (i32.const 1)))
                      (br $d)))
                  (local.set $c2 (call $dalariByte (i32.add (local.get $p) (i32.const 1))))
                  (if (i32.and (i32.eq (local.get $c) (i32.const ".")) (call $lexIsDigit (local.get $c2)))
                    (then
                      (local.set $p (i32.add (local.get $p) (i32.const 1)))
                      (br $d)))
                  (br_if $number (i32.ne (i32.or (local.get $c) (i32.const 32)) (i32.const "e")))
                  ;; $group: 1 when a sign follows the `e`
                  (local.set $group (byteset.get "+-" (local.get $c2)))
                  (if (local.get $group)
                    (then (local.set $c2 (call $dalariByte (i32.add (local.get $p) (i32.const 2))))))
                  (br_if $number (i32.eqz (call $lexIsDigit (local.get $c2))))
                  (local.set $p (i32.add (local.get $p) (i32.add (i32.const 1) (local.get $group))))
                  (br $d)))
              (global.set $ptr (local.get $p))
              (local.set $hl (enum.get $Token.number))
              (if (call $dalariUnitFollows (local.get $p))
                (then (local.set $expect (i32.const 2))))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "@"))
            (then
              ;; a confidence level `@68%`
              (if (call $lexIsDigit (local.get $c2))
                (then
                  (local.set $hl (enum.get $Token.constant.builtin))
                  (block $level
                    (loop $l
                      (local.set $c (call $dalariByte (global.get $ptr)))
                      (br_if $level
                        (i32.eqz (i32.or (call $lexIsDigit (local.get $c)) (byteset.get "._" (local.get $c)))))
                      (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
                      (br $l)))
                  (if (i32.eq (call $dalariByte (global.get $ptr)) (i32.const "%"))
                    (then (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))))
                  (br $emit)))
              ;; a lexicon reference `@a.b`
              (local.set $hl (enum.get $Token.none))
              (br_if $emit (i32.eqz (call $dalariIsLetter (local.get $c2))))
              (local.set $hl (enum.get $Token.string.special.symbol))
              (global.set $ptr
                (call $dalariPathEnd (call $dalariWordEnd (global.get $ptr)) (i32.const 1)))
              (local.set $ends (i32.const 1))
              (br $emit)))

          ;; `±`
          (if (i32.and (i32.eq (local.get $c) (i32.const 0xc2)) (i32.eq (local.get $c2) (i32.const 0xb1)))
            (then
              (local.set $hl (enum.get $Token.constant.builtin))
              (global.set $ptr (i32.add (local.get $lhs) (i32.const 2)))
              (br $emit)))

          ;; raw triple-quoted literal `r"""..."""`
          (if (i32.and (i32.eq (local.get $c) (i32.const "r")) (call $dalariTriple (i32.add (local.get $lhs) (i32.const 1))))
            (then
              (global.set $ptr (i32.add (local.get $lhs) (i32.const 4)))
              (local.set $hl (enum.get $Token.string))
              (local.set $ends (i32.const 1))
              (if (call $dalariOpensBlock (global.get $ptr))
                (then
                  (local.set $mode (i32.const 3))
                  (br $emit)))
              (block $rawClosed
                (loop $l
                  (br_if $rawClosed (i32.ge_u (global.get $ptr) (global.get $end)))
                  (local.set $c (i32.load8_u (global.get $ptr)))
                  (br_if $rawClosed (byteset.get "\0a\0d" (local.get $c)))
                  (if (call $dalariTriple (global.get $ptr))
                    (then
                      (global.set $ptr (i32.add (global.get $ptr) (i32.const 3)))
                      (br $rawClosed)))
                  (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
                  (br $l)))
              (br $emit)))

          (if (call $dalariIsLetter (local.get $c))
            (then
              (local.set $p (call $dalariWordEnd (local.get $lhs)))
              (global.set $ptr (local.get $p))
              (local.set $ends (i32.const 1))
              ;; a unit after a number, `Num`, `Int` or `unit`
              (if (i32.eq (local.get $wasExpect) (i32.const 2))
                (then
                  (local.set $hl (enum.get $Token.type.builtin))
                  (global.set $ptr (call $dalariUnitEnd (local.get $lhs)))
                  (br $emit)))
              (if (i32.eq (local.get $wasExpect) (i32.const 6))
                (then
                  (local.set $hl (enum.get $Token.attribute))
                  (br $emit)))
              ;; a type name; `Num` and `Int` may take a unit
              (if (i32.eqz (call $dalariIsLower (local.get $c)))
                (then
                  (local.set $hl (enum.get $Token.type))
                  (if
                    (i32.or
                      (call $dalariIs (local.get $lhs) (local.get $p) (i32.const "Num") (i32.const 3))
                      (call $dalariIs (local.get $lhs) (local.get $p) (i32.const "Int") (i32.const 3)))
                    (then
                      (if (call $dalariUnitFollows (local.get $p))
                        (then
                          (local.set $expect (i32.const 2))
                          (br $emit)))))
                  ;; `Rite rites.vow { … }`: the path after it is the entity's ID
                  (if (i32.and (local.get $start) (i32.eqz (local.get $mode)))
                    (then (local.set $prev (i32.const 3))))
                  (br $emit)))
              (local.set $group (call $dalariWord (local.get $lhs) (local.get $p)))
              (local.set $c2 (call $dalariPathEnd (local.get $p) (i32.const 0)))
              ;; a field's key, a parameter, or a named member before `:`
              (if
                (i32.and
                  (i32.eqz (local.get $binding))
                  (call $dalariColonFollows (local.get $c2)))
                (then
                  (global.set $ptr (local.get $c2))
                  (local.set $hl
                    (select
                      (enum.get $Token.enum)
                      (select
                        (enum.get $Token.variable.parameter)
                        (enum.get $Token.property)
                        (i32.eq (local.get $block) (i32.const 7)))
                      (i32.eq (local.get $block) (i32.const 4))))
                  (br $emit)))
              ;; axis member definition inside `axis <name> { ... }`
              (if
                (i32.and
                  (i32.eqz (local.get $mode))
                  (i32.and
                    (i32.ne (local.get $axisDepth) (i32.const 0))
                    (i32.eq (local.get $blockDepth) (local.get $axisDepth))))
                (then
                  (local.set $hl (enum.get $Token.function.definition))
                  (br $emit)))
              ;; a key whose `:` is on a later line: the word begins a member of a
              ;; block of fields, and only a comment follows it on its line
              (if
                (i32.and
                  (i32.and
                    (i32.eqz (local.get $mode))
                    (i32.eq (local.get $block) (i32.const 1)))
                  (i32.and
                    (i32.or
                      (i32.eq (local.get $wasPrev) (i32.const 4))
                      (i32.and (local.get $start) (local.get $wasEnds)))
                    (i32.and
                      (i32.ne (local.get $group) (i32.const 10))
                      (i32.and
                        (i32.ge_u (i32.sub (local.get $group) (i32.const 15)) (i32.const 2))
                        (call $dalariLineRestEmpty (local.get $c2))))))
                (then
                  (global.set $ptr (local.get $c2))
                  (local.set $hl (enum.get $Token.property))
                  (br $emit)))
              (if (i32.eq (local.get $wasExpect) (i32.const 5))
                (then
                  (local.set $hl (enum.get $Token.property))
                  (br $emit)))
              (if (i32.eq (local.get $wasExpect) (i32.const 3))
                (then
                  (local.set $hl (enum.get $Token.variable.parameter))
                  (br $emit)))
              (if (i32.eq (local.get $wasExpect) (i32.const 4))
                (then
                  (local.set $hl (enum.get $Token.enum))
                  (br $emit)))
              (if (i32.and (i32.eqz (local.get $mode)) (i32.eq (local.get $block) (i32.const 4)))
                (then
                  (local.set $hl (enum.get $Token.enum))
                  (br $emit)))
              (if
                (i32.and
                  (i32.and (i32.ne (local.get $group) (i32.const 0)) (i32.ne (local.get $wasExpect) (i32.const 1)))
                  (i32.or (i32.lt_u (local.get $group) (i32.const 19)) (i32.ne (local.get $mode) (i32.const 0))))
                (then
                  (local.set $ends (i32.const 0))
                  (local.set $hl (enum.get $Token.keyword))
                  (block $word
                    (block $on
                      (block $axis
                        (block $source
                          (block $project
                            (block $unknown
                              (block $boolean
                                (block $passage
                                  (block $field
                                    (block $as
                                      (block $for
                                        (block $binds
                                          (block $unit
                                            (block $enum
                                              (block $scale
                                                (block $declares
                                                  (br_table
                                                    $word $word $declares $scale $enum $unit $binds $for
                                                    $as $field $passage $boolean $unknown $project $source
                                                    $declares $word $axis $on $binds $word
                                                    $word
                                                    (local.get $group)))
                                                ;; $declares
                                                (local.set $expect (i32.const 1))
                                                (br $emit))
                                              ;; $scale
                                              (local.set $expect (i32.const 1))
                                              (local.set $blockNext (i32.const 4))
                                              (br $emit))
                                            ;; $enum
                                            (local.set $blockNext (i32.const 4))
                                            (br $emit))
                                          ;; $unit
                                          (local.set $expect (i32.const 2))
                                          (br $emit))
                                        ;; $binds
                                        (local.set $expect (i32.const 3))
                                        (local.set $binding (i32.const 1))
                                        (br $emit))
                                      ;; $for: `[for x in …: …]` and `{for x in …: …}` bind; `requires(…) for validity` names a member
                                      (if
                                        (i32.or
                                          (i32.eq (local.get $wasPrev) (i32.const 1))
                                          (i32.and
                                            (i32.ne (local.get $mode) (i32.const 0))
                                            (i32.eq (call $dalariTop (local.get $frames) (local.get $depth)) (i32.const 6))))
                                        (then
                                          (local.set $expect (i32.const 3))
                                          (local.set $binding (i32.const 1)))
                                        (else (local.set $expect (i32.const 4))))
                                      (br $emit))
                                    ;; $as
                                    (local.set $expect (i32.const 5))
                                    (br $emit))
                                  ;; $field: `reading.asOf`
                                  (if (i32.eq (call $dalariByte (local.get $p)) (i32.const "."))
                                    (then
                                      (local.set $ends (i32.const 1))
                                      (br $emit)))
                                  (local.set $hl (enum.get $Token.variable))
                                  (local.set $ends (i32.const 1))
                                  (br $emit))
                                ;; $passage
                                (local.set $passage (i32.const 1))
                                (br $emit))
                              ;; $boolean
                              (local.set $hl (enum.get $Token.boolean))
                              (local.set $ends (i32.const 1))
                              (br $emit))
                            ;; $unknown
                            (local.set $hl (enum.get $Token.constant))
                            (local.set $ends (i32.const 1))
                            (br $emit))
                          ;; $project: a keyword where it begins an item, else a value
                          (if (i32.eqz (i32.and (local.get $start) (i32.eqz (local.get $mode))))
                            (then
                              (local.set $hl (enum.get $Token.constant))
                              (local.set $ends (i32.const 1))))
                          (br $emit))
                        ;; $source
                        (if (i32.and (local.get $start) (i32.eqz (local.get $mode)))
                          (then (local.set $expect (i32.const 1)))
                          (else
                            (local.set $hl (enum.get $Token.constant))
                            (local.set $ends (i32.const 1))))
                        (br $emit))
                      ;; $axis
                      (local.set $expect (i32.const 1))
                      (local.set $axisNext (i32.const 1))
                      (br $emit))
                    ;; $on: `on tick(...)` at line start declares transition; `property p on m` mid-line references m
                    (if (i32.and (local.get $start) (i32.eqz (local.get $mode)))
                      (then (local.set $expect (i32.const 1))))
                    (br $emit))
                  ;; $word: `in` at the start of an item opens a block of items, `match` one of arms
                  (if
                    (i32.and
                      (call $dalariIs (local.get $lhs) (i32.sub (local.get $p) (i32.const 1)) (i32.const "matc") (i32.const 4))
                      (i32.eq (call $dalariByte (i32.add (local.get $lhs) (i32.const 4))) (i32.const "h")))
                    (then (local.set $blockNext (i32.const 3))))
                  (if
                    (i32.and
                      (i32.and (local.get $start) (i32.eqz (local.get $mode)))
                      (call $dalariIs (local.get $lhs) (local.get $p) (i32.const "in") (i32.const 2)))
                    (then (local.set $blockNext (i32.const 2))))
                  (br $emit)))
              ;; a path: a declared ID, or a reference
              (global.set $ptr (local.get $c2))
              (local.set $hl (enum.get $Token.variable))
              (if
                (i32.or
                  (i32.or
                    (i32.eq (local.get $wasExpect) (i32.const 1))
                    (i32.eq (local.get $wasPrev) (i32.const 3)))
                  (i32.and
                    (i32.and (local.get $start) (i32.eqz (local.get $mode)))
                    (call $dalariAssignFollows (local.get $c2))))
                (then
                  (local.set $hl (enum.get $Token.function.definition))
                  (local.set $prev (i32.const 2))))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "."))
            (then
              (if (i32.eq (local.get $c2) (i32.const "."))
                (then
                  (local.set $hl (enum.get $Token.operator))
                  (global.set $ptr (i32.add (local.get $lhs) (i32.const 2)))
                  (br $emit)))
              (local.set $hl (enum.get $Token.punctuation.delimiter))
              ;; after a value, `.` reads a field, also across spaces
              (if (local.get $wasEnds)
                (then
                  (local.set $expect (i32.const 5))
                  (br $emit)))
              ;; a member `.absolute`
              (if (call $dalariIsLower (local.get $c2))
                (then
                  (local.set $hl (enum.get $Token.enum))
                  (global.set $ptr (call $dalariWordEnd (global.get $ptr)))
                  (local.set $ends (i32.const 1))))
              (br $emit)))

          (if (i32.and (i32.eq (local.get $c) (i32.const "_")) (i32.eqz (call $dalariIsAlnum (local.get $c2))))
            (then
              (local.set $hl (enum.get $Token.constant))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "{"))
            (then
              (local.set $hl (enum.get $Token.punctuation.bracket))
              (if (local.get $mode)
                (then
                  (local.set $frames (call $dalariPush (local.get $frames) (local.get $depth) (i32.const 2)))
                  (local.set $depth (i32.add (local.get $depth) (i32.const 1)))
                  (br $emit)))
              (local.set $blocks
                (call $dalariPush
                  (local.get $blocks)
                  (local.get $blockDepth)
                  (select (local.get $blockNext) (i32.const 1) (local.get $blockNext))))
              (local.set $blockDepth (i32.add (local.get $blockDepth) (i32.const 1)))
              (if (local.get $axisNext)
                (then
                  (local.set $axisDepth (local.get $blockDepth))
                  (local.set $axisNext (i32.const 0))))
              (local.set $blockNext (i32.const 0))
              (local.set $prev (i32.const 4))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "}"))
            (then
              (local.set $hl (enum.get $Token.punctuation.bracket))
              (local.set $ends (i32.const 1))
              (if (local.get $mode)
                (then
                  ;; the end of a hole is markup
                  (local.set $top (call $dalariTop (local.get $frames) (local.get $depth)))
                  (if (i32.eq (local.get $top) (i32.const 1))
                    (then (local.set $hl (enum.get $Token.punctuation.special))))
                  (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
                  (local.set $frames (call $dalariCut (local.get $frames) (local.get $depth)))
                  (br $emit)))
              (if (local.get $blockDepth)
                (then
                  (if (i32.eq (local.get $blockDepth) (local.get $axisDepth))
                    (then (local.set $axisDepth (i32.const 0))))
                  (local.set $blockDepth (i32.sub (local.get $blockDepth) (i32.const 1)))
                  (local.set $blocks (call $dalariCut (local.get $blocks) (local.get $blockDepth)))))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "~"))
            (then
              (local.set $hl (enum.get $Token.punctuation.special))
              (if (local.get $mode)
                (then (local.set $expect (i32.const 6))))
              (br $emit)))

          (if (byteset.get "()[]" (local.get $c))
            (then
              (local.set $hl (enum.get $Token.punctuation.bracket))
              (if (byteset.get "([" (local.get $c))
                (then
                  (if (i32.eq (local.get $c) (i32.const "["))
                    (then (local.set $prev (i32.const 1))))
                  (if (i32.eqz (local.get $mode))
                    (then
                      (local.set $blocks
                        (call $dalariPush
                          (local.get $blocks)
                          (local.get $blockDepth)
                          (select
                            (i32.const 6)
                            (select (i32.const 7) (i32.const 5) (i32.eq (local.get $wasPrev) (i32.const 2)))
                            (i32.eq (local.get $c) (i32.const "[")))))
                      (local.set $blockDepth (i32.add (local.get $blockDepth) (i32.const 1)))))
                  (br $emit)))
              (local.set $ends (i32.const 1))
              (if (i32.and (i32.eqz (local.get $mode)) (i32.ne (local.get $blockDepth) (i32.const 0)))
                (then
                  (local.set $blockDepth (i32.sub (local.get $blockDepth) (i32.const 1)))
                  (local.set $blocks (call $dalariCut (local.get $blocks) (local.get $blockDepth)))))
              (br $emit)))

          (if (byteset.get ",:" (local.get $c))
            (then
              (local.set $hl (enum.get $Token.punctuation.delimiter))
              (if (i32.eq (local.get $c) (i32.const ","))
                (then (local.set $prev (i32.const 4))))
              (if (i32.eq (local.get $c) (i32.const ":"))
                (then
                  (local.set $binding (i32.const 0))
                  (if
                    (i32.and
                      (i32.ne (local.get $mode) (i32.const 0))
                      (i32.eq (call $dalariTop (local.get $frames) (local.get $depth)) (i32.const 6)))
                    (then
                      (local.set $hl (enum.get $Token.punctuation.special))
                      (local.set $frames (call $dalariCut (local.get $frames) (i32.sub (local.get $depth) (i32.const 1))))
                      (local.set $frames (call $dalariPush (local.get $frames) (i32.sub (local.get $depth) (i32.const 1)) (i32.const 0)))))))
              (br $emit)))

          (if (byteset.get "=!<>+-*/&|?" (local.get $c))
            (then
              (local.set $hl (enum.get $Token.operator))
              ;; `==`, `!=`, `<=`, `>=`, `=>`, `->`
              (if
                (i32.or
                  (i32.and (byteset.get "=!<>" (local.get $c)) (i32.eq (local.get $c2) (i32.const "=")))
                  (i32.and (byteset.get "=-" (local.get $c)) (i32.eq (local.get $c2) (i32.const ">"))))
                (then (global.set $ptr (i32.add (local.get $lhs) (i32.const 2)))))
              (br $emit)))

          (local.set $hl (enum.get $Token.none))
          (global.set $ptr (call $utf8SpanEnd (global.get $ptr) (global.get $end))))
        (call $emitTok (local.get $hl) (local.get $lhs) (global.get $ptr))
        (br $next)))
    (if (i32.eqz (global.get $streaming))
      (then
        (i32.store (i32.const $mem.dalariState) (local.get $mode))
        (i64.store offset=8 (i32.const $mem.dalariState) (local.get $frames))
        (i32.store offset=16 (i32.const $mem.dalariState) (local.get $depth))
        (i64.store offset=24 (i32.const $mem.dalariState) (local.get $blocks))
        (i32.store offset=32 (i32.const $mem.dalariState) (local.get $blockDepth))
        (i32.store offset=36 (i32.const $mem.dalariState) (local.get $blockNext))
        (i32.store offset=40 (i32.const $mem.dalariState) (local.get $binding))
        (i32.store offset=44 (i32.const $mem.dalariState) (local.get $midLine))
        (i32.store offset=48 (i32.const $mem.dalariState) (local.get $expect))
        (i32.store offset=52 (i32.const $mem.dalariState) (local.get $prev))
        (i32.store offset=56 (i32.const $mem.dalariState) (local.get $passage))
        (i32.store offset=60 (i32.const $mem.dalariState) (local.get $ends))
        (i32.store offset=64 (i32.const $mem.dalariState) (local.get $axisNext))
        (i32.store offset=68 (i32.const $mem.dalariState) (local.get $axisDepth)))))
)
