import { config } from "../config/env";

export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly requestId?: string;

  constructor(
    message: string,
    status: number,
    code: string,
    requestId?: string
  ) {
    super(message);

    this.name = "ApiError";
    this.status = status;
    this.code = code;
    this.requestId = requestId;
  }
}

interface ApiEnvelope<T> {
  success: boolean;
  data?: T;
  error?: {
    code?: string;
    message?: string;
  };
  requestId?: string;
}

export async function apiRequest<T>(
  path: string,
  options: RequestInit = {}
): Promise<T> {
  if (
    !path.startsWith("/") ||
    path.startsWith("//") ||
    path.includes("\\") ||
    path.includes("..")
  ) {
    throw new Error("Invalid API path.");
  }

  const controller = new AbortController();

  const timeout = setTimeout(
    () => controller.abort(),
    config.timeoutMs
  );

  const externalSignal = options.signal;

  const abortRequest = () => controller.abort();

  if (externalSignal?.aborted) {
    controller.abort();
  }

  externalSignal?.addEventListener(
    "abort",
    abortRequest,
    { once: true }
  );

  const headers = new Headers(options.headers);

  headers.set("Accept", "application/json");

  if (
    typeof options.body === "string" &&
    !headers.has("Content-Type")
  ) {
    headers.set("Content-Type", "application/json");
  }

  try {
    const response = await fetch(
      `${config.apiBaseUrl}${path}`,
      {
        ...options,
        headers,
        signal: controller.signal,
        credentials: options.credentials ?? "omit",
        cache: "no-store",
        redirect: "error",
      }
    );

    let payload: ApiEnvelope<T>;

    try {
      payload = await response.json();
    } catch {
      throw new ApiError(
        "The server returned an invalid response.",
        response.status,
        "INVALID_RESPONSE"
      );
    }

    if (
      !response.ok ||
      payload.success !== true ||
      payload.data === undefined
    ) {
      throw new ApiError(
        "The request could not be completed.",
        response.status,
        payload.error?.code ?? "REQUEST_FAILED",
        payload.requestId
      );
    }

    return payload.data;
  } catch (error) {
    if (error instanceof ApiError) {
      throw error;
    }

    if (controller.signal.aborted) {
      throw new ApiError(
        externalSignal?.aborted
          ? "The request was cancelled."
          : "The server took too long to respond.",
        0,
        externalSignal?.aborted
          ? "REQUEST_CANCELLED"
          : "REQUEST_TIMEOUT"
      );
    }

    throw new ApiError(
      "Unable to connect to the server.",
      0,
      "NETWORK_ERROR"
    );
  } finally {
    clearTimeout(timeout);

    externalSignal?.removeEventListener(
      "abort",
      abortRequest
    );
  }
}
