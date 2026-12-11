// Lee las Releases públicas del repositorio para que la web no haya que tocarla al publicar.
const REPO = "jmblanco-dev/rpg-apk";
const API = `https://api.github.com/repos/${REPO}/releases?per_page=6`;
const MAX_RELEASES = 5;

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

showDesktopHint();
lightRegions();
loadReleases();
