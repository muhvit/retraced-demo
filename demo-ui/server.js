import fs from "node:fs/promises";
import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";

import { createViewerSession, getDemoConfig, waitForRetraced } from "./lib/retraced-demo.mjs";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const config = getDemoConfig();
const port = Number.parseInt(process.env.PORT || "4000", 10);
const clientDir = path.join(__dirname, "public");
const proxyTarget = new URL(config.endpoint);

function json(res, statusCode, payload) {
  res.writeHead(statusCode, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store"
  });
  res.end(JSON.stringify(payload));
}

function contentTypeFor(filePath) {
  const ext = path.extname(filePath).toLowerCase();

  switch (ext) {
    case ".css":
      return "text/css; charset=utf-8";
    case ".js":
      return "text/javascript; charset=utf-8";
    case ".json":
      return "application/json; charset=utf-8";
    case ".svg":
      return "image/svg+xml";
    case ".html":
    default:
      return "text/html; charset=utf-8";
  }
}

async function readRequestBody(req) {
  const chunks = [];

  for await (const chunk of req) {
    chunks.push(chunk);
  }

  return Buffer.concat(chunks);
}

async function proxyRequest(req, res) {
  const targetUrl = new URL(req.url, proxyTarget);
  const body = await readRequestBody(req);
  const headers = new Headers();

  for (const [name, value] of Object.entries(req.headers)) {
    if (value == null) {
      continue;
    }

    if (Array.isArray(value)) {
      headers.set(name, value.join(", "));
    } else {
      headers.set(name, value);
    }
  }

  headers.set("host", proxyTarget.host);

  const response = await fetch(targetUrl, {
    method: req.method,
    headers,
    body: body.length > 0 ? body : undefined,
    redirect: "manual"
  });

  const responseBody = Buffer.from(await response.arrayBuffer());
  const responseHeaders = {};

  for (const [name, value] of response.headers.entries()) {
    if (name === "transfer-encoding") {
      continue;
    }

    responseHeaders[name] = value;
  }

  res.writeHead(response.status, responseHeaders);
  res.end(responseBody);
}

async function serveStatic(req, res) {
  const pathname = new URL(req.url, "http://localhost").pathname;
  const urlPath = pathname === "/" ? "/index.html" : pathname;
  const normalizedPath = path
    .normalize(urlPath)
    .replace(/^([/\\])+/, "")
    .replace(/^(\.\.[/\\])+/, "");
  const filePath = path.join(clientDir, normalizedPath);

  try {
    const data = await fs.readFile(filePath);
    res.writeHead(200, {
      "Content-Type": contentTypeFor(filePath),
      "Cache-Control": filePath.endsWith(".html") ? "no-store" : "public, max-age=300"
    });
    res.end(data);
  } catch {
    if (path.extname(filePath)) {
      json(res, 404, { error: "Static asset not found." });
      return;
    }

    const indexPath = path.join(clientDir, "index.html");
    const data = await fs.readFile(indexPath);
    res.writeHead(200, {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store"
    });
    res.end(data);
  }
}

const server = http.createServer(async (req, res) => {
  try {
    if (!req.url) {
      json(res, 400, { error: "Missing request URL." });
      return;
    }

    if (req.url === "/api/session" && req.method === "GET") {
      await waitForRetraced();
      const sessionToken = await createViewerSession();

      json(res, 200, {
        sessionToken,
        groupId: config.groupId,
        groupName: config.groupName,
        searchExamples: [
          "action:document.*",
          "actor.id:sophia.admin@acme-co.demo",
          "crud:r",
          "action:demo.auditlog.view"
        ]
      });
      return;
    }

    if (req.url.startsWith(config.publicBasePath)) {
      await proxyRequest(req, res);
      return;
    }

    await serveStatic(req, res);
  } catch (error) {
    json(res, 503, {
      error: error instanceof Error ? error.message : "Unexpected error."
    });
  }
});

server.listen(port, () => {
  console.log(`Retraced demo UI listening on port ${port}.`);
});
