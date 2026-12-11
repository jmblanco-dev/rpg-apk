// Cloudflare Worker: recibe los comentarios de la web y los publica como issue
// en GitHub. El token vive sólo aquí (secret GITHUB_TOKEN), nunca en la web.

const LIMITS = { titleMin: 3, titleMax: 120, descMin: 10, descMax: 4000 };
// Quien rellena el formulario en menos de esto es casi seguro un bot.
const MIN_FILL_MS = 2500;

const KINDS = {
  bug: { label: "bug", name: "Error" },
  idea: { label: "enhancement", name: "Sugerencia" },
  other: { label: null, name: "Otro" },
};

export default {
  async fetch(request, env) {
    const origin = request.headers.get("Origin") || "";
    const cors = corsHeaders(origin, env);

    if (request.method === "OPTIONS") {
      return new Response(null, { status: cors ? 204 : 403, headers: cors || {} });
    }
    if (!cors) return json({ error: "Origen no permitido." }, 403);
    if (request.method !== "POST") return json({ error: "Método no permitido." }, 405, cors);

    if (env.FEEDBACK_LIMITER) {
      const ip = request.headers.get("CF-Connecting-IP") || "unknown";
      const { success } = await env.FEEDBACK_LIMITER.limit({ key: ip });
      if (!success) return json({ error: "Demasiados envíos seguidos. Prueba en un minuto." }, 429, cors);
    }

    let data;
    try {
      data = await request.json();
    } catch {
      return json({ error: "Petición no válida." }, 400, cors);
    }

    const problem = validate(data);
    if (problem) return json({ error: problem }, 400, cors);

    // Honeypot o envío demasiado rápido: fingimos éxito para no dar pistas al bot.
    if (data.website || Number(data.elapsed) < MIN_FILL_MS) {
      return json({ ok: true }, 200, cors);
    }

    const kind = KINDS[data.kind] || KINDS.other;
    const issue = {
      title: `[${kind.name}] ${clean(data.title)}`,
      body: buildBody(data),
      labels: kind.label ? [kind.label] : [],
    };

    const res = await fetch(`https://api.github.com/repos/${env.GITHUB_REPO}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "brilloria-feedback-worker",
        "Content-Type": "application/json",
      },
      body: JSON.stringify(issue),
    });

    if (!res.ok) {
      console.error("GitHub respondió", res.status, await res.text());
      return json({ error: "No se ha podido guardar ahora mismo." }, 502, cors);
    }

    const created = await res.json();
    return json({ ok: true, number: created.number, url: created.html_url }, 201, cors);
  },
};

function corsHeaders(origin, env) {
  const allowed = (env.ALLOWED_ORIGINS || "").split(",").map((o) => o.trim()).filter(Boolean);
  if (!allowed.includes(origin)) return null;
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type",
    "Access-Control-Max-Age": "86400",
    Vary: "Origin",
  };
}

function validate(data) {
  if (!data || typeof data !== "object") return "Petición no válida.";
  const title = typeof data.title === "string" ? data.title.trim() : "";
  const desc = typeof data.description === "string" ? data.description.trim() : "";
  if (title.length < LIMITS.titleMin || title.length > LIMITS.titleMax) {
    return `El título debe tener entre ${LIMITS.titleMin} y ${LIMITS.titleMax} caracteres.`;
  }
  if (desc.length < LIMITS.descMin || desc.length > LIMITS.descMax) {
    return `La descripción debe tener entre ${LIMITS.descMin} y ${LIMITS.descMax} caracteres.`;
  }
  return null;
}

// Evita que el texto del visitante mencione a gente (@usuario) o cierre/enlace issues.
function clean(text) {
  return String(text)
    .trim()
    .replace(/@(?=\w)/g, "@​")
    .replace(/#(?=\d)/g, "#​");
}

function buildBody(data) {
  const meta = data.meta && typeof data.meta === "object" ? data.meta : {};
  const rows = [
    ["Versión del juego", meta.version],
    ["Dispositivo", meta.userAgent],
    ["Página", meta.page],
  ]
    .filter(([, v]) => typeof v === "string" && v.trim())
    .map(([k, v]) => `| ${k} | ${clean(v).slice(0, 300).replace(/\|/g, "\\|").replace(/\n/g, " ")} |`);

  const parts = [clean(data.description)];
  if (rows.length) parts.push("", "<details><summary>Datos del envío</summary>", "", "| | |", "|---|---|", ...rows, "", "</details>");
  parts.push("", "_Enviado desde la web de Brilloria._");
  return parts.join("\n");
}

function json(body, status, headers = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...headers, "Content-Type": "application/json; charset=utf-8" },
  });
}
