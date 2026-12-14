import { useEffect, useState } from "react";
import type { FormEvent } from "react";
import { apiRequest, ApiError } from "../lib/api-client";

type Resource =
  | "company"
  | "brands"
  | "branches"
  | "users"
  | "roles"
  | "permissions"
  | "audit-logs";

interface RecordItem {
  id: string;
  name?: string;
  display_name?: string;
  email?: string;
  phone?: string | null;
  code?: string;
  status?: string;
  version?: number;
  legal_name?: string | null;
  brand_id?: string;
  address?: string | null;
  city?: string | null;
  country_code?: string;
  currency_code?: string;
  timezone?: string;
  business_day_cutoff?: string;
  identity_domain?: string;
  action?: string;
  result?: string;
  occurred_at?: string;
  resource_type?: string;
}

interface Page {
  items: RecordItem[];
  hasMore: boolean;
}

const tabs: { id: Resource; label: string }[] = [
  { id: "company", label: "Company" },
  { id: "brands", label: "Brands" },
  { id: "branches", label: "Branches" },
  { id: "users", label: "Staff users" },
  { id: "roles", label: "Roles" },
  { id: "permissions", label: "Permissions" },
  { id: "audit-logs", label: "Audit logs" }
];

const buttonClass =
  "rounded-lg border border-gray-300 px-4 py-2 text-sm disabled:opacity-50";

const inputClass =
  "w-full rounded-lg border border-gray-300 bg-white px-3 py-2 text-sm";

export function ManagementPanel() {
  const [resource, setResource] = useState<Resource>("company");
  const [records, setRecords] = useState<RecordItem[]>([]);
  const [brands, setBrands] = useState<RecordItem[]>([]);
  const [selected, setSelected] = useState<RecordItem | null>(null);
  const [creating, setCreating] = useState(false);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [revision, setRevision] = useState(0);
  const [offset, setOffset] = useState(0);
  const [hasMore, setHasMore] = useState(false);

  const editable = ["company", "brands", "branches", "users"]
    .includes(resource);

  useEffect(() => {
    let cancelled = false;

    async function load() {
      setLoading(true);
      setError("");
      setRecords([]);

      try {
        if (resource === "company") {
          const company = await apiRequest<RecordItem | null>(
            "/staff/company",
            { credentials: "include" }
          );

          if (!cancelled) {
            setRecords(company ? [company] : []);
            setHasMore(false);
          }
        } else {
          const page = await apiRequest<Page>(
            `/staff/${resource}?limit=25&offset=${offset}`,
            { credentials: "include" }
          );

          if (!cancelled) {
            setRecords(page.items);
            setHasMore(page.hasMore);
          }
        }

        if (resource === "branches") {
          const available: RecordItem[] = [];
          let brandOffset = 0;

          while (brandOffset <= 10000) {
            const page = await apiRequest<Page>(
              `/staff/brands?limit=100&offset=${brandOffset}`,
              { credentials: "include" }
            );

            if (cancelled) return;

            available.push(...page.items.filter(
              (item) => item.status === "ACTIVE"
            ));

            if (!page.hasMore) break;
            brandOffset += 100;
          }

          if (!cancelled) setBrands(available);
        }
      } catch (reason) {
        if (!cancelled) {
          setError(
            reason instanceof ApiError
              ? `Unable to load records: ${reason.code}`
              : "Unable to load records."
          );
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void load();

    return () => {
      cancelled = true;
    };
  }, [resource, revision, offset]);

  function changeResource(next: Resource) {
    setResource(next);
    setSelected(null);
    setCreating(false);
    setNotice("");
    setError("");
    setOffset(0);
    setHasMore(false);
  }

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (saving || !editable) return;

    const values = new FormData(event.currentTarget);
    const value = (key: string) =>
      String(values.get(key) ?? "").trim();

    let body: Record<string, unknown> = {
      name: value("name")
    };

    let path = `/staff/${resource}`;
    let method = creating ? "POST" : "PATCH";

    if (!creating) {
      if (!selected?.version) return;

      body.version = selected.version;

      if (resource !== "company") {
        path += `/${selected.id}`;
      }
    }

    if (resource === "users") {
      delete body.name;
      body.displayName = value("name");
      body.phone = value("phone") || null;

      if (creating) {
        body.email = value("email");
      }
    }

    if (resource === "company") {
      method = "PATCH";
      body.legalName = value("legalName") || null;
    }

    if (resource === "brands" && creating) {
      body.code = value("code").toUpperCase();
    }

    if (resource === "branches") {
      body = {
        ...body,
        address: value("address") || null,
        city: value("city") || null,
        timezone: value("timezone"),
        businessDayCutoff: value("businessDayCutoff")
      };

      if (creating) {
        body.brandId = value("brandId");
        body.code = value("code").toUpperCase();
        body.countryCode = value("countryCode").toUpperCase();
        body.currencyCode = value("currencyCode").toUpperCase();
      }
    }

    setSaving(true);
    setError("");
    setNotice("");

    try {
      await apiRequest(path, {
        method,
        credentials: "include",
        body: JSON.stringify(body)
      });

      setSelected(null);
      setCreating(false);
      setNotice("Changes saved successfully.");
      setRevision((current) => current + 1);
    } catch (reason) {
      if (reason instanceof ApiError) {
        if (reason.status === 409) {
          setError(
            "Record conflict. Reload records before trying again."
          );
        } else if (reason.status === 401) {
          setError(
            "Session expired. Sign in again before saving."
          );
        } else {
          setError(`Save failed: ${reason.code}`);
        }
      } else {
        setError("Save failed. Verify records before retrying.");
      }
    } finally {
      setSaving(false);
    }
  }

  function field(
    label: string,
    name: string,
    initial = "",
    required = true
  ) {
    return (
      <label className="grid gap-1 text-sm">
        {label}
        <input
          className={inputClass}
          name={name}
          defaultValue={initial}
          required={required}
          maxLength={name === "address" ? 1000 : 200}
        />
      </label>
    );
  }

  return (
    <section className="mt-6 rounded-xl border border-gray-200 bg-white p-5">
      <h2 className="text-lg font-semibold">
        Administration
      </h2>

      <p className="mt-1 text-sm text-gray-500">
        Organization and access management
      </p>

      <nav className="mt-5 flex flex-wrap gap-2">
        {tabs.map((tab) => (
          <button
            key={tab.id}
            disabled={saving}
            onClick={() => changeResource(tab.id)}
            className={`${buttonClass} ${
              resource === tab.id
                ? "bg-neutral-800 text-white"
                : "bg-gray-100"
            }`}
          >
            {tab.label}
          </button>
        ))}
      </nav>

      <div className="mt-5 flex flex-wrap items-center justify-between gap-3">
        <h3 className="font-medium">
          {tabs.find((tab) => tab.id === resource)?.label}
        </h3>

        <div className="flex gap-2">
          <button
            className={buttonClass}
            disabled={saving || loading}
            onClick={() => {
              setSelected(null);
              setCreating(false);
              setRevision((current) => current + 1);
            }}
          >
            Reload
          </button>

          {(["brands", "branches", "users"].includes(resource)) && (
            <button
              className={`${buttonClass} bg-neutral-800 text-white`}
              disabled={saving || loading}
              onClick={() => {
                setSelected(null);
                setCreating(true);
                setError("");
                setNotice("");
              }}
            >
              {resource === "brands"
                ? "Add brand"
                : resource === "branches" ? "Add branch" : "Add staff"}
            </button>
          )}
        </div>
      </div>

      {error && (
        <p role="alert" className="mt-4 text-sm text-red-700">
          {error}
        </p>
      )}

      {notice && (
        <p role="status" className="mt-4 text-sm text-green-700">
          {notice}
        </p>
      )}

      {editable && (creating || selected) && (
        <form
          key={`${resource}-${selected?.id ?? "new"}`}
          onSubmit={save}
          className="mt-5 rounded-xl border border-gray-200 bg-gray-50 p-5"
        >
          <h3 className="mb-4 font-semibold">
            {creating ? "Create record" : "Edit record"}
          </h3>

          <fieldset
            disabled={saving}
            className="grid gap-4 md:grid-cols-2"
          >
            {field("Name", "name", selected?.name ?? selected?.display_name)}

            {resource === "company" &&
              field(
                "Legal name",
                "legalName",
                selected?.legal_name ?? "",
                false
              )}

            {creating && resource !== "users" &&
              field("Code", "code")}

            {resource === "users" && (
              <>
                {creating && (
                  <label className="grid gap-1 text-sm">
                    Email address
                    <input
                      type="email"
                      name="email"
                      required
                      maxLength={254}
                      className={inputClass}
                    />
                  </label>
                )}

                {field(
                  "Phone",
                  "phone",
                  selected?.phone ?? "",
                  false
                )}

                <p className="text-sm text-gray-500">
                  New staff accounts require secure activation.
                  Creating a record does not enable login.
                </p>
              </>
            )}

            {resource === "branches" && (
              <>
                {creating && (
                  <>
                    <label className="grid gap-1 text-sm">
                      Brand
                      <select
                        name="brandId"
                        required
                        className={inputClass}
                      >
                        <option value="">Select brand</option>

                        {brands.map((brand) => (
                          <option key={brand.id} value={brand.id}>
                            {brand.name}
                          </option>
                        ))}
                      </select>
                    </label>

                    {field("Country code", "countryCode", "PK")}
                    {field("Currency", "currencyCode", "PKR")}
                  </>
                )}

                {field(
                  "Address",
                  "address",
                  selected?.address ?? "",
                  false
                )}

                {field(
                  "City",
                  "city",
                  selected?.city ?? "",
                  false
                )}

                {field(
                  "Timezone",
                  "timezone",
                  selected?.timezone ?? "Asia/Karachi"
                )}

                {field(
                  "Business day cutoff",
                  "businessDayCutoff",
                  selected?.business_day_cutoff ?? "04:00"
                )}
              </>
            )}
          </fieldset>

          <div className="mt-5 flex gap-2">
            <button
              type="submit"
              disabled={saving}
              className={`${buttonClass} bg-neutral-800 text-white`}
            >
              {saving ? "Saving..." : "Save changes"}
            </button>

            <button
              type="button"
              disabled={saving}
              className={buttonClass}
              onClick={() => {
                setCreating(false);
                setSelected(null);
              }}
            >
              Cancel
            </button>
          </div>
        </form>
      )}

      <div className="mt-5 overflow-x-auto">
        {loading ? (
          <p role="status">Loading records...</p>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="bg-gray-100">
              <tr>
                <th className="p-3">{resource === "audit-logs" ? "Action" : "Name"}</th>
                <th className="p-3">{resource === "audit-logs" ? "Date and time" : "Code / Email"}</th>
                <th className="p-3">Status</th>
                {editable && <th className="p-3">Action</th>}
              </tr>
            </thead>

            <tbody>
              {records.map((record) => (
                <tr
                  key={record.id}
                  className="border-b border-gray-200"
                >
                  <td className="p-3">
                    {record.name ?? record.display_name ?? record.action ?? "-"}
                  </td>

                  <td className="p-3">
                    {record.code ?? record.email ?? (record.occurred_at ? new Date(record.occurred_at).toLocaleString() : "-")}
                  </td>

                  <td className="p-3">
                    {record.status ?? record.result ?? "-"}
                  </td>

                  {editable && (
                    <td className="p-3">
                      <button
                        disabled={saving || (record.status !== "ACTIVE" && !(resource === "users" && record.status === "INVITED"))}
                        className={buttonClass}
                        onClick={() => {
                          setCreating(false);
                          setSelected(record);
                          setNotice("");
                          setError("");
                        }}
                      >
                        Edit
                      </button>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        )}

        {!loading && records.length === 0 && (
          <p className="p-4 text-sm text-gray-500">
            No records available.
          </p>
        )}
      </div>

      {resource !== "company" && (
        <div className="mt-4 flex items-center gap-3">
          <button
            className={buttonClass}
            disabled={offset === 0 || loading || saving}
            onClick={() => {
              setSelected(null);
              setCreating(false);
              setOffset((current) => Math.max(0, current - 25));
            }}
          >
            Previous
          </button>

          <span className="text-sm">
            Page {Math.floor(offset / 25) + 1}
          </span>

          <button
            className={buttonClass}
            disabled={!hasMore || loading || saving || offset >= 10000}
            onClick={() => {
              setSelected(null);
              setCreating(false);
              setOffset((current) => current + 25);
            }}
          >
            Next
          </button>
        </div>
      )}
    </section>
  );
}
