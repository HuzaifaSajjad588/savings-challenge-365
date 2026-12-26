(function () {
  if (!('serviceWorker' in navigator)) return;

  let waitingWorker = null;
  let userRequestedReload = false;

  const banner = document.getElementById('sw-update-banner');
  const updateBtn = document.getElementById('sw-update-btn');
  if (!banner || !updateBtn) return;

  function showUpdatePrompt(worker) {
    waitingWorker = worker;
    banner.classList.add('visible');
  }

  updateBtn.addEventListener('click', function () {
    if (!waitingWorker) return;
    userRequestedReload = true;
    banner.classList.remove('visible');
    waitingWorker.postMessage({ type: 'SKIP_WAITING' });
  });

  navigator.serviceWorker.addEventListener('controllerchange', function () {
    if (userRequestedReload) {
      window.location.reload();
    }
  });

  window.addEventListener('load', function () {
    navigator.serviceWorker.register('sw.js').then(function (reg) {
      if (reg.waiting && navigator.serviceWorker.controller) {
        showUpdatePrompt(reg.waiting);
      }
      reg.addEventListener('updatefound', function () {
        const newWorker = reg.installing;
        if (!newWorker) return;
        newWorker.addEventListener('statechange', function () {
          if (
            newWorker.state === 'installed' &&
            navigator.serviceWorker.controller
          ) {
            showUpdatePrompt(newWorker);
          }
        });
      });
    }).catch(function () {});
  });
})();
