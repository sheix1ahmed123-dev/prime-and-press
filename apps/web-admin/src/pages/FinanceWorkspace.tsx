import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  ArrowLeft,
  Calculator,
  ChartColumn,
  FileText,
  RefreshCw,
  ShieldCheck,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";

import { authService } from "../services/auth-service";
import {
  financeService,
  type FinancePage,
  type FinanceRow,
} from "../services/finance-service";
import { ApiError } from "../lib/api-client";
import "../styles/finance.css";

interface Branch {
  id: string;
  name: string;
  status: string;
}

interface Resource {
  key: string;
  title: string;
  description: string;
  scoped: boolean;
  columns: string[];
}

const accounting: Resource[] = [
  {
    key: "accounts",
    title: "Chart of accounts",
    description: "Account classifications and hierarchy.",
    scoped: false,
    columns: ["code","name","account_type","normal_side","is_postable","status"],
  },
  {
    key: "fiscal-years",
    title: "Fiscal years",
    description: "Financial year configuration.",
    scoped: false,
    columns: ["name","starts_on","ends_on","status"],
  },
  {
    key: "periods",
    title: "Accounting periods",
    description: "Financial reporting and closing periods.",
    scoped: false,
    columns: ["name","starts_on","ends_on","status"],
  },
  {
    key: "journals",
    title: "Journal entries",
    description: "Branch-scoped financial journal records.",
    scoped: true,
    columns: ["journal_number","business_date","description","currency_code","status","posted_at"],
  },
];

const analytics: Resource[] = [
  {
    key: "sales",
    title: "Sales performance",
    description: "Verified daily sales projections.",
    scoped: true,
    columns: ["business_date","currency_code","order_count","gross_sales_minor","discount_minor","tax_minor","net_sales_minor","refund_minor","is_complete"],
  },
  {
    key: "products",
    title: "Product performance",
    description: "Product sales and recorded costs.",
    scoped: true,
    columns: ["business_date","variant_id","sold_quantity","currency_code","sales_minor","cost_minor","is_complete"],
  },
  {
    key: "payments",
    title: "Payments and refunds",
    description: "Confirmed payment projections.",
    scoped: true,
    columns: ["business_date","payment_method_id","payment_count","currency_code","confirmed_minor","refund_minor","is_complete"],
  },
  {
    key: "inventory",
    title: "Inventory and food costs",
    description: "Recorded consumption, receipts and wastage.",
    scoped: true,
    columns: ["business_date","ingredient_id","received_quantity","consumed_quantity","wasted_quantity","currency_code","consumption_cost_minor","is_complete"],
  },
  {
    key: "staff",
    title: "Staff performance",
    description: "Authorized operational staff metrics.",
    scoped: true,
    columns: ["business_date","user_id","served_order_count","worked_seconds","is_complete"],
  },
  {
    key: "tables",
    title: "Table utilization",
    description: "Recorded table sessions and occupancy.",
    scoped: true,
    columns: ["business_date","table_id","session_count","occupied_seconds","guest_count","is_complete"],
  },
  {
    key: "kitchen",
    title: "Kitchen performance",
    description: "Kitchen ticket and preparation metrics.",
    scoped: true,
    columns: ["business_date","station_id","completed_ticket_count","preparation_seconds","is_complete"],
  },
  {
    key: "customers",
    title: "Customer analytics",
    description: "Customer and loyalty projections.",
    scoped: true,
    columns: ["business_date","customer_count","returning_customer_count","loyalty_earned","loyalty_redeemed","is_complete"],
  },
];

const reports: Resource[] = [
  {
    key: "reports",
    title: "Report definitions",
    description: "Approved report configurations.",
    scoped: false,
    columns: ["code","name","max_date_range_days","is_enabled"],
  },
];

const groups = [
  { name: "Accounting", icon: Calculator, resources: accounting },
  { name: "Analytics", icon: ChartColumn, resources: analytics },
  { name: "Reports", icon: FileText, resources: reports },
];

function localDate(date: Date) {
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2,"0"),
    String(date.getDate()).padStart(2,"0"),
  ].join("-");
}

function formatCell(row: FinanceRow, field: string): string {
  const value = row[field];

  if (value === null || value === undefined) {
    return "Unavailable";
  }

  if (typeof value === "boolean") {
    return value ? "Yes" : "No";
  }

  if (field.endsWith("_minor")) {
    return `${String(value)} minor units`;
  }

  if (
    field === "business_date" ||
    field === "starts_on" ||
    field === "ends_on"
  ) {
    return String(value).slice(0,10);
  }

  return String(value);
}

export default function FinanceWorkspace() {
  const navigate = useNavigate();

  const [branches,setBranches] = useState<Branch[]>([]);
  const [branchId,setBranchId] = useState("");
  const [resource,setResource] = useState<Resource>(accounting[0]!);

  const [from,setFrom] = useState(() => {
    const now = new Date();
    return localDate(new Date(now.getFullYear(),now.getMonth(),1));
  });

  const [to,setTo] = useState(() => localDate(new Date()));

  const [page,setPage] = useState(1);
  const [revision,setRevision] = useState(0);
  const [ready,setReady] = useState(false);
  const [loading,setLoading] = useState(true);
  const [error,setError] = useState("");
  const [result,setResult] = useState<FinancePage | null>(null);

  useEffect(() => {
    let active = true;

    async function initialize() {
      try {
        await authService.me();
        const directory = await authService.branches();

        if (!active) return;

        const available = directory.items.filter(
          (branch) => branch.status === "ACTIVE",
        );

        setBranches(available);
        setBranchId(available[0]?.id ?? "");
        setReady(true);
      } catch (err) {
        if (!active) return;

        if (err instanceof ApiError && err.status === 401) {
          navigate("/login",{replace:true});
          return;
        }

        setError("Unable to initialize the finance workspace.");
        setLoading(false);
      }
    }

    void initialize();

    return () => {
      active = false;
    };
  },[navigate]);

  useEffect(() => {
    if (!ready) return;

    let active = true;

    async function load() {
      setLoading(true);
      setError("");
      setResult(null);

      if (resource.scoped && !branchId) {
        setError("Select an authorized branch.");
        setLoading(false);
        return;
      }

      if (resource.scoped && (!from || !to || from > to)) {
        setError("Select a valid date range.");
        setLoading(false);
        return;
      }

      try {
        const response = await financeService.list(resource.key,{
          page,
          limit:25,
          ...(resource.scoped ? {branchId,from,to} : {}),
        });

        if (active) setResult(response);
      } catch (err) {
        if (!active) return;

        if (err instanceof ApiError && err.status === 401) {
          navigate("/login",{replace:true});
          return;
        }

        setError(
          err instanceof Error
            ? err.message
            : "Unable to load financial records.",
        );
      } finally {
        if (active) setLoading(false);
      }
    }

    void load();

    return () => {
      active = false;
    };
  },[ready,resource,branchId,from,to,page,revision,navigate]);

  function selectResource(next: Resource) {
    setResult(null);
    setPage(1);
    setResource(next);
  }

  return (
    <main className="finance-workspace">
      <header className="finance-header">
        <div>
          <button
            className="finance-back"
            onClick={() => navigate("/dashboard")}
          >
            <ArrowLeft size={16}/> Dashboard
          </button>

          <h1>Finance & Analytics</h1>
          <p>Prime & Press restaurant management</p>
        </div>

        <div className="finance-security">
          <ShieldCheck size={18}/>
          Restricted read access
        </div>
      </header>

      <section className="finance-summary">
        <article>
          <span>Financial posting</span>
          <strong>Disabled</strong>
          <small>Verification required</small>
        </article>

        <article>
          <span>Analytics aggregation</span>
          <strong>Not active</strong>
          <small>Source integration pending</small>
        </article>

        <article>
          <span>Report exports</span>
          <strong>Unavailable</strong>
          <small>Export workers pending</small>
        </article>

        <article>
          <span>Current access</span>
          <strong>Read only</strong>
          <small>Role and branch protected</small>
        </article>
      </section>

      <div className="finance-layout">
        <aside className="finance-sidebar">
          {groups.map((group) => (
            <section key={group.name}>
              <h2><group.icon size={17}/>{group.name}</h2>

              {group.resources.map((item) => (
                <button
                  key={item.key}
                  className={resource.key === item.key ? "selected" : ""}
                  onClick={() => selectResource(item)}
                >
                  {item.title}
                </button>
              ))}
            </section>
          ))}
        </aside>

        <section className="finance-content">
          <div className="finance-section-heading">
            <div>
              <h2>{resource.title}</h2>
              <p>{resource.description}</p>
            </div>

            <button
              className="finance-button"
              disabled={loading}
              onClick={() => setRevision((value) => value + 1)}
            >
              <RefreshCw size={15}/> Refresh
            </button>
          </div>

          {resource.scoped && (
            <div className="finance-filters">
              <label>
                Branch
                <select
                  value={branchId}
                  onChange={(event) => {
                    setResult(null);
                    setPage(1);
                    setBranchId(event.target.value);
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

              <label>
                From
                <input
                  type="date"
                  value={from}
                  onChange={(event) => {
                    setResult(null);
                    setPage(1);
                    setFrom(event.target.value);
                  }}
                />
              </label>

              <label>
                To
                <input
                  type="date"
                  value={to}
                  onChange={(event) => {
                    setResult(null);
                    setPage(1);
                    setTo(event.target.value);
                  }}
                />
              </label>
            </div>
          )}

          <div className="finance-notice">
            Financial records are not generated from unverified
            transactions. Missing records do not represent zero revenue.
            Monetary values are displayed in exact minor units.
          </div>

          {error && (
            <div className="finance-error" role="alert">{error}</div>
          )}

          {loading ? (
            <div className="finance-empty">Loading records...</div>
          ) : result && result.items.length > 0 ? (
            <div className="finance-table-scroll">
              <table className="finance-table">
                <thead>
                  <tr>
                    {resource.columns.map((column) => (
                      <th key={column}>
                        {column.replaceAll("_"," ")}
                      </th>
                    ))}
                  </tr>
                </thead>

                <tbody>
                  {result.items.map((row,index) => (
                    <tr key={String(row.id ?? index)}>
                      {resource.columns.map((column) => (
                        <td key={column}>
                          {formatCell(row,column)}
                        </td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : !error && (
            <div className="finance-empty">
              <FileText size={32}/>
              <h3>No records available</h3>
              <p>
                No matching records exist in this view.
                Financial activity may not yet be integrated.
              </p>
            </div>
          )}

          {result && (
            <footer className="finance-pagination">
              <span>Page {page} · {result.items.length} records</span>

              <div>
                <button
                  className="finance-button"
                  disabled={page <= 1 || loading}
                  onClick={() => setPage((value) => value - 1)}
                >
                  <ChevronLeft size={16}/> Previous
                </button>

                <button
                  className="finance-button"
                  disabled={!result.hasMore || loading || page >= 1000}
                  onClick={() => setPage((value) => value + 1)}
                >
                  Next <ChevronRight size={16}/>
                </button>
              </div>
            </footer>
          )}
        </section>
      </div>
    </main>
  );
}
