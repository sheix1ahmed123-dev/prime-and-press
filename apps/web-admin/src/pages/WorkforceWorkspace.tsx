import { RecordCell } from "../components/RecordStatus";
import { useEffect, useState } from "react";

import { authService } from "../services/auth-service";
import { workforceService } from "../services/workforce-service";
import { workforceResources } from "../services/workforce-config";

import "../styles/workforce.css";

const groups = [
    "HR",
    "Payroll",
    "Attendance",
    "Employee Self-Service",
    "Training"
] as const;

type Group = typeof groups[number];

function formatValue(value: unknown): string {
    if (value === null || value === undefined) return "-";
    if (typeof value === "boolean") return value ? "Yes" : "No";
    if (typeof value === "object") return JSON.stringify(value);
    return String(value);
}

export default function WorkforceWorkspace() {
    const [group, setGroup] = useState<Group>("HR");
    const [resourceKey, setResourceKey] = useState("departments");
    const [branches, setBranches] = useState<
        { id: string; name: string }[]
    >([]);
    const [branchId, setBranchId] = useState("");
    const [rows, setRows] = useState<Record<string, unknown>[]>([]);
    const [page, setPage] = useState(1);
    const [hasMore, setHasMore] = useState(false);
    const [loading, setLoading] = useState(true);
    const [authorized, setAuthorized] = useState(false);
    const [error, setError] = useState("");
    const [details, setDetails] =
        useState<Record<string, unknown> | null>(null);

    const resource = workforceResources.find(
        item => item.key === resourceKey
    );

    useEffect(() => {
        let active = true;

        authService.me()
            .then(async () => {
                if (!active) return;

                setAuthorized(true);

                try {
                    const result = await authService.branches();

                    if (!active) return;

                    const available = result.items.filter(
                        item => item.status === "ACTIVE"
                    );

                    setBranches(available);
                    setBranchId(available[0]?.id ?? "");
                } catch {
                    // Employee-only accounts may not have branch-list access.
                }
            })
            .catch(() => {
                if (active) {
                    setError("Please sign in with an authorized account.");
                    setLoading(false);
                }
            });

        return () => { active = false; };
    }, []);

    useEffect(() => {
        if (!authorized) return;

        let active = true;

        async function load() {
            setLoading(true);
            setError("");
            setRows([]);
            setDetails(null);
            setHasMore(false);

            try {
                if (group === "Employee Self-Service") {
                    const profile = await workforceService.selfProfile();

                    if (active) setRows([profile]);
                    return;
                }

                if (!resource) return;

                if (resource.scope === "BRANCH" && !branchId) {
                    if (active) setError("Select an authorized branch.");
                    return;
                }

                const result = await workforceService.list(
                    resource.key,
                    page,
                    resource.scope === "BRANCH" ? branchId : undefined
                );

                if (active) {
                    setRows(result.items);
                    setHasMore(result.hasMore);
                }
            } catch (failure) {
                if (active) {
                    setError(
                        failure instanceof Error
                            ? failure.message
                            : "Unable to load workforce records."
                    );
                }
            } finally {
                if (active) setLoading(false);
            }
        }

        void load();

        return () => { active = false; };
    }, [authorized, group, resource, branchId, page]);

    const columns = group === "Employee Self-Service"
        ? ["employee_number", "display_name", "employment_status", "hire_date"]
        : resource?.columns.filter(column => column !== "id") ?? [];

    return (
        <main className="wf-workspace">
            <header className="wf-header">
                <div>
                    <h1>HR & Workforce</h1>
                    <p>Manage employees, payroll, attendance and training.</p>
                </div>
                <span className="wf-status">Restricted access</span>
            </header>

            <nav className="wf-tabs" aria-label="Workforce modules">
                {groups.map(item => (
                    <button
                        key={item}
                        className={group === item ? "active" : ""}
                        onClick={() => {
                            setGroup(item);
                            setPage(1);

                            const first = workforceResources.find(
                                entry => entry.group === item
                            );

                            setResourceKey(first?.key ?? "");
                        }}
                    >
                        {item}
                    </button>
                ))}
            </nav>

            <div className="wf-notice">
                Read-only verified access. Payroll posting, salary
                disbursement, private payslips, biometric operations
                and unverified changes are disabled.
            </div>

            <section className="wf-layout">
                <aside className="wf-sidebar">
                    <h2>{group}</h2>

                    {group === "Employee Self-Service" ? (
                        <p>My employee profile</p>
                    ) : workforceResources
                        .filter(item => item.group === group)
                        .map(item => (
                            <button
                                key={item.key}
                                className={
                                    resourceKey === item.key ? "active" : ""
                                }
                                onClick={() => {
                                    setResourceKey(item.key);
                                    setPage(1);
                                }}
                            >
                                {item.label}
                            </button>
                        ))}
                </aside>

                <section className="wf-panel">
                    <div className="wf-panel-header">
                        <h2>
                            {group === "Employee Self-Service"
                                ? "My profile"
                                : resource?.label}
                        </h2>

                        {resource?.scope === "BRANCH" && (
                            <select
                                aria-label="Branch"
                                value={branchId}
                                onChange={event => {
                                    setBranchId(event.target.value);
                                    setPage(1);
                                }}
                            >
                                <option value="">Select branch</option>

                                {branches.map(branch => (
                                    <option key={branch.id} value={branch.id}>
                                        {branch.name}
                                    </option>
                                ))}
                            </select>
                        )}
                    </div>

                    {loading ? (
                        <p className="wf-message">Loading records...</p>
                    ) : error ? (
                        <p role="alert" className="wf-message">{error}</p>
                    ) : rows.length === 0 ? (
                        <p className="wf-message">No records available.</p>
                    ) : (
                        <div className="wf-table-scroll">
                            <table>
                                <thead>
                                    <tr>
                                        {columns.map(column => (
                                            <th key={column}>
                                                {column.replaceAll("_", " ")}
                                            </th>
                                        ))}
                                        <th>Details</th>
                                    </tr>
                                </thead>

                                <tbody>
                                    {rows.map((row, index) => (
                                        <tr key={String(row.id ?? index)}>
                                            {columns.map(column => (
                                                <td key={column}>
                                                    <RecordCell column={column} value={formatValue(row[column])} />
                                                </td>
                                            ))}
                                            <td>
                                                <button onClick={() => setDetails(row)}>
                                                    View
                                                </button>
                                            </td>
                                        </tr>
                                    ))}
                                </tbody>
                            </table>
                        </div>
                    )}

                    {group !== "Employee Self-Service" && !error && (
                        <div className="wf-pagination">
                            <button
                                disabled={page === 1 || loading}
                                onClick={() => setPage(value => value - 1)}
                            >
                                Previous
                            </button>

                            <span>Page {page}</span>

                            <button
                                disabled={!hasMore || loading}
                                onClick={() => setPage(value => value + 1)}
                            >
                                Next
                            </button>
                        </div>
                    )}

                    {details && (
                        <section className="wf-details">
                            <button onClick={() => setDetails(null)}>
                                Close details
                            </button>

                            <dl>
                                {Object.entries(details).map(([key, value]) => (
                                    <div key={key}>
                                        <dt>{key.replaceAll("_", " ")}</dt>
                                        <dd>{formatValue(value)}</dd>
                                    </div>
                                ))}
                            </dl>
                        </section>
                    )}
                </section>
            </section>
        </main>
    );
}
