// scaffold/upload.js — in-app "Add materials" page (intake path C)
// Depends on: global CONTENT map, callAnthropic() helper (see app.js / ai-tutor.md)
const UPLOAD_KEY = "studyApp.uploadedItems";
function loadUploaded(){ try { return JSON.parse(localStorage.getItem(UPLOAD_KEY)) || []; } catch { return []; } }
function saveUploaded(items){ localStorage.setItem(UPLOAD_KEY, JSON.stringify(items)); }

CONTENT["upload"] = () => `
  <h1>➕ Add materials</h1>
  <p>Drop PDFs, images, or text. They'll be turned into study questions and added to your drills.</p>
  <div id="dropzone" class="dropzone">Drag files here, or
    <label class="link-btn">browse<input id="fileInput" type="file" multiple
      accept=".pdf,.png,.jpg,.jpeg,.txt" hidden></label>
  </div>
  <div id="uploadStatus"></div>
  <h2>Your uploaded sources</h2>
  <ul id="uploadList"></ul>
`;

// Called by the router after rendering the "upload" page (wire in app.js render()).
function wireUpload(){
  const dz = document.getElementById("dropzone");
  const input = document.getElementById("fileInput");
  if (!dz || !input) return;
  const onFiles = (files) => handleFiles([...files]);
  dz.addEventListener("dragover", e => { e.preventDefault(); dz.classList.add("over"); });
  dz.addEventListener("dragleave", () => dz.classList.remove("over"));
  dz.addEventListener("drop", e => { e.preventDefault(); dz.classList.remove("over"); onFiles(e.dataTransfer.files); });
  input.addEventListener("change", () => onFiles(input.files));
  renderUploadList();
}

async function extractText(file){
  if (file.type === "text/plain") return await file.text();
  if (file.type === "application/pdf"){
    if (!window.pdfjsLib){
      await new Promise((res, rej) => { const s=document.createElement("script");
        s.src="https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.min.js";
        s.onload=res; s.onerror=rej; document.head.appendChild(s); });
      window.pdfjsLib.GlobalWorkerOptions.workerSrc =
        "https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.worker.min.js";
    }
    const buf = await file.arrayBuffer();
    const pdf = await window.pdfjsLib.getDocument({data: buf}).promise;
    let txt = "";
    for (let i=1; i<=pdf.numPages; i++){
      const page = await pdf.getPage(i);
      const c = await page.getTextContent();
      txt += c.items.map(it => it.str).join(" ") + "\n";
    }
    return txt;
  }
  return ""; // images: handled by sending base64 to the model (see ai-tutor.md)
}

async function handleFiles(files){
  const status = document.getElementById("uploadStatus");
  for (const file of files){
    status.textContent = `Processing ${file.name}…`;
    const text = await extractText(file);
    const prompt = `From this course material, write 8-12 study questions with answers and a topic label.
Return ONLY JSON: [{"q":"...","a":"...","topic":"..."}]. Material:\n${text.slice(0, 12000)}`;
    let items = [];
    try {
      const reply = await callAnthropic(prompt);     // helper defined in app.js
      items = JSON.parse(reply.match(/\[[\s\S]*\]/)[0]);
    } catch(e){ status.textContent = `Could not parse ${file.name}: ${e.message}`; continue; }
    const store = loadUploaded();
    store.push({ source: file.name, items });
    saveUploaded(store);
    renderUploadList();
    status.textContent = `Added ${items.length} questions from ${file.name}.`;
  }
}

function renderUploadList(){
  const ul = document.getElementById("uploadList");
  if (!ul) return;
  const store = loadUploaded();
  ul.innerHTML = store.length
    ? store.map((s,i) => `<li>${s.source} — ${s.items.length} Q
        <button data-rm="${i}" class="link-btn">remove</button></li>`).join("")
    : "<li>None yet.</li>";
  ul.querySelectorAll("[data-rm]").forEach(b => b.addEventListener("click", () => {
    const store = loadUploaded(); store.splice(+b.dataset.rm, 1); saveUploaded(store); renderUploadList();
  }));
}
