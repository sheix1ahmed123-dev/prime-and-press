export type Branch = {
  id: string;
  name: string;
  currencyCode: string;
};

export type MenuItem = {
  itemId: string;
  name: string;
  description?: string;
  categoryId: string;
  category: string;
  variantId: string;
  variant: string;
  amountMinor: string;
};

export type MenuResponse = {
  branch: Branch;
  items: MenuItem[];
};

export type QrContext = {
  branchId: string;
  branchName: string;
  currencyCode: string;
  tableId: string;
  tableCode: string;
  tableName: string;
};

export type OrderType =
  | "TAKEAWAY"
  | "DINE_IN";

export type SubmitOrderResult = {
  submissionId: string;
  status: string;
  subtotalMinor: string;
  currencyCode: string;
  orderType: OrderType;
  table: {
    id: string;
    code: string;
    name: string;
  } | null;
  duplicate: boolean;
};

const API_BASE =
  import.meta.env.VITE_API_BASE_URL ??
  "http://127.0.0.1:4000/api/v1";

async function parse<T>(
  response: Response,
): Promise<T> {
  const payload = await response.json();

  if (!response.ok || !payload.success) {
    throw new Error(
      payload?.error?.message ??
        "Prime & Press request failed",
    );
  }

  return payload.data as T;
}

export async function getBranches() {
  return parse<Branch[]>(
    await fetch(
      `${API_BASE}/public/branches`,
    ),
  );
}

export async function getMenu(
  branchId: string,
) {
  return parse<MenuResponse>(
    await fetch(
      `${API_BASE}/public/branches/${branchId}/menu`,
    ),
  );
}

export async function resolveTableQr(
  token: string,
) {
  return parse<QrContext>(
    await fetch(
      `${API_BASE}/public/qr/${encodeURIComponent(
        token,
      )}`,
    ),
  );
}

export async function submitOrder(input: {
  branchId: string;
  orderType: OrderType;
  qrToken?: string;

  customer: {
    name: string;
    phone: string;
  };

  notes?: string;

  items: Array<{
    variantId: string;
    quantity: number;
  }>;
}) {
  const idempotencyKey =
    `web:${crypto.randomUUID()}`;

  return parse<SubmitOrderResult>(
    await fetch(
      `${API_BASE}/public/orders`,
      {
        method: "POST",

        headers: {
          "Content-Type":
            "application/json",

          "Idempotency-Key":
            idempotencyKey,
        },

        body: JSON.stringify(input),
      },
    ),
  );
}