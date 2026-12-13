// Remote Back key (Tizen 10009, webOS 461) -> Escape, which Fladder's BackIntentDpad already handles.
window.addEventListener(
  'keydown',
  function (e) {
    if (e.keyCode !== 10009 && e.keyCode !== 461) {
      return;
    }
    e.preventDefault();
    e.stopImmediatePropagation();
    ['keydown', 'keyup'].forEach(function (type) {
      e.target.dispatchEvent(
        new KeyboardEvent(type, { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true, cancelable: true }),
      );
    });
  },
  true,
);

// Samsung only delivers the remote's media keys to apps that register them.
if (window.tizen && tizen.tvinputdevice) {
  ['MediaPlayPause', 'MediaPlay', 'MediaPause', 'MediaStop', 'MediaFastForward', 'MediaRewind'].forEach(function (key) {
    try {
      tizen.tvinputdevice.registerKey(key);
    } catch (e) {
      console.warn('registerKey ' + key + ' failed', e);
    }
  });
}
