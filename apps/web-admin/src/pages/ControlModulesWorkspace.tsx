import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { authService } from "../services/auth-service";
import {
  controlModuleConfig,
  type ControlResource
} from "../services/control-modules-config";
import {
  listControlResource,
  type ControlPage
} from "../services/control-modules-service";
import "../styles/control-modules.css";

const modules: {
  number: string;
  name: string;
  description: string;
  resources: ControlResource[];
}[] = [
  {
    number: "22",
    name: "Feedback & Reviews",
    description: "Survey configuration, complaints, SLA policies and rating analytics.",
    resources: [
      "survey-templates",
      "survey-versions",
      "survey-questions",
      "survey-responses",
      "complaint-categories",
      "complaint-sla-policies",
      "complaint-tickets",
      "rating-snapshots"
    ]
  },
  {
    number: "26",
    name: "Quality, Hygiene & Safety",
    description: "HACCP configuration, inspections, temperature monitoring and incidents.",
    resources: [
      "checklist-templates",
      "checklist-versions",
      "checklist-items",
      "inspection-schedules",
      "inspections",
      "temperature-limits",
      "temperature-logs",
      "safety-incidents"
    ]
  },
  {
    number: "27",
    name: "Asset & Maintenance",
    description: "Asset registers, preventive maintenance, service records and contracts.",
    resources: [
      "asset-categories",
      "asset-locations",
      "assets",
      "maintenance-schedules",
      "maintenance-work-orders",
      "maintenance-service-records",
      "asset-warranties",
      "maintenance-contracts"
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
  return String(value);
}

export function ControlModulesWorkspace() {
  useEffect(() => {
    const previousTitle = document.title;
    document.title = "Prime & Press | Control Modules";

    return () => {
      document.title = previousTitle;
    };
  }, []);
  const [activeModule, setActiveModule] = useState(0);
  const [resource, setResource] =
    useState<ControlResource>("survey-templates");

  const [branches, setBranches] =
    useState<{ id: string; name: string }[]>([]);

  const [branchId, setBranchId] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<ControlPage | null>(null);
  const [authorized, setAuthorized] = useState(false);
  const [initializing, setInitializing] = useState(true);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [refresh, setRefresh] = useState(0);

  const config = controlModuleConfig[resource];
  const selectedModule = modules[activeModule];

  const effectiveBranchId =
    config.scope === "BRANCH" ? branchId : undefined;

  useEffect(() => {
    let cancelled = false;

    async function initialize() {
      try {
        await authService.me();

        if (cancelled) return;

        setAuthorized(true);

        try {
          const result = await authService.branches();

          if (!cancelled) {
            setBranches(result.items);
            setBranchId(result.items[0]?.id ?? "");
          }
        } catch {
          if (!cancelled) {
            setBranches([]);
            setBranchId("");
          }
        }
      } catch {
        if (!cancelled) {
          setError(
            "Session unavailable or access denied. Please sign in."
          );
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
    if (!authorized || initializing) return;

    let cancelled = false;

    async function load() {
      setData(null);
      setError("");

      if (
        config.scope === "BRANCH" &&
        !effectiveBranchId
      ) {
        setLoading(false);
        return;
      }

      setLoading(true);

      try {
        const result = await listControlResource(
          resource,
          page,
          effectiveBranchId
        );

        if (!cancelled) {
          setData(result);
        }
      } catch {
        if (!cancelled) {
          setError(
            "Unable to load this resource. Check your access or try again."
          );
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
    initializing,
    resource,
    page,
    effectiveBranchId,
    config.scope,
    refresh
  ]);

  function selectModule(index: number) {
    if (index === activeModule) return;

    setData(null);
    setError("");
    setActiveModule(index);
    setResource(modules[index].resources[0]);
    setPage(1);
  }

  function selectResource(next: ControlResource) {
    if (next === resource) return;

    setData(null);
    setError("");
    setResource(next);
    setPage(1);
  }

  function selectBranch(next: string) {
    if (next === branchId) return;

    setData(null);
    setError("");
    setBranchId(next);
    setPage(1);
  }

  function changePage(next: number) {
    if (next < 1 || next > 1000 || next === page) return;

    setData(null);
    setPage(next);
  }

  return (
    <main className="cm-workspace">
      <div className="cm-container">

        <header className="cm-header">
          <div>
            <p className="cm-eyebrow">PRIME & PRESS</p>
            <h1>Control Modules</h1>
            <p className="cm-subtitle">
              Feedback, quality assurance and asset maintenance.
            </p>
          </div>

          <Link className="cm-back" to="/dashboard">
            Back to dashboard
          </Link>
        </header>

        <section className="cm-notice" aria-label="Access mode">
          <strong>Restricted read-only workspace</strong>
          <p>
            Survey submissions, complaint resolution, corrective
            action closure, maintenance posting and operational
            changes are not enabled.
          </p>
        </section>

        {initializing ? (
          <div className="cm-state" role="status">
            Checking staff session...
          </div>
        ) : !authorized ? (
          <div className="cm-state" role="alert">
            <p>{error || "Staff authentication required."}</p>
            <Link className="cm-back" to="/login">
              Sign in
            </Link>
          </div>
        ) : (
          <>
            <section className="cm-summary" aria-label="Workspace overview">
              <div>
                <span>Control modules</span>
                <strong>3</strong>
              </div>
              <div>
                <span>Read resources</span>
                <strong>24</strong>
              </div>
              <div>
                <span>Operational changes</span>
                <strong>Disabled</strong>
              </div>
            </section>

            <nav className="cm-modules" aria-label="Control modules">
              {modules.map((module, index) => (
                <button
                  key={module.number}
                  type="button"
                  className={
                    `cm-module ${
                      activeModule === index ? "cm-active" : ""
                    }`
                  }
                  aria-pressed={activeModule === index}
                  onClick={() => selectModule(index)}
                >
                  <span className="cm-module-number">
                    Module {module.number}
                  </span>
                  <strong>{module.name}</strong>
                  <span>{module.description}</span>
                  <small>{module.resources.length} resources</small>
                </button>
              ))}
            </nav>

            <section className="cm-panel">
              <div className="cm-panel-heading">
                <div>
                  <h2>{selectedModule.name}</h2>
                  <p>{selectedModule.description}</p>
                </div>
                <span className="cm-mode">Read only</span>
              </div>

              <nav
                className="cm-resources"
                aria-label="Module resources"
              >
                {selectedModule.resources.map(item => (
                  <button
                    type="button"
                    key={item}
                    aria-pressed={resource === item}
                    className={
                      resource === item ? "cm-selected" : ""
                    }
                    onClick={() => selectResource(item)}
                  >
                    {label(item)}
                  </button>
                ))}
              </nav>

              <div className="cm-toolbar">
                <div>
                  <h3>{label(resource)}</h3>
                  <span className="cm-scope">
                    {config.scope === "COMPANY"
                      ? "Company-wide resource"
                      : "Branch-scoped resource"}
                  </span>
                </div>

                <div className="cm-filters">
                  {config.scope === "BRANCH" && (
                    <label className="cm-branch">
                      Branch
                      <select
                        value={branchId}
                        onChange={event =>
                          selectBranch(event.target.value)
                        }
                      >
                        <option value="">Select branch</option>
                        {branches.map(branch => (
                          <option
                            key={branch.id}
                            value={branch.id}
                          >
                            {branch.name}
                          </option>
                        ))}
                      </select>
                    </label>
                  )}

                  <button
                    type="button"
                    disabled={loading}
                    onClick={() => setRefresh(value => value + 1)}
                  >
                    Refresh
                  </button>
                </div>
              </div>

              {loading ? (
                <div className="cm-state" role="status">
                  Loading records...
                </div>
              ) : error ? (
                <div className="cm-state cm-error" role="alert">
                  <strong>Resource unavailable</strong>
                  <p>{error}</p>
                </div>
              ) : config.scope === "BRANCH" && !branchId ? (
                <div className="cm-state">
                  <strong>Branch selection required</strong>
                  <p>
                    Select an authorized branch to view its records.
                  </p>
                </div>
              ) : data && data.items.length === 0 ? (
                <div className="cm-state" role="status">
                  <strong>No records available</strong>
                  <p>
                    No records were returned for this resource and scope.
                  </p>
                </div>
              ) : data ? (
                <div className="cm-table-scroll">
                  <table className="cm-table">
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
              ) : (
                <div className="cm-state" role="status">
                  Preparing resource...
                </div>
              )}

              <footer className="cm-pagination">
                <span>
                  Page {page} | {data?.items.length ?? 0} records
                </span>

                <div>
                  <button
                    type="button"
                    disabled={page <= 1 || loading}
                    onClick={() => changePage(page - 1)}
                  >
                    Previous
                  </button>

                  <button
                    type="button"
                    disabled={
                      loading ||
                      !data?.hasMore ||
                      page >= 1000
                    }
                    onClick={() => changePage(page + 1)}
                  >
                    Next
                  </button>
                </div>
              </footer>
            </section>
          </>
        )}

        <footer className="cm-footer">
          Prime & Press | Restricted control operations
        </footer>
      </div>
    </main>
  );
}

export default ControlModulesWorkspace;
