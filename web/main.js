// Lee las Releases públicas del repositorio para que la web no haya que tocarla al publicar.
const REPO = "jmblanco-dev/rpg-apk";
const API = `https://api.github.com/repos/${REPO}/releases?per_page=6`;
const MAX_RELEASES = 5;
// URL del Worker que crea los issues (carpeta feedback-worker/). Vacía = se
// abre el formulario de GitHub ya relleno en lugar de enviarlo desde aquí.
const FEEDBACK_ENDPOINT = "";

let latestVersion = "";

const dateFmt = new Intl.DateTimeFormat("es-ES", { day: "numeric", month: "long", year: "numeric" });

function formatSize(bytes) {
  return `${(bytes / (1024 * 1024)).toFixed(0)} MB`;
}

function versionOf(release) {
  return release.tag_name.replace(/^v/, "");
}

function setupDownload(release) {
  const apk = release.assets.find((a) => a.name.endsWith(".apk"));
  if (!apk) return;
  document.getElementById("apk-link").href = apk.browser_download_url;
  const date = dateFmt.format(new Date(release.published_at));
  document.getElementById("apk-meta").textContent =
    `Versión ${versionOf(release)} · ${formatSize(apk.size)} · ${date}`;
}

function renderReleases(releases) {
  const list = document.getElementById("releases");
  list.replaceChildren();
  releases.slice(0, MAX_RELEASES).forEach((release, i) => {
    const li = document.createElement("li");

    const head = document.createElement("div");
    head.className = "releases__version";
    head.textContent = versionOf(release);
    if (i === 0) {
      const badge = document.createElement("span");
      badge.className = "badge";
      badge.textContent = "actual";
      head.append(badge);
    }
    const date = document.createElement("span");
    date.className = "releases__date";
    date.textContent = dateFmt.format(new Date(release.published_at));
    head.append(date);

    const notes = document.createElement("p");
    notes.className = "releases__notes";
    notes.textContent = (release.body || "Mejoras y correcciones.").trim();

    li.append(head, notes);
    list.append(li);
  });
}

function showReleasesError() {
  const list = document.getElementById("releases");
  list.innerHTML = '<li class="releases__empty">No se han podido cargar las novedades ahora mismo.</li>';
}

async function loadReleases() {
  try {
    const res = await fetch(API, { headers: { Accept: "application/vnd.github+json" } });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const releases = (await res.json()).filter((r) => !r.draft && !r.prerelease);
    if (!releases.length) throw new Error("sin versiones");
    latestVersion = versionOf(releases[0]);
    setupDownload(releases[0]);
    renderReleases(releases);
  } catch (err) {
    // El botón sigue llevando a la página de la última Release.
    console.warn("Brilloria: no se pudieron leer las versiones", err);
    showReleasesError();
  }
}

function showDesktopHint() {
  const isAndroid = /Android/i.test(navigator.userAgent);
  if (!isAndroid) document.getElementById("desktop-hint").hidden = false;
}

// Las regiones se "encienden" una a una al llegar a la sección.
function lightRegions() {
  const items = document.querySelectorAll(".regions li");
  if (!("IntersectionObserver" in window) || !items.length) return;
  const observer = new IntersectionObserver((entries) => {
    if (!entries.some((e) => e.isIntersecting)) return;
    items.forEach((li, i) => setTimeout(() => li.classList.add("is-lit"), 250 * i));
    observer.disconnect();
  }, { threshold: 0.6 });
  observer.observe(items[0].parentElement);
}

// ---------- Comentarios ----------

const KIND_NAMES = { bug: "Error", idea: "Sugerencia", other: "Otro" };
const KIND_LABELS = { bug: "bug", idea: "enhancement" };

function githubIssueUrl({ kind, title, description }) {
  const params = new URLSearchParams({
    title: `[${KIND_NAMES[kind]}] ${title}`,
    body: `${description}\n\n_Versión del juego: ${latestVersion || "?"}_`,
  });
  if (KIND_LABELS[kind]) params.set("labels", KIND_LABELS[kind]);
  return `https://github.com/${REPO}/issues/new?${params}`;
}

function setupFeedback() {
  const dialog = document.getElementById("feedback");
  const form = document.getElementById("feedback-form");
  const done = document.getElementById("feedback-done");
  const errorBox = document.getElementById("feedback-error");
  const submit = document.getElementById("feedback-submit");
  const counter = document.getElementById("desc-count");
  const link = document.getElementById("feedback-link");
  if (!dialog || typeof dialog.showModal !== "function") return; // Sin <dialog>: el enlace va a GitHub.

  const inputs = form.elements;
  let openedAt = 0;

  const open = () => {
    form.hidden = false;
    done.hidden = true;
    errorBox.hidden = true;
    openedAt = Date.now();
    dialog.showModal();
    inputs.title.focus();
  };

  const close = () => dialog.close();

  document.querySelectorAll("[data-open-feedback]").forEach((el) =>
    el.addEventListener("click", (e) => { e.preventDefault(); open(); }));
  document.querySelectorAll("[data-close-feedback]").forEach((el) => el.addEventListener("click", close));
  // Clic fuera de la tarjeta = cerrar.
  dialog.addEventListener("click", (e) => { if (e.target === dialog) close(); });

  inputs.description.addEventListener("input", () => {
    counter.textContent = `${inputs.description.value.length} / 4000`;
  });

  const showError = (message, fallbackUrl) => {
    errorBox.textContent = message;
    if (fallbackUrl) {
      const a = document.createElement("a");
      a.href = fallbackUrl;
      a.target = "_blank";
      a.rel = "noopener";
      a.textContent = "Envíalo desde GitHub";
      errorBox.append(" ", a, ".");
    }
    errorBox.hidden = false;
  };

  const showDone = (text, url) => {
    document.getElementById("feedback-done-text").textContent = text;
    link.hidden = !url;
    if (url) link.href = url;
    form.hidden = true;
    done.hidden = false;
    form.reset();
    counter.textContent = "0 / 4000";
  };

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    errorBox.hidden = true;

    const fields = [inputs.title, inputs.description];
    fields.forEach((f) => f.setAttribute("aria-invalid", String(!f.checkValidity())));
    const invalid = fields.find((f) => !f.checkValidity());
    if (invalid) {
      showError(invalid === inputs.title
        ? "Escribe un título de al menos 3 caracteres."
        : "Cuéntanos un poco más en la descripción (mínimo 10 caracteres).");
      invalid.focus();
      return;
    }

    const entry = {
      kind: inputs.kind.value,
      title: inputs.title.value.trim(),
      description: inputs.description.value.trim(),
    };

    if (!FEEDBACK_ENDPOINT) {
      window.open(githubIssueUrl(entry), "_blank", "noopener");
      showDone("Se ha abierto GitHub con tu comentario ya escrito. Solo falta pulsar «Create».", null);
      return;
    }

    submit.disabled = true;
    submit.textContent = "Enviando…";
    try {
      const res = await fetch(FEEDBACK_ENDPOINT, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          ...entry,
          website: inputs.website.value,
          elapsed: Date.now() - openedAt,
          meta: { version: latestVersion, userAgent: navigator.userAgent, page: location.href },
        }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || "No se ha podido enviar.");
      showDone("Hemos recibido tu comentario. ¡Nos ayuda mucho!", data.url);
    } catch (err) {
      showError(`${err.message} Inténtalo de nuevo en un momento o`, githubIssueUrl(entry));
    } finally {
      submit.disabled = false;
      submit.textContent = "Enviar";
    }
  });
}

showDesktopHint();
lightRegions();
setupFeedback();
loadReleases();
