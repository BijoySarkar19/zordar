// The page's own scroll bar, and the round button that returns to the top. The
// browser's bar is hidden from here, so it stays if this file cannot run.
{
const style = document.createElement('style');
style.textContent = `
html{scrollbar-width:none}html::-webkit-scrollbar{display:none}
#sb{position:fixed;right:0;top:0;bottom:0;z-index:40;width:18px;touch-action:none;user-select:none;-webkit-user-select:none}
#sb[hidden]{display:none}
#sb::before{content:"";position:absolute;right:5px;top:6px;bottom:6px;width:8px;border-radius:4px;background:#0A0F3D40;box-shadow:0 0 0 1px #ffffff40}
#sb i{position:absolute;right:4px;top:0;width:10px;border-radius:5px;background:linear-gradient(#FFC53D,#FF6A2B 55%,#FF3B4A);box-shadow:0 0 0 2px #0A0F3D;cursor:grab;transform-origin:right}
#sb i::before{content:"";position:absolute;inset:0 -6px}
#sb:hover i,#sb.held i{width:12px;right:3px}#sb.held i{cursor:grabbing}
@media(pointer:coarse){#sb{width:12px;pointer-events:none}#sb::before{right:3px;width:5px}#sb i,#sb:hover i{right:3px;width:5px;box-shadow:0 0 0 1px #0A0F3D}}
@media print{#sb{display:none}}
#up{position:fixed;right:max(28px,env(safe-area-inset-right));bottom:max(18px,env(safe-area-inset-bottom));z-index:25;width:60px;height:60px;padding:0;border:0;border-radius:50%;background:#1B33DD;color:#fff;cursor:pointer;box-shadow:0 8px 26px #0A0F3D59;opacity:0;visibility:hidden;transform:translateY(14px) scale(.9);transition:opacity .25s,transform .35s cubic-bezier(.22,1.2,.36,1),visibility 0s .25s}
#up.on{opacity:1;visibility:visible;transform:none;transition:opacity .25s,transform .35s cubic-bezier(.22,1.2,.36,1)}
#up.on:hover{transform:translateY(-3px)}#up.on:active{transform:scale(.93)}#up:focus-visible{outline:3px solid #FFC53D;outline-offset:4px}
#up svg{display:block;width:60px;height:60px;overflow:visible}
@media(prefers-reduced-motion:reduce){#up,#up.on{transition:none;transform:none!important}}
@media print{#up{display:none}}`;
const b = document.createElement('button');
b.id = 'up';
b.type = 'button';
b.setAttribute('aria-label', 'Back to the top');
b.innerHTML = `<svg viewBox="0 0 60 60" fill="none" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><defs><linearGradient id="upg" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#FFC53D"/><stop offset=".55" stop-color="#FF6A2B"/><stop offset="1" stop-color="#FF3B4A"/></linearGradient></defs><circle cx="30" cy="30" r="25" stroke="#fff" stroke-opacity=".3" stroke-width="4"/><circle cx="30" cy="30" r="25" stroke="url(#upg)" stroke-width="4" pathLength="100" stroke-dasharray="100" stroke-dashoffset="100" transform="rotate(-90 30 30)"/><path d="M20 33.5 30 23.5 40 33.5" stroke="#fff" stroke-width="4"/></svg>`;
const ring = b.querySelectorAll('circle')[1];

// Keyboards and screen readers scroll the page itself, so the bar is only for
// the eye and the mouse. On touch screens it shows the place, and fingers scroll.
const bar = document.createElement('div'), thumb = document.createElement('i');
bar.id = 'sb';
bar.setAttribute('aria-hidden', 'true');
bar.append(thumb);
const edge = 6, page = document.documentElement;
const sizes = () => {
  const room = innerHeight - 2 * edge, all = page.scrollHeight - innerHeight;
  const tall = Math.max(44, room * innerHeight / page.scrollHeight);
  return {all, tall, travel: room - tall};
};
const go = (y, smooth) => scrollTo({top: y, behavior: smooth && !matchMedia('(prefers-reduced-motion:reduce)').matches ? 'smooth' : 'instant'});
let held = null;
bar.onpointerdown = e => {
  if (e.button) return;
  e.preventDefault();
  const {all, tall, travel} = sizes();
  if (e.target !== thumb) return go((e.clientY - edge - tall / 2) / travel * all, true);
  held = {from: e.clientY, at: scrollY};
  bar.setPointerCapture(e.pointerId);
  bar.classList.add('held');
};
bar.onpointermove = e => {
  if (!held) return;
  const {all, travel} = sizes();
  go(held.at + (e.clientY - held.from) / travel * all);
};
bar.onpointerup = bar.onpointercancel = bar.onlostpointercapture = () => { held = null; bar.classList.remove('held'); };

let waiting = false;
const draw = () => {
  waiting = false;
  const {all, tall, travel} = sizes();
  const part = all > 0 ? Math.min(1, Math.max(0, scrollY / all)) : 0;
  ring.style.strokeDashoffset = 100 - 100 * part;
  bar.hidden = all < 2;
  thumb.style.height = tall + 'px';
  thumb.style.transform = `translateY(${edge + travel * part}px)`;
  b.classList.toggle('on', scrollY > innerHeight * .6);
};
const later = () => { if (!waiting) { waiting = true; requestAnimationFrame(draw); } };
b.onclick = () => {
  go(0, true);
  // Keyboard users continue from the top, because the button is about to hide.
  document.querySelector('.skip')?.focus({preventScroll: true});
  document.activeElement?.blur();
};
addEventListener('scroll', later, {passive: true});
addEventListener('resize', later);
// Pictures that load and questions that open change the page's height.
new ResizeObserver(later).observe(document.body);
document.head.append(style);
document.body.append(bar, b);
draw();
}

// The menu on phones and tablets.
{
const button = document.querySelector('.mb'), menu = document.querySelector('#menu');
const set = open => {
  menu.classList.toggle('open', open);
  button.setAttribute('aria-expanded', open);
  button.setAttribute('aria-label', open ? 'Close the menu' : 'Menu');
};
button.hidden = false;
button.onclick = () => set(!menu.classList.contains('open'));
menu.addEventListener('click', e => { if (e.target.closest('a')) set(false); });
addEventListener('pointerdown', e => { if (!e.target.closest('.bar')) set(false); });
addEventListener('keydown', e => {
  if (e.key !== 'Escape' || !menu.classList.contains('open')) return;
  set(false);
  button.focus();
});
// Turning a tablet can bring back the full header.
matchMedia('(max-width:1020px)').addEventListener('change', () => set(false));
}
