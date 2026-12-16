import { useState } from "react";
import { Link } from "react-router-dom";
import { apiRequest } from "../lib/api-client";

export function ActivationPage() {
  const [busy, setBusy] = useState(false);
  const [completed, setCompleted] = useState(false);
  const [error, setError] = useState("");

  return (
    <main className="pp-public min-h-screen bg-neutral-50 flex items-center justify-center p-6">
      <div className="w-full max-w-md">
        <div className="mb-8 text-center">
          <img
            src="/prime-and-press.svg"
            alt="Prime & Press"
            className="mx-auto mb-4 h-14 w-14"
          />
          <h1 className="text-3xl font-semibold text-neutral-800">
            Prime & Press
          </h1>
          <p className="mt-2 text-sm text-neutral-500">
            Staff account activation
          </p>
        </div>

        <section className="pp-public-card rounded-xl border border-neutral-200 bg-white p-7">
          {completed ? (
            <div className="grid gap-4">
              <h2 className="text-xl font-semibold">
                Account activated
              </h2>
              <p className="text-sm text-neutral-600">
                Your password has been created successfully.
                Your administrator must assign the appropriate
                permissions before you can access staff functions.
              </p>
              <Link
                to="/login"
                className="rounded-lg bg-neutral-800 p-3 text-center text-white"
              >
                Continue to sign in
              </Link>
            </div>
          ) : (
            <form
              className="grid gap-4"
              onSubmit={async event => {
                event.preventDefault();

                if (busy) return;

                const form = event.currentTarget;
                const data = new FormData(form);

                const token = String(data.get("token") ?? "").trim();
                const password = String(data.get("password") ?? "");
                const confirmation = String(data.get("confirmation") ?? "");

                setError("");

                if (!/^[A-Za-z0-9_-]{43}$/.test(token)) {
                  setError("Enter a valid activation token.");
                  return;
                }

                if (password.length < 15 || password.length > 128) {
                  setError("Password must contain 15 to 128 characters.");
                  return;
                }

                if (password !== confirmation) {
                  setError("Passwords do not match.");
                  return;
                }

                setBusy(true);

                try {
                  await apiRequest<{ activated: boolean }>(
                    "/staff/auth/activate",
                    {
                      method: "POST",
                      credentials: "omit",
                      body: JSON.stringify({ token, password })
                    }
                  );

                  form.reset();
                  setCompleted(true);
                } catch {
                  setError(
                    "Activation failed. Check your token or contact your administrator."
                  );
                } finally {
                  setBusy(false);
                }
              }}
            >
              <h2 className="text-xl font-semibold">
                Activate your account
              </h2>

              {error && (
                <p role="alert" className="text-sm text-red-700">
                  {error}
                </p>
              )}

              <label className="grid gap-1 text-sm">
                Activation token
                <input
                  name="token"
                  type="password"
                  autoComplete="off"
                  required
                  maxLength={43}
                  disabled={busy}
                  className="rounded-lg border border-neutral-300 p-3"
                />
              </label>

              <label className="grid gap-1 text-sm">
                New password
                <input
                  name="password"
                  type="password"
                  autoComplete="new-password"
                  required
                  minLength={15}
                  maxLength={128}
                  disabled={busy}
                  className="rounded-lg border border-neutral-300 p-3"
                />
              </label>

              <label className="grid gap-1 text-sm">
                Confirm password
                <input
                  name="confirmation"
                  type="password"
                  autoComplete="new-password"
                  required
                  minLength={15}
                  maxLength={128}
                  disabled={busy}
                  className="rounded-lg border border-neutral-300 p-3"
                />
              </label>

              <p className="text-xs text-neutral-500">
                Use a unique password of at least 15 characters.
                Never share your password or activation token.
              </p>

              <button
                type="submit"
                disabled={busy}
                className="rounded-lg bg-neutral-800 p-3 text-white disabled:opacity-50"
              >
                {busy ? "Activating..." : "Activate account"}
              </button>

              <Link
                to="/login"
                className="text-center text-sm text-neutral-600"
              >
                Back to sign in
              </Link>
            </form>
          )}
        </section>
      </div>
    </main>
  );
}
