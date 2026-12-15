import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  ArrowLeft,
  ChevronLeft,
  ChevronRight,
  ShoppingCart,
  Truck,
  Warehouse,
  RefreshCw,
  ShieldCheck,
  PackageOpen,
} from "lucide-react";

import { authService } from "../services/auth-service";
import type { OrganizationItem } from "../services/auth-service";
import { ApiError } from "../lib/api-client";
import {
  supplyResources,
  type SupplyGroup,
} from "../services/supply-config";
import {
  supplyService,
  type SupplyPage,
  type SupplyRecord,
} from "../services/supply-service";

import "../styles/supply-chain.css";

const groups = [
  {
    key: "procurement" as const,
    label: "Procurement",
    icon: ShoppingCart,
    description:
      "Purchase requests, quotations, orders and receiving",
  },
  {
    key: "suppliers" as const,
    label: "Supplier Management",
    icon: Truck,
    description:
      "Supplier contracts, terms and performance",
  },
  {
    key: "warehouse" as const,
    label: "Warehouse Management",
    icon: Warehouse,
    description:
      "Storage, batches, transfers and in-transit stock",
  },
];

function fieldLabel(field: string): string {
  return field
    .split("_")
    .map((part) =>
      part.charAt(0).toUpperCase() + part.slice(1),
    )
    .join(" ");
}

function displayValue(value: unknown): string {
  if (value === null || value === undefined) {
    return "Not available";
  }

  if (typeof value === "object") {
    return JSON.stringify(value);
  }

  return String(value);
}

function errorMessage(error: unknown): string {
  if (error instanceof ApiError) {
    if (error.status === 403) {
      return "You do not have permission to access this resource.";
    }

    return error.message;
  }

  return "Unable to load records. Please try again.";
}

export default function SupplyChainWorkspace() {
  const navigate = useNavigate();

  const [group, setGroup] =
    useState<SupplyGroup>("procurement");

  const [resourceKey, setResourceKey] =
    useState("purchase-requisitions");

  const [branches, setBranches] =
    useState<OrganizationItem[]>([]);

  const [branchId, setBranchId] = useState("");
  const [authenticated, setAuthenticated] =
    useState(false);

  const [page, setPage] = useState(1);
  const [refresh, setRefresh] = useState(0);

  const [result, setResult] =
    useState<SupplyPage | null>(null);

  const [selected, setSelected] =
    useState<SupplyRecord | null>(null);

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const resource = supplyResources.find(
    (item) => item.key === resourceKey,
  );

  const groupResources = supplyResources.filter(
    (item) => item.group === group,
  );

  useEffect(() => {
    let active = true;

    async function initialize() {
      try {
        await authService.me();

        const branchPage = await authService.branches();

        if (!active) return;

        const available = branchPage.items.filter(
          (branch) => branch.status === "ACTIVE",
        );

        setBranches(available);
        setBranchId(available[0]?.id ?? "");
        setAuthenticated(true);
      } catch (failure) {
        if (!active) return;

        if (
          failure instanceof ApiError &&
          failure.status === 401
        ) {
          navigate("/login", { replace: true });
          return;
        }

        setError(errorMessage(failure));
        setLoading(false);
      }
    }

    void initialize();

    return () => {
      active = false;
    };
  }, [navigate]);

  useEffect(() => {
    if (!authenticated || !resource) return;

    let active = true;

    async function load() {
      if (!resource) return;

      setLoading(true);
      setError("");
      setResult(null);
      setSelected(null);

      if (resource.scope === "BRANCH" && !branchId) {
        setError("Select an active branch to view records.");
        setLoading(false);
        return;
      }

      try {
        const response = await supplyService.list(
          resource.key,
          page,
          resource.scope === "BRANCH"
            ? branchId
            : undefined,
        );

        if (active) {
          setResult(response);
        }
      } catch (failure) {
        if (!active) return;

        if (
          failure instanceof ApiError &&
          failure.status === 401
        ) {
          navigate("/login", { replace: true });
          return;
        }

        setError(errorMessage(failure));
      } finally {
        if (active) setLoading(false);
      }
    }

    void load();

    return () => {
      active = false;
    };
  }, [
    authenticated,
    resource,
    branchId,
    page,
    refresh,
    navigate,
  ]);

  function changeResource(key: string) {
    setResult(null);
    setSelected(null);
    setLoading(true);
    setPage(1);
    setResourceKey(key);
  }

  function changeGroup(next: SupplyGroup) {
    if (next === group) return;

    const first = supplyResources.find(
      (item) => item.group === next,
    );

    if (!first) return;

    setGroup(next);
    changeResource(first.key);
  }

  const columns = resource?.columns.filter(
    (field) => field !== "id",
  ).slice(0, 8) ?? [];

  return (
    <main className="sc-page">
      <header className="sc-header">
        <div>
          <button
            className="sc-back"
            onClick={() => navigate("/dashboard")}
          >
            <ArrowLeft size={16} />
            Dashboard
          </button>

          <div className="sc-eyebrow">PRIME & PRESS</div>

          <h1>Supply Chain Management</h1>

          <p>
            Procurement, suppliers and warehouse operations
            in one workspace.
          </p>
        </div>

        <span className="sc-mode">
          <ShieldCheck size={17} />
          Restricted read-only access
        </span>
      </header>

      <section
        className="sc-groups"
        aria-label="Supply chain modules"
      >
        {groups.map((item) => {
          const Icon = item.icon;
          const count = supplyResources.filter(
            (entry) => entry.group === item.key,
          ).length;

          return (
            <button
              key={item.key}
              className={`sc-group ${
                group === item.key ? "sc-active" : ""
              }`}
              aria-pressed={group === item.key}
              onClick={() => changeGroup(item.key)}
            >
              <Icon size={24} />

              <div>
                <strong>{item.label}</strong>
                <p>{item.description}</p>
                <small>{count} record types</small>
              </div>
            </button>
          );
        })}
      </section>

      <div className="sc-layout">
        <aside className="sc-sidebar">
          <h2>Records</h2>

          <nav aria-label="Record types">
            {groupResources.map((item) => (
              <button
                key={item.key}
                aria-current={
                  item.key === resourceKey
                    ? "page"
                    : undefined
                }
                className={
                  item.key === resourceKey
                    ? "sc-nav-active"
                    : ""
                }
                onClick={() => {
                  if (item.key !== resourceKey) {
                    changeResource(item.key);
                  }
                }}
              >
                {item.label}
              </button>
            ))}
          </nav>
        </aside>

        <section className="sc-content">
          <div className="sc-toolbar">
            <div>
              <h2>{resource?.label ?? "Records"}</h2>
              <p>
                {resource?.scope === "BRANCH"
                  ? "Branch-scoped records"
                  : "Company-wide records"}
              </p>
            </div>

            <div className="sc-controls">
              {resource?.scope === "BRANCH" && (
                <label>
                  Branch
                  <select
                    value={branchId}
                    onChange={(event) => {
                      setResult(null);
                      setSelected(null);
                      setBranchId(event.target.value);
                      setPage(1);
                    }}
                  >
                    <option value="">Select branch</option>

                    {branches.map((branch) => (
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
                disabled={loading}
                onClick={() => setRefresh(
                  (value) => value + 1,
                )}
              >
                <RefreshCw size={16} />
                Refresh
              </button>
            </div>
          </div>

          <div className="sc-notice">
            Transaction posting is disabled.
            This workspace displays authorized database
            records without modifying stock or financial balances.
          </div>

          {loading ? (
            <div className="sc-empty" role="status">
              Loading records...
            </div>
          ) : error ? (
            <div className="sc-error" role="alert">
              {error}
            </div>
          ) : !result?.items.length ? (
            <div className="sc-empty">
              <PackageOpen size={38} />
              <h3>No records available</h3>
              <p>
                No records were returned for this selection.
                Missing records are not treated as zero balances.
              </p>
            </div>
          ) : (
            <>
              <div className="sc-table-scroll">
                <table>
                  <thead>
                    <tr>
                      {columns.map((field) => (
                        <th key={field}>
                          {fieldLabel(field)}
                        </th>
                      ))}
                      <th>Details</th>
                    </tr>
                  </thead>

                  <tbody>
                    {result.items.map((record, index) => (
                      <tr key={String(record.id ?? index)}>
                        {columns.map((field) => (
                          <td
                            key={field}
                            title={displayValue(record[field])}
                          >
                            {displayValue(record[field])}
                          </td>
                        ))}

                        <td>
                          <button
                            onClick={() => setSelected(record)}
                          >
                            View
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>

              <p className="sc-unit-note">
                Monetary fields ending in Minor are displayed
                in exact currency minor units.
              </p>
            </>
          )}

          <footer className="sc-pagination">
            <span>
              Page {page}
              {result
                ? ` - ${result.items.length} records`
                : ""}
            </span>

            <div>
              <button
                disabled={page <= 1 || loading}
                onClick={() => {
                  setResult(null);
                  setSelected(null);
                  setPage((value) => value - 1);
                }}
              >
                <ChevronLeft size={16} />
                Previous
              </button>

              <button
                disabled={!result?.hasMore || loading}
                onClick={() => {
                  setResult(null);
                  setSelected(null);
                  setPage((value) => value + 1);
                }}
              >
                Next
                <ChevronRight size={16} />
              </button>
            </div>
          </footer>

          {selected && (
            <section className="sc-details">
              <div className="sc-detail-header">
                <h3>Record details</h3>

                <button onClick={() => setSelected(null)}>
                  Close
                </button>
              </div>

              <dl>
                {Object.entries(selected).map(
                  ([field, value]) => (
                    <div key={field}>
                      <dt>{fieldLabel(field)}</dt>
                      <dd>{displayValue(value)}</dd>
                    </div>
                  ),
                )}
              </dl>
            </section>
          )}
        </section>
      </div>

      <footer className="sc-footer">
        Prime & Press · Supply Chain Management
      </footer>
    </main>
  );
}
