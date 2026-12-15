{{flutter_js}}
{{flutter_build_config}}

// 예전 서비스 워커가 옛 앱을 붙잡아 두지 않게 지운다. 앞으로는 늘 서버의 최신 앱을 받는다.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker
    .getRegistrations()
    .then((regs) => regs.forEach((r) => r.unregister()))
    .catch(() => {});
}
if (window.caches) {
  caches
    .keys()
    .then((keys) => keys.filter((k) => k.startsWith('flutter')).forEach((k) => caches.delete(k)))
    .catch(() => {});
}

_flutter.loader.load();

// 탭을 오래 열어 두면 옛 앱이 계속 돈다. 새 버전이 배포되면 새로고침하라고 알린다.
(function () {
  let loaded = null;
  async function stamp() {
    try {
      const r = await fetch('main.dart.js', { method: 'HEAD', cache: 'no-store' });
      return r.ok ? r.headers.get('etag') || r.headers.get('last-modified') : null;
    } catch (_) {
      return null;
    }
  }
  function show() {
    if (document.getElementById('md-update')) return;
    const bar = document.createElement('div');
    bar.id = 'md-update';
    bar.setAttribute('role', 'status');
    bar.style.cssText =
      'position:fixed;left:50%;bottom:24px;transform:translateX(-50%);z-index:2147483647;' +
      'display:flex;align-items:center;gap:14px;padding:12px 14px 12px 18px;border-radius:12px;' +
      'background:#1f1f23;color:#f4f4f5;border:1px solid #3f3f46;box-shadow:0 8px 24px rgba(0,0,0,.35);' +
      'font:500 14px/1.4 system-ui,-apple-system,"Noto Sans KR",sans-serif;';
    const text = document.createElement('span');
    text.textContent = '새 버전이 나왔어요. 새로고침하면 바로 적용돼요.';
    const button = document.createElement('button');
    button.textContent = '새로고침';
    button.style.cssText =
      'border:0;border-radius:8px;padding:7px 12px;background:#f4f4f5;color:#18181b;' +
      'font:600 13px system-ui,-apple-system,"Noto Sans KR",sans-serif;cursor:pointer;';
    button.onclick = () => location.reload();
    bar.append(text, button);
    document.body.append(bar);
  }
  async function check() {
    const now = await stamp();
    if (!now) return;
    if (loaded === null) loaded = now;
    else if (now !== loaded) show();
  }
  check();
  setInterval(check, 5 * 60 * 1000);
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) check();
  });
})();
