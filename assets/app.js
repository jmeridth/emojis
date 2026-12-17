/* jmeridth.fun: search and copy emojis. Pure helpers are exported for node tests. */
(function (root) {
  'use strict';

  var IMAGE_EXT = ['png', 'gif', 'jpg', 'jpeg', 'webp', 'svg'];
  var SEEN_KEY = 'jmeridth.fun:seen';
  var MOTION_KEY = 'jmeridth.fun:motion';

  function extOf(file) {
    var i = file.lastIndexOf('.');
    return i > 0 ? file.slice(i + 1).toLowerCase() : '';
  }

  function isImage(file) {
    return IMAGE_EXT.indexOf(extOf(file)) !== -1;
  }

  function toEmoji(file) {
    var ext = extOf(file);
    return { file: file, name: file.slice(0, file.length - ext.length - 1), ext: ext, animated: ext === 'gif' };
  }

  function filterEmojis(list, query, kind) {
    var q = (query || '').trim().toLowerCase();
    return list.filter(function (e) {
      if (kind === 'animated' && !e.animated) return false;
      if (kind === 'static' && e.animated) return false;
      return e.name.toLowerCase().indexOf(q) !== -1;
    });
  }

  function formatScore(n) {
    var s = String(n);
    while (s.length < 6) s = '0' + s;
    return s;
  }

  function parseSeen(raw) {
    if (raw == null) return null;
    try {
      var v = JSON.parse(raw);
      if (!Array.isArray(v) || !v.every(function (x) { return typeof x === 'string'; })) return null;
      return v;
    } catch (err) {
      return null;
    }
  }

  function diffNew(seen, current) {
    if (!seen) return [];
    var had = new Set(seen);
    return current.filter(function (f) { return !had.has(f); });
  }

  // 'png': write the file as is. 'convert': draw to a canvas, write a PNG. 'link': copy the URL.
  function copyStrategy(emoji, canWriteImages) {
    if (emoji.animated || !canWriteImages) return 'link';
    return emoji.ext === 'png' ? 'png' : 'convert';
  }

  function emojiUrl(origin, file) {
    return origin + '/' + encodeURIComponent(file);
  }

  // A saved 'paused' or 'playing' choice wins; otherwise follow reduce-motion.
  function initialMotionPaused(saved, prefersReducedMotion) {
    if (saved === 'paused') return true;
    if (saved === 'playing') return false;
    return prefersReducedMotion;
  }

  var api = {
    isImage: isImage, toEmoji: toEmoji, filterEmojis: filterEmojis, formatScore: formatScore,
    parseSeen: parseSeen, diffNew: diffNew, copyStrategy: copyStrategy, emojiUrl: emojiUrl,
    initialMotionPaused: initialMotionPaused,
  };

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
    return;
  }

  /* ---------- browser ---------- */

  var doc = root.document;
  var $ = function (id) { return doc.getElementById(id); };
  var files = (root.EMOJI_FILES || []).filter(isImage).sort(function (a, b) {
    return a.toLowerCase() < b.toLowerCase() ? -1 : a.toLowerCase() > b.toLowerCase() ? 1 : 0;
  });
  var emojis = files.map(toEmoji);
  var state = { q: '', kind: 'all' };
  var newFiles = [];
  var tiles = [];
  var toastTimer = null;
  var motionPaused = false;

  var ICON_LINK = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/></svg>';
  var ICON_DL = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 4v11M7 10l5 5 5-5M5 20h14"/></svg>';

  function el(tag, attrs, text) {
    var n = doc.createElement(tag);
    Object.keys(attrs || {}).forEach(function (k) { n.setAttribute(k, attrs[k]); });
    if (text != null) n.textContent = text;
    return n;
  }

  function canWriteImages() {
    if (typeof root.ClipboardItem === 'undefined' || !root.navigator.clipboard || !root.navigator.clipboard.write) return false;
    if (typeof root.ClipboardItem.supports === 'function') return root.ClipboardItem.supports('image/png');
    return true;
  }

  function toast(title, sub) {
    var t = $('toast');
    $('toast-title').textContent = title;
    $('toast-sub').textContent = sub;
    t.hidden = false;
    t.classList.remove('pop');
    void t.offsetWidth; // restart the animation
    t.classList.add('pop');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.hidden = true; }, 2200);
  }

  function copyLink(e) {
    var url = emojiUrl(root.location.origin, e.file);
    if (!root.navigator.clipboard) return toast('NO CLIPBOARD', url);
    root.navigator.clipboard.writeText(url).then(
      function () { toast('+1 LINK COPIED', ':' + e.name + ':'); },
      function () { toast('COPY BLOCKED', 'Your browser refused the clipboard'); }
    );
  }

  function pngFromCanvas(url) {
    return new Promise(function (resolve, reject) {
      var img = new Image();
      img.onload = function () {
        var w = img.naturalWidth || 128;
        var h = img.naturalHeight || 128;
        var c = el('canvas');
        c.width = w;
        c.height = h;
        c.getContext('2d').drawImage(img, 0, 0, w, h);
        c.toBlob(function (b) { b ? resolve(b) : reject(new Error('toBlob failed')); }, 'image/png');
      };
      img.onerror = function () { reject(new Error('image failed to load')); };
      img.src = url;
    });
  }

  // Safari requires clipboard.write to start inside the click, so the blob goes in as a promise.
  function copyEmoji(e) {
    var strategy = copyStrategy(e, canWriteImages());
    if (strategy === 'link') return copyLink(e);
    var url = emojiUrl(root.location.origin, e.file);
    var blob = strategy === 'png'
      ? fetch(url).then(function (r) {
          if (!r.ok) throw new Error('HTTP ' + r.status);
          return r.blob();
        }).then(function (b) { return new Blob([b], { type: 'image/png' }); })
      : pngFromCanvas(url);
    root.navigator.clipboard.write([new root.ClipboardItem({ 'image/png': blob })]).then(
      function () { toast('+1 COPIED', ':' + e.name + ': is on your clipboard'); },
      function () { toast('COPY FAILED', 'Try the link or download button'); }
    );
  }

  // GIFs can't be paused with CSS, so a paused GIF shows a PNG of its first frame.
  function freeze(img) {
    if (img.dataset.still) { img.src = img.dataset.still; return; }
    if (!img.complete || !img.naturalWidth) return; // freezes on load instead
    var c = el('canvas');
    c.width = img.naturalWidth;
    c.height = img.naturalHeight;
    c.getContext('2d').drawImage(img, 0, 0);
    try {
      img.dataset.still = c.toDataURL('image/png');
      img.src = img.dataset.still;
    } catch (err) { /* leave it animated rather than break the tile */ }
  }

  function onGifLoad(ev) {
    var img = ev.target;
    if (motionPaused && img.getAttribute('src') === img.dataset.anim) freeze(img);
  }

  function setMotionPaused(paused, save) {
    motionPaused = paused;
    $('motion').setAttribute('aria-pressed', String(paused));
    doc.querySelectorAll('img[data-anim]').forEach(function (img) {
      if (paused) freeze(img); else if (img.getAttribute('src') !== img.dataset.anim) img.src = img.dataset.anim;
    });
    if (save) {
      try { root.localStorage.setItem(MOTION_KEY, paused ? 'paused' : 'playing'); } catch (err) { /* blocked */ }
    }
  }

  function buildTile(e, i) {
    var tile = el('div', { class: 'cab', 'data-i': String(i) });
    var face = el('button', { type: 'button', class: 'face', 'data-act': 'copy', 'aria-label': 'Copy ' + e.name });
    var screen = el('span', { class: 'screen' });
    var img = el('img', { src: encodeURIComponent(e.file), alt: '', width: '72', height: '72', loading: 'lazy', decoding: 'async' });
    if (e.animated) {
      img.setAttribute('data-anim', encodeURIComponent(e.file));
      img.addEventListener('load', onGifLoad);
    }
    screen.appendChild(img);
    face.appendChild(screen);
    face.appendChild(el('span', { class: 'name', title: ':' + e.name + ':' }, ':' + e.name + ':'));
    tile.appendChild(face);
    tile.appendChild(el('span', { class: 'tag' }, e.animated ? 'GIF' : e.ext.toUpperCase()));
    var actions = el('div', { class: 'actions' });
    var link = el('button', { type: 'button', class: 'mini', 'data-act': 'link', 'aria-label': 'Copy link to ' + e.file });
    link.innerHTML = ICON_LINK;
    var dl = el('a', { class: 'mini', href: encodeURIComponent(e.file), download: e.file, 'aria-label': 'Download ' + e.file });
    dl.innerHTML = ICON_DL;
    actions.appendChild(link);
    actions.appendChild(dl);
    tile.appendChild(actions);
    return tile;
  }

  function visible() {
    if (state.kind === 'new') {
      var fresh = new Set(newFiles);
      return filterEmojis(emojis, state.q, 'all').filter(function (e) { return fresh.has(e.file); });
    }
    return filterEmojis(emojis, state.q, state.kind);
  }

  function render() {
    var shown = new Set(visible());
    tiles.forEach(function (t, i) { t.hidden = !shown.has(emojis[i]); });
    $('empty').hidden = shown.size !== 0;
    $('showing').textContent = shown.size === emojis.length ? '' : 'SHOWING ' + shown.size;
    doc.querySelectorAll('.chip').forEach(function (c) {
      c.setAttribute('aria-pressed', String(c.getAttribute('data-kind') === state.kind));
    });
    var url = new URL(root.location.href);
    if (state.q) url.searchParams.set('q', state.q); else url.searchParams.delete('q');
    root.history.replaceState(null, '', url);
  }

  function firstVisible() {
    for (var i = 0; i < tiles.length; i++) if (!tiles[i].hidden) return emojis[i];
    return null;
  }

  function loadNew() {
    var seen = null;
    try { seen = parseSeen(root.localStorage.getItem(SEEN_KEY)); } catch (err) { return; }
    newFiles = diffNew(seen, files);
    try { root.localStorage.setItem(SEEN_KEY, JSON.stringify(files)); } catch (err) { /* storage full or blocked */ }
  }

  function init() {
    loadNew();
    var reduce = root.matchMedia ? root.matchMedia('(prefers-reduced-motion: reduce)') : null;
    var savedMotion = null;
    try { savedMotion = root.localStorage.getItem(MOTION_KEY); } catch (err) { /* blocked */ }
    motionPaused = initialMotionPaused(savedMotion, !!(reduce && reduce.matches));
    var gifs = emojis.filter(function (e) { return e.animated; }).length;
    $('score').textContent = formatScore(emojis.length);
    $('count-all').textContent = emojis.length;
    $('count-static').textContent = emojis.length - gifs;
    $('count-animated').textContent = gifs;

    var newSet = new Set(newFiles);
    var frag = doc.createDocumentFragment();
    emojis.forEach(function (e, i) {
      var t = buildTile(e, i);
      if (newSet.has(e.file)) t.classList.add('is-new');
      tiles.push(t);
      frag.appendChild(t);
    });
    $('grid').appendChild(frag);

    if (newFiles.length) {
      $('count-new').textContent = newFiles.length;
      $('chip-new').hidden = false;
      $('banner-count').textContent = '+' + newFiles.length;
      $('banner').hidden = false;
    }

    var search = $('q');
    var clear = $('clear');
    function setQuery(q) {
      state.q = q;
      search.value = q;
      clear.hidden = !q;
    }
    function clearSearch() {
      setQuery('');
      render();
      search.focus();
    }
    setQuery(new URL(root.location.href).searchParams.get('q') || '');

    search.addEventListener('input', function () { clear.hidden = !search.value; state.q = search.value; render(); });
    search.addEventListener('keydown', function (ev) {
      if (ev.key === 'Escape' && search.value) {
        ev.preventDefault();
        clearSearch();
        return;
      }
      if (ev.key !== 'Enter') return;
      ev.preventDefault();
      var e = firstVisible();
      if (e) copyEmoji(e);
    });
    clear.addEventListener('click', clearSearch);
    doc.addEventListener('keydown', function (ev) {
      if (ev.key !== '/' || ev.metaKey || ev.ctrlKey || ev.altKey) return;
      var tag = (doc.activeElement && doc.activeElement.tagName) || '';
      if (tag === 'INPUT' || tag === 'TEXTAREA') return;
      ev.preventDefault();
      search.focus();
      search.select();
    });

    $('grid').addEventListener('click', function (ev) {
      var btn = ev.target.closest('[data-act]');
      if (!btn) return;
      var e = emojis[Number(btn.closest('.cab').getAttribute('data-i'))];
      if (btn.getAttribute('data-act') === 'copy') copyEmoji(e); else copyLink(e);
    });

    doc.querySelectorAll('.chip').forEach(function (c) {
      c.addEventListener('click', function () { state.kind = c.getAttribute('data-kind'); render(); });
    });
    $('show-new').addEventListener('click', function () { state.kind = 'new'; setQuery(''); render(); });
    $('random').addEventListener('click', function () {
      if (!emojis.length) return;
      var e = emojis[Math.floor(Math.random() * emojis.length)];
      setQuery(e.name);
      state.kind = 'all';
      render();
      toast('RANDOM PICK', ':' + e.name + ':');
    });

    $('motion').setAttribute('aria-pressed', String(motionPaused));
    $('motion').addEventListener('click', function () { setMotionPaused(!motionPaused, true); });
    if (reduce && reduce.addEventListener) {
      reduce.addEventListener('change', function (ev) {
        var saved = null;
        try { saved = root.localStorage.getItem(MOTION_KEY); } catch (err) { /* blocked */ }
        if (!saved) setMotionPaused(ev.matches, false);
      });
    }

    render();
  }

  if (doc.readyState === 'loading') doc.addEventListener('DOMContentLoaded', init); else init();
})(typeof window !== 'undefined' ? window : globalThis);
