(module
  (import "../emitter.wat")
  (import "@pierre/wat-tools/lexer-state.wat")
  (memory-region $mem.dalariWords 512)

  (import "@pierre/wat-tools/common.wat")

  ;; Dalari (`.dal`): the reserved words of its specification, grouped by
  ;; what they say about the next token. $hlDalari dispatches on the group.
  (keyword-table $dalariWords $mem.dalariWords $mem.dalariWords+512
    (group ;; 1: a keyword
      "adopt" "and" "at" "bound" "ci" "derived" "during" "expect"
      "expects" "forbids" "if" "in" "kind" "match" "motivatedBy" "not" "open"
      "or" "per" "permits" "requires" "say" "since" "spread" "where"
      "withdraw" "wordings")
    (group ;; 2: the next path is the ID the item declares
      "calendar" "claim" "context" "corpus" "edition" "fn" "measurement"
      "migration" "norm" "override" "page" "priority" "prose" "quantity"
      "query" "question" "rule" "text" "view")
    (group "scale")               ;; 3: declares a name, then a block of members
    (group "enum")                ;; 4: a type, then a block of members
    (group "unit")                ;; 5: the next word is a unit
    (group "exists" "forall")     ;; 6: binds the next name
    (group "for")                 ;; 7: binds in `[for`, else names a member
    (group "as")                  ;; 8: the next name is a field
    (group "reading")             ;; 9: a keyword before `.field`
    (group "passage")             ;; 10: a key string, then a raw literal
    (group "false" "true")        ;; 11
    (group "unknown")             ;; 12
    (group "project")             ;; 13: a keyword at the start of an item
    (group "source"))             ;; 14: a keyword at the start of an item

  (func $dalariIsLetter (param $c i32) (result i32)
    (i32.le_u (i32.sub (i32.or (local.get $c) (i32.const 32)) (i32.const "a")) (i32.const 25)))

  (func $dalariIsLower (param $c i32) (result i32)
    (i32.le_u (i32.sub (local.get $c) (i32.const "a")) (i32.const 25)))

  (func $dalariIsAlnum (param $c i32) (result i32)
    (i32.or (call $dalariIsLetter (local.get $c)) (call $lexIsDigit (local.get $c))))

  ;; The end of the run of letters and digits at $p.
  (func $dalariWordEnd (param $p i32) (result i32)
    (block $done
      (loop $l
        (br_if $done (i32.eqz (call $dalariIsAlnum (call $templateByte (local.get $p)))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $l)))
    (local.get $p))

  ;; The end of a dotted path whose first word ends at $p. A segment starts
  ;; with a lowercase letter, or with any letter when $anyCase is set.
  (func $dalariPathEnd (param $p i32) (param $anyCase i32) (result i32)
    (local $c i32)
    (block $done
      (loop $l
        (br_if $done (i32.ne (call $templateByte (local.get $p)) (i32.const ".")))
        (local.set $c (call $templateByte (i32.add (local.get $p) (i32.const 1))))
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
        (if (i32.eq (call $templateByte (local.get $p)) (i32.const "^"))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.eq (call $templateByte (local.get $p)) (i32.const "-"))
              (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))
            (block $digits
              (loop $d
                (br_if $digits (i32.eqz (call $lexIsDigit (call $templateByte (local.get $p)))))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $d)))))
        (local.set $c (call $templateByte (local.get $p)))
        (br_if $done (i32.eqz (byteset.get "./*" (local.get $c))))
        (br_if $done
          (i32.eqz (call $dalariIsLetter (call $templateByte (i32.add (local.get $p) (i32.const 1))))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $l)))
    (local.get $p))

  ;; The keyword group of [$lhs, $rhs), 0 for a name. The table's hash
  ;; cannot tell `excuses` from `expects`, `test` from `text`, or `scope`
  ;; from `scale`, so the first of each pair is matched here.
  (func $dalariWord (param $lhs i32) (param $rhs i32) (result i32)
    (local $n i32)
    (local $w i32)
    (local.set $n (i32.sub (local.get $rhs) (local.get $lhs)))
    (local.set $w (i32.load (local.get $lhs)))
    (if (i32.and (i32.eq (local.get $n) (i32.const 4)) (i32.eq (local.get $w) (i32.const "test")))
      (then (return (i32.const 1))))
    (if
      (i32.and
        (i32.and (i32.eq (local.get $n) (i32.const 5)) (i32.eq (local.get $w) (i32.const "scop")))
        (i32.eq (i32.load8_u offset=4 (local.get $lhs)) (i32.const "e")))
      (then (return (i32.const 9))))
    (if
      (i32.and
        (i32.and (i32.eq (local.get $n) (i32.const 7)) (i32.eq (local.get $w) (i32.const "excu")))
        (i32.eq (i32.load offset=3 (local.get $lhs)) (i32.const "uses")))
      (then (return (i32.const 1))))
    (keyword-table.get $dalariWords (local.get $lhs) (local.get $rhs)))

  ;; A unit follows a number or `Num` ending at $p: one space, then a word
  ;; that starts with a letter and is not a keyword (spec §4.3).
  (func $dalariUnitFollows (param $p i32) (result i32)
    (local $q i32)
    (if (i32.ne (call $templateByte (local.get $p)) (i32.const 32))
      (then (return (i32.const 0))))
    (local.set $p (i32.add (local.get $p) (i32.const 1)))
    (if (i32.eqz (call $dalariIsLetter (call $templateByte (local.get $p))))
      (then (return (i32.const 0))))
    (local.set $q (call $dalariWordEnd (local.get $p)))
    (i32.eqz (call $dalariWord (local.get $p) (local.get $q))))

  ;; `:` follows on this line, and is not `::`: the word before it is a key.
  (func $dalariColonFollows (param $p i32) (result i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (i32.and
      (i32.eq (call $templateByte (local.get $p)) (i32.const ":"))
      (i32.ne (call $templateByte (i32.add (local.get $p) (i32.const 1))) (i32.const ":"))))

  ;; `=` follows on this line, and is not `==` or `=>`: a fact's ID ends here.
  (func $dalariAssignFollows (param $p i32) (result i32)
    (local $c i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (local.set $c (call $templateByte (i32.add (local.get $p) (i32.const 1))))
    (i32.and
      (i32.eq (call $templateByte (local.get $p)) (i32.const "="))
      (i32.and (i32.ne (local.get $c) (i32.const "=")) (i32.ne (local.get $c) (i32.const ">")))))

  (func $dalariTriple (param $p i32) (result i32)
    (i32.and
      (i32.eq (call $templateByte (local.get $p)) (i32.const 34))
      (i32.and
        (i32.eq (call $templateByte (i32.add (local.get $p) (i32.const 1))) (i32.const 34))
        (i32.eq (call $templateByte (i32.add (local.get $p) (i32.const 2))) (i32.const 34)))))

  ;; Only spaces follow $p up to a line feed: a `"""` there opens a block.
  (func $dalariOpensBlock (param $p i32) (result i32)
    (local $c i32)
    (local.set $p (call $lexSkipSpaceAt (local.get $p)))
    (local.set $c (call $templateByte (local.get $p)))
    (if (i32.eq (local.get $c) (i32.const 13))
      (then
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (local.set $c (call $templateByte (local.get $p)))))
    (i32.eq (local.get $c) (i32.const 10)))

  ;; At a `{` of prose, $p after it: a span when `[` directly follows its
  ;; matching `}`, else a hole. The search ends with the line, and in an
  ;; inline literal ($inline) at its closing `"""`.
  (func $dalariBraceIsSpan (param $p i32) (param $inline i32) (result i32)
    (local $depth i32)
    (local $c i32)
    (local.set $depth (i32.const 1))
    (block $done
      (loop $l
        (br_if $done (i32.ge_u (local.get $p) (global.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (br_if $done (i32.or (i32.eq (local.get $c) (i32.const 10)) (i32.eq (local.get $c) (i32.const 13))))
        (if (i32.and (local.get $inline) (call $dalariTriple (local.get $p)))
          (then (return (i32.const 0))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (if (i32.eq (local.get $c) (i32.const 92))
          (then
            (if (i32.gt_u (call $templateByte (local.get $p)) (i32.const 13))
              (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))
            (br $l)))
        (if (i32.eq (local.get $c) (i32.const "{"))
          (then (local.set $depth (i32.add (local.get $depth) (i32.const 1)))))
        (if (i32.eq (local.get $c) (i32.const "}"))
          (then
            (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
            (if (i32.eqz (local.get $depth))
              (then (return (i32.eq (call $templateByte (local.get $p)) (i32.const "[")))))))
        (br $l)))
    (i32.const 0))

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
        (br_if $done (i32.or (i32.eq (local.get $c) (i32.const 10)) (i32.eq (local.get $c) (i32.const 13))))
        (if (i32.eq (local.get $c) (i32.const 34))
          (then
            (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
            (br $done)))
        (if (i32.eq (local.get $c) (i32.const 92))
          (then
            (call $emitTok (enum.get $Token.string) (local.get $seg) (global.get $ptr))
            (local.set $e (i32.add (global.get $ptr) (i32.const 1)))
            (if (i32.gt_u (call $templateByte (local.get $e)) (i32.const 13))
              (then (local.set $e (call $utf8SpanEnd (i32.add (local.get $e) (i32.const 1)) (global.get $end)))))
            (if
              (i32.and
                (i32.eq (call $templateByte (i32.add (global.get $ptr) (i32.const 1))) (i32.const "u"))
                (i32.eq (call $templateByte (local.get $e)) (i32.const "{")))
              (then
                (local.set $e (call $scanHexRun (i32.add (local.get $e) (i32.const 1)) (i32.const 6)))
                (local.set $e
                  (i32.add (local.get $e) (i32.eq (call $templateByte (local.get $e)) (i32.const "}"))))))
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

  ;; Dalari, the language of `.dal` files (spec §4 to §6). Classes follow
  ;; the Zed grammar, tree-sitter-dalari, and are checked against one corpus.
  ;;
  ;; Saved between lines:
  ;; $mode: 0 code, 1 inline prose, 2 block prose, 3 block raw literal.
  ;; $frames, $depth: the open braces and tags inside prose, two bits each
  ;; from the bottom: 0 a span (its content is prose), 1 a hole (code), 2 a
  ;; `{` inside a hole, 3 a tag `[…]`.
  ;; $braces: the depth of `{` in code; $members: the depth of the block
  ;; whose names are members (enum, scale), 0 for none; $membersNext: the
  ;; next `{` opens such a block. $params: inside a parameter list.
  ;; $binding: a quantifier or comprehension waits for its `:`.
  ;; $midLine: a token stands before the cursor on this line.
  ;; $expect, after the token that sets it: 1 the next path is a declared
  ;; ID, 2 the next word is a unit, 3 a parameter, 4 a member, 5 a field,
  ;; 6 a format. $prev: 1 after `[`, 2 after a declared ID, 3 after a type
  ;; that starts an item. $passage: 1 after `passage`, 2 after its key.
  ;; $adjacent: the token before the cursor ends an expression and touches it.
  (func $hlDalari
    (local $c i32)
    (local $c2 i32)
    (local $lhs i32)
    (local $gap i32)
    (local $p i32)
    (local $hl i32)
    (local $top i32)
    (local $group i32)
    (local $start i32)
    (local $wasExpect i32)
    (local $wasPrev i32)
    (local $wasPassage i32)
    (local $wasAdjacent i32)
    (local $mode i32)
    (local $frames i32)
    (local $depth i32)
    (local $braces i32)
    (local $members i32)
    (local $membersNext i32)
    (local $params i32)
    (local $binding i32)
    (local $midLine i32)
    (local $expect i32)
    (local $prev i32)
    (local $passage i32)
    (local $adjacent i32)
    (call $lexEmitLeadingContinuation)
    (block $done
      (loop $next
        (local.set $gap (global.get $ptr))
        (call $scanWhitespace)
        (if (call $lexGapHasBreak (local.get $gap) (global.get $ptr))
          (then
            (local.set $midLine (i32.const 0))
            (local.set $adjacent (i32.const 0))
            (local.set $membersNext (i32.const 0))
            ;; an inline literal ends with its line, and what its hole expected
            (if (i32.eq (local.get $mode) (i32.const 1))
              (then
                (local.set $expect (i32.const 0))
                (local.set $mode (i32.const 0))
                (local.set $frames (i32.const 0))
                (local.set $depth (i32.const 0))))))
        (if (i32.ne (local.get $gap) (global.get $ptr))
          (then (local.set $adjacent (i32.const 0))))
        (call $emitGap (local.get $gap) (global.get $ptr))
        (br_if $done (i32.ge_u (global.get $ptr) (global.get $end)))
        (local.set $lhs (global.get $ptr))
        (local.set $c (i32.load8_u (local.get $lhs)))
        (local.set $c2 (call $templateByte (i32.add (local.get $lhs) (i32.const 1))))
        (local.set $start (i32.eqz (local.get $midLine)))
        (local.set $midLine (i32.const 1))
        (local.set $wasExpect (local.get $expect))
        (local.set $wasPrev (local.get $prev))
        (local.set $wasPassage (local.get $passage))
        (local.set $wasAdjacent (local.get $adjacent))
        (local.set $expect (i32.const 0))
        (local.set $prev (i32.const 0))
        (local.set $passage (i32.const 0))
        (local.set $adjacent (i32.const 0))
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
              (call $scanToLineEnd)
              (br $emit)))

          (if (local.get $mode)
            (then
              (local.set $top (i32.const -1))
              (if (local.get $depth)
                (then
                  (local.set $top
                    (select
                      (i32.and
                        (i32.shr_u
                          (local.get $frames)
                          (i32.shl (i32.sub (local.get $depth) (i32.const 1)) (i32.const 1)))
                        (i32.const 3))
                      (i32.const 0)
                      (i32.le_u (local.get $depth) (i32.const 16))))))
              ;; the closing `"""`: in a block, first on its line; inline, the first one
              (if
                (i32.and
                  (call $dalariTriple (local.get $lhs))
                  (select
                    (local.get $start)
                    (i32.ne (local.get $top) (i32.const 3))
                    (i32.eq (local.get $mode) (i32.const 2))))
                (then
                  (local.set $mode (i32.const 0))
                  (local.set $frames (i32.const 0))
                  (local.set $depth (i32.const 0))
                  (local.set $hl (enum.get $Token.punctuation.special))
                  (global.set $ptr (i32.add (local.get $lhs) (i32.const 3)))
                  (br $emit)))

              ;; prose: its text, escapes, and the braces of spans and holes
              (if (i32.le_s (local.get $top) (i32.const 0))
                (then
                  (local.set $hl (enum.get $Token.punctuation.special))
                  (if (i32.eq (local.get $c) (i32.const "{"))
                    (then
                      (local.set $p
                        (i32.eqz
                          (call $dalariBraceIsSpan
                            (global.get $ptr)
                            (i32.eq (local.get $mode) (i32.const 1)))))
                      (if (i32.lt_u (local.get $depth) (i32.const 16))
                        (then
                          (local.set $frames
                            (i32.or
                              (local.get $frames)
                              (i32.shl (local.get $p) (i32.shl (local.get $depth) (i32.const 1)))))))
                      (local.set $depth (i32.add (local.get $depth) (i32.const 1)))
                      (br $emit)))
                  (if (i32.eq (local.get $c) (i32.const "}"))
                    (then
                      (if (local.get $depth)
                        (then
                          (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
                          (if (i32.lt_u (local.get $depth) (i32.const 16))
                            (then
                              (local.set $frames
                                (i32.and
                                  (local.get $frames)
                                  (i32.xor
                                    (i32.const -1)
                                    (i32.shl (i32.const 3) (i32.shl (local.get $depth) (i32.const 1))))))))
                          ;; a span's tag
                          (if (i32.eq (local.get $c2) (i32.const "["))
                            (then
                              (if (i32.lt_u (local.get $depth) (i32.const 16))
                                (then
                                  (local.set $frames
                                    (i32.or
                                      (local.get $frames)
                                      (i32.shl (i32.const 3) (i32.shl (local.get $depth) (i32.const 1)))))))
                              (local.set $depth (i32.add (local.get $depth) (i32.const 1)))))))
                      (br $emit)))
                  (if (i32.eq (local.get $c) (i32.const 92))
                    (then
                      (local.set $hl (enum.get $Token.string.escape))
                      (if (i32.gt_u (local.get $c2) (i32.const 13))
                        (then
                          (global.set $ptr
                            (call $utf8SpanEnd (i32.add (local.get $lhs) (i32.const 2)) (global.get $end)))))
                      (br $emit)))
                  (local.set $hl (enum.get $Token.primary))
                  (call $dalariProseText (i32.eq (local.get $mode) (i32.const 1)))
                  (br $emit)))

              ;; a tag: `[`, `~`, IDs and words are tag; `=`, `at`, strings and numbers keep their class
              (if (i32.eq (local.get $top) (i32.const 3))
                (then
                  (local.set $hl (enum.get $Token.tag))
                  (if (i32.eq (local.get $c) (i32.const "]"))
                    (then
                      (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
                      (if (i32.lt_u (local.get $depth) (i32.const 16))
                        (then
                          (local.set $frames
                            (i32.and
                              (local.get $frames)
                              (i32.xor
                                (i32.const -1)
                                (i32.shl (i32.const 3) (i32.shl (local.get $depth) (i32.const 1))))))))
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
                  (if (call $dalariIsLetter (local.get $c))
                    (then
                      (local.set $p (call $dalariWordEnd (local.get $lhs)))
                      (global.set $ptr (call $dalariPathEnd (local.get $p) (i32.const 0)))
                      (if
                        (i32.and
                          (i32.eq (i32.sub (local.get $p) (local.get $lhs)) (i32.const 2))
                          (i32.eq (i32.load16_u (local.get $lhs)) (i32.const "at")))
                        (then (local.set $hl (enum.get $Token.keyword))))
                      (br $emit)))
                  (global.set $ptr (call $utf8SpanEnd (global.get $ptr) (global.get $end)))
                  (br $emit)))))

          ;; code: items, members and expressions; also the inside of a hole
          (if (i32.and (i32.eq (local.get $c) (i32.const "/")) (i32.eq (local.get $c2) (i32.const "/")))
            (then
              (global.set $ptr (local.get $lhs))
              (call $lexLineComment (i32.const 2) (enum.get $Token.comment))
              (br $next)))

          (if (i32.eq (local.get $c) (i32.const 34))
            (then
              (if (call $dalariTriple (local.get $lhs))
                (then
                  (global.set $ptr (i32.add (local.get $lhs) (i32.const 3)))
                  (local.set $p (call $dalariOpensBlock (global.get $ptr)))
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
                  ;; a prose literal; inside a hole, its own `"""` ends it
                  (local.set $hl (enum.get $Token.punctuation.special))
                  (if (local.get $mode)
                    (then
                      (local.set $mode (i32.const 0))
                      (local.set $frames (i32.const 0))
                      (local.set $depth (i32.const 0))
                      (br $emit)))
                  (local.set $mode (select (i32.const 2) (i32.const 1) (local.get $p)))
                  (br $emit)))
              (global.set $ptr (local.get $lhs))
              (call $dalariString)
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
              (local.set $p (local.get $lhs))
              (block $digits
                (loop $d
                  (br_if $digits (i32.eqz (call $lexIsDigit (call $templateByte (local.get $p)))))
                  (local.set $p (i32.add (local.get $p) (i32.const 1)))
                  (br $d)))
              ;; a date `2027-03-21` or a month `1998-09`
              (if
                (i32.and
                  (i32.eq (i32.sub (local.get $p) (local.get $lhs)) (i32.const 4))
                  (i32.and
                    (i32.eq (call $templateByte (local.get $p)) (i32.const "-"))
                    (i32.and
                      (call $lexIsDigit (call $templateByte (i32.add (local.get $p) (i32.const 1))))
                      (call $lexIsDigit (call $templateByte (i32.add (local.get $p) (i32.const 2)))))))
                (then
                  (local.set $hl (enum.get $Token.string.special))
                  (local.set $p (i32.add (local.get $p) (i32.const 3)))
                  (if
                    (i32.and
                      (i32.eq (call $templateByte (local.get $p)) (i32.const "-"))
                      (i32.and
                        (call $lexIsDigit (call $templateByte (i32.add (local.get $p) (i32.const 1))))
                        (call $lexIsDigit (call $templateByte (i32.add (local.get $p) (i32.const 2))))))
                    (then (local.set $p (i32.add (local.get $p) (i32.const 3)))))
                  (global.set $ptr (local.get $p))
                  (br $emit)))
              ;; digits with `_`, a fraction, an exponent
              (block $number
                (loop $d
                  (local.set $c (call $templateByte (local.get $p)))
                  (if (i32.or (call $lexIsDigit (local.get $c)) (i32.eq (local.get $c) (i32.const "_")))
                    (then
                      (local.set $p (i32.add (local.get $p) (i32.const 1)))
                      (br $d)))
                  (local.set $c2 (call $templateByte (i32.add (local.get $p) (i32.const 1))))
                  (if (i32.and (i32.eq (local.get $c) (i32.const ".")) (call $lexIsDigit (local.get $c2)))
                    (then
                      (local.set $p (i32.add (local.get $p) (i32.const 1)))
                      (br $d)))
                  (br_if $number (i32.ne (i32.or (local.get $c) (i32.const 32)) (i32.const "e")))
                  ;; $group: 1 when a sign follows the `e`
                  (local.set $group (byteset.get "+-" (local.get $c2)))
                  (if (local.get $group)
                    (then (local.set $c2 (call $templateByte (i32.add (local.get $p) (i32.const 2))))))
                  (br_if $number (i32.eqz (call $lexIsDigit (local.get $c2))))
                  (local.set $p (i32.add (local.get $p) (i32.add (i32.const 1) (local.get $group))))
                  (br $d)))
              (global.set $ptr (local.get $p))
              (local.set $hl (enum.get $Token.number))
              (if (call $dalariUnitFollows (local.get $p))
                (then (local.set $expect (i32.const 2))))
              (local.set $adjacent (i32.const 1))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "@"))
            (then
              ;; a confidence level `@68%`
              (if (call $lexIsDigit (local.get $c2))
                (then
                  (local.set $hl (enum.get $Token.constant.builtin))
                  (block $level
                    (loop $l
                      (local.set $c (call $templateByte (global.get $ptr)))
                      (br_if $level
                        (i32.eqz (i32.or (call $lexIsDigit (local.get $c)) (byteset.get "._" (local.get $c)))))
                      (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))
                      (br $l)))
                  (if (i32.eq (call $templateByte (global.get $ptr)) (i32.const "%"))
                    (then (global.set $ptr (i32.add (global.get $ptr) (i32.const 1)))))
                  (br $emit)))
              ;; a lexicon reference `@a.b`
              (local.set $hl (enum.get $Token.none))
              (br_if $emit (i32.eqz (call $dalariIsLetter (local.get $c2))))
              (local.set $hl (enum.get $Token.string.special.symbol))
              (global.set $ptr
                (call $dalariPathEnd (call $dalariWordEnd (global.get $ptr)) (i32.const 1)))
              (local.set $adjacent (i32.const 1))
              (br $emit)))

          ;; `±`
          (if (i32.and (i32.eq (local.get $c) (i32.const 0xc2)) (i32.eq (local.get $c2) (i32.const 0xb1)))
            (then
              (local.set $hl (enum.get $Token.constant.builtin))
              (global.set $ptr (i32.add (local.get $lhs) (i32.const 2)))
              (br $emit)))

          (if (call $dalariIsLetter (local.get $c))
            (then
              (local.set $p (call $dalariWordEnd (local.get $lhs)))
              (global.set $ptr (local.get $p))
              (local.set $adjacent (i32.const 1))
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
                    (i32.and
                      (i32.eq (i32.sub (local.get $p) (local.get $lhs)) (i32.const 3))
                      (i32.or
                        (i32.and
                          (i32.eq (i32.load16_u (local.get $lhs)) (i32.const "Nu"))
                          (i32.eq (i32.load8_u offset=2 (local.get $lhs)) (i32.const "m")))
                        (i32.and
                          (i32.eq (i32.load16_u (local.get $lhs)) (i32.const "In"))
                          (i32.eq (i32.load8_u offset=2 (local.get $lhs)) (i32.const "t")))))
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
                        (local.get $params))
                      (i32.and
                        (i32.ne (local.get $members) (i32.const 0))
                        (i32.eq (local.get $members) (local.get $braces)))))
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
              (if
                (i32.and
                  (i32.ne (local.get $members) (i32.const 0))
                  (i32.eq (local.get $members) (local.get $braces)))
                (then
                  (local.set $hl (enum.get $Token.enum))
                  (br $emit)))
              (if (i32.and (i32.ne (local.get $group) (i32.const 0)) (i32.ne (local.get $wasExpect) (i32.const 1)))
                (then
                  (local.set $adjacent (i32.const 0))
                  (local.set $hl (enum.get $Token.keyword))
                  (block $word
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
                                                $word
                                                (local.get $group)))
                                            ;; $declares
                                            (local.set $expect (i32.const 1))
                                            (br $emit))
                                          ;; $scale
                                          (local.set $expect (i32.const 1))
                                          (local.set $membersNext (i32.const 1))
                                          (br $emit))
                                        ;; $enum
                                        (local.set $membersNext (i32.const 1))
                                        (br $emit))
                                      ;; $unit
                                      (local.set $expect (i32.const 2))
                                      (br $emit))
                                    ;; $binds
                                    (local.set $expect (i32.const 3))
                                    (local.set $binding (i32.const 1))
                                    (br $emit))
                                  ;; $for: `[for x in …: …]` binds; `requires(…) for validity` names a member
                                  (if (i32.eq (local.get $wasPrev) (i32.const 1))
                                    (then
                                      (local.set $expect (i32.const 3))
                                      (local.set $binding (i32.const 1)))
                                    (else (local.set $expect (i32.const 4))))
                                  (br $emit))
                                ;; $as
                                (local.set $expect (i32.const 5))
                                (br $emit))
                              ;; $field: `reading.asOf`
                              (if (i32.eq (call $templateByte (local.get $p)) (i32.const "."))
                                (then
                                  (local.set $adjacent (i32.const 1))
                                  (br $emit)))
                              (local.set $hl (enum.get $Token.variable))
                              (br $emit))
                            ;; $passage
                            (local.set $passage (i32.const 1))
                            (br $emit))
                          ;; $boolean
                          (local.set $hl (enum.get $Token.boolean))
                          (local.set $adjacent (i32.const 1))
                          (br $emit))
                        ;; $unknown
                        (local.set $hl (enum.get $Token.constant))
                        (local.set $adjacent (i32.const 1))
                        (br $emit))
                      ;; $project: a keyword where it begins an item, else a value
                      (if (i32.eqz (i32.and (local.get $start) (i32.eqz (local.get $mode))))
                        (then
                          (local.set $hl (enum.get $Token.constant))
                          (local.set $adjacent (i32.const 1))))
                      (br $emit))
                    ;; $source
                    (if (i32.and (local.get $start) (i32.eqz (local.get $mode)))
                      (then (local.set $expect (i32.const 1)))
                      (else
                        (local.set $hl (enum.get $Token.constant))
                        (local.set $adjacent (i32.const 1))))
                    (br $emit))
                  ;; $word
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
              (if (local.get $wasAdjacent)
                (then
                  (local.set $expect (i32.const 5))
                  (br $emit)))
              ;; a member `.absolute`
              (if (call $dalariIsLower (local.get $c2))
                (then
                  (local.set $hl (enum.get $Token.enum))
                  (global.set $ptr (call $dalariWordEnd (global.get $ptr)))
                  (local.set $adjacent (i32.const 1))))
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
                  (if (i32.lt_u (local.get $depth) (i32.const 16))
                    (then
                      (local.set $frames
                        (i32.or
                          (local.get $frames)
                          (i32.shl (i32.const 2) (i32.shl (local.get $depth) (i32.const 1)))))))
                  (local.set $depth (i32.add (local.get $depth) (i32.const 1)))
                  (br $emit)))
              (local.set $braces (i32.add (local.get $braces) (i32.const 1)))
              (if (local.get $membersNext)
                (then
                  (local.set $members (local.get $braces))
                  (local.set $membersNext (i32.const 0))))
              (br $emit)))

          (if (i32.eq (local.get $c) (i32.const "}"))
            (then
              (local.set $hl (enum.get $Token.punctuation.bracket))
              (if (local.get $mode)
                (then
                  ;; the end of a hole is markup
                  (if (i32.eq (local.get $top) (i32.const 1))
                    (then (local.set $hl (enum.get $Token.punctuation.special))))
                  (local.set $depth (i32.sub (local.get $depth) (i32.const 1)))
                  (if (i32.lt_u (local.get $depth) (i32.const 16))
                    (then
                      (local.set $frames
                        (i32.and
                          (local.get $frames)
                          (i32.xor
                            (i32.const -1)
                            (i32.shl (i32.const 3) (i32.shl (local.get $depth) (i32.const 1))))))))
                  (br $emit)))
              (if (i32.eq (local.get $members) (local.get $braces))
                (then (local.set $members (i32.const 0))))
              (if (local.get $braces)
                (then (local.set $braces (i32.sub (local.get $braces) (i32.const 1)))))
              (local.set $adjacent (i32.const 1))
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
              (if (i32.eq (local.get $c) (i32.const "("))
                (then
                  (if (i32.eq (local.get $wasPrev) (i32.const 2))
                    (then (local.set $params (i32.const 1))))
                  (br $emit)))
              (if (i32.eq (local.get $c) (i32.const "["))
                (then
                  (local.set $prev (i32.const 1))
                  (br $emit)))
              (if (i32.eq (local.get $c) (i32.const ")"))
                (then (local.set $params (i32.const 0))))
              (local.set $adjacent (i32.const 1))
              (br $emit)))

          (if (byteset.get ",:" (local.get $c))
            (then
              (local.set $hl (enum.get $Token.punctuation.delimiter))
              (if (i32.eq (local.get $c) (i32.const ":"))
                (then (local.set $binding (i32.const 0))))
              (br $emit)))

          (if (byteset.get "=!<>+-*/&|" (local.get $c))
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
        (br $next))))
)
