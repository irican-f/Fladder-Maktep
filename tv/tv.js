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

// Samsung TVs up to 2022 and LG TVs up to 2022 have a browser older than Flutter supports: the app may never draw
// anything there. Say so on the page itself; the app covers it, or removes it with its first frame. No recent syntax
// here, this file has to run on them.
var chromium = /(?:Chrome\/|Gecko\) )(\d+)\./.exec(navigator.userAgent);
if (chromium && Number(chromium[1]) < 94) {
  var french = (navigator.language || '').indexOf('fr') === 0;
  var notice = document.createElement('p');
  notice.textContent = french
    ? 'Démarrage… Si rien ne s’affiche d’ici une minute, ce téléviseur est trop ancien pour Ciné Maktep.'
    : 'Starting… If nothing shows within a minute, this TV is too old for Ciné Maktep.';
  notice.style.cssText = 'position:fixed;top:45%;left:10%;right:10%;margin:0;text-align:center;color:#fff;font:32px sans-serif';
  document.body.style.background = '#121212';
  document.body.appendChild(notice);
  window.addEventListener('flutter-first-frame', function () {
    notice.remove();
    document.body.style.background = '';
  });
}
