import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { authService } from "../services/auth-service";
import { customerChannelConfig } from "../services/customer-channels-config";
import {
  listChannelResource,
  type ChannelPage
} from "../services/customer-channels-service";
import "../styles/customer-channels.css";

type Resource = keyof typeof customerChannelConfig;

const modules: {
  name: string;
  description: string;
  resources: Resource[];
}[] = [
  {
    name: "CRM & Loyalty",
    description: "Customer directory and loyalty configuration.",
    resources: [
      "customers", "loyalty-programs",
      "loyalty-tiers", "loyalty-rewards"
    ]
  },
  {
    name: "Marketing",
    description: "Campaigns and versioned promotions.",
    resources: [
      "campaigns", "promotions", "promotion-versions"
    ]
  },
  {
    name: "QR & Kiosk",
    description: "Table QR registrations and kiosk configuration.",
    resources: ["qr-codes", "kiosk-devices"]
  },
  {
    name: "Online & Delivery",
    description: "Ordering channels and delivery operations.",
    resources: [
      "ordering-channels", "delivery-zones",
      "delivery-slots", "delivery-orders", "delivery-riders"
    ]
  },
  {
    name: "Call Center",
    description: "Agent directory and support operations.",
    resources: [
      "call-agents", "call-interactions", "support-cases"
    ]
  },
  {
    name: "Reservations & Banquet",
    description: "Reservations, waiting lists and event spaces.",
    resources: [
      "reservations", "waiting-list", "banquet-spaces",
      "banquet-packages", "banquet-bookings"
    ]
  }
];

function label(value: string) {
  return value.replace(/[-_]/g, " ").replace(
    /\b\w/g, (character) => character.toUpperCase()
  );
}

function display(value: unknown) {
  if (value === null || value === undefined) return "-";
  if (typeof value === "boolean") return value ? "Yes" : "No";
  if (typeof value === "object") return "Structured value";
  return String(value);
}

export function CustomerChannelsWorkspace() {
  const [active, setActive] = useState(0);
  const [resource, setResource] = useState<Resource>("customers");
  const [branches, setBranches] = useState<
    { id: string; name: string }[]
  >([]);
  const [branchId, setBranchId] = useState("");
  const [page, setPage] = useState(1);
  const [data, setData] = useState<ChannelPage | null>(null);
  const [authorized, setAuthorized] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const config = customerChannelConfig[resource];

  useEffect(() => {
    let cancelled = false;

    async function initialize() {
      try {
        await authService.me();
        const result = await authService.branches();

        if (!cancelled) {
          setBranches(result.items);
          setBranchId(result.items[0]?.id ?? "");
          setAuthorized(true);
          setLoading(false);
        }
      } catch {
        if (!cancelled) {
          setError("Session unavailable or access denied. Please sign in.");
          setLoading(false);
        }
      }
    }

    void initialize();
    return () => { cancelled = true; };
  }, []);

  useEffect(() => {
    if (!authorized) return;
    if (config.scope === "BRANCH" && !branchId) return;

    let cancelled = false;

    async function load() {
      setLoading(true);
      setError("");
      setData(null);

      try {
        const result = await listChannelResource(
          resource,
          page,
          config.scope === "BRANCH" ? branchId : undefined
        );

        if (!cancelled) setData(result);
      } catch {
        if (!cancelled) {
          setError("Unable to load records. Check your session and permissions.");
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void load();
    return () => { cancelled = true; };
  }, [authorized, resource, page, branchId, config.scope]);

  function selectModule(index: number) {
    const selected = modules[index];
    const first = selected?.resources[0];

    if (!first) return;

    setActive(index);
    setResource(first);
    setPage(1);
    setData(null);
  }

  const current = modules[active] ?? modules[0]!;

  return (
    <main className="cc-workspace">
      <header className="cc-header">
        <div>
          <span className="cc-eyebrow">PRIME & PRESS</span>
          <h1>Customers & Channels</h1>
          <p>Manage customer and ordering channel records.</p>
        </div>
        <Link to="/dashboard" className="cc-button">
          Back to dashboard
        </Link>
      </header>

      <div className="cc-notice">
        Restricted administrative access. Operational writes,
        public ordering and external integrations are disabled.
      </div>

      {!authorized && !loading ? (
        <section className="cc-panel">
          <p role="alert">{error}</p>
          <Link to="/login" className="cc-button">Sign in</Link>
        </section>
      ) : (
        <>
          <nav className="cc-tabs" aria-label="Customer channel modules">
            {modules.map((module, index) => (
              <button
                key={module.name}
                type="button"
                aria-pressed={active === index}
                className={active === index ? "cc-selected" : ""}
                onClick={() => selectModule(index)}
              >
                {module.name}
              </button>
            ))}
          </nav>

          <section className="cc-panel">
            <h2>{current.name}</h2>
            <p>{current.description}</p>

            <div className="cc-controls">
              <label>
                Resource
                <select
                  value={resource}
                  onChange={(event) => {
                    setResource(event.target.value as Resource);
                    setPage(1);
                    setData(null);
                  }}
                >
                  {current.resources.map((item) => (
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
                    onChange={(event) => {
                      setBranchId(event.target.value);
                      setPage(1);
                      setData(null);
                    }}
                  >
                    <option value="">Select branch</option>
                    {branches.map((branch) => (
                      <option key={branch.id} value={branch.id}>
                        {branch.name}
                      </option>
                    ))}
                  </select>
                </label>
              )}
            </div>

            {loading && <p role="status">Loading records...</p>}
            {error && <p role="alert">{error}</p>}

            {config.scope === "BRANCH" && !branchId && (
              <p>Select an authorized branch to view records.</p>
            )}

            {data && data.items.length === 0 && (
              <div className="cc-empty">
                <h3>No records yet</h3>
                <p>No records were returned by the database.</p>
              </div>
            )}

            {data && data.items.length > 0 && (
              <div className="cc-table-wrap">
                <table>
                  <thead>
                    <tr>
                      {config.columns.map((column) => (
                        <th key={column}>{label(column)}</th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {data.items.map((item, index) => (
                      <tr key={String(item.id ?? index)}>
                        {config.columns.map((column) => (
                          <td key={column}>{display(item[column])}</td>
                        ))}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}

            <footer className="cc-pagination">
              <button
                type="button"
                disabled={page === 1 || loading}
                onClick={() => setPage((value) => value - 1)}
              >
                Previous
              </button>
              <span>Page {page}</span>
              <button
                type="button"
                disabled={!data?.hasMore || loading || page >= 1000}
                onClick={() => setPage((value) => value + 1)}
              >
                Next
              </button>
            </footer>
          </section>
        </>
      )}
    </main>
  );
}

export default CustomerChannelsWorkspace;
