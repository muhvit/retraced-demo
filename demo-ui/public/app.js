const pageLimit = 20;
const searchQuery = `
  query SearchPaginated(
    $query: String!
    $pageOffset: Int!
    $pageLimit: Int!
    $startCursor: String
    $sortOrder: sortOrder
  ) {
    searchPaginated(
      query: $query
      pageOffset: $pageOffset
      pageLimit: $pageLimit
      startCursor: $startCursor
      sortOrder: $sortOrder
    ) {
      totalCount
      edges {
        cursor
        node {
          id
          action
          crud
          created
          received
          canonical_time
          description
          actor {
            id
            name
          }
          group {
            id
            name
          }
          target {
            id
            name
            type
          }
          source_ip
          country
          display {
            markdown
          }
        }
      }
    }
  }
`;

const state = {
  sessionToken: "",
  groupName: "Acme Co",
  query: "crud:c,u,d",
  pageOffset: 0,
  totalCount: 0,
  rows: []
};

const elements = {
  error: document.querySelector("#error"),
  groupName: document.querySelector("#group-name"),
  nextButton: document.querySelector("#next-button"),
  pagerLabel: document.querySelector("#pager-label"),
  prevButton: document.querySelector("#prev-button"),
  resultsBody: document.querySelector("#results-body"),
  searchExamples: document.querySelector("#search-examples"),
  searchForm: document.querySelector("#search-form"),
  searchInput: document.querySelector("#search-input"),
  status: document.querySelector("#status")
};

function setStatus(message) {
  elements.status.textContent = message;
  elements.status.classList.remove("hidden");
}

function clearStatus() {
  elements.status.classList.add("hidden");
}

function setError(message) {
  elements.error.textContent = message;
  elements.error.classList.remove("hidden");
}

function clearError() {
  elements.error.textContent = "";
  elements.error.classList.add("hidden");
}

function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

function formatDate(value) {
  if (!value) {
    return "n/a";
  }

  const date = new Date(value);

  if (Number.isNaN(date.getTime())) {
    return value;
  }

  return new Intl.DateTimeFormat(undefined, {
    dateStyle: "medium",
    timeStyle: "short"
  }).format(date);
}

function actorLabel(event) {
  return event.actor?.name || event.actor?.id || "n/a";
}

function targetLabel(event) {
  return event.target?.name || event.target?.id || event.target?.type || "n/a";
}

function descriptionLabel(event) {
  return event.description || event.display?.markdown || "n/a";
}

function renderExamples(examples) {
  elements.searchExamples.innerHTML = examples
    .map((example) => `<button type="button" class="query-chip">${escapeHtml(example)}</button>`)
    .join("");

  for (const button of elements.searchExamples.querySelectorAll(".query-chip")) {
    button.addEventListener("click", () => {
      const value = button.textContent || "";
      elements.searchInput.value = value;
      state.query = value;
      state.pageOffset = 0;
      loadEvents();
    });
  }
}

function renderResults() {
  if (state.rows.length === 0) {
    elements.resultsBody.innerHTML = `
      <tr>
        <td colspan="7" class="empty-state">
          No events matched <code>${escapeHtml(state.query)}</code>.
        </td>
      </tr>
    `;
  } else {
    elements.resultsBody.innerHTML = state.rows
      .map((event) => {
        return `
          <tr>
            <td>${escapeHtml(formatDate(event.canonical_time || event.created || event.received))}</td>
            <td><code>${escapeHtml(event.action || "n/a")}</code></td>
            <td>${escapeHtml(descriptionLabel(event))}</td>
            <td>${escapeHtml(actorLabel(event))}</td>
            <td>${escapeHtml(targetLabel(event))}</td>
            <td><span class="crud-pill">${escapeHtml((event.crud || "n/a").toUpperCase())}</span></td>
            <td>${escapeHtml(event.country || event.source_ip || "n/a")}</td>
          </tr>
        `;
      })
      .join("");
  }

  const pageStart = state.totalCount === 0 ? 0 : state.pageOffset + 1;
  const pageEnd = state.pageOffset + state.rows.length;
  elements.pagerLabel.textContent =
    state.totalCount === 0
      ? "No events to display"
      : `Showing ${pageStart}-${pageEnd} of ${state.totalCount}`;

  elements.prevButton.disabled = state.pageOffset === 0;
  elements.nextButton.disabled = state.pageOffset + pageLimit >= state.totalCount;
}

async function fetchJson(url, init) {
  const response = await fetch(url, init);
  const payload = await response.json().catch(() => ({}));

  if (!response.ok) {
    throw new Error(payload.error || payload.message || `Request failed with ${response.status}`);
  }

  return payload;
}

async function createSession() {
  setStatus("Connecting to Retraced and preparing a viewer session...");
  const payload = await fetchJson("/api/session");
  state.sessionToken = payload.sessionToken;
  state.groupName = payload.groupName;
  elements.groupName.textContent = payload.groupName;
  renderExamples(payload.searchExamples || []);
  clearStatus();
}

async function loadEvents() {
  try {
    clearError();
    setStatus("Loading audit events...");

    const payload = await fetchJson("/auditlog/viewer/v1/graphql/paginated", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: state.sessionToken
      },
      body: JSON.stringify({
        query: searchQuery,
        variables: {
          query: state.query,
          pageLimit,
          pageOffset: state.pageOffset,
          sortOrder: "desc",
          startCursor: ""
        }
      })
    });

    const search = payload.data?.searchPaginated;
    state.totalCount = search?.totalCount || 0;
    state.rows = search?.edges?.map((edge) => edge.node) || [];

    renderResults();
    clearStatus();
  } catch (error) {
    setError(error instanceof Error ? error.message : "Unable to load audit events.");
    clearStatus();
  }
}

elements.searchForm.addEventListener("submit", (event) => {
  event.preventDefault();
  state.query = elements.searchInput.value.trim() || "crud:c,u,d";
  state.pageOffset = 0;
  loadEvents();
});

elements.prevButton.addEventListener("click", () => {
  state.pageOffset = Math.max(0, state.pageOffset - pageLimit);
  loadEvents();
});

elements.nextButton.addEventListener("click", () => {
  state.pageOffset += pageLimit;
  loadEvents();
});

async function main() {
  try {
    await createSession();
    await loadEvents();
  } catch (error) {
    setError(error instanceof Error ? error.message : "Unable to initialize the demo.");
    clearStatus();
  }
}

main();
