import { useState } from "react";
import { Link } from "react-router-dom";

import {
  Button,
  Card,
  StatusBadge,
} from "../components/ui";

import {
  getApiHealth,
  type HealthResponse,
} from "../services/health-service";

import { ApiError } from "../lib/api-client";

export function ConnectionPage() {
  const [loading, setLoading] = useState(false);

  const [result, setResult] =
    useState<HealthResponse | null>(null);

  const [error, setError] = useState("");

  async function checkConnection() {
    if (loading) return;

    setLoading(true);
    setError("");
    setResult(null);

    try {
      const health = await getApiHealth();

      if (
        health.status !== "ok" ||
        health.service !== "prime-and-press-api"
      ) {
        throw new Error("Unexpected service response.");
      }

      setResult(health);
    } catch (error) {
      setError(
        error instanceof ApiError
          ? error.message
          : "Connection verification failed."
      );
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="pp-public flex min-h-dvh items-center justify-center bg-surface p-4">
      <Card className="w-full max-w-md space-y-5">

        <div>
          <h1 className="text-xl font-semibold">
            API connection check
          </h1>

          <p className="mt-2 text-sm text-ink-muted">
            Development-only connectivity verification.
          </p>
        </div>

        <Button
          fullWidth
          disabled={loading}
          onClick={checkConnection}
        >
          {loading
            ? "Checking connection..."
            : "Check backend connection"}
        </Button>

        <div aria-live="polite">
          {result && (
            <div className="space-y-3 rounded-control border border-border p-4">
              <StatusBadge variant="success">
                Connected
              </StatusBadge>

              <p className="text-sm">
                Service: {result.service}
              </p>

              <p className="text-sm">
                Version: {result.version}
              </p>

              <p className="break-all text-xs text-ink-muted">
                {result.timestamp}
              </p>
            </div>
          )}

          {error && (
            <div className="space-y-2">
              <StatusBadge variant="danger">
                Disconnected
              </StatusBadge>

              <p className="text-sm text-danger-text">
                {error}
              </p>
            </div>
          )}
        </div>

        <Link
          to="/login"
          className="block text-center text-sm text-ink-secondary underline"
        >
          Return to sign in
        </Link>

      </Card>
    </main>
  );
}
