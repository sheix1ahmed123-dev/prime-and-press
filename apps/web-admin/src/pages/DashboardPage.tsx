import CatalogWorkflowPanel from "./CatalogWorkflowPanel";
import { CatalogPanel } from "./CatalogPanel";
import { InvitationPanel } from "./InvitationPanel";
import { SettingsPanel } from "./SettingsPanel";
import { ManagementPanel } from "./ManagementPanel";
import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";

import {
  Building2,
  Store,
  ShieldCheck,
  LogOut,
  LayoutDashboard
} from "lucide-react";

import { authService } from "../services/auth-service";

import type {
  StaffIdentity,
  Company,
  OrganizationItem
} from "../services/auth-service";

import { ApiError } from "../lib/api-client";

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
  const [busy, setBusy] = useState(false);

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

  async function logout() {
    setBusy(true);

    try {
      await authService.logout();
      setData(undefined);
      navigate("/login", { replace: true });
    } catch {
      setError("Sign out failed. Please try again.");
    } finally {
      setBusy(false);
    }
  }

  if (!data) {
    return (
      <main className="flex min-h-dvh items-center justify-center bg-surface">
        <p role="status">
          {error || "Loading secure workspace..."}
        </p>
      </main>
    );
  }

  return (
    <main className="min-h-dvh bg-surface text-ink">
      <header className="flex flex-wrap items-center justify-between gap-4 border-b border-border bg-white px-6 py-4">
        <div>
          <h1 className="text-xl font-semibold">
            Prime &amp; Press
          </h1>
          <p className="text-sm text-ink-muted">
            Administration workspace
          </p>
        </div>

        <button
          onClick={logout}
          disabled={busy}
          className="flex items-center gap-2 rounded-lg border border-border bg-surface px-4 py-2 text-sm"
        >
          <LogOut size={16} />
          {busy ? "Signing out..." : "Sign out"}
        </button>
      </header>

      <div className="mx-auto max-w-7xl p-6">
        <div className="mb-8">
          <div className="mb-3 flex items-center gap-2 text-sm text-ink-muted">
            <LayoutDashboard size={16} />
            Dashboard
          </div>

          <h2 className="text-2xl font-semibold">
            Welcome, {data.identity.displayName}
          </h2>

          <p className="mt-1 text-sm text-ink-muted">
            Manage your restaurant organization.
          </p>
        </div>

        {error && (
          <p role="alert" className="mb-4 text-red-700">
            {error}
          </p>
        )}

        <section className="grid gap-4 md:grid-cols-3">
          <div className="rounded-xl border border-border bg-white p-5">
            <Building2 size={22} />
            <p className="mt-4 text-sm text-ink-muted">
              Company
            </p>
            <h3 className="mt-1 text-xl font-semibold">
              {data.company.name}
            </h3>
            <p className="mt-2 text-sm">
              {data.company.default_currency}
            </p>
          </div>

          <div className="rounded-xl border border-border bg-white p-5">
            <Store size={22} />
            <p className="mt-4 text-sm text-ink-muted">
              Brands and branches
            </p>
            <p className="mt-1 text-xl font-semibold">
              {data.brands.length} brands loaded
            </p>
            <p className="mt-2 text-sm">
              {data.branches.length} branches loaded
            </p>
          </div>

          <div className="rounded-xl border border-border bg-white p-5">
            <ShieldCheck size={22} />
            <p className="mt-4 text-sm text-ink-muted">
              Session security
            </p>
            <p className="mt-1 text-xl font-semibold">
              {data.identity.mfaVerified
                ? "MFA verified"
                : "Authenticated"}
            </p>
          </div>
        </section>

        <section className="mt-6 rounded-xl border border-border bg-white p-5">
  <h3 className="text-lg font-semibold">Restaurant operations</h3>
  <p className="mt-2 text-sm text-ink-muted">
    POS, tables, waiter orders, kitchen display and billing.
  </p>
  <button
    onClick={() => navigate("/selling")}
    className="mt-4 rounded-lg bg-[#363636] px-5 py-3 text-sm text-white"
  >
    Open selling workspace
  </button>
</section>

        <section className="rounded-xl border border-neutral-200 bg-white p-6">
  <div className="flex flex-wrap items-center justify-between gap-4">
    <div>
      <h2 className="text-lg font-semibold text-neutral-800">
        Finance &amp; Analytics
      </h2>
      <p className="mt-1 text-sm text-neutral-500">
        Accounting records, financial reports and operational analytics.
      </p>
    </div>
    <button
      type="button"
      onClick={() => navigate("/finance")}
      className="rounded-lg bg-neutral-700 px-4 py-3 text-sm font-medium text-white hover:bg-neutral-800"
    >
      Open finance workspace
    </button>
  </div>
</section>

<section
  style={{
    background: "#fff",
    border: "1px solid #e2e2e2",
    borderRadius: "12px",
    padding: "22px",
    marginBottom: "20px",
  }}
>
  <h2 style={{
    fontSize: "18px",
    fontWeight: 650,
    marginBottom: "8px",
  }}>
    Supply Chain Management
  </h2>

  <p style={{
    fontSize: "13px",
    color: "#666",
    marginBottom: "16px",
  }}>
    Procurement, supplier contracts, warehouses,
    batches and stock transfers.
  </p>

  <button
    type="button"
    onClick={() => navigate("/supply-chain")}
    style={{
      background: "#363636",
      color: "#fff",
      padding: "10px 18px",
      borderRadius: "7px",
      fontSize: "13px",
    }}
  >
    Open Supply Chain
  </button>
</section>

<section style={{
    padding: "20px",
    border: "1px solid #e2e2e2",
    borderRadius: "10px",
    background: "#fff",
    marginBottom: "20px"
}}>
    <h2 style={{ fontSize: "18px", fontWeight: 600 }}>
        HR & Workforce
    </h2>
    <p style={{ color: "#666", margin: "8px 0" }}>
        Employees, payroll, attendance, self-service and training.
    </p>
    <a href="/workforce" style={{
        display: "inline-block",
        padding: "10px 16px",
        borderRadius: "7px",
        background: "#363636",
        color: "#fff"
    }}>
        Open workforce workspace
    </a>
</section>
<section style={{
  background: "#fff",
  border: "1px solid #e2e2e2",
  borderRadius: "12px",
  padding: "20px",
  marginBottom: "20px"
}}>
  <h2 style={{ fontWeight: 600 }}>Customers & Channels</h2>
  <p style={{ color: "#666", margin: "8px 0 16px" }}>
    CRM, loyalty, marketing, QR ordering, delivery,
    call center, reservations and banquet.
  </p>
  <a href="/customer-channels" style={{
    display: "inline-block",
    background: "#363636",
    color: "#fff",
    borderRadius: "7px",
    padding: "10px 16px",
    textDecoration: "none"
  }}>
    Open Customers & Channels
  </a>
</section>
<section className="mb-5 rounded-xl border border-neutral-200 bg-white p-5">
  <h2 className="text-lg font-semibold text-neutral-800">
    Enterprise Operations
  </h2>

  <p className="mt-2 text-sm text-neutral-500">
    Branch networks, franchise management, central kitchen,
    production, hotels and hospitality.
  </p>

  <p className="mt-2 text-xs text-neutral-500">
    27 restricted read-only resources.
  </p>

  <button
    type="button"
    onClick={() => navigate("/enterprise-operations")}
    className="mt-4 rounded-lg bg-[#363636] px-5 py-3 text-sm text-white"
  >
    Open Enterprise Operations
  </button>
</section>
<section style={{
  background: "#fff",
  border: "1px solid #dedede",
  borderRadius: "10px",
  padding: "20px",
  marginBottom: "20px"
}}>
  <h2 style={{ fontWeight: 600 }}>Control Modules</h2>
  <p style={{ color: "#666", margin: "8px 0 16px" }}>
    Feedback and reviews, quality assurance, hygiene,
    safety, asset management and maintenance.
  </p>
  <a href="/control-modules" style={{
    display: "inline-block",
    background: "#363636",
    color: "#fff",
    borderRadius: "7px",
    padding: "10px 16px",
    textDecoration: "none"
  }}>
    Open Control Modules
  </a>
</section>
<section style={{
    background: "#ffffff",
    border: "1px solid #dddddd",
    borderRadius: "12px",
    padding: "20px",
    marginBottom: "16px"
}}>
    <h2>Integrations</h2>
    <p>Inspect external providers, connections, webhooks and API resources.</p>
    <a
        href="/integrations"
        style={{
            display: "inline-block",
            padding: "10px 16px",
            background: "#f1f1f1",
            color: "#222222",
            border: "1px solid #dddddd",
            borderRadius: "8px",
            textDecoration: "none"
        }}
    >
        Open integrations
    </a>
</section>
<ManagementPanel />
        <SettingsPanel />
        <InvitationPanel />
        <CatalogPanel />
        <CatalogWorkflowPanel />

        <section className="mt-6 overflow-hidden rounded-xl border border-border bg-white">
          <h3 className="border-b border-border p-5 font-semibold">
            Branch directory
          </h3>

          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="bg-surface">
                <tr>
                  <th className="p-4">Branch</th>
                  <th className="p-4">Code</th>
                  <th className="p-4">Status</th>
                </tr>
              </thead>

              <tbody>
                {data.branches.map((branch) => (
                  <tr
                    key={branch.id}
                    className="border-t border-border"
                  >
                    <td className="p-4">{branch.name}</td>
                    <td className="p-4">{branch.code}</td>
                    <td className="p-4">{branch.status}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </main>
  );
}
