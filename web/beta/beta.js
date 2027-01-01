// Halaman beta ikut tahap Play Store yang dipilih di panel admin. Tanpa jawaban server, tetap tahap menunggu.
fetch('../api/halaman').then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then(({ atur: { play } }) => {
  for (const a of document.querySelectorAll('[data-tautan]')) if (play[a.dataset.tautan]) a.href = play[a.dataset.tautan];
  for (const e of document.querySelectorAll('[data-tahap]')) e.hidden = !e.dataset.tahap.split(' ').includes(play.tahap);
}).catch(() => {});
