import { useEffect, useState } from "react";
import { apiRequest, ApiError } from "../lib/api-client";

interface Setting {
  id: string;
  setting_key: string;
  value_json: string;
  version: number;
}

const fields = [
  {
    key: "general.support_email",
    label: "Support email",
    type: "email",
    max: 254
  },
  {
    key: "general.support_phone",
    label: "Support phone",
    type: "tel",
    max: 32
  },
  {
    key: "general.website",
    label: "Website",
    type: "url",
    max: 500
  },
  {
    key: "general.receipt_footer",
    label: "Receipt footer",
    type: "text",
    max: 500
  }
];

export function SettingsPanel() {
  const [open, setOpen] = useState(false);
  const [records, setRecords] = useState<Setting[]>([]);
  const [values, setValues] = useState<Record<string, string>>({});
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState("");
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [loaded, setLoaded] = useState(false);
  const [revision, setRevision] = useState(0);

  useEffect(() => {
    if (!open) return;

    let cancelled = false;

    async function load() {
      setLoading(true);
      setLoaded(false);
      setError("");

      try {
        const data = await apiRequest<Setting[]>(
          "/staff/settings/general",
          { credentials: "include" }
        );

        if (cancelled) return;

        setRecords(data);
        setValues(Object.fromEntries(
          data.map(item => [
            item.setting_key,
            item.value_json
          ])
        ));

        setLoaded(true);
      } catch {
        if (!cancelled) {
          setError("Unable to load settings.");
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void load();

    return () => {
      cancelled = true;
    };
  }, [open, revision]);

  async function save(key: string) {
    if (!loaded || saving) return;

    setSaving(key);
    setError("");
    setMessage("");

    try {
      const record = await apiRequest<Setting>(
        "/staff/settings/general",
        {
          method: "PUT",
          credentials: "include",
          body: JSON.stringify({
            key,
            value: values[key] ?? "",
            version: records.find(
              item => item.setting_key === key
            )?.version ?? 0
          })
        }
      );

      setRecords(previous => [
        ...previous.filter(
          item => item.setting_key !== key
        ),
        record
      ]);

      setMessage("Setting saved successfully.");
    } catch (reason) {
      setError(
        reason instanceof ApiError
          ? `Save failed: ${reason.code}`
          : "Save failed. Reload before retrying."
      );
    } finally {
      setSaving("");
    }
  }

  return (
    <section className="mt-6 rounded-xl border border-gray-200 bg-white p-5">
      <div className="flex items-center justify-between gap-3">
        <h2 className="font-semibold">General settings</h2>

        <button
          disabled={Boolean(saving)}
          className="rounded-lg border border-gray-300 px-4 py-2 text-sm"
          onClick={() => setOpen(value => !value)}
        >
          {open ? "Close" : "Manage settings"}
        </button>
      </div>

      {open && (
        <div className="mt-5 grid gap-4">
          {loading && <p role="status">Loading settings...</p>}
          {error && <p role="alert" className="text-red-700">{error}</p>}
          {message && <p role="status" className="text-green-700">{message}</p>}

          <button
            disabled={loading || Boolean(saving)}
            onClick={() => setRevision(value => value + 1)}
            className="w-fit rounded-lg border border-gray-300 px-4 py-2 text-sm"
          >
            Reload settings
          </button>

          {loaded && fields.map(field => (
            <form
              key={field.key}
              className="flex flex-wrap items-end gap-3"
              onSubmit={event => {
                event.preventDefault();
                void save(field.key);
              }}
            >
              <label className="grid flex-1 gap-1 text-sm">
                {field.label}
                <input
                  type={field.type}
                  maxLength={field.max}
                  required={field.type === "email" || field.type === "url"}
                  disabled={Boolean(saving)}
                  value={values[field.key] ?? ""}
                  onChange={event => {
                    const value = event.target.value;
                    setValues(previous => ({
                      ...previous,
                      [field.key]: value
                    }));
                  }}
                  className="rounded-lg border border-gray-300 px-3 py-2"
                />
              </label>

              <button
                type="submit"
                disabled={Boolean(saving)}
                className="rounded-lg bg-neutral-800 px-4 py-2 text-sm text-white disabled:opacity-50"
              >
                {saving === field.key ? "Saving..." : "Save"}
              </button>
            </form>
          ))}
        </div>
      )}
    </section>
  );
}
