// Opens the player's own email with the message filled in. The website sends nothing.
{
const TO = 'bijoysarkar7252@gmail.com';
// Windows cuts off email links that are longer than about 2,000 letters.
const LIMITS = {mailto: 1900, gmail: 7500};
const $ = id => document.getElementById(id);
const message = $('message'), done = $('done');
const say = text => { done.textContent = text; };
const mark = bad => {
  message.setAttribute('aria-invalid', bad);
  $('message-e').textContent = bad ? 'Write your message.' : '';
  $('message-e').hidden = !bad;
};
const body = () => [message.value.trim(), $('name').value.trim()].filter(Boolean).join('\n\n').replace(/\r?\n/g, '\r\n');
const link = (kind, text) => {
  const subject = encodeURIComponent(`ZORDAR: ${$('topic').value}`), words = encodeURIComponent(text);
  return kind === 'gmail'
    ? `https://mail.google.com/mail/?view=cm&fs=1&to=${encodeURIComponent(TO)}&su=${subject}&body=${words}`
    : `mailto:${TO}?subject=${subject}&body=${words}`;
};
const write = kind => {
  if (!message.value.trim()) { say(''); mark(true); message.focus(); return; }
  mark(false);
  let to = link(kind, body());
  say(kind === 'gmail' ? 'Gmail is open in a new tab. Press Send there.' : 'Press Send in your email app. If nothing opened, use Gmail or copy the address.');
  if (to.length > LIMITS[kind]) {
    // Writing in Hindi or Bengali makes the link several times longer.
    to = link(kind, 'Paste your message here');
    const failed = () => say('Your message is too long to fill in. Copy it from the box above and paste it into the email.');
    if (navigator.clipboard) navigator.clipboard.writeText(body()).then(() => say('Your message is long, so we copied it. Paste it into the email, then press Send.'), failed);
    else failed();
  }
  if (kind === 'gmail') open(to, '_blank', 'noopener');
  else location.href = to;
};
$('form').addEventListener('submit', e => { e.preventDefault(); write('mailto'); });
$('gmail').addEventListener('click', () => write('gmail'));
message.addEventListener('input', () => { if (message.value.trim()) mark(false); });
$('copy').addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText(TO);
    $('copy').textContent = 'Copied';
    setTimeout(() => { $('copy').textContent = 'Copy the address'; }, 2000);
  } catch {
    getSelection().selectAllChildren(document.querySelector('.mail'));
  }
});
}
