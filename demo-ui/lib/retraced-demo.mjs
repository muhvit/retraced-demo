const defaultConfig = {
  endpoint: process.env.RETRACED_INTERNAL_ENDPOINT || "http://retraced-api:3000/auditlog",
  publicBasePath: process.env.RETRACED_PUBLIC_BASE_PATH || "/auditlog",
  projectId: process.env.RETRACED_PUBLISHER_PROJECT_ID || "dev",
  apiKey: process.env.RETRACED_PUBLISHER_API_KEY || "dev",
  groupId: process.env.DEMO_GROUP_ID || "acme-co",
  groupName: process.env.DEMO_GROUP_NAME || "Acme Co",
  viewerActorId: process.env.DEMO_VIEWER_ACTOR_ID || "auditor@acme-co.demo",
  viewLogAction: process.env.DEMO_VIEW_LOG_ACTION || "demo.auditlog.view"
};

export function getDemoConfig() {
  return { ...defaultConfig };
}

function getPublisherEventUrl() {
  const config = getDemoConfig();
  return `${config.endpoint}/publisher/v1/project/${config.projectId}/event/bulk`;
}

function getViewerTokenUrl() {
  const config = getDemoConfig();
  const params = new URLSearchParams({
    actor_id: config.viewerActorId,
    group_id: config.groupId,
    is_admin: "false",
    view_log_action: config.viewLogAction
  });

  return `${config.endpoint}/publisher/v1/project/${config.projectId}/viewertoken?${params.toString()}`;
}

function getViewerSessionUrl() {
  const config = getDemoConfig();
  return `${config.endpoint}/viewer/v1/viewersession`;
}

async function readJson(response) {
  const text = await response.text();

  if (!text) {
    return null;
  }

  try {
    return JSON.parse(text);
  } catch {
    throw new Error(`Unexpected response body: ${text}`);
  }
}

async function fetchJson(url, init) {
  const response = await fetch(url, init);
  const payload = await readJson(response);

  if (!response.ok) {
    const message = payload?.error || payload?.message || response.statusText || "Request failed";
    throw new Error(`${response.status} ${message}`);
  }

  return payload;
}

function isoOffset(minutesAgo) {
  return new Date(Date.now() - minutesAgo * 60 * 1000);
}

export function buildSampleEvents() {
  const config = getDemoConfig();

  return [
    {
      action: "user.login",
      crud: "r",
      created: isoOffset(65),
      description: "Sophia signed into the Acme admin workspace.",
      source_ip: "203.0.113.10",
      group: {
        id: config.groupId,
        name: config.groupName
      },
      actor: {
        id: "sophia.admin@acme-co.demo",
        name: "Sophia Admin",
        href: "https://demo.acme.test/users/sophia"
      },
      target: {
        id: "workspace-admin",
        name: "Admin Workspace",
        type: "Workspace",
        href: "https://demo.acme.test/workspaces/admin"
      },
      fields: {
        auth_method: "sso",
        session_risk: "low"
      }
    },
    {
      action: "document.created",
      crud: "c",
      created: isoOffset(52),
      description: "Quarterly security report created for customer review.",
      source_ip: "203.0.113.10",
      group: {
        id: config.groupId,
        name: config.groupName
      },
      actor: {
        id: "sophia.admin@acme-co.demo",
        name: "Sophia Admin",
        href: "https://demo.acme.test/users/sophia"
      },
      target: {
        id: "doc-sec-q2",
        name: "Q2 Security Review",
        type: "Document",
        href: "https://demo.acme.test/documents/doc-sec-q2"
      },
      fields: {
        sensitivity: "confidential",
        team: "security"
      }
    },
    {
      action: "document.shared",
      crud: "u",
      created: isoOffset(44),
      description: "Support package shared with an external auditor.",
      source_ip: "198.51.100.25",
      group: {
        id: config.groupId,
        name: config.groupName
      },
      actor: {
        id: "marco.support@acme-co.demo",
        name: "Marco Support",
        href: "https://demo.acme.test/users/marco"
      },
      target: {
        id: "pkg-support-771",
        name: "Support Package 771",
        type: "Package",
        href: "https://demo.acme.test/packages/771"
      },
      is_failure: false,
      fields: {
        recipient_domain: "audit.example",
        delivery: "secure-link"
      }
    },
    {
      action: "settings.updated",
      crud: "u",
      created: isoOffset(31),
      description: "Retention policy changed from 30 to 90 days.",
      source_ip: "198.51.100.25",
      group: {
        id: config.groupId,
        name: config.groupName
      },
      actor: {
        id: "ops.automation@acme-co.demo",
        name: "Ops Automation",
        href: "https://demo.acme.test/bots/ops-automation"
      },
      target: {
        id: "retention-policy",
        name: "Retention Policy",
        type: "Setting",
        href: "https://demo.acme.test/settings/retention"
      },
      fields: {
        previous_value: "30d",
        new_value: "90d"
      },
      metadata: {
        change_ticket: "CHG-1042",
        approved_by: "security-cab"
      }
    },
    {
      action: "export.generated",
      crud: "r",
      created: isoOffset(18),
      description: "Audit export generated for the compliance team.",
      source_ip: "192.0.2.88",
      group: {
        id: config.groupId,
        name: config.groupName
      },
      actor: {
        id: "riley.compliance@acme-co.demo",
        name: "Riley Compliance",
        href: "https://demo.acme.test/users/riley"
      },
      target: {
        id: "export-2026-05-22",
        name: "May 2026 Audit Export",
        type: "Export",
        href: "https://demo.acme.test/exports/may-2026"
      },
      fields: {
        format: "csv",
        rows: "5"
      }
    },
    {
      action: "api.token.rotated",
      crud: "u",
      created: isoOffset(7),
      description: "Integration token rotated after a scheduled secret refresh.",
      source_ip: "192.0.2.44",
      group: {
        id: config.groupId,
        name: config.groupName
      },
      actor: {
        id: "platform.bot@acme-co.demo",
        name: "Platform Bot",
        href: "https://demo.acme.test/bots/platform"
      },
      target: {
        id: "token-crm-sync",
        name: "CRM Sync Token",
        type: "API Token",
        href: "https://demo.acme.test/tokens/crm-sync"
      },
      fields: {
        rotation_reason: "scheduled",
        integration: "crm-sync"
      }
    }
  ];
}

export async function waitForRetraced({
  attempts = 45,
  delayMs = 2000
} = {}) {
  for (let attempt = 1; attempt <= attempts; attempt += 1) {
    try {
      await createViewerToken();
      return;
    } catch (error) {
      if (attempt === attempts) {
        throw new Error(`Retraced did not become ready: ${error.message}`);
      }

      await new Promise((resolve) => {
        setTimeout(resolve, delayMs);
      });
    }
  }
}

export async function seedDemoData() {
  const config = getDemoConfig();
  await waitForRetraced();

  const records = await fetchJson(getPublisherEventUrl(), {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Accept: "application/json",
      Authorization: `token=${config.apiKey}`
    },
    body: JSON.stringify({
      events: buildSampleEvents()
    })
  });

  return records.map((record) => record.id);
}

export async function createViewerToken() {
  const config = getDemoConfig();
  const payload = await fetchJson(getViewerTokenUrl(), {
    headers: {
      Authorization: `Token token=${config.apiKey}`
    }
  });

  return payload.token;
}

export async function createViewerSession() {
  const token = await createViewerToken();
  const payload = await fetchJson(getViewerSessionUrl(), {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Accept: "application/json"
    },
    body: JSON.stringify({ token })
  });

  return payload.token;
}
