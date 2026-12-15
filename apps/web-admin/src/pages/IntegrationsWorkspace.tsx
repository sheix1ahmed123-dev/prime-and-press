import { useEffect, useState } from "react";
import { Link } from "react-router-dom";

import { authService } from "../services/auth-service";

import {
    integrationConfig,
    type IntegrationResource,
} from "../services/integrations-config";

import {
    listIntegrationResource,
    type IntegrationPage,
} from "../services/integrations-service";

import "../styles/integrations.css";

type Branch = {
    id: string;
    name: string;
};

type Session = {
    status: "loading" | "authorized" | "denied";
    branches: Branch[];
};

type RequestResult = {
    key: string;
    data: IntegrationPage | null;
    error: string;
};

const groups: {
    name: string;
    resources: IntegrationResource[];
}[] = [
    {
        name: "Providers and Connections",
        resources: [
            "providers",
            "provider-capabilities",
            "connections",
            "connection-verifications",
            "connection-status-history",
        ],
    },
    {
        name: "Webhooks and Requests",
        resources: [
            "webhook-endpoints",
            "webhook-receipts",
            "integration-requests",
            "integration-attempts",
            "dead-letter-records",
        ],
    },
    {
        name: "Fiscal and Accounting",
        resources: [
            "fiscal-submissions",
            "accounting-exports",
        ],
    },
    {
        name: "API Clients",
        resources: ["api-clients"],
    },
];

function label(value: string): string {
    return value
        .replace(/[-_]/g, " ")
        .replace(/\b\w/g, (letter) => letter.toUpperCase());
}

function displayValue(value: unknown): string {
    if (value === null || value === undefined) return "-";
    if (typeof value === "boolean") return value ? "Yes" : "No";
    if (typeof value === "string" || typeof value === "number") {
        return String(value);
    }
    return "Unavailable";
}

async function loadBranches(): Promise<Branch[]> {
    try {
        const response = await authService.branches();

        return response.items.map((branch) => ({
            id: branch.id,
            name: branch.name,
        }));
    } catch {
        return [];
    }
}

export function IntegrationsWorkspace() {
    const [group, setGroup] = useState(0);

    const [resource, setResource] =
        useState<IntegrationResource>("providers");

    const [session, setSession] = useState<Session>({
        status: "loading",
        branches: [],
    });

    const [branchId, setBranchId] = useState("");
    const [page, setPage] = useState(1);
    const [refresh, setRefresh] = useState(0);

    const [result, setResult] =
        useState<RequestResult | null>(null);

    const config = integrationConfig[resource];

    const authorized = session.status === "authorized";
    const initializing = session.status === "loading";

    const effectiveBranchId =
        config.scope === "BRANCH" ? branchId : "";

    const missingBranch =
        config.scope === "BRANCH" && !effectiveBranchId;

    const requestKey = JSON.stringify([
        resource,
        effectiveBranchId,
        page,
        refresh,
    ]);

    const currentResult =
        result?.key === requestKey ? result : null;

    const data = currentResult?.data ?? null;
    const error = currentResult?.error ?? "";

    const loading =
        authorized && !missingBranch && currentResult === null;

    useEffect(() => {
        const previous = document.title;
        document.title = "Prime & Press | Integrations";

        return () => {
            document.title = previous;
        };
    }, []);

    useEffect(() => {
        let cancelled = false;

        void authService.me().then(async () => {
            const branches = await loadBranches();

            if (!cancelled) {
                setSession({
                    status: "authorized",
                    branches,
                });

                setBranchId(branches[0]?.id ?? "");
            }
        }).catch(() => {
            if (!cancelled) {
                setSession({
                    status: "denied",
                    branches: [],
                });
            }
        });

        return () => {
            cancelled = true;
        };
    }, []);

    useEffect(() => {
        if (!authorized || missingBranch) return;

        let cancelled = false;

        void listIntegrationResource(
            resource,
            page,
            effectiveBranchId || undefined
        ).then((response) => {
            if (!cancelled) {
                setResult({
                    key: requestKey,
                    data: response,
                    error: "",
                });
            }
        }).catch(() => {
            if (!cancelled) {
                setResult({
                    key: requestKey,
                    data: null,
                    error: "Unable to load this integration resource.",
                });
            }
        });

        return () => {
            cancelled = true;
        };
    }, [
        authorized,
        missingBranch,
        resource,
        page,
        effectiveBranchId,
        requestKey,
    ]);

    function selectGroup(index: number) {
        if (index === group) return;

        setGroup(index);
        setResource(groups[index].resources[0]);
        setPage(1);
        setResult(null);
    }

    function selectResource(next: IntegrationResource) {
        if (next === resource) return;

        setResource(next);
        setPage(1);
        setResult(null);
    }

    function selectBranch(next: string) {
        if (next === branchId) return;

        setBranchId(next);
        setPage(1);
        setResult(null);
    }

    function changePage(next: number) {
        if (next < 1 || next > 1000 || next === page) return;

        setPage(next);
        setResult(null);
    }

    return (
        <main className="ig-workspace">
            <header className="ig-header">
                <div>
                    <p>Prime &amp; Press</p>
                    <h1>Integrations</h1>
                    <p>External services and API administration</p>
                </div>
                <Link className="ig-back" to="/dashboard">
                    Back to dashboard
                </Link>
            </header>

            <section className="ig-notice" role="status">
                <strong>Restricted read-only workspace</strong>
                <p>
                    External providers are not verified.
                    Connection activation, external execution,
                    webhook processing and API key authentication
                    remain disabled.
                </p>
            </section>

            <section className="ig-summary">
                <article>
                    <span>Resource groups</span>
                    <strong>4</strong>
                </article>
                <article>
                    <span>Integration resources</span>
                    <strong>13</strong>
                </article>
                <article>
                    <span>Provider verification</span>
                    <strong>Not verified</strong>
                </article>
            </section>

            <section className="ig-panel">
                <div className="ig-panel-heading">
                    <h2>Integration resources</h2>
                    <p>Select a category to inspect available records.</p>
                </div>

                <nav className="ig-modules" aria-label="Integration categories">
                    {groups.map((item, index) => (
                        <button
                            key={item.name}
                            type="button"
                            className="ig-module"
                            aria-pressed={group === index}
                            onClick={() => selectGroup(index)}
                        >
                            {item.name}
                        </button>
                    ))}
                </nav>

                <nav className="ig-resources" aria-label="Integration resources">
                    {groups[group].resources.map((item) => (
                        <button
                            key={item}
                            type="button"
                            aria-pressed={resource === item}
                            onClick={() => selectResource(item)}
                        >
                            {label(item)}
                        </button>
                    ))}
                </nav>

                <div className="ig-toolbar">
                    <div>
                        <h3>{label(resource)}</h3>
                        <span className="ig-scope">
                            {config.scope === "COMPANY"
                                ? "Company-wide"
                                : "Branch-scoped"}
                        </span>
                    </div>

                    <div className="ig-filters">
                        {config.scope === "BRANCH" && (
                            <label className="ig-branch">
                                Branch
                                <select
                                    value={branchId}
                                    onChange={(event) =>
                                        selectBranch(event.target.value)
                                    }
                                >
                                    <option value="">Select branch</option>
                                    {session.branches.map((branch) => (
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
                            disabled={
                                initializing ||
                                !authorized ||
                                missingBranch ||
                                loading
                            }
                            onClick={() => setRefresh((value) => value + 1)}
                        >
                            Refresh
                        </button>
                    </div>
                </div>

                {initializing ? (
                    <div className="ig-state">
                        Initializing workspace...
                    </div>
                ) : !authorized ? (
                    <div className="ig-state">
                        Sign in to view integration resources.
                    </div>
                ) : missingBranch ? (
                    <div className="ig-state">
                        Select an authorized branch.
                    </div>
                ) : loading ? (
                    <div className="ig-state" role="status">
                        Loading records...
                    </div>
                ) : error ? (
                    <div className="ig-error" role="alert">
                        {error}
                    </div>
                ) : data && data.items.length === 0 ? (
                    <div className="ig-state">
                        No records available.
                    </div>
                ) : data ? (
                    <div className="ig-table-wrap">
                        <table className="ig-table">
                            <thead>
                                <tr>
                                    {config.columns.map((column) => (
                                        <th key={column} scope="col">
                                            {label(column)}
                                        </th>
                                    ))}
                                </tr>
                            </thead>
                            <tbody>
                                {data.items.map((item, index) => {
                                    const row =
                                        item as Record<string, unknown>;

                                    return (
                                        <tr key={String(row.id ?? index)}>
                                            {config.columns.map((column) => (
                                                <td key={column}>
                                                    {displayValue(row[column])}
                                                </td>
                                            ))}
                                        </tr>
                                    );
                                })}
                            </tbody>
                        </table>
                    </div>
                ) : null}

                <div className="ig-pagination">
                    <span>Page {page}</span>

                    <button
                        type="button"
                        disabled={
                            !authorized ||
                            missingBranch ||
                            page === 1 ||
                            loading
                        }
                        onClick={() => changePage(page - 1)}
                    >
                        Previous
                    </button>

                    <button
                        type="button"
                        disabled={
                            !authorized ||
                            missingBranch ||
                            loading ||
                            !data?.hasMore ||
                            page >= 1000
                        }
                        onClick={() => changePage(page + 1)}
                    >
                        Next
                    </button>
                </div>
            </section>

            <footer>
                Integration execution is disabled until
                provider-specific verification is complete.
            </footer>
        </main>
    );
}

export default IntegrationsWorkspace;
