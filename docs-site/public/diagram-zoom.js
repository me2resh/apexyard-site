// Click to zoom for the docs diagram images (#318, AgDR-0025).
//
// Each diagram image is a link to its SVG. Without JS the link opens the SVG
// at full size. With JS, a click opens the image in a modal dialog on the
// same page. Esc, the close button or a click outside the image closes it,
// and the focus goes back to the link. The dialog is a native <dialog>
// opened with showModal(), so the rest of the page is inert while it is open.
(function () {
  'use strict';
  var SELECTOR = 'figure.diagram a[href$=".svg"], .doc-diagram a[href$=".svg"]';
  var dialog = null;
  var image = null;
  var opener = null;

  function build() {
    dialog = document.createElement('dialog');
    dialog.className = 'dz-dialog';
    dialog.setAttribute('role', 'dialog');
    dialog.setAttribute('aria-modal', 'true');
    var close = document.createElement('button');
    close.type = 'button';
    close.className = 'dz-close';
    close.setAttribute('aria-label', 'Close the image');
    close.textContent = '×';
    var stage = document.createElement('div');
    stage.className = 'dz-stage';
    image = document.createElement('img');
    image.className = 'dz-image';
    image.alt = '';
    stage.appendChild(image);
    dialog.appendChild(close);
    dialog.appendChild(stage);
    document.body.appendChild(dialog);
    close.addEventListener('click', function () { dialog.close(); });
    // A click outside the image (on the dialog or the stage) closes it.
    dialog.addEventListener('click', function (event) {
      if (event.target === dialog || event.target === stage) dialog.close();
    });
    // Focus trap: the close button is the one control, so Tab stays on it.
    dialog.addEventListener('keydown', function (event) {
      if (event.key === 'Tab') { event.preventDefault(); close.focus(); }
    });
    // Esc fires "cancel" and then "close". Both paths come here.
    dialog.addEventListener('close', function () {
      document.documentElement.classList.remove('dz-open');
      if (opener) opener.focus();
      opener = null;
    });
  }

  function open(link) {
    var img = link.querySelector('img');
    if (!img) return false;
    if (!dialog) build();
    opener = link;
    image.src = link.getAttribute('href');
    image.alt = img.alt;
    dialog.setAttribute('aria-label', img.alt || 'Diagram');
    document.documentElement.classList.add('dz-open');
    dialog.showModal();
    dialog.querySelector('.dz-close').focus();
    return true;
  }

  document.addEventListener('click', function (event) {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    var link = event.target.closest && event.target.closest(SELECTOR);
    if (!link || typeof HTMLDialogElement !== 'function') return;
    if (open(link)) event.preventDefault();
  });
})();
