(function () {
  'use strict';

  window.ElectroProUI = {
    version: '0.1.0',
    phase: 'Phase 1 UI skeleton',
    bridgeReady: false
  };

  document.documentElement.dataset.electroproUi = 'ready';
  var statusElement = document.getElementById('status-text');
  if (statusElement) {
    statusElement.textContent = 'UI skeleton ready';
  }
})();
