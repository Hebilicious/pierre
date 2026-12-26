import { expect, test } from 'bun:test';

import { samples } from './_samples';
import {
  assertLineFedParity,
  distinctTheme,
  kindOfColor,
  loadSplitLang,
  spansOf,
  tokenKinds,
} from './_util';

test('dalari: items, declared IDs, fields, and members', () => {
  const code =
    '// A tiny canon λ\n' +
    'kind Vow { minAge: Num yr.civil, by: Person }\n' +
    'vow.minAge = 18 yr.civil\n' +
    'Vow vows.first { minAge: vow.minAge } since codex.one\n' +
    'claim vows.rule per sources.book at "p. 4" { states: vow.minAge }\n' +
    'enum Grade { low, high: @grade.high }\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['// A tiny canon λ', 'comment'],
    ['kind', 'keyword'],
    ['Vow', 'type'],
    ['{', 'punctuation.bracket'],
    ['minAge', 'property'],
    [':', 'punctuation.delimiter'],
    ['Num', 'type'],
    ['yr.civil', 'type.builtin'],
    [',', 'punctuation.delimiter'],
    ['by', 'property'],
    [':', 'punctuation.delimiter'],
    ['Person', 'type'],
    ['}', 'punctuation.bracket'],
    ['vow.minAge', 'function.definition'],
    ['=', 'operator'],
    ['18', 'number'],
    ['yr.civil', 'type.builtin'],
    ['Vow', 'type'],
    ['vows.first', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['minAge', 'property'],
    [':', 'punctuation.delimiter'],
    ['vow.minAge', 'variable'],
    ['}', 'punctuation.bracket'],
    ['since', 'keyword'],
    ['codex.one', 'variable'],
    ['claim', 'keyword'],
    ['vows.rule', 'function.definition'],
    ['per', 'keyword'],
    ['sources.book', 'variable'],
    ['at', 'keyword'],
    ['"p. 4"', 'string'],
    ['{', 'punctuation.bracket'],
    ['states', 'property'],
    [':', 'punctuation.delimiter'],
    ['vow.minAge', 'variable'],
    ['}', 'punctuation.bracket'],
    ['enum', 'keyword'],
    ['Grade', 'type'],
    ['{', 'punctuation.bracket'],
    ['low', 'enum'],
    [',', 'punctuation.delimiter'],
    ['high', 'enum'],
    [':', 'punctuation.delimiter'],
    ['@grade.high', 'string.special.symbol'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: numbers, units, uncertainty, dates, and intervals', () => {
  const code =
    'g = 9.81 m/s^2 ± (-0.5, +0.6) @95% as stat\n' +
    'd = [2027-03-21 .. 1998-09)\n' +
    'n = 1_000.5e-3 + x.y.z * 2\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['g', 'function.definition'],
    ['=', 'operator'],
    ['9.81', 'number'],
    ['m/s^2', 'type.builtin'],
    ['±', 'constant.builtin'],
    ['(', 'punctuation.bracket'],
    ['-', 'operator'],
    ['0.5', 'number'],
    [',', 'punctuation.delimiter'],
    ['+', 'operator'],
    ['0.6', 'number'],
    [')', 'punctuation.bracket'],
    ['@95%', 'constant.builtin'],
    ['as', 'keyword'],
    ['stat', 'property'],
    ['d', 'function.definition'],
    ['=', 'operator'],
    ['[', 'punctuation.bracket'],
    ['2027-03-21', 'string.special'],
    ['..', 'operator'],
    ['1998-09', 'string.special'],
    [')', 'punctuation.bracket'],
    ['n', 'function.definition'],
    ['=', 'operator'],
    ['1_000.5e-3', 'number'],
    ['+', 'operator'],
    ['x.y.z', 'variable'],
    ['*', 'operator'],
    ['2', 'number'],
  ]);
  // a word after one space is a unit unless it is a keyword
  expect(tokenKinds('dalari', 'a = 3 in xs\nb = 3 inch')).toEqual([
    ['a', 'function.definition'],
    ['=', 'operator'],
    ['3', 'number'],
    ['in', 'keyword'],
    ['xs', 'variable'],
    ['b', 'function.definition'],
    ['=', 'operator'],
    ['3', 'number'],
    ['inch', 'type.builtin'],
  ]);
});

test('dalari: functions, parameters, quantifiers, and match arms', () => {
  const code =
    'fn law.score(c: Case) -> Int =\n' +
    '  c.harm * 2\n' +
    'rule law.near(a: Person) if forall y in a.kin: y.age > 1\n' +
    'law.pick = match s { 1 | 2 => .low, _ => .high }\n' +
    'law.ok = requires(x.done) for validity and project != unknown\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['fn', 'keyword'],
    ['law.score', 'function.definition'],
    ['(', 'punctuation.bracket'],
    ['c', 'variable.parameter'],
    [':', 'punctuation.delimiter'],
    ['Case', 'type'],
    [')', 'punctuation.bracket'],
    ['->', 'operator'],
    ['Int', 'type'],
    ['=', 'operator'],
    ['c.harm', 'variable'],
    ['*', 'operator'],
    ['2', 'number'],
    ['rule', 'keyword'],
    ['law.near', 'function.definition'],
    ['(', 'punctuation.bracket'],
    ['a', 'variable.parameter'],
    [':', 'punctuation.delimiter'],
    ['Person', 'type'],
    [')', 'punctuation.bracket'],
    ['if forall', 'keyword'],
    ['y', 'variable.parameter'],
    ['in', 'keyword'],
    ['a.kin', 'variable'],
    [':', 'punctuation.delimiter'],
    ['y.age', 'variable'],
    ['>', 'operator'],
    ['1', 'number'],
    ['law.pick', 'function.definition'],
    ['=', 'operator'],
    ['match', 'keyword'],
    ['s', 'variable'],
    ['{', 'punctuation.bracket'],
    ['1', 'number'],
    ['|', 'operator'],
    ['2', 'number'],
    ['=>', 'operator'],
    ['.low', 'enum'],
    [',', 'punctuation.delimiter'],
    ['_', 'constant'],
    ['=>', 'operator'],
    ['.high', 'enum'],
    ['}', 'punctuation.bracket'],
    ['law.ok', 'function.definition'],
    ['=', 'operator'],
    ['requires', 'keyword'],
    ['(', 'punctuation.bracket'],
    ['x.done', 'variable'],
    [')', 'punctuation.bracket'],
    ['for', 'keyword'],
    ['validity', 'enum'],
    ['and', 'keyword'],
    ['project', 'constant'],
    ['!=', 'operator'],
    ['unknown', 'constant'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a keyword stands as a name before `:`, after `.` and after `as`', () => {
  const code =
    'kind K { requires: Role, match: Int }\n' +
    'law.flag = law.a.in\n' +
    'x = 1 ± 2 as spread\n' +
    'wordings [K.match, law.b] { en: """{source ~ name}""" }\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['kind', 'keyword'],
    ['K', 'type'],
    ['{', 'punctuation.bracket'],
    ['requires', 'property'],
    [':', 'punctuation.delimiter'],
    ['Role', 'type'],
    [',', 'punctuation.delimiter'],
    ['match', 'property'],
    [':', 'punctuation.delimiter'],
    ['Int', 'type'],
    ['}', 'punctuation.bracket'],
    ['law.flag', 'function.definition'],
    ['=', 'operator'],
    ['law.a.in', 'variable'],
    ['x', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
    ['±', 'constant.builtin'],
    ['2', 'number'],
    ['as', 'keyword'],
    ['spread', 'property'],
    ['wordings', 'keyword'],
    ['[', 'punctuation.bracket'],
    ['K', 'type'],
    ['.', 'punctuation.delimiter'],
    ['match', 'property'],
    [',', 'punctuation.delimiter'],
    ['law.b', 'variable'],
    ['] {', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""{', 'punctuation.special'],
    ['source', 'constant'],
    ['~', 'punctuation.special'],
    ['name', 'attribute'],
    ['}"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: prose, spans, holes, tags, and escapes in a block literal', () => {
  const code =
    'page p.intro {\n' +
    '  en: """\n' +
    '    {Taken at {vow.minAge ~ words}.}[vow.minAge] {say doc.x}\n' +
    '    {Light}[~ doc.light, texts.a at "1"] {{@vow}}[ui maxLen: 40] \\{x\\}\n' +
    '    He said """hi""" λ😀\n' +
    '    """\n' +
    '}\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['page', 'keyword'],
    ['p.intro', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""', 'punctuation.special'],
    ['{', 'punctuation.special'],
    ['Taken at', 'primary'],
    ['{', 'punctuation.special'],
    ['vow.minAge', 'variable'],
    ['~', 'punctuation.special'],
    ['words', 'attribute'],
    ['}', 'punctuation.special'],
    ['.', 'primary'],
    ['}', 'punctuation.special'],
    ['[vow.minAge]', 'tag'],
    ['{', 'punctuation.special'],
    ['say', 'keyword'],
    ['doc.x', 'variable'],
    ['}', 'punctuation.special'],
    ['{', 'punctuation.special'],
    ['Light', 'primary'],
    ['}', 'punctuation.special'],
    ['[~ doc.light', 'tag'],
    [',', 'punctuation.delimiter'],
    ['texts.a', 'tag'],
    ['at', 'keyword'],
    ['"1"', 'string'],
    [']', 'tag'],
    ['{{', 'punctuation.special'],
    ['@vow', 'string.special.symbol'],
    ['}}', 'punctuation.special'],
    ['[ui maxLen', 'tag'],
    [':', 'punctuation.delimiter'],
    ['40', 'number'],
    [']', 'tag'],
    ['\\{', 'string.escape'],
    ['x', 'primary'],
    ['\\}', 'string.escape'],
    ['He said """hi""" λ😀', 'primary'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
  assertLineFedParity('dalari', code.replaceAll('\n', '\r\n'));
});

test('dalari: the received text of a passage is a raw string', () => {
  const code =
    'text t.x {\n' +
    '  passage "1" """Raw {not} [markup]"""\n' +
    '  passage "2" """\n' +
    '    Line {one}\n' +
    '    """\n' +
    '}\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['text', 'keyword'],
    ['t.x', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['passage', 'keyword'],
    ['"1" """Raw {not} [markup]"""', 'string'],
    ['passage', 'keyword'],
    ['"2" """', 'string'],
    ['Line {one}', 'string'],
    ['"""', 'string'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: an unclosed construct stops at its line or at the end of the input', () => {
  // an inline literal ends with its line, so the next line is code again;
  // a brace the literal never closes is text
  expect(tokenKinds('dalari', 'x = """open {hole ~\ny = "s\\u{1F600}')).toEqual(
    [
      ['x', 'function.definition'],
      ['=', 'operator'],
      ['"""', 'punctuation.special'],
      ['open {hole ~', 'primary'],
      ['y', 'function.definition'],
      ['=', 'operator'],
      ['"s', 'string'],
      ['\\u{1F600}', 'string.escape'],
    ]
  );
  for (const code of [
    '"""\n  {a {b ~ c}[t',
    'x = """{{@a}}[ui m: 4',
    'passage "k" """\n  open',
    '[for y in xs where',
    '@ ± \\ ~ 1e @9 _x .',
  ]) {
    const kinds = tokenKinds('dalari', code);
    expect(
      kinds
        .map(([text]) => text)
        .join('')
        .replace(/\s/g, '')
    ).toBe(code.replace(/\s/g, ''));
    assertLineFedParity('dalari', code);
  }
});

// The kind of every UTF-16 unit of the split harness's HTML, blanks apart.
function unitKinds(html: string): (string | null)[] {
  const kinds: (string | null)[] = [];
  for (const span of spansOf(html)) {
    for (const unit of span.text) {
      for (let i = 0; i < unit.length; i++) {
        kinds.push(/\s/.test(unit) ? 'blank' : kindOfColor(span.color));
      }
    }
  }
  return kinds;
}

test('dalari: a scan cut at any byte keeps every class', () => {
  const split = loadSplitLang('dalari');
  const encoder = new TextEncoder();
  for (const code of [
    'page p {\n  en: """\n    body {1 + 2} {x}[voice] "hello" λ😀\n    {first\n    second}[voice]\n    """\n}\n' +
      'x = "hello" + 1000-245 as // note\n  requires\ny = """a {b ~ c}"""\n',
    samples.dalari.code,
  ]) {
    const length = encoder.encode(code).length;
    const whole = unitKinds(split(code, length, distinctTheme));
    for (let cut = 0; cut <= length; cut++) {
      expect({
        cut,
        kinds: unitKinds(split(code, cut, distinctTheme)),
      }).toEqual({
        cut,
        kinds: whole,
      });
    }
  }
});

test('dalari: a prose literal inside a hole closes back into its hole', () => {
  const code =
    'page p {\n  en: """\n    {{"""inner"""}}[voice]\n    A line.\n    """\n}\na = 1\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['page', 'keyword'],
    ['p', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""', 'punctuation.special'],
    ['{{"""', 'punctuation.special'],
    ['inner', 'primary'],
    ['"""}}', 'punctuation.special'],
    ['[voice]', 'tag'],
    ['A line.', 'primary'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
    ['a', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: four digits, a hyphen and three digits are a subtraction', () => {
  expect(tokenKinds('dalari', 'a = 1000-245\nb = 1998-09')).toEqual([
    ['a', 'function.definition'],
    ['=', 'operator'],
    ['1000', 'number'],
    ['-', 'operator'],
    ['245', 'number'],
    ['b', 'function.definition'],
    ['=', 'operator'],
    ['1998-09', 'string.special'],
  ]);
});

test('dalari: comments, spaces and line breaks keep a name in its context', () => {
  const code =
    'kind Bond {\n  a: Int\n  requires // note\n  : Int\n}\n' +
    'a = 1 ± 2 as // note\n  requires\n' +
    'b = (item) .requires\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['kind', 'keyword'],
    ['Bond', 'type'],
    ['{', 'punctuation.bracket'],
    ['a', 'property'],
    [':', 'punctuation.delimiter'],
    ['Int', 'type'],
    ['requires', 'property'],
    ['// note', 'comment'],
    [':', 'punctuation.delimiter'],
    ['Int', 'type'],
    ['}', 'punctuation.bracket'],
    ['a', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
    ['±', 'constant.builtin'],
    ['2', 'number'],
    ['as', 'keyword'],
    ['// note', 'comment'],
    ['requires', 'property'],
    ['b', 'function.definition'],
    ['=', 'operator'],
    ['(', 'punctuation.bracket'],
    ['item', 'variable'],
    [')', 'punctuation.bracket'],
    ['.', 'punctuation.delimiter'],
    ['requires', 'property'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a span may open on one line of a block literal and close on the next', () => {
  const code =
    'page p {\n  en: """\n    {first\n    second}[voice]\n    """\n}\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['page', 'keyword'],
    ['p', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""', 'punctuation.special'],
    ['{', 'punctuation.special'],
    ['first', 'primary'],
    ['second', 'primary'],
    ['}', 'punctuation.special'],
    ['[voice]', 'tag'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a brace that its literal never closes is prose text', () => {
  const code =
    'page p {\n  en: """The age is {rites.vow.minAge years."""\n  de: """Das Alter."""\n}\n' +
    'claim c.x { states: a.b }\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['page', 'keyword'],
    ['p', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""', 'punctuation.special'],
    ['The age is {rites.vow.minAge years.', 'primary'],
    ['"""', 'punctuation.special'],
    ['de', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""', 'punctuation.special'],
    ['Das Alter.', 'primary'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
    ['claim', 'keyword'],
    ['c.x', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['states', 'property'],
    [':', 'punctuation.delimiter'],
    ['a.b', 'variable'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: spans nested past the frame limit leave the outer frames right', () => {
  for (const depth of [17, 40]) {
    const code = `x = """${'{a '.repeat(depth)}${'}[voice]'.repeat(depth)}"""\n`;
    const kinds = tokenKinds('dalari', code).flatMap(([text, kind]) =>
      text
        .split('[voice]')
        .slice(1)
        .map(() => kind)
    );
    // the tags of the outer spans, up to the 21 frames the lexer records, stay tags
    const recorded = Math.min(depth, 21);
    expect(kinds.slice(-recorded)).toEqual(Array(recorded).fill('tag'));
    assertLineFedParity('dalari', code);
  }
});

test('dalari: a closing brace outside every span or hole is prose text', () => {
  const code = 'x = """a } b {c}[t] d}"""\ny = 1\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['x', 'function.definition'],
    ['=', 'operator'],
    ['"""', 'punctuation.special'],
    ['a } b', 'primary'],
    ['{', 'punctuation.special'],
    ['c', 'primary'],
    ['}', 'punctuation.special'],
    ['[t]', 'tag'],
    ['d}', 'primary'],
    ['"""', 'punctuation.special'],
    ['y', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a hole or a span of any length on one line keeps its markup', () => {
  const hole = 'x + '.repeat(1100);
  const words = 'long '.repeat(820);
  const code = `page p {\n  en: """{${hole}x}"""\n  de: """{${words}}[voice]"""\n}\nclaim c { states: x }\n`;
  const kinds = tokenKinds('dalari', code);
  expect(kinds.slice(0, 8)).toEqual([
    ['page', 'keyword'],
    ['p', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""{', 'punctuation.special'],
    ['x', 'variable'],
    ['+', 'operator'],
  ]);
  expect(kinds.slice(-17)).toEqual([
    ['x', 'variable'],
    ['}"""', 'punctuation.special'],
    ['de', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""{', 'punctuation.special'],
    [words.trim(), 'primary'],
    ['}', 'punctuation.special'],
    ['[voice]', 'tag'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
    ['claim', 'keyword'],
    ['c', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['states', 'property'],
    [':', 'punctuation.delimiter'],
    ['x', 'variable'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a backslash at the end of a line is one escape, and the line ends the literal', () => {
  for (const [code, open, kind] of [
    ['a = "abc\\\nb = 2\n', '"abc', 'string'],
    ['a = """x\\\nb = 2\n', '"""', 'punctuation.special'],
  ]) {
    const kinds = tokenKinds('dalari', code).filter(([, k]) => k !== 'primary');
    expect(kinds).toEqual([
      ['a', 'function.definition'],
      ['=', 'operator'],
      [open, kind],
      ['\\', 'string.escape'],
      ['b', 'function.definition'],
      ['=', 'operator'],
      ['2', 'number'],
    ]);
    assertLineFedParity('dalari', code);
  }
});

test('dalari: after a brace its literal never closes, the rest of the literal is text', () => {
  const code = 'x = """unmatched { then {x}[t] \\{"""\ny = 1\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['x', 'function.definition'],
    ['=', 'operator'],
    ['"""', 'punctuation.special'],
    ['unmatched { then {x}[t] \\{', 'primary'],
    ['"""', 'punctuation.special'],
    ['y', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a backslash before the closing quotes of an inline literal escapes nothing', () => {
  const code = 'x = """{x} slash\\"""\ny = 1\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['x', 'function.definition'],
    ['=', 'operator'],
    ['"""{', 'punctuation.special'],
    ['x', 'variable'],
    ['}', 'punctuation.special'],
    ['slash', 'primary'],
    ['\\', 'string.escape'],
    ['"""', 'punctuation.special'],
    ['y', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: a Unicode escape covers the range the checker reads, valid or not', () => {
  const code = 'a = "\\u{1F600} \\u{D800} \\u{110000} \\u{} \\u{12 \\uZ"\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['a', 'function.definition'],
    ['=', 'operator'],
    ['"', 'string'],
    ['\\u{1F600}', 'string.escape'],
    ['\\u{D800}', 'string.escape'],
    ['\\u{110000}', 'string.escape'],
    ['\\u{}', 'string.escape'],
    ['\\u{12', 'string.escape'],
    ['\\u', 'string.escape'],
    ['Z"', 'string'],
  ]);
});

test('dalari: a malformed escape in prose takes a quote, but not the closing quotes', () => {
  const code = 'a = """say \\"hello"""\nb = """x\\"""\nc = 1\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['a', 'function.definition'],
    ['=', 'operator'],
    ['"""', 'punctuation.special'],
    ['say', 'primary'],
    ['\\"', 'string.escape'],
    ['hello', 'primary'],
    ['"""', 'punctuation.special'],
    ['b', 'function.definition'],
    ['=', 'operator'],
    ['"""', 'punctuation.special'],
    ['x', 'primary'],
    ['\\', 'string.escape'],
    ['"""', 'punctuation.special'],
    ['c', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: term declarations, heading tags, and retired prose keyword', () => {
  const code =
    'term lexicon.dawn { en: "Dawn" }\n' +
    'prose = 1\n' +
    'page p.intro { body: """{Opening}[h2]""" }\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['term', 'keyword'],
    ['lexicon.dawn', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"Dawn"', 'string'],
    ['}', 'punctuation.bracket'],
    ['prose', 'function.definition'],
    ['=', 'operator'],
    ['1', 'number'],
    ['page', 'keyword'],
    ['p.intro', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['body', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""{', 'punctuation.special'],
    ['Opening', 'primary'],
    ['}', 'punctuation.special'],
    ['[h2]', 'tag'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: diff hunk with closing triple quotes keeps following test block in code mode', () => {
  const hunk =
    '    {law.crime.sovereigntyOfBonds}\n' +
    '    """\n' +
    '}\n' +
    '\n' +
    'test "law.pages.bonds renders" {\n' +
    '  asOf: 2027-01-03\n' +
    '  expect contains(render(law.pages.bonds), "## Bond I")\n' +
    '}\n';
  expect(tokenKinds('dalari', hunk)).toEqual([
    ['{', 'punctuation.bracket'],
    ['law.crime.sovereigntyOfBonds', 'variable'],
    ['}', 'punctuation.bracket'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
    ['test', 'keyword'],
    ['"law.pages.bonds renders"', 'string'],
    ['{', 'punctuation.bracket'],
    ['asOf', 'property'],
    [':', 'punctuation.delimiter'],
    ['2027-01-03', 'string.special'],
    ['expect', 'keyword'],
    ['contains', 'variable'],
    ['(', 'punctuation.bracket'],
    ['render', 'variable'],
    ['(', 'punctuation.bracket'],
    ['law.pages.bonds', 'variable'],
    [')', 'punctuation.bracket'],
    [',', 'punctuation.delimiter'],
    ['"## Bond I"', 'string'],
    [')', 'punctuation.bracket'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', hunk);
});

test('dalari: narrative declarations, Typst headings/lists, {for} loops, and {table} holes', () => {
  const code =
    'narrative canon.intro = """Connective prose."""\n' +
    'page canon.guide {\n' +
    '  en: """\n' +
    '    = Title\n' +
    '\n' +
    '    {for b in Bond where b.number >= 1 by b.number :\n' +
    '      == Bond {b.roman}\n' +
    '      - Protected: {b.trust}\n' +
    '    }\n' +
    '\n' +
    '    {table p in Precept by p.number : "#" => p.number}\n' +
    '    """\n' +
    '}\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['narrative', 'keyword'],
    ['canon.intro', 'function.definition'],
    ['=', 'operator'],
    ['"""', 'punctuation.special'],
    ['Connective prose.', 'primary'],
    ['"""', 'punctuation.special'],
    ['page', 'keyword'],
    ['canon.guide', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['en', 'property'],
    [':', 'punctuation.delimiter'],
    ['"""', 'punctuation.special'],
    ['=', 'punctuation.special'],
    ['Title', 'primary'],
    ['{', 'punctuation.special'],
    ['for', 'keyword'],
    ['b', 'variable.parameter'],
    ['in', 'keyword'],
    ['Bond', 'type'],
    ['where', 'keyword'],
    ['b.number', 'variable'],
    ['>=', 'operator'],
    ['1', 'number'],
    ['by', 'keyword'],
    ['b.number', 'variable'],
    [':', 'punctuation.special'],
    ['==', 'punctuation.special'],
    ['Bond', 'primary'],
    ['{', 'punctuation.special'],
    ['b.roman', 'variable'],
    ['}', 'punctuation.special'],
    ['-', 'punctuation.special'],
    ['Protected:', 'primary'],
    ['{', 'punctuation.special'],
    ['b.trust', 'variable'],
    ['}', 'punctuation.special'],
    ['}', 'punctuation.special'],
    ['{', 'punctuation.special'],
    ['table', 'keyword'],
    ['p', 'variable.parameter'],
    ['in', 'keyword'],
    ['Precept', 'type'],
    ['by', 'keyword'],
    ['p.number', 'variable'],
    [':', 'punctuation.delimiter'],
    ['"#"', 'string'],
    ['=>', 'operator'],
    ['p.number', 'variable'],
    ['}', 'punctuation.special'],
    ['"""', 'punctuation.special'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});

test('dalari: spec 0.3 axes, external/export raw literals, machines, properties, couples, and named tests', () => {
  const code =
    'axis region {\n' +
    '  north\n' +
    '  south\n' +
    '}\n' +
    'exclude region.north & region.south\n' +
    'external demo.feed { type: Int? }\n' +
    'export demo.out { template: r"""rate={demo.rate}""" }\n' +
    'machine demo.counter {\n' +
    '  initial: State { note: null }\n' +
    '  on tick(s: State) when s.count < 10 { set: { count: s.count + 1 } }\n' +
    '}\n' +
    'property demo.bounded on demo.counter {\n' +
    '  always: s.active implies eventually s.count == 10\n' +
    '}\n' +
    'property demo.shift(x: Int) {\n' +
    '  holds: (demo.rate within region.north asOf 2026-01-01 under rel.v1) + x >= 0\n' +
    '}\n' +
    'couple demo.pair(a: State, b: State) { where: a.count == b.count }\n' +
    'test demo.smoke "smoke" { expect true }\n';
  expect(tokenKinds('dalari', code)).toEqual([
    ['axis', 'keyword'],
    ['region', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['north', 'function.definition'],
    ['south', 'function.definition'],
    ['}', 'punctuation.bracket'],
    ['exclude', 'keyword'],
    ['region.north', 'variable'],
    ['&', 'operator'],
    ['region.south', 'variable'],
    ['external', 'keyword'],
    ['demo.feed', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['type', 'property'],
    [':', 'punctuation.delimiter'],
    ['Int', 'type'],
    ['?', 'operator'],
    ['}', 'punctuation.bracket'],
    ['export', 'keyword'],
    ['demo.out', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['template', 'property'],
    [':', 'punctuation.delimiter'],
    ['r"""rate={demo.rate}"""', 'string'],
    ['}', 'punctuation.bracket'],
    ['machine', 'keyword'],
    ['demo.counter', 'function.definition'],
    ['{', 'punctuation.bracket'],
    ['initial', 'property'],
    [':', 'punctuation.delimiter'],
    ['State', 'type'],
    ['{', 'punctuation.bracket'],
    ['note', 'property'],
    [':', 'punctuation.delimiter'],
    ['null', 'constant'],
    ['}', 'punctuation.bracket'],
    ['on', 'keyword'],
    ['tick', 'function.definition'],
    ['(', 'punctuation.bracket'],
    ['s', 'variable.parameter'],
    [':', 'punctuation.delimiter'],
    ['State', 'type'],
    [')', 'punctuation.bracket'],
    ['when', 'keyword'],
    ['s.count', 'variable'],
    ['<', 'operator'],
    ['10', 'number'],
    ['{', 'punctuation.bracket'],
    ['set', 'property'],
    [':', 'punctuation.delimiter'],
    ['{', 'punctuation.bracket'],
    ['count', 'property'],
    [':', 'punctuation.delimiter'],
    ['s.count', 'variable'],
    ['+', 'operator'],
    ['1', 'number'],
    ['} }', 'punctuation.bracket'],
    ['}', 'punctuation.bracket'],
    ['property', 'keyword'],
    ['demo.bounded', 'function.definition'],
    ['on', 'keyword'],
    ['demo.counter', 'variable'],
    ['{', 'punctuation.bracket'],
    ['always', 'property'],
    [':', 'punctuation.delimiter'],
    ['s.active', 'variable'],
    ['implies eventually', 'keyword'],
    ['s.count', 'variable'],
    ['==', 'operator'],
    ['10', 'number'],
    ['}', 'punctuation.bracket'],
    ['property', 'keyword'],
    ['demo.shift', 'function.definition'],
    ['(', 'punctuation.bracket'],
    ['x', 'variable.parameter'],
    [':', 'punctuation.delimiter'],
    ['Int', 'type'],
    [') {', 'punctuation.bracket'],
    ['holds', 'property'],
    [':', 'punctuation.delimiter'],
    ['(', 'punctuation.bracket'],
    ['demo.rate', 'variable'],
    ['within', 'keyword'],
    ['region.north', 'variable'],
    ['asOf', 'keyword'],
    ['2026-01-01', 'string.special'],
    ['under', 'keyword'],
    ['rel.v1', 'variable'],
    [')', 'punctuation.bracket'],
    ['+', 'operator'],
    ['x', 'variable'],
    ['>=', 'operator'],
    ['0', 'number'],
    ['}', 'punctuation.bracket'],
    ['couple', 'keyword'],
    ['demo.pair', 'function.definition'],
    ['(', 'punctuation.bracket'],
    ['a', 'variable.parameter'],
    [':', 'punctuation.delimiter'],
    ['State', 'type'],
    [',', 'punctuation.delimiter'],
    ['b', 'variable.parameter'],
    [':', 'punctuation.delimiter'],
    ['State', 'type'],
    [') {', 'punctuation.bracket'],
    ['where', 'property'],
    [':', 'punctuation.delimiter'],
    ['a.count', 'variable'],
    ['==', 'operator'],
    ['b.count', 'variable'],
    ['}', 'punctuation.bracket'],
    ['test', 'keyword'],
    ['demo.smoke', 'function.definition'],
    ['"smoke"', 'string'],
    ['{', 'punctuation.bracket'],
    ['expect', 'keyword'],
    ['true', 'boolean'],
    ['}', 'punctuation.bracket'],
  ]);
  assertLineFedParity('dalari', code);
});
