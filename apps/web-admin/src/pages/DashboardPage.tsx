import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { Building2, Store, ShieldCheck, ArrowRight } from "lucide-react";
import { authService } from "../services/auth-service";
import type { StaffIdentity, Company, OrganizationItem } from "../services/auth-service";
import { ApiError } from "../lib/api-client";
import { workspaceLinks } from "../components/workspace-navigation";
import { RecordStatus } from "../components/RecordStatus";

interface DashboardData {
  identity: StaffIdentity;
  company: Company;
  brands: OrganizationItem[];
  branches: OrganizationItem[];
}

let pendingDashboard: Promise<DashboardData> | undefined;

function loadDashboard() {
  pendingDashboard ??= (async () => {
    const identity = await authService.me();
    const company = await authService.company();
    const brands = await authService.brands();
    const branches = await authService.branches();

    return {
      identity,
      company,
      brands: brands.items,
      branches: branches.items
    };
  })().finally(() => {
    pendingDashboard = undefined;
  });

  return pendingDashboard;
}

export function DashboardPage() {
  const navigate = useNavigate();

  const [data, setData] = useState<DashboardData>();
  const [error, setError] = useState("");

  useEffect(() => {
    let cancelled = false;

    loadDashboard()
      .then((result) => {
        if (!cancelled) setData(result);
      })
      .catch((reason: unknown) => {
        if (cancelled) return;

        if (
          reason instanceof ApiError &&
          reason.status === 401
        ) {
          navigate("/login", { replace: true });
        } else {
          setError("Unable to load your workspace.");
        }
      });

    return () => {
      cancelled = true;
    };
  }, [navigate]);


  if (!data) {
    return <main className="pp-page"><div className="pp-empty" role={error ? "alert" : "status"}>{error || "Loading secure workspace..."}</div></main>;
  }

  return (
    <main className="pp-page pp-dashboard">
      <header className="pp-page-heading">
        <div>
          <h1>Welcome, {data.identity.displayName}</h1>
          <p>Manage your restaurant organization.</p>
        </div>
      </header>
      {error && <p role="alert" className="pp-error">{error}</p>}
      <section className="pp-metric-grid" aria-label="Organization overview">
        <article className="pp-metric">
          <Building2 size={25} aria-hidden="true" />
          <div><p>Company</p><h2>{data.company.name}</h2><span>{data.company.default_currency}</span></div>
        </article>
        <article className="pp-metric">
          <Store size={25} aria-hidden="true" />
          <div><p>Brands and branches</p><h2>{data.brands.length} {data.brands.length === 1 ? "brand" : "brands"}</h2><span>{data.branches.length} {data.branches.length === 1 ? "branch" : "branches"}</span></div>
        </article>
        <article className="pp-metric">
          <ShieldCheck size={25} aria-hidden="true" />
          <div><p>Session security</p><h2>{data.identity.mfaVerified ? "MFA verified" : "Authenticated"}</h2></div>
        </article>
      </section>
      <section className="pp-workspaces" aria-labelledby="workspaces-title">
        <h2 id="workspaces-title">Workspaces</h2>
        <div className="pp-workspace-grid">
          {workspaceLinks.filter(item => item.path !== "/dashboard").map(item => (
            <Link className="pp-workspace-card" key={item.path} to={item.path}>
              <div className="pp-workspace-card-body">
                <item.icon size={23} aria-hidden="true" />
                <div><h3>{item.label}</h3><p>{item.description}</p></div>
              </div>
              <div className="pp-workspace-card-footer">Open workspace <ArrowRight size={16} aria-hidden="true" /></div>
            </Link>
          ))}
        </div>
      </section>
      <BranchDirectory branches={data.branches} />
    </main>
  );
}

function BranchDirectory({ branches }: { branches: OrganizationItem[] }) {
  return (
    <section className="pp-panel">
      <h2>Branch directory</h2>
      {branches.length === 0 ? <div className="pp-empty">No branches available.</div> : (
        <div className="pp-table-wrap">
          <table aria-label="Branch directory">
            <thead><tr><th scope="col">Branch</th><th scope="col">Code</th><th scope="col">Status</th></tr></thead>
            <tbody>{branches.map(branch => (
              <tr key={branch.id}><td>{branch.name}</td><td>{branch.code}</td><td><RecordStatus value={branch.status} /></td></tr>
            ))}</tbody>
          </table>
        </div>
      )}
    </section>
  );
}
