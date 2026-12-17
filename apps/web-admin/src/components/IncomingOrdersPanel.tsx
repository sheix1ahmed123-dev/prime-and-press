import {
  useCallback,
  useEffect,
  useState,
} from "react";

import {
  Check,
  Clock3,
  Eye,
  Phone,
  RefreshCw,
  ShoppingBag,
  User,
  X,
} from "lucide-react";

import {
  ApiError,
} from "../lib/api-client";

import {
  incomingOrdersService,
  type IncomingOrder,
  type IncomingOrderDetail,
} from "../services/incoming-orders-service";

interface Props {
  branchId: string;
  onUnauthorized: () => void;
}

function money(value: string, currency: string) {
  if (!/^\d{1,19}$/.test(value)) {
    return "-";
  }

  const amount = BigInt(value);

  if (currency !== "PKR") {
    return `${currency} ${amount.toString()} minor units`;
  }

  const whole = amount / 100n;
  const fraction = (amount % 100n)
    .toString()
    .padStart(2, "0");

  return `PKR ${whole.toLocaleString("en-PK")}.${fraction}`;
}

function dateTime(value: string) {
  const date = new Date(value);

  if (Number.isNaN(date.getTime())) {
    return value;
  }

  return date.toLocaleString();
}

function errorMessage(error: unknown) {
  if (error instanceof ApiError) {
    return `${error.code}: ${error.message}`;
  }

  return "The incoming order request could not be completed.";
}

export function IncomingOrdersPanel({
  branchId,
  onUnauthorized,
}: Props) {
  const [orders, setOrders] = useState<IncomingOrder[]>([]);
  const [selected, setSelected] =
    useState<IncomingOrderDetail>();

  const [loading, setLoading] = useState(false);
  const [detailLoading, setDetailLoading] =
    useState(false);

  const [decisionId, setDecisionId] = useState("");
  const [error, setError] = useState("");
  const [message, setMessage] = useState("");
  const [rejectReason, setRejectReason] = useState("");

  const load = useCallback(async () => {
    if (!branchId) {
      setOrders([]);
      return;
    }

    setLoading(true);
    setError("");

    try {
      const result =
        await incomingOrdersService.list(branchId);

      setOrders(result.items);

      if (
        selected &&
        !result.items.some(order => order.id === selected.id)
      ) {
        setSelected(undefined);
      }
    } catch (reason: unknown) {
      if (reason instanceof ApiError && reason.status === 401) {
        onUnauthorized();
        return;
      }

      setError(errorMessage(reason));
    } finally {
      setLoading(false);
    }
  }, [branchId, onUnauthorized, selected]);

  useEffect(() => {
    void load();
  }, [branchId]);

  async function openOrder(id: string) {
    setDetailLoading(true);
    setError("");
    setMessage("");
    setRejectReason("");

    try {
      const detail =
        await incomingOrdersService.detail(
          branchId,
          id,
        );

      setSelected(detail);
    } catch (reason: unknown) {
      if (reason instanceof ApiError && reason.status === 401) {
        onUnauthorized();
        return;
      }

      setError(errorMessage(reason));
    } finally {
      setDetailLoading(false);
    }
  }

  async function acceptOrder(id: string) {
    if (
      !window.confirm(
        "Accept this customer order and create the restaurant order?",
      )
    ) {
      return;
    }

    setDecisionId(id);
    setError("");
    setMessage("");

    try {
      const result =
        await incomingOrdersService.accept(
          branchId,
          id,
        );

      setMessage(
        result.orderId
          ? `Order accepted. Restaurant order ${result.orderId.slice(0, 8)} created.`
          : "Order accepted successfully.",
      );

      setSelected(undefined);
      await load();
    } catch (reason: unknown) {
      if (reason instanceof ApiError && reason.status === 401) {
        onUnauthorized();
        return;
      }

      setError(errorMessage(reason));
    } finally {
      setDecisionId("");
    }
  }

  async function rejectOrder(id: string) {
    if (
      !window.confirm(
        "Reject this customer order? This action will remove it from the pending queue.",
      )
    ) {
      return;
    }

    setDecisionId(id);
    setError("");
    setMessage("");

    try {
      await incomingOrdersService.reject(
        branchId,
        id,
        rejectReason,
      );

      setMessage("Customer order rejected.");
      setSelected(undefined);
      setRejectReason("");

      await load();
    } catch (reason: unknown) {
      if (reason instanceof ApiError && reason.status === 401) {
        onUnauthorized();
        return;
      }

      setError(errorMessage(reason));
    } finally {
      setDecisionId("");
    }
  }

  if (!branchId) {
    return (
      <section className="sell-panel">
        <h2>Incoming orders</h2>
        <div className="sell-empty">
          Select an active branch to view customer orders.
        </div>
      </section>
    );
  }

  return (
    <div className="incoming-orders-layout">
      <section className="sell-panel">
        <div className="pp-section-heading">
          <div>
            <h2>Incoming customer orders</h2>
            <p className="pp-muted">
              Website and QR customer orders waiting for restaurant approval.
            </p>
          </div>

          <button
            type="button"
            className="sell-button"
            disabled={loading || Boolean(decisionId)}
            onClick={() => void load()}
          >
            <RefreshCw size={16} />
            Refresh queue
          </button>
        </div>

        {error && (
          <p className="sell-error" role="alert">
            {error}
          </p>
        )}

        {message && (
          <p className="incoming-success" role="status">
            {message}
          </p>
        )}

        {loading && (
          <p role="status">
            Loading incoming customer orders...
          </p>
        )}

        {!loading && orders.length === 0 && (
          <div className="sell-empty">
            No pending customer orders for this branch.
          </div>
        )}

        {!loading && orders.length > 0 && (
          <div className="pp-table-wrap">
            <table aria-label="Incoming customer orders">
              <thead>
                <tr>
                  <th scope="col">Received</th>
                  <th scope="col">Customer</th>
                  <th scope="col">Phone</th>
                  <th scope="col">Type</th>
                  <th scope="col">Items</th>
                  <th scope="col">Status</th>
                  <th scope="col" className="pp-numeric">
                    Total
                  </th>
                  <th scope="col">Action</th>
                </tr>
              </thead>

              <tbody>
                {orders.map(order => (
                  <tr key={order.id}>
                    <td>
                      <span className="incoming-time">
                        <Clock3 size={14} />
                        {dateTime(order.created_at)}
                      </span>
                    </td>

                    <td>
                      <strong>{order.customer_name}</strong>
                    </td>

                    <td>{order.customer_phone}</td>

                    <td>
                      {order.order_type.replaceAll("_", " ")}
                    </td>

                    <td>{order.item_count}</td>

                    <td>
                      <span className="incoming-status">
                        {order.status}
                      </span>
                    </td>

                    <td className="pp-numeric">
                      {money(
                        order.subtotal_minor,
                        order.currency_code,
                      )}
                    </td>

                    <td>
                      <button
                        type="button"
                        className="sell-button"
                        disabled={
                          detailLoading ||
                          Boolean(decisionId)
                        }
                        onClick={() =>
                          void openOrder(order.id)
                        }
                      >
                        <Eye size={15} />
                        Review
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {detailLoading && (
        <section className="sell-panel">
          <p role="status">
            Loading customer order details...
          </p>
        </section>
      )}

      {selected && !detailLoading && (
        <section className="sell-panel incoming-detail">
          <div className="pp-section-heading">
            <div>
              <h2>Review customer order</h2>
              <p className="pp-muted">
                Intake {selected.id.slice(0, 8)}
              </p>
            </div>

            <button
              type="button"
              className="sell-button"
              disabled={Boolean(decisionId)}
              onClick={() => {
                setSelected(undefined);
                setRejectReason("");
              }}
            >
              <X size={16} />
              Close
            </button>
          </div>

          <div className="incoming-summary-grid">
            <div className="incoming-summary-card">
              <User size={18} />
              <div>
                <span>Customer</span>
                <strong>{selected.customer_name}</strong>
              </div>
            </div>

            <div className="incoming-summary-card">
              <Phone size={18} />
              <div>
                <span>Phone</span>
                <strong>{selected.customer_phone}</strong>
              </div>
            </div>

            <div className="incoming-summary-card">
              <ShoppingBag size={18} />
              <div>
                <span>Order type</span>
                <strong>
                  {selected.order_type.replaceAll("_", " ")}
                </strong>
              </div>
            </div>

            <div className="incoming-summary-card">
              <Clock3 size={18} />
              <div>
                <span>Received</span>
                <strong>
                  {dateTime(selected.created_at)}
                </strong>
              </div>
            </div>
          </div>

          {selected.customer_notes && (
            <div className="incoming-note">
              <strong>Customer notes</strong>
              <p>{selected.customer_notes}</p>
            </div>
          )}

          <div className="pp-table-wrap">
            <table aria-label="Incoming order items">
              <thead>
                <tr>
                  <th scope="col">Item</th>
                  <th scope="col">Variant</th>
                  <th scope="col">Instructions</th>
                  <th scope="col" className="pp-numeric">
                    Qty
                  </th>
                  <th scope="col" className="pp-numeric">
                    Unit
                  </th>
                  <th scope="col" className="pp-numeric">
                    Subtotal
                  </th>
                </tr>
              </thead>

              <tbody>
                {selected.items.map(item => (
                  <tr key={item.id}>
                    <td>
                      <strong>{item.item_name}</strong>
                    </td>

                    <td>{item.variant_name}</td>

                    <td>
                      {item.instructions || "-"}
                    </td>

                    <td className="pp-numeric">
                      {item.quantity}
                    </td>

                    <td className="pp-numeric">
                      {money(
                        item.unit_price_minor,
                        selected.currency_code,
                      )}
                    </td>

                    <td className="pp-numeric">
                      {money(
                        item.subtotal_minor,
                        selected.currency_code,
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="incoming-total">
            <span>Customer order total</span>
            <strong>
              {money(
                selected.subtotal_minor,
                selected.currency_code,
              )}
            </strong>
          </div>

          <div className="incoming-decision">
            <label>
              Rejection reason
              <textarea
                maxLength={500}
                rows={3}
                value={rejectReason}
                disabled={Boolean(decisionId)}
                placeholder="Optional internal reason for rejection"
                onChange={event =>
                  setRejectReason(event.target.value)
                }
              />
            </label>

            <div className="incoming-decision-actions">
              <button
                type="button"
                className="incoming-reject"
                disabled={Boolean(decisionId)}
                onClick={() =>
                  void rejectOrder(selected.id)
                }
              >
                <X size={17} />
                {decisionId === selected.id
                  ? "Processing..."
                  : "Reject order"}
              </button>

              <button
                type="button"
                className="incoming-accept"
                disabled={Boolean(decisionId)}
                onClick={() =>
                  void acceptOrder(selected.id)
                }
              >
                <Check size={17} />
                {decisionId === selected.id
                  ? "Processing..."
                  : "Accept order"}
              </button>
            </div>
          </div>
        </section>
      )}
    </div>
  );
}