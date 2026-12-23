// Turns the form into a GitHub report. Nothing is sent from here: the answers go
// into the address of GitHub's own form, which the player reads and posts.
{
const REPO = 'https://github.com/BijoySarkar19/zordar';
// GitHub refuses addresses much longer than this.
const LONGEST = 7500;
const $ = id => document.getElementById(id);
const form = $('form'), done = $('done');
const KINDS = {
  bug: {file: 'bug_report.yml', box: 'bug', need: ['title', 'what', 'steps', 'phone'], send: ['what', 'steps', 'phone', 'version', 'match']},
  idea: {file: 'feature_request.yml', box: 'ideas', need: ['title', 'idea', 'why'], send: ['idea', 'why']},
};
const ERRORS = {
  title: 'Write a short title.',
  what: 'Tell us what happened.',
  steps: 'Write the steps, or “It happened once”.',
  phone: 'Write your phone’s name and Android version.',
  idea: 'Tell us your idea.',
  why: 'Tell us why it would help.',
};
const kind = () => KINDS[form.elements.kind.value];
const say = text => { done.textContent = text; };
const value = id => {
  const text = $(id).value.trim();
  if (id !== 'match' || !$('light').value) return text;
  return [text, `Room light: ${$('light').value}`].filter(Boolean).join('. ');
};
const mark = (id, bad) => {
  $(id).setAttribute('aria-invalid', bad);
  $(id + '-e').textContent = bad ? ERRORS[id] : '';
  $(id + '-e').hidden = !bad;
};
const ready = () => {
  const empty = kind().need.filter(id => { const bad = !value(id); mark(id, bad); return bad; });
  if (!empty.length) return true;
  say('');
  $(empty[0]).focus();
  return false;
};
const link = (answer = value) => {
  const {file, send} = kind();
  const parts = [['template', file], ['title', value('title')], ...send.map(id => [id, answer(id)])];
  return `${REPO}/issues/new?` + parts.filter(p => p[1]).map(([k, v]) => `${k}=${encodeURIComponent(v)}`).join('&');
};
const text = () => [value('title'), ...kind().send.filter(value).map(id => {
  const label = document.querySelector(`label[for=${id}]`).firstChild.textContent.trim();
  return `${label}\n${value(id)}`;
})].join('\n\n');

const show = () => {
  for (const k of Object.values(KINDS)) $(k.box).hidden = k !== kind();
  $('title').placeholder = kind() === KINDS.bug ? 'The app closes when I scan my outfit' : 'Team colours on the map';
  say('');
};
for (const radio of form.elements.kind) radio.addEventListener('change', show);
// The browser can bring back the last choice when somebody returns to the page.
addEventListener('pageshow', show);
form.addEventListener('input', e => { if (e.target.getAttribute('aria-invalid') === 'true' && value(e.target.id)) mark(e.target.id, false); });

form.addEventListener('submit', e => {
  e.preventDefault();
  if (!ready()) return;
  const to = link();
  if (to.length > LONGEST) {
    // Writing in Hindi or Bengali makes the address several times longer.
    const short = link(id => $(id).tagName === 'TEXTAREA' ? 'Paste your report here' : value(id));
    navigator.clipboard?.writeText(text()).then(() => {
      say('Your report is long, so we copied it. In the new tab, paste it over “Paste your report here”.');
    }, () => say('Your report is long. Press Copy my report, then paste it in the new tab.'));
    open(short, '_blank', 'noopener');
    return;
  }
  open(to, '_blank', 'noopener');
  say('Your report is open in a new tab. This page keeps your words until you close it.');
});

$('copy').addEventListener('click', async () => {
  if (!ready()) return;
  try {
    await navigator.clipboard.writeText(text());
    say('Copied. You can paste it into a GitHub report or a message.');
  } catch {
    say('Your browser did not allow copying. Press Continue on GitHub instead.');
  }
});

// Android browsers can tell the page the phone's model, but only when asked.
if (navigator.userAgentData?.platform === 'Android') {
  $('mine').hidden = false;
  $('mine').addEventListener('click', async () => {
    const {model, platformVersion} = await navigator.userAgentData.getHighEntropyValues(['model', 'platformVersion']);
    $('phone').value = [model, platformVersion && `Android ${platformVersion.split('.')[0]}`].filter(Boolean).join(', ');
    if (value('phone')) mark('phone', false);
    $('phone').focus();
  });
}
}
