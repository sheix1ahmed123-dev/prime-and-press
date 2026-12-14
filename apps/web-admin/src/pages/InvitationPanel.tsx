import { useState } from "react";
import { apiRequest } from "../lib/api-client";

interface Staff {
  id: string;
  display_name: string;
  email: string;
  status: string;
}

interface StaffPage {
  items: Staff[];
  hasMore: boolean;
}

interface Invitation {
  token: string;
  expiresAt: string;
}

export function InvitationPanel() {
  const [open, setOpen] = useState(false);
  const [staff, setStaff] = useState<Staff[]>([]);
  const [selected, setSelected] = useState("");
  const [invitation, setInvitation] = useState<Invitation | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [offset, setOffset] = useState(0);
  const [hasMore, setHasMore] = useState(false);
  const [copied, setCopied] = useState(false);

  async function load(nextOffset = 0) {
    setBusy(true);
    setError("");
    setSelected("");
    setInvitation(null);
    setCopied(false);

    try {
      const data = await apiRequest<StaffPage>(
        `/staff/users?limit=25&offset=${nextOffset}`,
        { credentials: "include" }
      );

      setStaff(data.items.filter(
        item => item.status === "INVITED"
      ));

      setOffset(nextOffset);
      setHasMore(data.hasMore);
    } catch {
      setStaff([]);
      setError("Unable to load staff records.");
    } finally {
      setBusy(false);
    }
  }

  async function issue() {
    if (!selected || busy) return;

    setBusy(true);
    setError("");
    setInvitation(null);
    setCopied(false);

    try {
      const result = await apiRequest<Invitation>(
        `/staff/users/${encodeURIComponent(selected)}/invite`,
        {
          method: "POST",
          credentials: "include",
          body: JSON.stringify({})
        }
      );

      setInvitation(result);
    } catch {
      setError(
        "Invitation could not be issued. Reload before retrying."
      );
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="mt-6 rounded-xl border border-neutral-200 bg-white p-5">
      <div className="flex items-center justify-between gap-3">
        <h2 className="font-semibold">Staff invitations</h2>

        <button
          disabled={busy}
          className="rounded-lg border border-neutral-300 px-4 py-2 text-sm"
          onClick={() => {
            if (open) {
              setOpen(false);
              setInvitation(null);
              setSelected("");
              setCopied(false);
            } else {
              setOpen(true);
              void load();
            }
          }}
        >
          {open ? "Close" : "Manage invitations"}
        </button>
      </div>

      {open && (
        <div className="mt-5 grid gap-4">
          {error && (
            <p role="alert" className="text-sm text-red-700">
              {error}
            </p>
          )}

          {busy && <p role="status">Please wait...</p>}

          <label className="grid gap-2 text-sm">
            Select invited employee

            <select
              disabled={busy}
              value={selected}
              onChange={event => {
                setSelected(event.target.value);
                setInvitation(null);
                setCopied(false);
              }}
              className="rounded-lg border border-neutral-300 p-3"
            >
              <option value="">Select employee</option>

              {staff.map(item => (
                <option key={item.id} value={item.id}>
                  {item.display_name} - {item.email}
                </option>
              ))}
            </select>
          </label>

          {!busy && staff.length === 0 && (
            <p className="text-sm text-neutral-500">
              No invited employees on this page.
            </p>
          )}

          <div className="flex flex-wrap gap-2">
            <button
              disabled={busy || offset === 0}
              onClick={() => void load(Math.max(0, offset - 25))}
              className="rounded-lg border border-neutral-300 px-3 py-2 text-sm disabled:opacity-40"
            >
              Previous
            </button>

            <button
              disabled={busy || !hasMore}
              onClick={() => void load(offset + 25)}
              className="rounded-lg border border-neutral-300 px-3 py-2 text-sm disabled:opacity-40"
            >
              Next
            </button>

            <button
              disabled={busy}
              onClick={() => void load(offset)}
              className="rounded-lg border border-neutral-300 px-3 py-2 text-sm"
            >
              Refresh
            </button>
          </div>

          <p className="text-sm text-neutral-500">
            Issuing a new invitation invalidates the employee's
            previous unused invitation.
          </p>

          <button
            disabled={busy || !selected}
            onClick={() => {
              if (window.confirm(
                "Issue a new single-use activation token?"
              )) {
                void issue();
              }
            }}
            className="w-fit rounded-lg bg-neutral-800 px-4 py-2 text-sm text-white disabled:opacity-40"
          >
            Generate invitation
          </button>

          {invitation && (
            <div className="grid gap-3 rounded-lg border border-neutral-300 bg-neutral-50 p-4">
              <h3 className="font-semibold">
                Invitation generated
              </h3>

              <p className="text-sm">
                Expires: {new Date(
                  invitation.expiresAt
                ).toLocaleString()}
              </p>

              <input
                aria-label="Activation token"
                type="password"
                readOnly
                value={invitation.token}
                className="w-full rounded-lg border border-neutral-300 bg-white p-3"
              />

              <button
                className="w-fit rounded-lg border border-neutral-300 bg-white px-4 py-2 text-sm"
                onClick={async () => {
                  try {
                    await navigator.clipboard.writeText(
                      invitation.token
                    );
                    setCopied(true);
                  } catch {
                    setError("Clipboard access unavailable.");
                  }
                }}
              >
                {copied ? "Copied" : "Copy activation token"}
              </button>

              <p className="text-sm text-neutral-600">
                Share the token privately with the intended
                employee. They must enter it on the activation page.
                No email has been sent automatically.
              </p>

              <p className="break-all text-sm">
                Activation page: {window.location.origin}/activate
              </p>

              <button
                onClick={() => {
                  setInvitation(null);
                  setCopied(false);
                }}
                className="w-fit rounded-lg border border-neutral-300 px-4 py-2 text-sm"
              >
                Hide and discard token
              </button>
            </div>
          )}
        </div>
      )}
    </section>
  );
}
