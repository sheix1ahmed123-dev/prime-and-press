import { useEffect, useState } from "react";
import { Link, NavLink, Outlet, useLocation, useNavigate } from "react-router-dom";
import {
  Building2, LogOut, Menu, X, ChevronRight, ArrowRight,
} from "lucide-react";

import { authService } from "../services/auth-service";
import type { StaffIdentity, OrganizationItem } from "../services/auth-service";
import { ApiError } from "../lib/api-client";
import { workspaceLinks } from "./workspace-navigation";

export interface AdminSession {
  identity: StaffIdentity;
  branches: OrganizationItem[];
}

let pendingSession: Promise<AdminSession> | undefined;

function loadSession() {
  pendingSession ??= (async () => {
    const identity = await authService.me();
    const branches = await authService.branches().then(value => value.items).catch(() => []);
    return { identity, branches };
  })().finally(() => { pendingSession = undefined; });

  return pendingSession;
}

export function AdminShell() {
  const navigate = useNavigate();
  const location = useLocation();
  const [session, setSession] = useState<AdminSession>();
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [expanded, setExpanded] = useState(false);
  const [retry, setRetry] = useState(0);
  const label = workspaceLinks.find(link => link.path === location.pathname)?.label ?? "Workspace";

  useEffect(() => {
    let cancelled = false;
    void loadSession().then(result => {
      if (!cancelled) setSession(result);
    }).catch((reason: unknown) => {
      if (cancelled) return;
      if (reason instanceof ApiError && reason.status === 401) {
        navigate("/login", { replace: true });
      } else {
        setError("Unable to verify your staff session. Try again or sign in.");
      }
    });
    return () => { cancelled = true; };
  }, [navigate, retry]);

  async function logout() {
    setBusy(true);
    setError("");
    try {
      await authService.logout();
      setSession(undefined);
      navigate("/login", { replace: true });
    } catch {
      setError("Sign out failed. Please try again.");
    } finally {
      setBusy(false);
    }
  }

  const activeBranches = session?.branches.filter(branch => branch.status === "ACTIVE") ?? [];
  const initials = session?.identity.displayName.trim().split(/\s+/).slice(0, 2).map(word => word.charAt(0).toUpperCase()).join("") || "ST";

  if (!session) {
    return (
      <main className="pp-session">
        <div className="pp-session-card">
          <h1>Prime &amp; Press</h1>
          <p role={error ? "alert" : "status"}>{error || "Loading secure workspace..."}</p>
          {error && <div className="pp-session-actions">
            <button className="pp-button" onClick={() => { setError(""); setRetry(value => value + 1); }}>Retry</button>
            <Link className="pp-button pp-primary" to="/login">Sign in <ArrowRight size={16} /></Link>
          </div>}
        </div>
      </main>
    );
  }

  return (
    <div className="pp-shell">
      <a className="pp-skip" href="#workspace-content">Skip to content</a>
      <aside className={expanded ? "pp-sidebar is-open" : "pp-sidebar"}>
        <Link className="pp-brand" to="/dashboard" onClick={() => setExpanded(false)}>
          <strong>Prime &amp; Press</strong>
          <span>Administration</span>
        </Link>
        <nav id="pp-navigation" className="pp-navigation" aria-label="Main navigation">
          {workspaceLinks.map(item => (
            <NavLink
              key={item.path}
              to={item.path}
              end
              className={({ isActive }) => isActive ? "pp-nav-link is-active" : "pp-nav-link"}
              onClick={() => setExpanded(false)}
            >
              <item.icon size={18} aria-hidden="true" />
              <span>{item.label}</span>
            </NavLink>
          ))}
        </nav>
        <div className="pp-sidebar-footer">Prime &amp; Press</div>
      </aside>
      {expanded && <button className="pp-scrim" aria-label="Close navigation" onClick={() => setExpanded(false)} />}
      <div className="pp-body">
        <header className="pp-topbar">
          <div className="pp-topbar-start">
            <button type="button" className="pp-mobile-toggle pp-button" aria-expanded={expanded} aria-controls="pp-navigation" aria-label={expanded ? "Close navigation" : "Open navigation"} onClick={() => setExpanded(value => !value)}>
              {expanded ? <X size={20} /> : <Menu size={20} />}
            </button>
            <nav className="pp-breadcrumb" aria-label="Breadcrumb">
              {location.pathname === "/dashboard" ? (
                <span aria-current="page">Dashboard</span>
              ) : (
                <>
                  <Link to="/dashboard">Dashboard</Link>
                  <ChevronRight size={14} aria-hidden="true" />
                  <span aria-current="page">{label}</span>
                </>
              )}
            </nav>
          </div>
          <div className="pp-topbar-end">
            {activeBranches.length > 0 && (
              <span className="pp-branch" title="Authorized active branches. Select a branch within the relevant workspace.">
                <Building2 size={15} aria-hidden="true" />
                {activeBranches.length === 1 ? activeBranches[0].name : activeBranches.length + " branches"}
              </span>
            )}
            <span className="pp-avatar" title={session.identity.displayName} aria-label={session.identity.displayName}>{initials}</span>
            <button type="button" className="pp-button pp-signout" disabled={busy} onClick={() => void logout()}>
              <LogOut size={16} aria-hidden="true" /> <span>{busy ? "Signing out..." : "Sign out"}</span>
            </button>
          </div>
        </header>
        <div className="pp-main" id="workspace-content">
          {error && <p className="pp-error" role="alert">{error}</p>}
          <Outlet context={session} />
        </div>
      </div>
    </div>
  );
}
