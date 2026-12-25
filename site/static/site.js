const $ = (s) => document.querySelector(s);
const root = document.documentElement;

// Light or dark: the device's choice until the reader makes one.
$('.look-button').onclick = () => {
  const now = root.dataset.look ?? (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
  root.dataset.look = now === 'dark' ? 'light' : 'dark';
  try { localStorage.setItem('look', root.dataset.look); } catch {}
};

$('.menu-button').onclick = (e) => {
  const open = document.body.classList.toggle('menu-open');
  e.currentTarget.setAttribute('aria-expanded', open);
};
const here = $('.side [aria-current]');
if (here) $('.side').scrollTop = here.offsetTop - $('.side').clientHeight / 2;

for (const pre of document.querySelectorAll('pre.code')) {
  const button = Object.assign(document.createElement('button'), { className: 'copy', textContent: 'Copy' });
  button.onclick = async () => {
    await navigator.clipboard.writeText(pre.querySelector('code').textContent);
    button.textContent = 'Copied';
    setTimeout(() => { button.textContent = 'Copy'; }, 1500);
  };
  (pre.closest('.codebox') ?? pre).append(button);
}

// Marks the part of the page that is on the screen.
const marks = new Map([...document.querySelectorAll('.toc a')].map((a) => [a.hash.slice(1), a]));
if (marks.size) {
  const heads = [...marks.keys()].map((id) => document.getElementById(id));
  const mark = () => {
    const now = heads.findLast((h) => h.getBoundingClientRect().top < 120) ?? heads[0];
    for (const [id, a] of marks) a.classList.toggle('on', id === now.id);
  };
  addEventListener('scroll', mark, { passive: true });
  mark();
}

const dialog = $('dialog.search');
const input = dialog.querySelector('input');
const list = dialog.querySelector('ul');
let pages;
const openSearch = async () => {
  dialog.showModal();
  pages ??= await (await fetch('/search.json')).json();
  input.oninput(); // for what was typed while it loaded
};
$('.search-button').onclick = openSearch;
addEventListener('keydown', (e) => {
  if ((e.key === '/' || (e.key === 'k' && (e.metaKey || e.ctrlKey))) && !dialog.open) {
    e.preventDefault();
    openSearch();
  }
});
dialog.onclick = (e) => { if (e.target === dialog) dialog.close(); };
const score = (p, words) => {
  let all = 0;
  for (const w of words) {
    const s = (p.t.toLowerCase().includes(w) ? 10 : 0) + (p.d.toLowerCase().includes(w) ? 4 : 0) + (p.x.toLowerCase().includes(w) ? 1 : 0);
    if (!s) return 0;
    all += s;
  }
  return all;
};
input.oninput = () => {
  const words = input.value.toLowerCase().split(/\s+/).filter(Boolean);
  const found = !words.length || !pages ? [] : pages
    .map((p) => [score(p, words), p]).filter(([s]) => s).sort((a, b) => b[0] - a[0]).slice(0, 12);
  list.replaceChildren(...found.map(([, p]) => {
    const li = document.createElement('li'), a = document.createElement('a'), span = document.createElement('span');
    a.href = p.u;
    a.textContent = p.t;
    span.textContent = p.d;
    a.append(span);
    li.append(a);
    return li;
  }));
  if (words.length && pages && !found.length) list.textContent = 'Nothing found';
};
dialog.querySelector('form').onsubmit = (e) => {
  if (e.submitter && document.activeElement !== input) return;
  const first = list.querySelector('a');
  if (first) { e.preventDefault(); location.href = first.href; }
};
