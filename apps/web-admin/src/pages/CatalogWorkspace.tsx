import { useState } from "react";
import { useOutletContext } from "react-router-dom";
import type { AdminSession } from "../components/AdminShell";
import { CatalogPanel } from "./CatalogPanel";
import CatalogWorkflowPanel from "./CatalogWorkflowPanel";
import { RecordStatus } from "../components/RecordStatus";

export function CatalogWorkspace({ mode }: { mode: "catalog" | "inventory" }) {
  const [view, setView] = useState<"records" | "workflows">("records");
  const { branches } = useOutletContext<AdminSession>();
  const inventory = mode === "inventory";

  return (
    <main className="pp-page pp-admin-panels">
      <header className="pp-page-heading"><div>
        <h1>{inventory ? "Inventory" : "Catalog"}</h1>
        <p>{inventory ? "Manage ingredients, units, stock locations and inventory records." : "Manage menu items, recipes, pricing and suppliers."}</p>
      </div></header>
      <nav className="pp-tabs" aria-label={inventory ? "Inventory views" : "Catalog views"}>
        <button type="button" aria-pressed={view === "records"} onClick={() => setView("records")}>Records</button>
        <button type="button" aria-pressed={view === "workflows"} onClick={() => setView("workflows")}>Workflows</button>
      </nav>
      <div hidden={view !== "records"}>
        <CatalogPanel mode={mode} />
      </div>
      <div hidden={view !== "workflows"}>
        <div className="pp-workflow-layout">
          <CatalogWorkflowPanel mode={mode} />
          <section className="pp-panel pp-branch-reference">
            <h2>Branch directory</h2>
            {branches.length === 0 ? <div className="pp-empty">No branches available.</div> : (
              <div className="pp-table-wrap"><table aria-label="Branch directory">
                <thead><tr><th scope="col">Branch</th><th scope="col">Code</th><th scope="col">Status</th></tr></thead>
                <tbody>{branches.map(branch => (
                  <tr key={branch.id}><td>{branch.name}</td><td>{branch.code}</td><td><RecordStatus value={branch.status} /></td></tr>
                ))}</tbody>
              </table></div>
            )}
          </section>
        </div>
      </div>
    </main>
  );
}
