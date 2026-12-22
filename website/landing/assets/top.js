// The round button that returns to the top. Its ring fills as you scroll.
{
const style = document.createElement('style');
style.textContent = `
#up{position:fixed;right:max(18px,env(safe-area-inset-right));bottom:max(18px,env(safe-area-inset-bottom));z-index:25;width:60px;height:60px;padding:0;border:0;border-radius:50%;background:#1B33DD;color:#fff;cursor:pointer;box-shadow:0 8px 26px #0A0F3D59;opacity:0;visibility:hidden;transform:translateY(14px) scale(.9);transition:opacity .25s,transform .35s cubic-bezier(.22,1.2,.36,1),visibility 0s .25s}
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
let waiting = false;
const draw = () => {
  waiting = false;
  const all = document.documentElement.scrollHeight - innerHeight;
  ring.style.strokeDashoffset = 100 - 100 * Math.min(1, all > 0 ? scrollY / all : 0);
  b.classList.toggle('on', scrollY > innerHeight * .6);
};
const later = () => { if (!waiting) { waiting = true; requestAnimationFrame(draw); } };
b.onclick = () => {
  scrollTo({top: 0, behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth'});
  // Keyboard users continue from the top, because the button is about to hide.
  document.querySelector('.skip')?.focus({preventScroll: true});
  document.activeElement?.blur();
};
addEventListener('scroll', later, {passive: true});
addEventListener('resize', later);
document.head.append(style);
document.body.append(b);
draw();
}
