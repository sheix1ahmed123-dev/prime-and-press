import { apiRequest } from "../lib/api-client";

export interface HealthResponse {
  status: "ok";
  service: string;
  version: string;
  timestamp: string;
}

export function getApiHealth(signal?: AbortSignal) {
  return apiRequest<HealthResponse>(
    "/health",
    {
      method: "GET",
      signal,
    }
  );
}
