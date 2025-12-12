// Simple local AI chat using Universal Sentence Encoder (USE) for retrieval.
// Modes:
// 1) Q/A mode: loads /MODEL AI/qa.json + /MODEL AI/embeddings.json
// 2) Docs mode: loads local files listed in /MODEL AI/sources_manifest.json, chunks and embeds

const MODELS_BASE = "/MODEL%20AI"; // folder name with a space; URL-encoded
const SOURCES_MANIFEST = `${MODELS_BASE}/sources_manifest.json`;
const chatLog = document.getElementById("chatLog");
const chatForm = document.getElementById("chatForm");
const messageInput = document.getElementById("messageInput");
const sendBtn = document.getElementById("sendBtn");
const modelStatus = document.getElementById("modelStatus");

const datasetFile = document.getElementById("datasetFile");
const importBtn = document.getElementById("importBtn");
const downloadQaBtn = document.getElementById("downloadQaBtn");
const downloadEmbBtn = document.getElementById("downloadEmbBtn");
const thresholdInput = document.getElementById("thresholdInput");

const loadSourcesBtn = document.getElementById("loadSourcesBtn");
const buildDocEmbBtn = document.getElementById("buildDocEmbBtn");
const sourcesList = document.getElementById("sourcesList");

const state = {
  qa: [], // [{question, answer}]
  embeddings: null, // number[][] aligned with qa
  useModel: null,
  ready: false,
  busy: false,
  threshold: 0.62,
  // Docs mode
  sources: [], // [{title, url, path, present}]
  docChunks: [], // [{text, title, url}]
  docEmbeddings: null, // number[][] aligned with docChunks
};

thresholdInput.addEventListener("change", () => {
  const v = parseFloat(thresholdInput.value || "0.62");
  state.threshold = Math.min(1, Math.max(0, v));
});

function setStatus(text, ok = false) {
  modelStatus.textContent = text;
  modelStatus.style.color = ok ? "#22c55e" : "#94a3b8";
}

function appendMessage(role, text) {
  const msg = document.createElement("div");
  msg.className = `msg ${role}`;

  const bubble = document.createElement("div");
  bubble.className = "bubble";
  bubble.textContent = text;

  const roleLabel = document.createElement("div");
  roleLabel.className = "role";
  roleLabel.textContent = role === "user" ? "คุณ" : "AI";

  msg.appendChild(roleLabel);
  msg.appendChild(bubble);
  chatLog.appendChild(msg);
  chatLog.scrollTop = chatLog.scrollHeight;
}

function streamAssistant(text) {
  const msg = document.createElement("div");
  msg.className = "msg assistant";
  const roleLabel = document.createElement("div");
  roleLabel.className = "role";
  roleLabel.textContent = "AI";
  const bubble = document.createElement("div");
  bubble.className = "bubble";
  msg.appendChild(roleLabel);
  msg.appendChild(bubble);
  chatLog.appendChild(msg);
  chatLog.scrollTop = chatLog.scrollHeight;
  let i = 0;
  const tick = () => {
    bubble.textContent = text.slice(0, i);
    chatLog.scrollTop = chatLog.scrollHeight;
    if (i < text.length) {
      i += Math.max(1, Math.floor(text.length / 120));
      requestAnimationFrame(tick);
    }
  };
  tick();
}

async function loadUse() {
  setStatus("กำลังโหลด USE model...");
  try { await tf.setBackend("webgl"); } catch {}
  await tf.ready();
  state.useModel = await use.load();
}

async function fetchJsonIfExists(url) {
  try {
    const res = await fetch(url, { cache: "no-store" });
    if (!res.ok) return null;
    return await res.json();
  } catch { return null; }
}

async function fetchTextIfExists(url) {
  try {
    const res = await fetch(url, { cache: "no-store" });
    if (!res.ok) return null;
    return await res.text();
  } catch { return null; }
}

async function tryLoadLocalModel() {
  const qa = await fetchJsonIfExists(`${MODELS_BASE}/qa.json`);
  const emb = await fetchJsonIfExists(`${MODELS_BASE}/embeddings.json`);
  if (qa && Array.isArray(qa) && emb && Array.isArray(emb)) {
    state.qa = qa;
    state.embeddings = emb;
    setStatus(`โมเดลพร้อมใช้งาน: โหลดจาก ${MODELS_BASE}`, true);
    return true;
  }
  const lsQa = localStorage.getItem("ai_chat_qa");
  const lsEmb = localStorage.getItem("ai_chat_emb");
  if (lsQa && lsEmb) {
    try {
      state.qa = JSON.parse(lsQa);
      state.embeddings = JSON.parse(lsEmb);
      setStatus("โมเดลพร้อมใช้งาน: โหลดจาก localStorage", true);
      return true;
    } catch {}
  }
  setStatus("ยังไม่มีโมเดล Q/A – โปรดอิมพอร์ตหรือใช้เอกสารแหล่งข้อมูล");
  return false;
}

function normalizeText(s) {
  return (s || "")
    .toLowerCase()
    .replace(/[\p{P}\p{S}]+/gu, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function cosineSimilarity(a, b) {
  let dot = 0, na = 0, nb = 0;
  for (let i = 0; i < a.length; i++) {
    const x = a[i], y = b[i];
    dot += x * y; na += x * x; nb += y * y;
  }
  return dot / (Math.sqrt(na) * Math.sqrt(nb) + 1e-9);
}

async function embedSentences(texts) {
  const emb = await state.useModel.embed(texts);
  const arr = await emb.array();
  emb.dispose();
  return arr;
}

async function answerWithRetrieval(query) {
  const q = normalizeText(query);
  // Prefer docs mode if available
  if (state.docChunks.length && state.docEmbeddings) {
    const [qEmb] = await embedSentences([q]);
    let bestIdx = -1, bestSim = -1;
    for (let i = 0; i < state.docEmbeddings.length; i++) {
      const sim = cosineSimilarity(qEmb, state.docEmbeddings[i]);
      if (sim > bestSim) { bestSim = sim; bestIdx = i; }
    }
    const best = state.docChunks[bestIdx];
    if (!best || bestSim < state.threshold) {
      return `ยังไม่มั่นใจจากเอกสาร (similarity=${bestSim.toFixed(2)}<${state.threshold}). ลองเพิ่มบริบท หรือปรับ threshold.`;
    }
    const cite = best.url ? `\n\nที่มา: ${best.title} (${best.url})` : `\n\nที่มา: ${best.title}`;
    return `${best.text}${cite}`;
  }

  // Fallback to Q/A mode
  if (!state.qa.length || !state.embeddings) {
    return "ยังไม่มีโมเดล Q/A หรือเอกสารในระบบ ลองอิมพอร์ตชุดข้อมูลหรือโหลดเอกสารจาก sources";
  }
  const [qEmb] = await embedSentences([q]);
  let bestIdx = -1, bestSim = -1;
  for (let i = 0; i < state.embeddings.length; i++) {
    const sim = cosineSimilarity(qEmb, state.embeddings[i]);
    if (sim > bestSim) { bestSim = sim; bestIdx = i; }
  }
  const best = state.qa[bestIdx];
  if (!best || bestSim < state.threshold) {
    return `ผมยังไม่มั่นใจคำตอบ (similarity=${bestSim.toFixed(2)}<${state.threshold}). ลองให้บริบทเพิ่มหรืออิมพอร์ตชุดข้อมูล`;
  }
  return best.answer;
}

chatForm.addEventListener("submit", async (e) => {
  e.preventDefault();
  if (state.busy) return;
  const text = messageInput.value.trim();
  if (!text) return;
  appendMessage("user", text);
  messageInput.value = "";

  try {
    state.busy = true; sendBtn.disabled = true;
    const reply = await answerWithRetrieval(text);
    streamAssistant(reply);
  } catch (err) {
    streamAssistant("เกิดข้อผิดพลาด: " + String(err?.message || err));
  } finally {
    state.busy = false; sendBtn.disabled = false;
  }
});

// Training: import JSON/CSV, compute embeddings, allow download
importBtn.addEventListener("click", async () => {
  const file = datasetFile.files?.[0];
  if (!file) { alert("กรุณาเลือกไฟล์ JSON หรือ CSV ก่อน"); return; }
  const content = await file.text();
  let pairs = [];
  if (file.name.toLowerCase().endsWith(".json")) {
    try {
      const data = JSON.parse(content);
      if (Array.isArray(data)) {
        pairs = data.filter(x => x && x.question && x.answer).map(x => ({
          question: String(x.question),
          answer: String(x.answer),
        }));
      }
    } catch { alert("JSON ไม่ถูกต้อง"); return; }
  } else {
    // CSV: columns question,answer (basic parser)
    const lines = content.split(/\r?\n/).filter(Boolean);
    const header = lines.shift();
    const cols = header.split(",").map(s => s.trim().toLowerCase());
    const qi = cols.indexOf("question"), ai = cols.indexOf("answer");
    if (qi === -1 || ai === -1) { alert("CSV ต้องมีคอลัมน์ question,answer"); return; }
    for (const line of lines) {
      const parts = line.split(",");
      const q = parts[qi];
      const a = parts[ai];
      if (q && a) pairs.push({ question: q, answer: a });
    }
  }
  if (!pairs.length) { alert("ไม่พบคู่ Q/A ในไฟล์"); return; }

  setStatus("กำลังฝึก (คำนวณ embeddings ด้วย USE)...");
  const questions = pairs.map(p => normalizeText(p.question));
  const emb = await embedSentences(questions);
  state.qa = pairs;
  state.embeddings = emb;
  localStorage.setItem("ai_chat_qa", JSON.stringify(state.qa));
  localStorage.setItem("ai_chat_emb", JSON.stringify(state.embeddings));
  setStatus("ฝึกเสร็จและบันทึกลง localStorage แล้ว", true);
  alert("ฝึกเสร็จ! สามารถดาวน์โหลดไฟล์เพื่อนำไปไว้ในโฟลเดอร์ MODEL AI ได้");
});

function downloadJson(filename, obj) {
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([JSON.stringify(obj, null, 2)], { type: "application/json" }));
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 0);
}

downloadQaBtn.addEventListener("click", () => {
  if (!state.qa.length) { alert("ยังไม่มีข้อมูล Q/A"); return; }
  downloadJson("qa.json", state.qa);
});
downloadEmbBtn.addEventListener("click", () => {
  if (!state.embeddings) { alert("ยังไม่มี embeddings"); return; }
  downloadJson("embeddings.json", state.embeddings);
});

// -------- Docs mode ---------
function extractTextFromHtml(html) {
  try {
    const parser = new DOMParser();
    const doc = parser.parseFromString(html, "text/html");
    // remove scripts/styles
    doc.querySelectorAll("script,style,noscript").forEach(n => n.remove());
    const root = doc.querySelector("main, article, body") || doc.body;
    const text = root.textContent || "";
    return text.replace(/\s+/g, " ").trim();
  } catch { return html.replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim(); }
}

function chunkText(text, size = 700, overlap = 120) {
  const out = [];
  let i = 0;
  while (i < text.length) {
    const end = Math.min(text.length, i + size);
    out.push(text.slice(i, end));
    i = end - overlap;
    if (i < 0) i = 0;
  }
  return out.map(t => t.trim()).filter(t => t.length > 40);
}

function renderSources() {
  sourcesList.innerHTML = "";
  for (const s of state.sources) {
    const row = document.createElement("div");
    row.className = "src-item";
    const left = document.createElement("div");
    left.innerHTML = `<div>${s.title}</div><div class='src-meta'>${s.url || s.path}</div>`;
    const right = document.createElement("div");
    right.className = s.present ? "src-ok" : "src-miss";
    right.textContent = s.present ? "พบไฟล์" : "ไม่มีไฟล์";
    row.appendChild(left); row.appendChild(right);
    sourcesList.appendChild(row);
  }
}

async function loadSourcesFromManifest() {
  const manifest = await fetchJsonIfExists(SOURCES_MANIFEST);
  if (!manifest || !Array.isArray(manifest)) {
    alert("ไม่พบ sources_manifest.json หรือรูปแบบไม่ถูกต้อง");
    return;
  }
  state.sources = [];
  for (const item of manifest) {
    const { title, url, path } = item || {};
    const text = await fetchTextIfExists(path);
    const present = !!text;
    state.sources.push({ title, url, path, present });
    if (present) {
      const txt = extractTextFromHtml(text);
      const chunks = chunkText(txt);
      for (const c of chunks) {
        state.docChunks.push({ text: c, title, url });
      }
    }
  }
  renderSources();
  const count = state.docChunks.length;
  setStatus(`โหลดเอกสารสำเร็จ: ${count} ชิ้นจาก ${state.sources.length} แหล่ง`, count > 0);
}

buildDocEmbBtn.addEventListener("click", async () => {
  if (!state.docChunks.length) { alert("ยังไม่มีชิ้นเอกสาร ให้กดโหลดไฟล์จาก sources ก่อน"); return; }
  setStatus("กำลังคำนวณ embeddings สำหรับเอกสาร...");
  const texts = state.docChunks.map(d => normalizeText(d.text));
  const emb = await embedSentences(texts);
  state.docEmbeddings = emb;
  localStorage.setItem("ai_chat_doc_chunks", JSON.stringify(state.docChunks));
  localStorage.setItem("ai_chat_doc_emb", JSON.stringify(state.docEmbeddings));
  setStatus("คำนวณ embeddings เสร็จและบันทึกใน localStorage แล้ว", true);
});

loadSourcesBtn.addEventListener("click", async () => {
  // reset previous docs
  state.docChunks = []; state.docEmbeddings = null;
  await loadSourcesFromManifest();
});

(async function init() {
  appendMessage("assistant", "สวัสดีครับ! วางโฟลเดอร์ MODEL AI พร้อมไฟล์ qa.json/embeddings.json หรือแหล่งเอกสารใน MODEL AI/sources ตาม sources_manifest.json แล้วโหลด/ฝึกได้เลยครับ");
  try {
    await loadUse();
    const ok = await tryLoadLocalModel();
    // Restore docs from localStorage if present
    try {
      const dc = localStorage.getItem("ai_chat_doc_chunks");
      const de = localStorage.getItem("ai_chat_doc_emb");
      if (dc && de) {
        state.docChunks = JSON.parse(dc);
        state.docEmbeddings = JSON.parse(de);
        setStatus("มีเอกสารพร้อมใช้งานจาก localStorage", true);
      }
    } catch {}
    if (!ok && !state.docChunks.length) setStatus("USE พร้อมแล้ว แต่ยังไม่มีโมเดล Q/A หรือเอกสาร", false);
    state.ready = true;
  } catch (e) {
    setStatus("โหลดโมเดลไม่สำเร็จ: " + String(e?.message || e));
  }
})();