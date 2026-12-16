import { useEffect, useState } from "react";
import type { FormEvent } from "react";
import { Plus, Pencil, RefreshCw, X } from "lucide-react";

import { ApiError } from "../lib/api-client";
import { authService } from "../services/auth-service";
import { catalogService } from "../services/catalog-service";
import type { CatalogRow } from "../services/catalog-service";
import { catalogResources } from "../services/catalog-config";
import type { Field } from "../services/catalog-config";
import { RecordCell } from "../components/RecordStatus";

const control =
  "w-full rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm";

const button =
  "rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm disabled:opacity-50";

const primary =
  "rounded-lg bg-[#363636] px-4 py-2 text-sm font-medium text-white disabled:opacity-50";

function message(error: unknown) {
  if (error instanceof ApiError) {
    if (error.status === 401) return "Session expired. Sign in again.";
    if (error.status === 403) return "You do not have permission for this operation.";
    if (error.status === 409) return "Record conflict. Reload before trying again.";
    if (error.status === 400) return "Invalid data. Review the entered values.";
  }

  return "Operation failed. Reload the records before retrying.";
}

function display(value: unknown): string {
  if (value === null || value === undefined) return "-";
  if (typeof value === "boolean") return value ? "Yes" : "No";
  if (typeof value === "object") return JSON.stringify(value);
  return String(value);
}

export function CatalogPanel({ mode = "catalog" }: { mode?: "catalog" | "inventory" }) {
  const availableGroups = mode === "inventory" ? ["Inventory"] : ["Menu", "Recipes", "Suppliers"];
  const initialGroup = availableGroups[0];
  const [group, setGroup] = useState(initialGroup);
  const [resourceKey, setResourceKey] = useState(() => catalogResources.find(r => r.group === initialGroup)!.key);
  const [branches, setBranches] = useState<{id: string; name: string}[]>([]);
  const [branchId, setBranchId] = useState("");
  const [rows, setRows] = useState<CatalogRow[]>([]);
  const [page, setPage] = useState(1);
  const [hasMore, setHasMore] = useState(false);
  const [revision, setRevision] = useState(0);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [editor, setEditor] = useState<"create" | CatalogRow | null>(null);
  const [form, setForm] = useState<Record<string, string>>({});
  const [references, setReferences] = useState<Record<string, CatalogRow[]>>({});
  const [referenceLoading, setReferenceLoading] = useState(false);

  const resource = catalogResources.find(r => r.key === resourceKey)!;

  const fields = (resource.fields ?? []).filter(
    f => editor === "create" || !f.immutable
  );

  useEffect(() => {
    let cancelled = false;

    authService.branches().then(result => {
      if (cancelled) return;
      setBranches(result.items);
      setBranchId(result.items[0]?.id ?? "");
    }).catch(() => {
      if (!cancelled) setError("Unable to load branches.");
    });

    return () => { cancelled = true; };
  }, []);

  useEffect(() => {
    let cancelled = false;

    async function load() {
      setLoading(true);
      setError("");
      setRows([]);
      setHasMore(false);

      if (resource.branchScoped && !branchId) {
        setLoading(false);
        return;
      }

      try {
        const result = await catalogService.list(
          resource.key,
          page,
          resource.branchScoped ? branchId : undefined
        );

        if (!cancelled) {
          setRows(result.items);
          setHasMore(result.hasMore);
        }
      } catch (reason) {
        if (!cancelled) setError(message(reason));
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void load();

    return () => { cancelled = true; };
  }, [resource, page, branchId, revision]);

  function selectResource(key: string) {
    setResourceKey(key);
    setPage(1);
    setEditor(null);
    setNotice("");
    setError("");
  }

  async function openEditor(row?: CatalogRow) {
    setError("");
    setNotice("");
    setReferences({});
    setReferenceLoading(true);

    const initial: Record<string, string> = {};

    for (const field of resource.fields ?? []) {
      const value = row?.[field.key];

      initial[field.key] =
        value === null || value === undefined
          ? ""
          : String(value);
    }

    setForm(initial);
    setEditor(row ?? "create");

    try {
      const keys = [...new Set(
        (resource.fields ?? [])
          .filter(f => f.reference && (!row || !f.immutable))
          .map(f => f.reference!)
      )];

      const result: Record<string, CatalogRow[]> = {};

      for (const key of keys) {
        const records: CatalogRow[] = [];

        for (let p = 1; p <= 4; p++) {
          const target = catalogResources.find(r => r.key === key);
          const response = await catalogService.list(
            key, p, target?.branchScoped ? branchId : undefined
          );
          records.push(...response.items);

          if (!response.hasMore) break;
        }

        result[key] = records;
      }

      setReferences(result);
    } catch (reason) {
      setError(message(reason));
      setEditor(null);
    } finally {
      setReferenceLoading(false);
    }
  }

  async function save(event: FormEvent) {
    event.preventDefault();

    if (!editor || saving || referenceLoading) return;

    setSaving(true);
    setError("");
    setNotice("");

    try {
      const payload: Record<string, unknown> = {};

      for (const field of fields) {
        const raw = form[field.key] ?? "";

        if (raw === "") {
          if (field.required) {
            throw new Error(`Enter ${field.label}.`);
          }

          if (editor !== "create" && field.nullable) {
            payload[field.key] = null;
          }

          continue;
        }

        if (field.type === "number") {
          const value = Number(raw);

          if (!Number.isSafeInteger(value)) {
            throw new Error(`Invalid ${field.label}.`);
          }

          payload[field.key] = value;
        } else if (field.type === "boolean") {
          payload[field.key] = raw === "true";
        } else {
          payload[field.key] = raw;
        }
      }

      if (editor === "create") {
        if (resource.branchScoped) {
          if (!branchId) throw new Error("Select a branch.");
          payload.branch_id = branchId;
        }

        await catalogService.create(resource.key, payload);
      } else {
        const version = Number(editor.version);

        if (!Number.isSafeInteger(version) || version < 1) {
          throw new Error("Invalid record version. Reload the list.");
        }

        await catalogService.update(
          resource.key, editor.id, version, payload
        );
      }

      setEditor(null);
      setNotice("Record saved successfully.");
      setRevision(value => value + 1);
    } catch (reason) {
      setError(
        reason instanceof Error && !(reason instanceof ApiError)
          ? reason.message
          : message(reason)
      );
    } finally {
      setSaving(false);
    }
  }

  function renderField(field: Field) {
    const value = form[field.key] ?? "";

    const change = (next: string) => {
      setForm(previous => ({ ...previous, [field.key]: next }));
    };

    if (field.type === "reference") {
      const options = (references[field.reference!] ?? []).filter(
        row => !(editor !== "create" && row.id === editor?.id &&
          field.key === "parent_id")
      );

      return (
        <select
          className={control}
          value={value}
          required={field.required}
          onChange={event => change(event.target.value)}
        >
          <option value="">Select {field.label.toLowerCase()}</option>
          {value && !options.some(row => row.id === value) && (
            <option value={value}>Current selection</option>
          )}
          {options.map(row => (
            <option key={row.id} value={row.id}>
              {display(row.name ?? row.code ?? row.id)}
            </option>
          ))}
        </select>
      );
    }

    if (field.type === "select" || field.type === "boolean") {
      const options = field.type === "boolean"
        ? ["true", "false"]
        : field.options ?? [];

      return (
        <select
          className={control}
          value={value}
          required={field.required}
          onChange={event => change(event.target.value)}
        >
          <option value="">Select</option>
          {options.map(option => (
            <option key={option} value={option}>
              {option === "true" ? "Yes" : option === "false" ? "No" : option}
            </option>
          ))}
        </select>
      );
    }

    return (
      <input
        className={control}
        type={field.type === "number" ? "number" : "text"}
        value={value}
        required={field.required}
        maxLength={1000}
        onChange={event => change(event.target.value)}
      />
    );
  }

  const columns = rows[0]
    ? Object.keys(rows[0]).filter(key => key !== "id")
    : [];

  const locked = saving || referenceLoading;

  return (
    <section className="pp-panel pp-catalog-panel">
      <div className="mb-5">
        <h2>{mode === "inventory" ? "Inventory records" : "Restaurant catalog"}</h2>
        <p className="mt-1 text-sm text-gray-500">
          {mode === "inventory" ? "Manage ingredient and stock records." : "Manage menu, recipes and suppliers."}
        </p>
      </div>

      <nav className="pp-tabs" aria-label="Catalog sections" hidden={availableGroups.length < 2}>
        {availableGroups.map(item => (
          <button
            key={item}
            disabled={locked}
            className={group === item ? "pp-tab is-active" : "pp-tab"}
            aria-pressed={group === item}
            onClick={() => {
              setGroup(item);
              selectResource(catalogResources.find(r => r.group === item)!.key);
            }}
          >
            {item}
          </button>
        ))}
      </nav>

      <div className="pp-resource-tabs" role="group" aria-label="Record types">
        {catalogResources.filter(r => r.group === group).map(item => (
          <button
            key={item.key}
            disabled={locked}
            className={resourceKey === item.key ? "pp-tab is-active" : "pp-tab"}
            aria-pressed={resourceKey === item.key}
            onClick={() => selectResource(item.key)}
          >
            {item.label}
          </button>
        ))}
      </div>

      <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
        <div>
          <h3 className="font-semibold">{resource.label}</h3>
          <p className="text-xs text-gray-500">
            {resource.fields ? "Create and edit records" : "Read-only workspace"}
          </p>
        </div>

        <div className="flex flex-wrap gap-2">
          {resource.branchScoped && (
            <select
              aria-label="Branch"
              className={button}
              value={branchId}
              disabled={locked || !!editor}
              onChange={event => {
                setBranchId(event.target.value);
                setPage(1);
              }}
            >
              {branches.map(branch => (
                <option key={branch.id} value={branch.id}>
                  {branch.name}
                </option>
              ))}
            </select>
          )}

          <button
            className={button}
            disabled={loading || locked}
            onClick={() => setRevision(value => value + 1)}
          >
            <RefreshCw size={16} className="inline" /> Refresh
          </button>

          {resource.fields && (
            <button
              className={primary}
              disabled={loading || locked || !!editor}
              onClick={() => void openEditor()}
            >
              <Plus size={16} className="inline" /> Add record
            </button>
          )}
        </div>
      </div>

      {error && (
        <p role="alert" className="mb-3 rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">
          {error}
        </p>
      )}

      {notice && (
        <p role="status" className="mb-3 rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800">
          {notice}
        </p>
      )}

      {editor && (
        <form
          onSubmit={save}
          className="mb-5 rounded-xl border border-gray-200 bg-gray-50 p-4"
        >
          <div className="mb-4 flex items-center justify-between">
            <h3 className="font-semibold">
              {editor === "create" ? "Create record" : "Edit record"}
            </h3>

            <button
              type="button"
              aria-label="Close editor"
              disabled={locked}
              onClick={() => setEditor(null)}
            >
              <X size={20} />
            </button>
          </div>

          <fieldset disabled={locked}>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
              {fields.map(field => (
                <label key={field.key} className="block text-sm">
                  <span className="mb-1 block font-medium">
                    {field.label}{field.required ? " *" : ""}
                  </span>
                  {renderField(field)}
                </label>
              ))}
            </div>
          </fieldset>

          {referenceLoading && (
            <p className="mt-3 text-sm">Loading reference records...</p>
          )}

          <p className="mt-3 text-xs text-gray-500">
            Reference selectors display up to 100 records per resource.
          </p>

          <div className="mt-4 flex gap-2">
            <button className={primary} disabled={locked}>
              {saving ? "Saving..." : "Save record"}
            </button>

            <button
              type="button"
              className={button}
              disabled={locked}
              onClick={() => setEditor(null)}
            >
              Cancel
            </button>
          </div>
        </form>
      )}

      {loading ? (
        <p role="status" className="p-6 text-center text-sm text-gray-500">
          Loading records...
        </p>
      ) : rows.length === 0 ? (
        <div className="rounded-lg border border-dashed border-gray-300 p-10 text-center">
          <p className="font-medium">
            {error ? "Records unavailable" : "No records available"}
          </p>
          <p className="mt-1 text-sm text-gray-500">
            {error
              ? "Resolve the error and reload."
              : resource.fields
                ? "Use Add record to create your first entry."
                : "Records will appear when the relevant workflow is available."}
          </p>
        </div>
      ) : (
        <div className="overflow-x-auto rounded-lg border border-gray-200">
          <table className="w-full text-left text-sm">
            <thead className="bg-gray-100">
              <tr>
                {columns.map(column => (
                  <th key={column} className="whitespace-nowrap px-3 py-3 font-medium capitalize">
                    {column.replaceAll("_", " ")}
                  </th>
                ))}
                {resource.fields && <th className="px-3 py-3">Actions</th>}
              </tr>
            </thead>

            <tbody>
              {rows.map(row => (
                <tr key={row.id} className="border-t border-gray-200">
                  {columns.map(column => (
                    <td key={column} className="max-w-64 px-3 py-3" title={display(row[column])}>
                      <RecordCell column={column} value={display(row[column])} />
                    </td>
                  ))}

                  {resource.fields && (
                    <td className="px-3 py-3">
                      <button
                        className={button}
                        disabled={locked || !!editor}
                        onClick={() => void openEditor(row)}
                      >
                        <Pencil size={14} className="inline" /> Edit
                      </button>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      <div className="mt-4 flex items-center justify-between text-sm">
        <span>Page {page} · {rows.length} records</span>
        <div className="flex gap-2">
          <button
            className={button}
            disabled={page === 1 || loading || locked}
            onClick={() => setPage(value => value - 1)}
          >
            Previous
          </button>

          <button
            className={button}
            disabled={!hasMore || loading || locked}
            onClick={() => setPage(value => value + 1)}
          >
            Next
          </button>
        </div>
      </div>
    </section>
  );
}
