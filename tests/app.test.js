const { test } = require('node:test');
const assert = require('node:assert/strict');
const app = require('../assets/app.js');

const names = ['ack.png', 'ack-ty.png', 'blob-excited.gif', 'rtfm.jpg', 'parabol.webp', 'airbrake.svg', 'Flag-of-Washington-state.jpg'];

test('toEmoji derives name, extension and kind', () => {
  assert.deepEqual(app.toEmoji('blob-excited.gif'), { file: 'blob-excited.gif', name: 'blob-excited', ext: 'gif', animated: true });
  assert.deepEqual(app.toEmoji('rtfm.jpg'), { file: 'rtfm.jpg', name: 'rtfm', ext: 'jpg', animated: false });
});

test('toEmoji lowercases the extension and keeps dots in the name', () => {
  assert.deepEqual(app.toEmoji('0.0.PNG'), { file: '0.0.PNG', name: '0.0', ext: 'png', animated: false });
});

test('isImage accepts only image extensions', () => {
  for (const f of ['a.png', 'a.gif', 'a.jpg', 'a.jpeg', 'a.webp', 'a.svg', 'A.PNG']) assert.equal(app.isImage(f), true, f);
  for (const f of ['LICENSE', 'README.md', '.gitignore', 'app.js', 'png']) assert.equal(app.isImage(f), false, f);
});

test('filterEmojis matches case-insensitive substrings on the name', () => {
  const list = names.map(app.toEmoji);
  assert.deepEqual(app.filterEmojis(list, 'ACK', 'all').map((e) => e.name), ['ack', 'ack-ty']);
  assert.deepEqual(app.filterEmojis(list, 'washington', 'all').map((e) => e.name), ['Flag-of-Washington-state']);
});

test('filterEmojis ignores surrounding whitespace and returns all on empty query', () => {
  const list = names.map(app.toEmoji);
  assert.equal(app.filterEmojis(list, '   ', 'all').length, list.length);
  assert.equal(app.filterEmojis(list, ' rtfm ', 'all').length, 1);
});

test('filterEmojis does not match on the extension', () => {
  const list = names.map(app.toEmoji);
  assert.deepEqual(app.filterEmojis(list, 'gif', 'all'), []);
});

test('filterEmojis applies the kind filter', () => {
  const list = names.map(app.toEmoji);
  assert.deepEqual(app.filterEmojis(list, '', 'animated').map((e) => e.name), ['blob-excited']);
  assert.equal(app.filterEmojis(list, '', 'static').length, list.length - 1);
  assert.deepEqual(app.filterEmojis(list, 'ack', 'animated'), []);
});

test('formatScore pads to six digits and never truncates', () => {
  assert.equal(app.formatScore(0), '000000');
  assert.equal(app.formatScore(1280), '001280');
  assert.equal(app.formatScore(1234567), '1234567');
});

test('diffNew returns nothing on a first visit', () => {
  assert.deepEqual(app.diffNew(null, ['a.png']), []);
});

test('diffNew returns files added since the last visit and ignores removals', () => {
  assert.deepEqual(app.diffNew(['a.png', 'gone.png'], ['a.png', 'b.gif', 'c.png']), ['b.gif', 'c.png']);
  assert.deepEqual(app.diffNew(['a.png'], ['a.png']), []);
});

test('parseSeen tolerates missing or corrupt storage', () => {
  assert.equal(app.parseSeen(null), null);
  assert.equal(app.parseSeen('not json'), null);
  assert.equal(app.parseSeen('{"a":1}'), null);
  assert.equal(app.parseSeen('[1,2]'), null);
  assert.deepEqual(app.parseSeen('["a.png"]'), ['a.png']);
});

test('copyStrategy picks link for GIFs, direct for PNG, convert for other static images', () => {
  assert.equal(app.copyStrategy(app.toEmoji('a.gif'), true), 'link');
  assert.equal(app.copyStrategy(app.toEmoji('a.png'), true), 'png');
  for (const f of ['a.jpg', 'a.jpeg', 'a.webp', 'a.svg']) assert.equal(app.copyStrategy(app.toEmoji(f), true), 'convert', f);
});

test('copyStrategy falls back to link when the browser cannot write images', () => {
  assert.equal(app.copyStrategy(app.toEmoji('a.png'), false), 'link');
  assert.equal(app.copyStrategy(app.toEmoji('a.jpg'), false), 'link');
});

test('emojiUrl encodes the file name against the origin', () => {
  assert.equal(app.emojiUrl('https://jmeridth.fun', 'ack.png'), 'https://jmeridth.fun/ack.png');
  assert.equal(app.emojiUrl('https://jmeridth.fun', 'a b#c.png'), 'https://jmeridth.fun/a%20b%23c.png');
});

test('initialMotionPaused follows reduce-motion when there is no saved choice', () => {
  assert.equal(app.initialMotionPaused(null, true), true);
  assert.equal(app.initialMotionPaused(null, false), false);
});

test('initialMotionPaused prefers the saved choice over reduce-motion', () => {
  assert.equal(app.initialMotionPaused('paused', false), true);
  assert.equal(app.initialMotionPaused('playing', true), false);
});

test('initialMotionPaused ignores unknown saved values', () => {
  assert.equal(app.initialMotionPaused('junk', true), true);
  assert.equal(app.initialMotionPaused('junk', false), false);
});
