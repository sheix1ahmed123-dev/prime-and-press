import { apiRequest } from "../lib/api-client";

export interface IncomingOrder {
  id: string;
  branch_id: string;
  status: string;
  order_type: string;
  currency_code: string;
  subtotal_minor: string;
  customer_name: string;
  customer_phone: string;
  customer_notes: string | null;
  selling_order_id: string | null;
  created_at: string;
  updated_at: string;
  item_count: number;
}

export interface IncomingOrderItem {
  id: string;
  variant_id: string;
  menu_item_id: string;
  item_name: string;
  variant_name: string;
  quantity: number;
  unit_price_minor: string;
  subtotal_minor: string;
  instructions: string | null;
}

export interface IncomingOrderDetail
  extends Omit<IncomingOrder, "item_count"> {
  items: IncomingOrderItem[];
}

export interface IncomingOrderPage {
  items: IncomingOrder[];
  page: number;
  limit: number;
  hasMore: boolean;
}

export interface IncomingOrderDecision {
  intakeId: string;
  status: string;
  orderId?: string;
}

function query(params: Record<string, string>) {
  return new URLSearchParams(params).toString();
}

export const incomingOrdersService = {
  list(branchId: string, page = 1) {
    return apiRequest<IncomingOrderPage>(
      `/staff/selling/incoming-orders?${query({
        branchId,
        page: String(page),
        limit: "50",
      })}`,
      {
        credentials: "include",
      },
    );
  },

  detail(branchId: string, id: string) {
    return apiRequest<IncomingOrderDetail>(
      `/staff/selling/incoming-orders/${id}?${query({
        branchId,
      })}`,
      {
        credentials: "include",
      },
    );
  },

  accept(branchId: string, id: string) {
    return apiRequest<IncomingOrderDecision>(
      `/staff/selling/incoming-orders/${id}/accept`,
      {
        method: "POST",
        credentials: "include",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          branchId,
        }),
      },
    );
  },

  reject(
    branchId: string,
    id: string,
    reason?: string,
  ) {
    return apiRequest<IncomingOrderDecision>(
      `/staff/selling/incoming-orders/${id}/reject`,
      {
        method: "POST",
        credentials: "include",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          branchId,
          ...(reason?.trim()
            ? { reason: reason.trim() }
            : {}),
        }),
      },
    );
  },
};