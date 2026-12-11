# Worker de comentarios

Recibe el formulario «Enviar comentarios» de la web (`web/`) y lo publica como issue en
`jmblanco-dev/rpg-apk`. El token de GitHub sólo vive aquí, como secret de Cloudflare; la web nunca lo ve.

Protecciones: sólo acepta peticiones de los orígenes de `ALLOWED_ORIGINS`, valida longitudes,
descarta bots (campo trampa y envíos en menos de 2,5 s), limita a 5 envíos por minuto e IP y
neutraliza `@menciones` y `#números` para que nadie reciba avisos ni se enlacen issues.

## Desplegar (una vez)

1. **Token de GitHub**: GitHub → Settings → Developer settings → *Fine-grained tokens* → nuevo token
   con acceso **sólo** a `rpg-apk` y permiso **Issues: Read and write**. Nada más.
2. **Cloudflare** (plan gratuito): crea una cuenta si no tienes.
3. Desde esta carpeta:

   ```bash
   npm install
   npx wrangler login
   npx wrangler secret put GITHUB_TOKEN
   npm run deploy
   ```

   `deploy` muestra la URL del Worker, por ejemplo `https://brilloria-feedback.<tu-subdominio>.workers.dev`.
4. Pon esa URL en `FEEDBACK_ENDPOINT` de `web/main.js` y haz push: la web se vuelve a publicar sola.

Mientras `FEEDBACK_ENDPOINT` esté vacío, el formulario abre GitHub con el comentario ya escrito
(hace falta cuenta de GitHub para enviarlo).

## Desarrollo

```bash
npm test          # tests del Worker (Node, sin dependencias)
npm run dev       # Worker en local, en http://localhost:8787
```

Para probar en local crea `.dev.vars` con `GITHUB_TOKEN=...` (está en `.gitignore`).
