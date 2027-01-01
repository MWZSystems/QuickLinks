// Visor propio de PDF (PDF.js, Apache 2.0): el documento se lee dentro de la página, también en teléfonos, sin botón de
// descarga ni pestaña aparte. El servidor solo entrega el PDF de un material a este visor y mientras se leen los materiales.
import * as pdfjs from '../lib/pdfjs/pdf.min.js';
pdfjs.GlobalWorkerOptions.workerSrc = new URL('../lib/pdfjs/pdf.worker.min.js', import.meta.url).href;

for (const box of document.querySelectorAll('[data-pdf]')) show(box);

async function show(box) {
  const status = box.querySelector('[data-pdf-status]');
  try {
    // isEvalSupported: false — la política de contenido del sitio no permite evaluar código.
    const doc = await pdfjs.getDocument({ url: box.dataset.pdf, httpHeaders: { 'X-Requested-With': 'XMLHttpRequest' }, isEvalSupported: false }).promise;
    const base = (await doc.getPage(1)).getViewport({ scale: 1 });
    // Solo se dibujan las páginas cercanas a lo que se ve: un documento largo no agota la memoria del teléfono.
    const watch = new IntersectionObserver(entries => entries.forEach(entry => {
      if (!entry.isIntersecting) return;
      watch.unobserve(entry.target);
      draw(doc, entry.target);
    }), { root: box, rootMargin: '800px 0px' });
    const pages = [];
    for (let number = 1; number <= doc.numPages; number++) {
      const canvas = document.createElement('canvas');
      canvas.className = 'pdf-page';
      canvas.dataset.page = number;
      canvas.setAttribute('role', 'img');
      canvas.setAttribute('aria-label', `${box.dataset.pdfPage || 'Página'} ${number} / ${doc.numPages}`);
      canvas.style.aspectRatio = `${base.width} / ${base.height}`;
      canvas.style.setProperty('--pdf-ratio', base.width / base.height);
      pages.push(canvas);
    }
    box.replaceChildren(...pages);
    pages.forEach(canvas => watch.observe(canvas));
    fullScreen(box, () => pages.filter(canvas => canvas.dataset.drawn).forEach(canvas => draw(doc, canvas).catch(() => {})));
  } catch {
    if (status) status.textContent = box.dataset.pdfError || 'No se pudo mostrar el documento.';
  }
}

async function draw(doc, canvas) {
  const page = await doc.getPage(Number(canvas.dataset.page));
  const width = canvas.clientWidth || canvas.parentElement.clientWidth;
  const viewport = page.getViewport({ scale: width / page.getViewport({ scale: 1 }).width * Math.min(window.devicePixelRatio || 1, 2) });
  canvas.width = viewport.width;
  canvas.height = viewport.height;
  canvas.style.aspectRatio = `${viewport.width} / ${viewport.height}`;
  canvas.dataset.drawn = '1';
  await page.render({ canvasContext: canvas.getContext('2d'), viewport }).promise;
}

// Pantalla completa (pedido del usuario, 2026-12-02). Usa la del navegador cuando existe y, si no (iPhone), cubre la ventana.
// Al entrar y al salir se vuelven a dibujar las páginas ya vistas con el nuevo tamaño, para que no se vean borrosas.
function fullScreen(box, redraw) {
  const frame = box.closest('[data-pdf-pantalla]'), open = document.querySelector('[data-pdf-completa]');
  if (!frame || !open) return;
  const page = () => [...box.children].find(canvas => canvas.offsetTop + canvas.offsetHeight > box.scrollTop);
  const set = on => {
    const current = page();
    frame.classList.toggle('pdf-completa', on);
    document.body.style.overflow = on ? 'hidden' : '';
    redraw();
    current?.scrollIntoView({ block: 'center' });
    (on ? box : open).focus();
  };
  open.addEventListener('click', () => { set(true); frame.requestFullscreen?.().catch(() => {}); });
  frame.querySelector('[data-pdf-salir]')?.addEventListener('click', () => document.fullscreenElement ? document.exitFullscreen() : set(false));
  document.addEventListener('fullscreenchange', () => {
    if (document.fullscreenElement === frame) redraw();
    else if (frame.classList.contains('pdf-completa')) set(false);
  });
  document.addEventListener('keydown', event => { if (event.key === 'Escape' && frame.classList.contains('pdf-completa') && !document.fullscreenElement) set(false); });
}
