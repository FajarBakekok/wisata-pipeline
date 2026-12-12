/* Jelajah Surabaya - dashboard kunjungan wisata. JavaScript murni, tanpa library. */
(function () {
  'use strict';

  // ---------- Konfigurasi: ubah di sini bila path berbeda ----------
  const BASE = '../data/'; // halaman di /dashboard/, CSV di /data/ (path relatif)
  const FILES = {
    wisata: 'wisata_clean.csv',
    ringkasan: 'ringkasan_wisata.csv',
    qc: 'qc_report.csv',
    wlStatus: 'weblog_status.csv',
    wlPath: 'weblog_top_path.csv',
    status: 'status.json' // TAMBAHAN opsional, dibuat status_pipeline.sh
  };
  const KOLOM = ['tanggal', 'tahun', 'bulan', 'destinasi', 'kategori', 'wisman',
    'wisnus', 'total', 'persen_wisman', 'flag_nol', 'flag_sama_bulan_lalu'];
  const BLN = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep',
    'Okt', 'Nov', 'Des'];
  const ANGKA = new Intl.NumberFormat('id-ID');
  const RINGKAS = new Intl.NumberFormat('id-ID',
    { notation: 'compact', maximumFractionDigits: 1 });
  const LABEL_QC = {
    baris_mentah: 'Baris data mentah', baris_ditolak: 'Baris ditolak (rusak)',
    duplikat_kunci: 'Duplikat dibuang', baris_bersih: 'Baris data bersih',
    nama_dirapikan: 'Nama destinasi dirapikan', flag_nol: 'Baris bernilai nol',
    flag_sama_bulan_lalu: 'Baris sama dengan bulan lalu',
    destinasi_unik: 'Jumlah destinasi', periode_awal: 'Periode awal',
    periode_akhir: 'Periode akhir'
  };

  const STATE = { rows: [], got: {}, tahun: 'all', kategori: 'all' };

  // ---------- Fungsi bantu ----------
  const $ = (id) => document.getElementById(id);
  const SVGNS = 'http://www.w3.org/2000/svg';
  // Semua teks dari CSV dimasukkan lewat textContent (bukan innerHTML) agar aman.
  function el(tag, cls, text) {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined) n.textContent = text;
    return n;
  }
  function svgEl(tag, attrs, text) {
    const n = document.createElementNS(SVGNS, tag);
    for (const k in attrs) n.setAttribute(k, attrs[k]);
    if (text !== undefined) n.textContent = text;
    return n;
  }
  const sum = (arr, f) => arr.reduce((a, r) => a + f(r), 0);
  const pct = (a, b) => (b > 0 ? (100 * a) / b : 0);
  const fmtPct = (v) => v.toLocaleString('id-ID', { maximumFractionDigits: 1 }) + '%';
  const labelBulan = (t) => BLN[Number(t.slice(5, 7)) - 1] + ' ' + t.slice(0, 4);

  function niceMax(v) {
    if (!(v > 0)) return 1;
    const p = Math.pow(10, Math.floor(Math.log10(v)));
    const n = v / p;
    return (n <= 1 ? 1 : n <= 2 ? 2 : n <= 5 ? 5 : 10) * p;
  }

  function parseCSV(text) {
    text = text.replace(/^\uFEFF/, '');
    const rows = [];
    let row = [], cur = '', q = false;
    for (let i = 0; i < text.length; i++) {
      const c = text[i];
      if (q) {
        if (c === '"') {
          if (text[i + 1] === '"') { cur += '"'; i++; } else q = false;
        } else cur += c;
      } else if (c === '"') q = true;
      else if (c === ',') { row.push(cur); cur = ''; }
      else if (c === '\n') { row.push(cur); rows.push(row); row = []; cur = ''; }
      else if (c !== '\r') cur += c;
    }
    if (cur !== '' || row.length) { row.push(cur); rows.push(row); }
    return rows.filter((r) => r.some((x) => x.trim() !== ''));
  }
  function toObjects(rows) {
    const head = rows[0].map((s) => s.trim());
    return rows.slice(1).map((r) => {
      const o = {};
      head.forEach((h, i) => { o[h] = (r[i] === undefined ? '' : r[i]).trim(); });
      return o;
    });
  }
  async function ambil(nama) {
    // no-cache = browser selalu bertanya ke server (dapat 304 bila tidak berubah)
    const res = await fetch(BASE + nama, { cache: 'no-cache' });
    if (!res.ok) throw new Error(nama + ': HTTP ' + res.status);
    return { text: await res.text(), modified: res.headers.get('Last-Modified') };
  }

  // ---------- Pengolahan data ----------
  function olahWisata(text) {
    const rows = parseCSV(text);
    if (rows.length < 2) throw new Error('wisata_clean.csv kosong.');
    const head = rows[0].map((s) => s.trim());
    const hilang = KOLOM.filter((k) => head.indexOf(k) < 0);
    if (hilang.length) {
      throw new Error('Kolom tidak ada di wisata_clean.csv: ' + hilang.join(', '));
    }
    const out = toObjects(rows).map((o) => ({
      tanggal: o.tanggal, tahun: Number(o.tahun), bulan: Number(o.bulan),
      destinasi: o.destinasi, kategori: o.kategori,
      wisman: Number(o.wisman) || 0, wisnus: Number(o.wisnus) || 0,
      total: Number(o.total) || 0,
      nol: o.flag_nol === 'Ya', sama: o.flag_sama_bulan_lalu === 'Ya'
    })).filter((r) => r.tahun > 1900 && r.bulan >= 1 && r.bulan <= 12 && r.destinasi);
    if (!out.length) throw new Error('Tidak ada baris valid di wisata_clean.csv.');
    return out;
  }
  function groupBy(rows, key) {
    const m = new Map();
    rows.forEach((r) => {
      let g = m.get(r[key]);
      if (!g) {
        g = { nama: r[key], kategori: r.kategori, total: 0, wisnus: 0, wisman: 0 };
        m.set(r[key], g);
      }
      g.total += r.total; g.wisnus += r.wisnus; g.wisman += r.wisman;
    });
    return Array.from(m.values()).sort((a, b) => b.total - a.total);
  }
  function perBulan(rows) {
    const m = new Map();
    rows.forEach((r) => {
      let g = m.get(r.tanggal);
      if (!g) {
        g = { tanggal: r.tanggal, wisnus: 0, wisman: 0, n: 0, sama: 0 };
        m.set(r.tanggal, g);
      }
      g.wisnus += r.wisnus; g.wisman += r.wisman; g.n++;
      if (r.sama) g.sama++;
    });
    return Array.from(m.values()).sort((a, b) => (a.tanggal < b.tanggal ? -1 : 1));
  }
  function bulanPerTahun(rows) {
    const m = new Map();
    rows.forEach((r) => {
      if (!m.has(r.tahun)) m.set(r.tahun, new Set());
      m.get(r.tahun).add(r.bulan);
    });
    return m;
  }
  function rentang(set) {
    const a = Array.from(set).sort((x, y) => x - y);
    const lurus = a[a.length - 1] - a[0] + 1 === a.length;
    return lurus ? BLN[a[0] - 1] + '–' + BLN[a[a.length - 1] - 1]
      : a.map((b) => BLN[b - 1]).join(', ');
  }
  function terfilter() {
    return STATE.rows.filter((r) =>
      (STATE.tahun === 'all' || r.tahun === Number(STATE.tahun)) &&
      (STATE.kategori === 'all' || r.kategori === STATE.kategori));
  }

  // ---------- Komponen tampilan ----------
  function barList(host, items, opsi) {
    host.replaceChildren();
    if (!items.length) { host.append(el('p', 'muted', 'Belum ada data.')); return; }
    const mx = Math.max.apply(null, items.map((i) => i.value)) || 1;
    items.forEach((it) => {
      const row = el('div', 'bar-row');
      const lab = el('div', 'bar-label', it.label);
      if (it.note) lab.append(el('small', '', it.note));
      const track = el('div', 'bar-track');
      const fill = el('div', 'bar-fill ' + ((opsi && opsi.cls) || it.cls || ''));
      fill.style.width = Math.max(1.5, (100 * it.value) / mx) + '%';
      track.append(fill);
      row.append(lab, track, el('div', 'bar-val', ANGKA.format(it.value)));
      host.append(row);
    });
  }

  function lineChart(host, pts, cls, judul) {
    host.replaceChildren();
    if (!pts.length) { host.append(el('p', 'muted', 'Belum ada data.')); return; }
    const W = 640, H = 240, m = { l: 58, r: 16, t: 16, b: 34 };
    const iw = W - m.l - m.r, ih = H - m.t - m.b;
    const mx = niceMax(Math.max.apply(null, pts.map((p) => p.v)));
    const x = (i) => m.l + (pts.length === 1 ? iw / 2 : (iw * i) / (pts.length - 1));
    const y = (v) => m.t + ih - (ih * v) / mx;
    const svg = svgEl('svg', { viewBox: '0 0 ' + W + ' ' + H, role: 'img',
      'aria-label': judul, class: 'chart ' + cls });
    for (let t = 0; t <= 4; t++) {
      const yy = y((mx * t) / 4);
      svg.append(svgEl('line', { x1: m.l, x2: W - m.r, y1: yy, y2: yy, class: 'grid' }));
      svg.append(svgEl('text', { x: m.l - 8, y: yy + 4, class: 'tick end' },
        RINGKAS.format((mx * t) / 4)));
    }
    const step = Math.ceil(pts.length / 8);
    pts.forEach((p, i) => {
      if (i % step === 0) {
        svg.append(svgEl('text', { x: x(i), y: H - 10, class: 'tick mid' }, p.label));
      }
    });
    const d = pts.map((p, i) => (i ? 'L' : 'M') + x(i).toFixed(1) + ' ' + y(p.v).toFixed(1));
    if (pts.length > 1) {
      svg.append(svgEl('path', { d: d.join(' ') + ' L' + x(pts.length - 1).toFixed(1) +
        ' ' + y(0) + ' L' + x(0).toFixed(1) + ' ' + y(0) + ' Z', class: 'area' }));
      svg.append(svgEl('path', { d: d.join(' '), class: 'line' }));
    }
    pts.forEach((p, i) => {
      const g = svgEl('g', {});
      if (p.mark) g.append(svgEl('circle', { cx: x(i), cy: y(p.v), r: 9, class: 'ring' }));
      const c = svgEl('circle', { cx: x(i), cy: y(p.v), r: 4, class: 'dot' });
      c.append(svgEl('title', {}, p.label + ': ' + ANGKA.format(p.v) + ' kunjungan' +
        (p.mark ? ' (banyak destinasi bernilai sama dengan bulan lalu)' : '')));
      g.append(c);
      svg.append(g);
    });
    host.append(svg);
  }

  function tabel(host, kepala, baris) {
    host.replaceChildren();
    const t = el('table', 'tabel');
    const hr = el('tr');
    kepala.forEach((k, i) => hr.append(el('th', i > 1 ? 'num' : '', k)));
    const th = el('thead');
    th.append(hr);
    t.append(th);
    const tb = el('tbody');
    baris.forEach((b) => {
      const tr = el('tr');
      b.forEach((v, i) => tr.append(el('td', i > 1 ? 'num' : '', String(v))));
      tb.append(tr);
    });
    t.append(tb);
    host.append(t);
  }

  function dl(host, pasangan) {
    host.replaceChildren();
    pasangan.forEach((p) => { host.append(el('dt', '', p[0]), el('dd', '', p[1])); });
  }

  // ---------- Render bagian yang mengikuti filter ----------
  function renderKpi(f) {
    const total = sum(f, (r) => r.total), wn = sum(f, (r) => r.wisnus);
    const wm = sum(f, (r) => r.wisman);
    const bulan = new Set(f.map((r) => r.tanggal)).size;
    const dest = new Set(f.map((r) => r.destinasi)).size;
    $('kpi-total').textContent = ANGKA.format(total);
    $('kpi-total-sub').textContent = 'dalam ' + bulan + ' bulan data';
    $('kpi-wisnus').textContent = ANGKA.format(wn);
    $('kpi-wisnus-sub').textContent = fmtPct(pct(wn, total)) + ' dari total';
    $('kpi-wisman').textContent = ANGKA.format(wm);
    $('kpi-wisman-sub').textContent = fmtPct(pct(wm, total)) + ' dari total';
    $('kpi-dest').textContent = ANGKA.format(dest);
    $('hero-judul').textContent = total > 0
      ? RINGKAS.format(total) + ' kunjungan wisata tercatat di ' + dest + ' destinasi Surabaya'
      : 'Belum ada data untuk filter ini';
    const bt = bulanPerTahun(STATE.rows);
    let info;
    if (!f.length) info = 'Tidak ada data untuk pilihan ini.';
    else if (STATE.tahun === 'all') {
      const t = Array.from(new Set(f.map((r) => r.tanggal))).sort();
      info = 'Periode data: ' + labelBulan(t[0]) + ' sampai ' + labelBulan(t[t.length - 1]) +
        ' (' + bulan + ' bulan).';
    } else {
      const s = bt.get(Number(STATE.tahun));
      info = 'Tahun ' + STATE.tahun + ': bulan ' + rentang(s) + ' (' + s.size + ' bulan)' +
        (s.size < 12 ? '. Belum satu tahun penuh, jangan dibandingkan langsung ' +
          'dengan tahun lain.' : '.');
    }
    $('periode-info').textContent = info;
  }

  function renderBanding() {
    const host = $('banding-isi');
    host.replaceChildren();
    const rows = STATE.rows.filter((r) =>
      STATE.kategori === 'all' || r.kategori === STATE.kategori);
    const bt = bulanPerTahun(rows);
    const tahun = Array.from(bt.keys()).sort();
    const last = tahun[tahun.length - 1], prev = last - 1;
    const bl = bt.get(last), bp = bt.get(prev);
    const ok = bl && bp && Array.from(bl).every((b) => bp.has(b));
    if (!ok) {
      host.append(el('p', 'muted',
        'Perbandingan bulan yang sama belum bisa dihitung ' +
        '(data tahun sebelumnya tidak lengkap).'));
      return;
    }
    const a = rows.filter((r) => r.tahun === last);
    const b = rows.filter((r) => r.tahun === prev && bl.has(r.bulan));
    const lab = rentang(bl);
    host.append(el('p', 'banding-judul', lab + ' ' + last + ' dibanding ' + lab + ' ' + prev));
    [['Total', 'total'], ['Wisatawan nusantara', 'wisnus'], ['Wisatawan mancanegara', 'wisman']]
      .forEach((p) => {
        const va = sum(a, (r) => r[p[1]]), vb = sum(b, (r) => r[p[1]]);
        const d = vb > 0 ? (100 * (va - vb)) / vb : 0;
        const row = el('div', 'banding-row');
        row.append(el('span', '', p[0]));
        row.append(el('span', 'num', ANGKA.format(vb) + ' → ' + ANGKA.format(va)));
        row.append(el('span', 'delta ' + (d >= 0 ? 'naik' : 'turun'),
          (d >= 0 ? '▲ ' : '▼ ') + fmtPct(Math.abs(d))));
        host.append(row);
      });
    host.append(el('p', 'muted kecil',
      'Memakai bulan yang sama di kedua tahun agar adil.'));
  }

  function renderTren(f) {
    const pb = perBulan(f);
    const mk = (g) => g.n > 0 && g.sama / g.n >= 0.5;
    lineChart($('chart-wisnus'), pb.map((g) => ({ label: labelBulan(g.tanggal),
      v: g.wisnus, mark: mk(g) })), 'seri-nusantara', 'Tren bulanan wisatawan nusantara');
    lineChart($('chart-wisman'), pb.map((g) => ({ label: labelBulan(g.tanggal),
      v: g.wisman, mark: mk(g) })), 'seri-mancanegara', 'Tren bulanan wisatawan mancanegara');
    const flagged = pb.filter(mk).map((g) => labelBulan(g.tanggal));
    $('tren-catatan').textContent = flagged.length
      ? 'Lingkaran putus-putus menandai bulan ketika separuh destinasi atau lebih ' +
        'punya angka ' +
        'persis sama dengan bulan sebelumnya: ' + flagged.join(', ') +
        '. Ini perlu dikonfirmasi ke penerbit data, bukan otomatis salah.'
      : 'Tidak ada bulan yang ditandai angka identik pada pilihan ini.';
  }

  function renderKategoriDestinasi(f) {
    const kat = groupBy(f, 'kategori').map((g) => ({ label: g.nama, value: g.total,
      note: 'wisman ' + fmtPct(pct(g.wisman, g.total)) }));
    barList($('bar-kategori'), kat, { cls: 'laut' });
    const dest = groupBy(f, 'destinasi');
    barList($('bar-top'), dest.slice(0, 5).map((g) => ({ label: g.nama, value: g.total,
      note: g.kategori + ' · wisman ' + fmtPct(pct(g.wisman, g.total)) })), { cls: 'laut' });
    tabel($('tabel-semua'), ['Destinasi', 'Kategori', 'Nusantara', 'Mancanegara', 'Total'],
      dest.map((g) => [g.nama, g.kategori, ANGKA.format(g.wisnus),
        ANGKA.format(g.wisman), ANGKA.format(g.total)]));
  }

  function renderTransparansi(f) {
    const n = f.length;
    const dari = ' dari ' + ANGKA.format(n);
    $('tr-nol').textContent = ANGKA.format(f.filter((r) => r.nol).length) + dari;
    $('tr-sama').textContent = ANGKA.format(f.filter((r) => r.sama).length) + dari;
  }

  function render() {
    const f = terfilter();
    renderKpi(f); renderBanding(); renderTren(f);
    renderKategoriDestinasi(f); renderTransparansi(f);
  }

  // ---------- Bagian yang tidak mengikuti filter ----------
  function pasangan(text) {
    return parseCSV(text).slice(1).map((r) => [r[0].trim(), (r[1] || '').trim()]);
  }
  function renderPipeline() {
    const g = STATE.got;
    const stHost = $('pipeline-status');
    if (g.status) {
      try {
        const s = JSON.parse(g.status.text);
        const kls = s.status === 'OK' ? 'ok' : s.status === 'GAGAL' ? 'gagal' : 'peringatan';
        stHost.replaceChildren(el('span', 'badge ' + kls, String(s.status)));
        const d = el('dl', 'dl');
        dl(d, [['Mulai', s.mulai || '-'], ['Selesai', s.selesai || '-'],
          ['Durasi', s.durasi_detik ? s.durasi_detik + ' detik' : '-'],
          ['Error / peringatan', (s.jumlah_error || 0) + ' / ' + (s.jumlah_warn || 0)],
          ['Resource', s.resource || '-'], ['Backup terakhir', s.backup_terakhir || '-']]);
        stHost.append(d);
      } catch (e) { stHost.replaceChildren(el('p', 'muted', 'status.json tidak terbaca.')); }
    } else {
      stHost.replaceChildren(el('p', 'muted',
        'Status pipeline belum tersedia (jalankan scripts/status_pipeline.sh).'));
    }

    const qcHost = $('qc-isi');
    if (g.qc) {
      const p = pasangan(g.qc.text);
      const d = el('dl', 'dl');
      dl(d, p.map((x) => [LABEL_QC[x[0]] || x[0],
        /^\d+$/.test(x[1]) ? ANGKA.format(Number(x[1])) : x[1]]));
      qcHost.replaceChildren(d);
    } else qcHost.replaceChildren(el('p', 'muted', 'qc_report.csv belum tersedia.'));

    const kons = $('konsistensi');
    if (g.ringkasan) {
      const map = {};
      pasangan(g.ringkasan.text).forEach((x) => { map[x[0]] = Number(x[1]); });
      const wm = sum(STATE.rows, (r) => r.wisman), wn = sum(STATE.rows, (r) => r.wisnus);
      const cocok = map.total_wisman === wm && map.total_wisnus === wn;
      kons.textContent = cocok
        ? '✓ Total di dashboard sama dengan ringkasan_wisata.csv.'
        : '⚠ Total di dashboard berbeda dari ringkasan_wisata.csv. Jalankan ulang pipeline.';
      kons.className = 'kecil ' + (cocok ? 'ok-teks' : 'peringatan-teks');
    } else kons.textContent = '';

    const ws = $('weblog-status'), wp = $('weblog-path');
    if (g.wlStatus) {
      barList(ws, pasangan(g.wlStatus.text).map((x) => ({ label: 'HTTP ' + x[0],
        value: Number(x[1]) || 0, cls: 's' + x[0].charAt(0) })));
    } else ws.replaceChildren(el('p', 'muted', 'weblog_status.csv belum tersedia.'));
    if (g.wlPath) {
      barList(wp, pasangan(g.wlPath.text).map((x) => ({ label: x[0],
        value: Number(x[1]) || 0 })), { cls: 'laut' });
    } else wp.replaceChildren(el('p', 'muted', 'weblog_top_path.csv belum tersedia.'));
  }

  // ---------- Filter, banner, pemuatan ----------
  function isiFilter() {
    const bt = bulanPerTahun(STATE.rows);
    const th = $('f-tahun'), kt = $('f-kategori');
    th.replaceChildren(new Option('Semua tahun', 'all'));
    Array.from(bt.keys()).sort().forEach((t) => {
      const s = bt.get(t);
      th.append(new Option(t + (s.size < 12 ? ' (' + rentang(s) + ')' : ''), String(t)));
    });
    kt.replaceChildren(new Option('Semua kategori', 'all'));
    Array.from(new Set(STATE.rows.map((r) => r.kategori))).sort()
      .forEach((k) => kt.append(new Option(k, k)));
    const ada = (sel, v) => Array.from(sel.options).some((o) => o.value === v);
    th.value = ada(th, STATE.tahun) ? STATE.tahun : 'all';
    kt.value = ada(kt, STATE.kategori) ? STATE.kategori : 'all';
    STATE.tahun = th.value; STATE.kategori = kt.value;
  }
  function banner(jenis, teks) {
    const b = $('banner');
    b.className = 'banner ' + jenis;
    b.textContent = teks;
    b.hidden = !teks;
  }
  function waktu(s) {
    if (!s) return '-';
    const d = new Date(s);
    return isNaN(d) ? '-' : d.toLocaleString('id-ID',
      { dateStyle: 'long', timeStyle: 'short', timeZone: 'Asia/Jakarta' }) + ' WIB';
  }

  async function init() {
    $('btn-reload').disabled = true;
    banner('', '');
    const nama = Object.keys(FILES);
    const hasil = await Promise.allSettled(nama.map((k) => ambil(FILES[k])));
    const got = {}, hilang = [];
    hasil.forEach((r, i) => {
      if (r.status === 'fulfilled') got[nama[i]] = r.value; else hilang.push(FILES[nama[i]]);
    });
    $('btn-reload').disabled = false;
    if (!got.wisata) {
      banner('error', 'Data utama tidak bisa dimuat (' + FILES.wisata + '). ' +
        'Jalankan scripts/publish.sh lalu muat ulang. Detail: tab Network di browser (F12).');
      return;
    }
    try { STATE.rows = olahWisata(got.wisata.text); }
    catch (e) { banner('error', e.message); return; }
    STATE.got = got;
    $('diperbarui').textContent = waktu(got.wisata.modified);
    isiFilter();
    render();
    renderPipeline();
    const opsional = hilang.filter((n) => n !== FILES.status);
    if (opsional.length) {
      banner('peringatan', 'Sebagian berkas belum tersedia: ' + opsional.join(', '));
    }
    console.info('Dashboard dimuat: ' + STATE.rows.length + ' baris wisata.');
  }

  document.addEventListener('DOMContentLoaded', () => {
    $('f-tahun').addEventListener('change', (e) => { STATE.tahun = e.target.value; render(); });
    $('f-kategori').addEventListener('change', (e) => {
      STATE.kategori = e.target.value; render();
    });
    $('btn-reset').addEventListener('click', () => {
      STATE.tahun = 'all'; STATE.kategori = 'all';
      $('f-tahun').value = 'all'; $('f-kategori').value = 'all'; render();
    });
    $('btn-reload').addEventListener('click', init);
    init();
  });
})();
