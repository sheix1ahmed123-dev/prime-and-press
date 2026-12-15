import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { authService } from "../services/auth-service";
import { ApiError } from "../lib/api-client";
import {
  enterpriseOperationsConfig
} from "../services/enterprise-operations-config";
import {
  listEnterpriseResource,
  type EnterpriseResource,
  type EnterprisePage
} from "../services/enterprise-operations-service";
import "../styles/enterprise-operations.css";

const modules: {
  name: string;
  description: string;
  resources: EnterpriseResource[];
}[] = [
  {
    name: "Branch Network & Franchise",
    description:
      "Branch groups, versioned policies, franchise agreements and performance records.",
    resources: [
      "branch-groups",
      "branch-group-members",
      "branch-policy-versions",
      "branch-policy-assignments",
      "franchise-partners",
      "franchise-agreements",
      "franchise-fee-rules",
      "branch-performance"
    ]
  },
  {
    name: "Central Kitchen & Production",
    description:
      "Production facilities, plans, batches, quality checks and distribution records.",
    resources: [
      "production-facilities",
      "production-lines",
      "production-plans",
      "production-plan-items",
      "production-batches",
      "batch-ingredients",
      "batch-outputs",
      "batch-quality-checks",
      "distribution-requests",
      "distribution-request-lines"
    ]
  },
  {
    name: "Hotel & Hospitality",
    description:
      "Hotel properties, rooms, guest stays, meal plans, room service and reconciliation.",
    resources: [
      "hotel-properties",
      "room-types",
      "hotel-rooms",
      "guest-stays",
      "meal-plans",
      "meal-plan-entitlements",
      "stay-meal-plans",
      "room-service-orders",
      "folio-reconciliations"
    ]
  }
];

function label(value: string) {
  return value
    .replace(/[-_]/g, " ")
    .replace(/\b\w/g, character => character.toUpperCase());
}

function display(value: unknown): string {
  if (value === null || value === undefined) return "-";
  if (typeof value === "boolean") return value ? "Yes" : "No";
  if (typeof value === "object") return "Structured value";

  // Preserve precise decimal quantities and monetary minor units.
  return String(value);
}

function errorMessage(error: unknown): string {
  if (error instanceof ApiError) {
    if (error.status === 401) {
      return "Your session has expired. Please sign in again.";
    }

    if (error.status === 403) {
      return "You do not have permission to view this resource.";
    }

    if (error.status === 400) {
      return "Invalid branch selection or request parameters.";
    }
  }

  return "Unable to load records. Please try again.";
}

export function EnterpriseOperationsWorkspace() {
  const [active, setActive] = useState(0);

  const [resource, setResource] =
    useState<EnterpriseResource>("branch-groups");

  const [branches, setBranches] =
    useState<{ id: string; name: string }[]>([]);

  const [branchId, setBranchId] = useState("");
  const [page, setPage] = useState(1);
  const [refresh, setRefresh] = useState(0);
  const [data, setData] = useState<EnterprisePage | null>(null);
  const [authorized, setAuthorized] = useState(false);
  const [initializing, setInitializing] = useState(true);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  const current = modules[active] ?? modules[0]!;
  const config = enterpriseOperationsConfig[resource];

  const requiresCompanyDistribution =
    resource === "distribution-requests" ||
    resource === "distribution-request-lines";

  useEffect(() => {
    let cancelled = false;

    async function initialize() {
      try {
        await authService.me();

        const result = await authService.branches();

        if (!cancelled) {
          setBranches(result.items);

          // Branch selection is explicit, not inferred.
          setBranchId("");
          setAuthorized(true);
        }
      } catch (reason: unknown) {
        if (!cancelled) {
          setError(errorMessage(reason));
        }
      } finally {
        if (!cancelled) {
          setInitializing(false);
        }
      }
    }

    void initialize();

    return () => {
      cancelled = true;
    };
  }, []);

  useEffect(() => {
    if (!authorized) return;

    if (config.scope === "BRANCH" && !branchId) {
      return;
    }

    let cancelled = false;

    async function load() {
      setLoading(true);
      setError("");
      setData(null);

      try {
        const result = await listEnterpriseResource(
          resource,
          page,
          config.scope === "BRANCH" ? branchId : undefined
        );

        if (!cancelled) {
          setData(result);
        }
      } catch (reason: unknown) {
        if (!cancelled) {
          setError(errorMessage(reason));
        }
      } finally {
        if (!cancelled) {
          setLoading(false);
        }
      }
    }

    void load();

    return () => {
      cancelled = true;
    };
  }, [
    authorized,
    resource,
    page,
    branchId,
    config.scope,
    refresh
  ]);

  function clearResults() {
    setData(null);
    setError("");
    setLoading(false);
  }

  function selectModule(index: number) {
    const selected = modules[index];
    const first = selected?.resources[0];

    if (!first) return;

    setActive(index);
    setResource(first);
    setPage(1);
    clearResults();
  }

  function selectResource(value: EnterpriseResource) {
    if (!current.resources.includes(value)) return;

    setResource(value);
    setPage(1);
    clearResults();
  }

  function changePage(next: number) {
    setPage(next);
    clearResults();
  }

  return (
    <main className="eo-workspace">
      <header className="eo-header">
        <div>
          <span className="eo-eyebrow">PRIME &amp; PRESS</span>
          <h1>Enterprise Operations</h1>
          <p>
            Multi-branch management, central production and hospitality.
          </p>
        </div>

        <Link to="/dashboard" className="eo-button">
          Back to dashboard
        </Link>
      </header>

      <div className="eo-notice">
        <strong>Restricted read-only workspace</strong>
        <p>
          Operational writes, production finalization, folio posting
          and external PMS integration are disabled.
        </p>
      </div>

      {initializing ? (
        <section className="eo-panel">
          <p role="status">Loading secure workspace...</p>
        </section>
      ) : !authorized ? (
        <section className="eo-panel">
          <p role="alert">{error}</p>
          <Link to="/login" className="eo-button">Sign in</Link>
        </section>
      ) : (
        <>
          <nav
            className="eo-module-grid"
            aria-label="Enterprise operations modules"
          >
            {modules.map((module, index) => (
              <button
                key={module.name}
                type="button"
                aria-pressed={active === index}
                className={
                  active === index
                    ? "eo-module eo-selected"
                    : "eo-module"
                }
                onClick={() => selectModule(index)}
              >
                <strong>{module.name}</strong>
                <span>{module.description}</span>
                <small>{module.resources.length} read-only resources</small>
              </button>
            ))}
          </nav>

          <section className="eo-panel">
            <div className="eo-panel-heading">
              <div>
                <h2>{current.name}</h2>
                <p>{current.description}</p>
              </div>
              <span className="eo-badge">Read only</span>
            </div>

            <div className="eo-controls">
              <label>
                Resource
                <select
                  value={resource}
                  onChange={event =>
                    selectResource(
                      event.target.value as EnterpriseResource
                    )
                  }
                >
                  {current.resources.map(item => (
                    <option key={item} value={item}>
                      {label(item)}
                    </option>
                  ))}
                </select>
              </label>

              {config.scope === "BRANCH" && (
                <label>
                  Branch
                  <select
                    value={branchId}
                    onChange={event => {
                      setBranchId(event.target.value);
                      setPage(1);
                      clearResults();
                    }}
                  >
                    <option value="">Select branch</option>

                    {branches.map(branch => (
                      <option key={branch.id} value={branch.id}>
                        {branch.name}
                      </option>
                    ))}
                  </select>
                </label>
              )}

              <button
                className="eo-button"
                type="button"
                disabled={
                  loading ||
                  (config.scope === "BRANCH" && !branchId)
                }
                onClick={() => {
                  clearResults();
                  setRefresh(value => value + 1);
                }}
              >
                Refresh records
              </button>
            </div>

            <div className="eo-resource-meta">
              <span>{label(resource)}</span>
              <span>
                {config.scope === "COMPANY"
                  ? "Company scope"
                  : "Branch scope"}
              </span>
            </div>

            {requiresCompanyDistribution && (
              <p className="eo-info">
                Distribution records require company-wide
                distribution permission and an explicit branch.
              </p>
            )}

            {config.scope === "BRANCH" && !branchId && (
              <div className="eo-empty">
                <h3>Select a branch</h3>
                <p>
                  Choose an authorized branch to view its records.
                </p>
              </div>
            )}

            {loading && (
              <p role="status" className="eo-info">
                Loading records...
              </p>
            )}

            {error && (
              <div role="alert" className="eo-error">
                <p>{error}</p>
                <Link to="/login">Sign in again</Link>
              </div>
            )}

            {data && (
              <>
                <div className="eo-result-summary">
                  {data.items.length} records on this page
                </div>

                <div className="eo-table-wrap">
                  <table aria-label={label(resource)}>
                    <thead>
                      <tr>
                        {config.columns.map(column => (
                          <th key={column} scope="col">
                            {label(column)}
                          </th>
                        ))}
                      </tr>
                    </thead>

                    <tbody>
                      {data.items.map((item, index) => (
                        <tr key={String(item.id ?? index)}>
                          {config.columns.map(column => (
                            <td key={column}>
                              {display(item[column])}
                            </td>
                          ))}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>

                {data.items.length === 0 && (
                  <div className="eo-empty">
                    <h3>No records yet</h3>
                    <p>
                      No records were returned for this resource
                      and selected scope.
                    </p>
                  </div>
                )}

                <footer className="eo-pagination">
                  <button
                    className="eo-button"
                    type="button"
                    disabled={page === 1 || loading}
                    onClick={() => changePage(page - 1)}
                  >
                    Previous
                  </button>

                  <span>Page {page}</span>

                  <button
                    className="eo-button"
                    type="button"
                    disabled={
                      !data.hasMore ||
                      loading ||
                      page >= 1000
                    }
                    onClick={() => changePage(page + 1)}
                  >
                    Next
                  </button>
                </footer>
              </>
            )}
          </section>
        </>
      )}
    </main>
  );
}

export default EnterpriseOperationsWorkspace;
