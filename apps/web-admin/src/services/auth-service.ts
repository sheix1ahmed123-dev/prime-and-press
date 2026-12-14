import { apiRequest, ApiError } from "../lib/api-client";

export interface StaffIdentity {
  userId: string;
  companyId: string;
  displayName: string;
  mfaVerified: boolean;
}

export interface Company {
  id: string;
  name: string;
  code: string;
  default_currency: string;
  country_code: string;
}

export interface OrganizationItem {
  id: string;
  name: string;
  code: string;
  status: string;
}

interface Page<T> {
  items: T[];
  limit: number;
  offset: number;
  hasMore: boolean;
}

function post<T>(path: string, body: unknown = {}) {
  return apiRequest<T>(path, {
    method: "POST",
    credentials: "include",
    body: JSON.stringify(body)
  });
}

let refreshPromise: Promise<unknown> | undefined;

async function refreshSession() {
  refreshPromise ??= post(
    "/staff/auth/refresh"
  ).finally(() => {
    refreshPromise = undefined;
  });

  return refreshPromise;
}

async function protectedRequest<T>(
  path: string
): Promise<T> {
  const request = () => apiRequest<T>(path, {
    credentials: "include"
  });

  try {
    return await request();
  } catch (error) {
    if (
      !(error instanceof ApiError) ||
      error.status !== 401
    ) {
      throw error;
    }

    await refreshSession();

    return request();
  }
}

export const authService = {
  login(email: string, password: string, mfaCode: string) {
    return post<{ authenticated: boolean }>(
      "/staff/auth/login",
      {
        email,
        password,
        ...(mfaCode ? { mfaCode } : {})
      }
    );
  },

  logout() {
    return post<{ authenticated: boolean }>(
      "/staff/auth/logout"
    );
  },

  me() {
    return protectedRequest<StaffIdentity>(
      "/staff/auth/me"
    );
  },

  company() {
    return protectedRequest<Company>(
      "/staff/company"
    );
  },

  brands() {
    return protectedRequest<Page<OrganizationItem>>(
      "/staff/brands"
    );
  },

  branches() {
    return protectedRequest<Page<OrganizationItem>>(
      "/staff/branches"
    );
  }
};
