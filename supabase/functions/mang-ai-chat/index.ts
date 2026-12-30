// Supabase Edge Function: mang-ai-chat
// Gerbang Mang AI untuk SEMUA user SSR-SPACE. Auth: JWT user +
// anggota org. Kuota: RPC check_quota('ai') (Gratis 30/bulan,
// Pro 1.000/bulan — migration_41). Pemakaian dicatat via
// record_ai_usage SETELAH sukses.
// Model server SAMA dengan jalur kunci manual (+373):
// ocz/mimo-v2.6-flash-free lewat router Sendy (menggantikan
// sb/google/gemini-3.5-flash-lite — kredit SandBase habis)
// (router.pos-ssr.site), kunci dipegang server sebagai Edge
// Function secret MANG_AI_ROUTER_KEY — TIDAK di APK, TIDAK
// ditampilkan ke pengguna. Cadangan satu router yang sama bila
// model utama kena limit sesaat. Jalur free-tier gateway lama
// (pesan "free usage limit") dipensiunkan.
// Secrets: MANG_AI_ROUTER_KEY, MANG_AI_ROUTER_URL (opsional).
// Deploy: supabase functions deploy mang-ai-chat
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SERVER_MODEL = "ocz/mimo-v2.6-flash-free";
// Cadangan yang sama dengan jalur 9router manual
// (fondasi_aman nineFallbackModels) — semuanya vision.
const FALLBACK_MODELS = [
  "ocz/mimo-v2.5-free",
  "ocz/muse-spark-1.3-contributor-free",
  "tokenharbor/deepseek-v4.1-flash:free",
];
// Suara (input_audio WAV): hanya model audio-input (MiMo).
const VOICE_MODELS = [SERVER_MODEL, "ocz/mimo-v2.5-free"];

// ===== Batch 284 tahap E: pipeline receipt server-side =====
// Prompt receipt dirakit di sini (kategori org dibaca dari DB),
// keluaran model dinormalisasi jadi JSON ketat untuk parser
// tunggal klien. Request gaya lama (prompt/model dari klien)
// tetap diterima: model klien yang allowlist tetap dihormati,
// prompt klien diganti prompt server khusus kind receipt.
const DEFAULT_RECEIPT_CATEGORIES = [
  "Makanan",
  "Transportasi",
  "Belanja",
  "Tagihan",
  "Kesehatan",
  "Pendidikan",
  "Hiburan",
  "Pulsa & Internet",
  "Tabungan",
  "Lainnya",
];

// Cermin scanReceiptSystemPrompt Dart (format baris — terbukti
// robust untuk LLM) dengan daftar kategori dari server.
function receiptSystemPrompt(categories: string[]): string {
  const cats = categories
    .map((c) => c.trim())
    .filter((c) => c.length > 0)
    .join(", ");
  return "Kamu pengurai struk belanja Indonesia. Baca gambar struk dengan teliti " +
    "dari atas sampai bawah. Balas HANYA teks dengan format persis seperti contoh " +
    "ini, tanpa markdown, tanpa penjelasan, tanpa teks lain:\n" +
    "MERCHANT: Nama Gerai\n" +
    "DATE: 2026-09-08\n" +
    "TOTAL: 16000\n" +
    "CATEGORY: Makanan\n" +
    "ITEMS:\n" +
    "Racik Bumbu Sayur Asem 33gr | 1 | 1700\n" +
    "Sasa Santan Kelapa Cair 65ml | 1 | 4500\n" +
    "Aturan:\n" +
    "- MERCHANT: nama gerai, atau kosong bila tak ada.\n" +
    "- DATE: tanggal transaksi format YYYY-MM-DD.\n" +
    "- TOTAL: GRAND TOTAL yang dibayar (SETELAH diskon), integer murni dalam " +
    "rupiah (contoh 16000).\n" +
    "- CATEGORY: harus persis salah satu dari: " + cats + ".\n" +
    "- ITEMS: SEMUA baris produk dari atas sampai bawah struk, lengkap jangan " +
    "diringkas. Tiap baris format persis: nama produk | jumlah pcs | harga TOTAL " +
    "baris itu (qty x harga satuan) dalam rupiah integer.\n" +
    "- Abaikan baris subtotal/pajak/diskon/pembulatan/tunai/kembalian/metode " +
    "bayar (bukan produk).\n" +
    "- Jangan karang angka bila ragu; baris yang ragu boleh dilewati.\n" +
    "- Jangan pakai tool.";
}

// Kategori org dari DB: daftar bawaan app + kategori (lapis atas)
// yang pernah dipakai transaksi org ini. Fail-open: error -> bawaan.
async function receiptCategories(
  db: ReturnType<typeof createClient>,
  orgId: string,
): Promise<string[]> {
  const out = [...DEFAULT_RECEIPT_CATEGORIES];
  try {
    const { data } = await db
      .from("transactions")
      .select("category")
      .eq("org_id", orgId)
      .order("date", { ascending: false })
      .limit(300);
    for (const row of (data ?? []) as Record<string, unknown>[]) {
      const top = (row?.category ?? "").toString().split(">")[0].trim();
      if (top && !out.some((x) => x.toLowerCase() === top.toLowerCase())) {
        out.push(top);
        if (out.length >= 20) break;
      }
    }
  } catch { /* fail-open: daftar bawaan saja */ }
  return out;
}

// Ekstrak objek JSON pertama yang valid dari teks (utuh / fence /
// kurung seimbang sadar-string). Null bila tak ada.
function extractReceiptJson(t: string): Record<string, unknown> | null {
  const s = (t ?? "").trim();
  if (!s) return null;
  const ok = (txt: string): Record<string, unknown> | null => {
    try {
      const j = JSON.parse(txt);
      if (j && typeof j === "object" && !Array.isArray(j)) {
        return j as Record<string, unknown>;
      }
    } catch { /* lanjut */ }
    return null;
  };
  let j = ok(s);
  if (j) return j;
  const fence = s.match(/```(?:json)?\s*(\{[\s\S]*\})\s*```/);
  if (fence) {
    j = ok(fence[1].trim());
    if (j) return j;
  }
  const start = s.indexOf("{");
  if (start >= 0) {
    let depth = 0, inStr = false, esc = false, end = -1;
    for (let i = start; i < s.length; i++) {
      const c = s[i];
      if (inStr) {
        if (esc) esc = false;
        else if (c === "\\") esc = true;
        else if (c === '"') inStr = false;
      } else {
        if (c === '"') inStr = true;
        else if (c === "{") depth++;
        else if (c === "}") {
          depth--;
          if (depth === 0) { end = i; break; }
        }
      }
    }
    if (end > start) {
      j = ok(s.slice(start, end + 1));
      if (j) return j;
    }
  }
  return null;
}

// Parser format baris (cermin parseReceiptScanText Dart yang
// dipensiunkan di klien): MERCHANT/DATE/TOTAL/CATEGORY + ITEMS.
function parseReceiptLines(t: string): Record<string, unknown> | null {
  let s = (t ?? "").trim();
  if (!s) return null;
  s = s.replace(/^```(\w+)?\s*/, "").replace(/\s*```$/, "");
  const lines = s.split(/\r?\n/).map((l) => l.trim()).filter((l) => l.length > 0);
  if (!lines.length) return null;
  let merchant: string | null = null;
  let dateStr: string | null = null;
  let total: number | null = null;
  let categoryRaw: string | null = null;
  let i = 0;
  for (; i < lines.length; i++) {
    const l = lines[i];
    if (l.toUpperCase() === "ITEMS:") { i++; break; }
    const colon = l.indexOf(":");
    if (colon <= 0) continue;
    const key = l.substring(0, colon).trim().toUpperCase();
    const val = l.substring(colon + 1).trim();
    if (key === "MERCHANT") merchant = val || null;
    else if (key === "DATE") dateStr = val;
    else if (key === "TOTAL") {
      const digits = val.replace(/[^0-9]/g, "");
      total = digits ? parseInt(digits, 10) : null;
    } else if (key === "CATEGORY") categoryRaw = val;
  }
  if (total === null || !Number.isFinite(total) || total <= 0) return null;
  if (!dateStr || !/^\d{4}-\d{2}-\d{2}$/.test(dateStr.trim())) return null;
  const ds = dateStr.trim();
  const dt = new Date(ds + "T00:00:00Z");
  if (isNaN(dt.getTime()) || dt.toISOString().slice(0, 10) !== ds) return null;
  if (!categoryRaw || !categoryRaw.trim()) return null;
  const items: { name: string; qty: number; price: number }[] = [];
  for (; i < lines.length; i++) {
    const l = lines[i];
    if (l.startsWith("...")) continue;
    const parts = l.split("|");
    if (parts.length < 3) continue;
    const priceDigits = parts[parts.length - 1].trim().replace(/[^0-9]/g, "");
    const price = priceDigits ? parseInt(priceDigits, 10) : null;
    if (price === null || price < 0) continue;
    const qtyDigits = parts[parts.length - 2].trim().replace(/[^0-9]/g, "");
    let qty = qtyDigits ? parseInt(qtyDigits, 10) : 1;
    if (!qty || qty <= 0 || qty > 10000) qty = 1;
    let name = parts.slice(0, parts.length - 2).join("|").trim();
    if (!name) continue;
    if (name.length > 120) name = name.substring(0, 120);
    if (items.length >= 100) continue;
    items.push({ name, qty, price });
  }
  if (merchant && merchant.length > 120) {
    merchant = merchant.substring(0, 120);
  }
  return { merchant, date: ds, total, category: categoryRaw.trim(), items };
}

// Normalisasi keluaran receipt jadi JSON ketat
// {merchant, date, total, category, items[]}. Sumber bisa JSON
// (diekstrak) atau format baris. Kategori dipetakan ke daftar
// server (tak sensitif huruf); di luar daftar -> 'Lainnya'/pertama
// bila daftar ada. Tak terparse / tak valid -> teks apa adanya.
function normalizeReceiptContract(t: string, categories: string[]): string {
  const src = extractReceiptJson(t) ?? parseReceiptLines(t);
  if (!src) return t;
  const total = src.total;
  if (
    typeof total !== "number" || !Number.isFinite(total) || total <= 0 ||
    Math.floor(total) !== total
  ) return t;
  const date = typeof src.date === "string" ? src.date.trim() : "";
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return t;
  const dt = new Date(date + "T00:00:00Z");
  if (isNaN(dt.getTime()) || dt.toISOString().slice(0, 10) !== date) return t;
  let category = typeof src.category === "string" ? src.category.trim() : "";
  if (!category) return t;
  const match = categories.find(
    (c) => c.toLowerCase() === category.toLowerCase(),
  );
  if (match) category = match;
  else if (categories.length) {
    category = categories.includes("Lainnya") ? "Lainnya" : categories[0];
  }
  const items: { name: string; qty: number; price: number }[] = [];
  if (Array.isArray(src.items)) {
    for (const e of src.items) {
      if (!e || typeof e !== "object") continue;
      const im = e as Record<string, unknown>;
      const nm = typeof im.name === "string" ? im.name.trim() : "";
      const pr = im.price;
      if (!nm) continue;
      if (
        typeof pr !== "number" || !Number.isFinite(pr) || pr < 0 ||
        Math.floor(pr) !== pr
      ) continue;
      let q = 1;
      if (
        typeof im.qty === "number" && im.qty > 0 && im.qty <= 10000 &&
        Math.floor(im.qty) === im.qty
      ) q = im.qty;
      items.push({
        name: nm.length > 120 ? nm.substring(0, 120) : nm,
        qty: q,
        price: pr,
      });
      if (items.length >= 100) break;
    }
  }
  const merchant =
    typeof src.merchant === "string" && src.merchant.trim()
      ? src.merchant.trim().substring(0, 120)
      : null;
  return JSON.stringify({ merchant, date, total, category, items });
}

const MAX_BODY_CHARS = 6_500_000;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// Normalisasi jawaban chat ke kontrak {"reply","action"}: sebagian
// model free membungkus JSON dengan prosa / fence sehingga parser
// ketat di aplikasi gagal dan JSON mentah bocor ke bubble user.
// Ekstrak objek kontraknya (pindai kurung seimbang dari kemunculan
// terakhir '{"reply"'), buang markdown ** di reply, serialisasi
// ulang bersih. Teks tanpa kontrak dikembalikan apa adanya.
function extractContractJson(t: string): Record<string, unknown> | null {
  const s = (t ?? "").trim();
  if (!s) return null;
  const ok = (txt: string): Record<string, unknown> | null => {
    try {
      const j = JSON.parse(txt);
      if (j && typeof j === "object" && typeof j.reply === "string" && j.reply.trim()) {
        return j as Record<string, unknown>;
      }
    } catch { /* lanjut */ }
    return null;
  };
  let j = ok(s);
  if (j) return j;
  const fence = s.match(/```(?:json)?\s*(\{[\s\S]*\})\s*```/);
  if (fence) {
    j = ok(fence[1].trim());
    if (j) return j;
  }
  let idx = s.lastIndexOf('{"reply"');
  while (idx >= 0) {
    let depth = 0, inStr = false, esc = false, end = -1;
    for (let i = idx; i < s.length; i++) {
      const c = s[i];
      if (inStr) {
        if (esc) esc = false;
        else if (c === "\\") esc = true;
        else if (c === '"') inStr = false;
      } else {
        if (c === '"') inStr = true;
        else if (c === "{") depth++;
        else if (c === "}") {
          depth--;
          if (depth === 0) { end = i; break; }
        }
      }
    }
    if (end > idx) {
      j = ok(s.slice(idx, end + 1));
      if (j) return j;
    }
    idx = idx > 0 ? s.lastIndexOf('{"reply"', idx - 1) : -1;
  }
  return null;
}

function normalizeChatContract(t: string): string {
  const j = extractContractJson(t);
  if (!j) return t;
  const reply = String(j.reply).replace(/\*\*/g, "").trim();
  return JSON.stringify({ reply, action: j.action ?? null });
}

serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization") ?? "";
  if (!authHeader.startsWith("Bearer ")) {
    return json({ error: "Token tidak ada" }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const routerUrl = (Deno.env.get("MANG_AI_ROUTER_URL") ??
    "https://router.pos-ssr.site").replace(/\/+$/, "");
  const routerKey = Deno.env.get("MANG_AI_ROUTER_KEY") ?? "";
  if (!routerKey) {
    return json(
      {
        error: "Mang AI server belum dikonfigurasi. Coba lagi nanti.",
        code: "AI_NOT_CONFIGURED",
      },
      500,
    );
  }

  // Validasi JWT pemanggil.
  const authClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: userData, error: userErr } = await authClient.auth.getUser();
  if (userErr || !userData.user) return json({ error: "Token tidak valid" }, 401);
  const user = userData.user;

  let raw: string;
  try {
    raw = await req.text();
  } catch {
    return json({ error: "Body tidak terbaca" }, 400);
  }
  if (raw.length > MAX_BODY_CHARS) {
    return json({ error: "Payload terlalu besar" }, 413);
  }
  let body: {
    org_id?: string;
    kind?: string;
    model?: string;
    max_tokens?: number;
    messages?: unknown;
  };
  try {
    body = JSON.parse(raw);
  } catch {
    return json({ error: "Body JSON tidak valid" }, 400);
  }

  const orgId = body.org_id;
  const kind = ["chat", "receipt", "quick", "voice"].includes(body.kind ?? "")
    ? (body.kind as string)
    : "chat";
  if (!orgId) return json({ error: "org_id wajib diisi" }, 400);
  if (!Array.isArray(body.messages) || body.messages.length === 0) {
    return json({ error: "messages wajib diisi" }, 400);
  }

  const db = createClient(supabaseUrl, serviceKey);

  // Pemanggil wajib anggota org.
  const { data: member } = await db
    .from("org_members")
    .select("org_id")
    .eq("org_id", orgId)
    .eq("user_id", user.id)
    .maybeSingle();
  if (!member) return json({ error: "Bukan anggota workspace ini" }, 403);

  // Kuota AI per plan (server-side, tidak bisa dilewati klien nakal).
  const { data: quota, error: quotaErr } = await authClient.rpc("check_quota", {
    p_org_id: orgId,
    p_kind: "ai",
  });
  // Fail-CLOSED: bila RPC kuota error (timeout/DB tak terjangkau), jangan
  // layani request — 503 jujur lebih baik daripada membuka kuota gratis.
  if (quotaErr) {
    return json(
      {
        error: "Kuota AI tidak dapat diverifikasi, coba lagi",
        code: "QUOTA_CHECK_FAILED",
      },
      503,
    );
  }
  if (quota && quota.allowed !== true) {
    const used = typeof quota.used === "number" ? quota.used : null;
    const limit = typeof quota.limit === "number" ? quota.limit : null;
    const plan = quota.plan === "pro" ? "Pro" : "Gratis";
    // Reset = tanggal 1 bulan depan (WIB).
    const wib = new Date(Date.now() + 7 * 3600 * 1000);
    const reset = new Date(Date.UTC(wib.getUTCFullYear(), wib.getUTCMonth() + 1, 1));
    const bulan = ["Januari","Februari","Maret","April","Mei","Juni","Juli","Agustus","September","Oktober","November","Desember"][reset.getUTCMonth()];
    const resetText = `1 ${bulan} ${reset.getUTCFullYear()}`;
    const angka = used !== null && limit !== null
      ? ` (${used} dari ${limit} panggilan paket ${plan} bulan ini)`
      : ` paket ${plan}`;
    const jalan = quota.plan === "pro"
      ? "Tunggu kuota baru, atau tempel kunci 9router sendiri di Provider AI untuk jalur manual."
      : "Naik ke Pro untuk kuota 1.000 panggilan/bulan, tunggu kuota baru, atau tempel kunci 9router sendiri di Provider AI.";
    return json(
      {
        error: `Kuota Mang AI bulan ini sudah habis${angka}. Kuota baru mulai ${resetText}. ${jalan}`,
        code: "QUOTA_EXCEEDED",
        used,
        limit,
        plan: quota.plan ?? "free",
        reset_at: reset.toISOString().slice(0, 10),
      },
      403,
    );
  }

  // Batch 284 tahap E: prompt receipt dirakit server — kategori org
  // dibaca dari DB, system prompt klien untuk kind receipt DIGANTI
  // prompt server. Pin model dari klien lama diabaikan — model
  // server yang menentukan (sama untuk semua pengguna).
  let receiptCats: string[] = [];
  let outMessages: unknown = body.messages;
  if (kind === "receipt") {
    receiptCats = await receiptCategories(db, orgId);
    const msgs = (body.messages as Record<string, unknown>[]).slice();
    const sysMsg = {
      role: "system",
      content: receiptSystemPrompt(receiptCats),
    };
    const sysIdx = msgs.findIndex((m) => m && m.role === "system");
    if (sysIdx >= 0) msgs[sysIdx] = sysMsg;
    else msgs.unshift(sysMsg);
    outMessages = msgs;
  }

  // Model ditentukan SERVER (pin model dari klien lama diabaikan):
  // model utama sama dengan jalur kunci manual, cadangan satu
  // router yang sama bila kena limit sesaat / jawaban kosong.
  const candidates = kind === "voice"
    ? VOICE_MODELS
    : [SERVER_MODEL, ...FALLBACK_MODELS];
  let gw: { text?: string; model?: string } | null = null;
  let sawBusy = false;
  for (const cand of candidates) {
    try {
      const res = await fetch(`${routerUrl}/v1/chat/completions`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${routerKey}`,
        },
        body: JSON.stringify({
          model: cand,
          messages: outMessages,
          stream: false,
          ...(typeof body.max_tokens === "number"
            ? { max_tokens: body.max_tokens }
            : {}),
        }),
      });
      const parsed = await res.json().catch(() => null);
      if (res.status === 429) {
        sawBusy = true;
        continue;
      }
      if (!res.ok || !parsed) continue;
      const choice = Array.isArray(parsed.choices) ? parsed.choices[0] : null;
      const msg = choice?.message ?? {};
      let text = "";
      if (typeof msg.content === "string") text = msg.content;
      else if (Array.isArray(msg.content)) {
        text = msg.content
          .map((part: Record<string, unknown>) =>
            typeof part?.text === "string" ? part.text : "")
          .join("");
      }
      if (!text.trim() && typeof msg.reasoning_content === "string") {
        text = msg.reasoning_content;
      }
      if (!text.trim()) continue;
      gw = { text, model: typeof parsed.model === "string" ? parsed.model : cand };
      break;
    } catch {
      // Router tak terjangkau untuk model ini; coba cadangan.
      continue;
    }
  }
  if (!gw) {
    // Pesan manusia, TANPA teks mentah upstream (mis. free usage limit).
    return sawBusy
      ? json(
        {
          error: "Mang AI lagi ramai, batas pemakaian sesaat tercapai. Tunggu sebentar, lalu coba lagi.",
          code: "AI_BUSY",
        },
        429,
      )
      : json(
        {
          error: "Mang AI server sedang tidak bisa menjawab. Coba lagi sebentar.",
          code: "AI_UPSTREAM",
        },
        502,
      );
  }

  // Catat pemakaian (best-effort, sama seperti klien lama).
  try {
    await authClient.rpc("record_ai_usage", { p_org_id: orgId, p_kind: kind });
  } catch { /* diam */ }

  let outText = gw.text;
  if ((kind === "chat" || kind === "quick") && gw.text) {
    outText = normalizeChatContract(gw.text);
  } else if (kind === "receipt" && gw.text) {
    // Tahap E: keluaran receipt dinormalisasi jadi JSON ketat
    // {merchant, date, total, category, items[]} untuk parser
    // tunggal klien; tak terparse -> teks apa adanya (fail-open).
    outText = normalizeReceiptContract(gw.text, receiptCats);
  }
  return json({ text: outText, model: gw.model ?? SERVER_MODEL, route: "server" });
});
