import { expect, test } from 'bun:test';

import { assertLineFedParity, tokenKinds } from './_util';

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
  // an inline literal ends with its line, so the next line is code again
  expect(tokenKinds('dalari', 'x = """open {hole ~\ny = "s\\u{1F600}')).toEqual(
    [
      ['x', 'function.definition'],
      ['=', 'operator'],
      ['"""', 'punctuation.special'],
      ['open', 'primary'],
      ['{', 'punctuation.special'],
      ['hole', 'variable'],
      ['~', 'punctuation.special'],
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
