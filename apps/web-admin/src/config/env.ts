const rawBaseUrl =
  import.meta.env.VITE_API_BASE_URL ??
  (import.meta.env.DEV
    ? "http://127.0.0.1:4000/api/v1"
    : "/api/v1");

const apiBaseUrl = rawBaseUrl.replace(/\/+$/, "");

const timeoutMs = Number(
  import.meta.env.VITE_API_TIMEOUT_MS ?? "10000"
);

if (
  !Number.isFinite(timeoutMs) ||
  timeoutMs < 1000 ||
  timeoutMs > 30000
) {
  throw new Error("Invalid API timeout configuration.");
}

export const config = {
  apiBaseUrl,
  timeoutMs,
} as const;
