import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  ShoppingCart,
  LayoutGrid,
  ClipboardList,
  ChefHat,
  Receipt,
  RefreshCw,
  Plus,
  Minus,
  Search,
  Inbox,
} from "lucide-react";

import { RecordStatus } from "../components/RecordStatus";
import { ApiError } from "../lib/api-client";
import { IncomingOrdersPanel } from "../components/IncomingOrdersPanel";
import {
  sellingService,
  type SellingRow,
} from "../services/selling-service";
import type {
  OrganizationItem,
} from "../services/auth-service";

import "../styles/selling.css";
import "../styles/incoming-orders.css";

type Tab = "incoming" | "pos" | "tables" | "waiter" | "kds" | "billing";

interface CartLine {
  id: string;
  name: string;
  price: string;
  quantity: number;
}

interface WorkspaceData {
  items: SellingRow[];
  variants: SellingRow[];
  prices: SellingRow[];
  availability: SellingRow[];
  categories: SellingRow[];
  floors: SellingRow[];
  tables: SellingRow[];
  orders: SellingRow[];
  stations: SellingRow[];
  tickets: SellingRow[];
}

const emptyData: WorkspaceData = {
  items: [],
  variants: [],
  prices: [],
  availability: [],
  categories: [],
  floors: [],
  tables: [],
  orders: [],
  stations: [],
  tickets: [],
};

const tabs = [
  { id: "incoming", label: "Incoming orders", icon: Inbox },
  { id: "pos", label: "Point of sale", icon: ShoppingCart },
  { id: "tables", label: "Tables & floors", icon: LayoutGrid },
  { id: "waiter", label: "Waiter orders", icon: ClipboardList },
  { id: "kds", label: "Kitchen display", icon: ChefHat },
  { id: "billing", label: "Billing", icon: Receipt },
] as const;

function field(row: SellingRow, key: string) {
  const value = row[key];

  return typeof value === "string" ||
    typeof value === "number"
    ? String(value)
    : "";
}

function minor(value: string): bigint {
  return /^\d{1,19}$/.test(value) ? BigInt(value) : 0n;
}

function amount(value: bigint, currency: string) {
  if (currency !== "PKR") {
    return `${currency} ${value.toString()} minor units`;
  }

  const whole = value / 100n;
  const fraction = (value % 100n).toString().padStart(2, "0");

  return `PKR ${whole.toLocaleString("en-PK")}.${fraction}`;
}

function detailValue(
  record: Record<string, unknown>,
  key: string,
) {
  const value = record[key];

  if (
    typeof value === "string" ||
    typeof value === "number"
  ) {
    return String(value);
  }

  return "";
}

function detailArray(
  record: Record<string, unknown>,
  key: string,
) {
  const value = record[key];

  return Array.isArray(value)
    ? value.filter(
        (entry): entry is Record<string, unknown> =>
          Boolean(entry) &&
          typeof entry === "object" &&
          !Array.isArray(entry),
      )
    : [];
}

function humanDate(value: string) {
  if (!value) return "-";

  const date = new Date(value);

  return Number.isNaN(date.getTime())
    ? value
    : date.toLocaleString("en-PK", {
        dateStyle: "medium",
        timeStyle: "short",
      });
}

function humanLabel(value: string) {
  return value
    ? value.replaceAll("_", " ")
    : "-";
}

function shortReference(value: string) {
  return value ? value.slice(0, 8).toUpperCase() : "-";
}

function HumanRecordDetail({
  detail,
}: {
  detail: Record<string, unknown>;
}) {
  const items = detailArray(detail, "items");

  const isTicket =
    Boolean(detailValue(detail, "station_id")) ||
    items.some(item =>
      Boolean(detailValue(item, "preparation_snapshot")),
    );

  const currency =
    detailValue(detail, "currency_code") || "PKR";

  const subtotal = detailValue(detail, "subtotal_minor");
  const total = detailValue(detail, "total_minor");

  return (
    <div className="sell-human-detail">
      <div className="sell-detail-summary">
        <div className="sell-detail-card">
          <span className="sell-detail-label">
            {isTicket ? "Ticket" : "Order"}
          </span>
          <strong>
            {shortReference(
              detailValue(
                detail,
                isTicket ? "id" : "order_number",
              ) ||
              detailValue(detail, "id"),
            )}
          </strong>
        </div>

        <div className="sell-detail-card">
          <span className="sell-detail-label">Status</span>
          <Status value={detailValue(detail, "status")} />
        </div>

        {detailValue(detail, "channel") && (
          <div className="sell-detail-card">
            <span className="sell-detail-label">Source</span>
            <strong>
              {humanLabel(detailValue(detail, "channel"))}
            </strong>
          </div>
        )}

        {detailValue(detail, "order_type") && (
          <div className="sell-detail-card">
            <span className="sell-detail-label">
              Order type
            </span>
            <strong>
              {humanLabel(
                detailValue(detail, "order_type"),
              )}
            </strong>
          </div>
        )}

        {detailValue(detail, "payment_status") && (
          <div className="sell-detail-card">
            <span className="sell-detail-label">
              Payment
            </span>
            <Status
              value={detailValue(
                detail,
                "payment_status",
              )}
            />
          </div>
        )}

        {detailValue(detail, "created_at") && (
          <div className="sell-detail-card">
            <span className="sell-detail-label">
              Created
            </span>
            <strong>
              {humanDate(
                detailValue(detail, "created_at"),
              )}
            </strong>
          </div>
        )}

        {subtotal && /^\d{1,19}$/.test(subtotal) && (
          <div className="sell-detail-card">
            <span className="sell-detail-label">
              Subtotal
            </span>
            <strong>
              {amount(minor(subtotal), currency)}
            </strong>
          </div>
        )}

        {total && /^\d{1,19}$/.test(total) && (
          <div className="sell-detail-card">
            <span className="sell-detail-label">
              Total
            </span>
            <strong>
              {amount(minor(total), currency)}
            </strong>
          </div>
        )}
      </div>

      <div className="sell-detail-items">
        <div className="sell-detail-items-heading">
          <div>
            <h3>
              {isTicket
                ? "Kitchen items"
                : "Order items"}
            </h3>
            <p className="sell-muted">
              {items.length}{" "}
              {items.length === 1 ? "item" : "items"}
            </p>
          </div>
        </div>

        {!items.length ? (
          <div className="sell-empty">
            No item details available.
          </div>
        ) : (
          <div className="pp-table-wrap">
            <table className="sell-detail-table">
              <thead>
                <tr>
                  <th scope="col">Item</th>
                  <th scope="col">Variant</th>
                  <th scope="col">Qty</th>
                  <th scope="col">Instructions</th>
                  <th scope="col">Status</th>
                </tr>
              </thead>

              <tbody>
                {items.map((item, index) => {
                  const snapshot =
                    item.preparation_snapshot &&
                    typeof item.preparation_snapshot ===
                      "object" &&
                    !Array.isArray(
                      item.preparation_snapshot,
                    )
                      ? item.preparation_snapshot as
                          Record<string, unknown>
                      : undefined;

                  const itemName =
                    detailValue(item, "item_name") ||
                    detailValue(item, "name") ||
                    (snapshot
                      ? detailValue(
                          snapshot,
                          "itemName",
                        )
                      : "") ||
                    `Item ${index + 1}`;

                  const variant =
                    detailValue(item, "variant_name") ||
                    (snapshot
                      ? detailValue(
                          snapshot,
                          "variantName",
                        )
                      : "");

                  const instructions =
                    detailValue(item, "instructions") ||
                    (snapshot
                      ? detailValue(
                          snapshot,
                          "instructions",
                        )
                      : "");

                  return (
                    <tr
                      key={
                        detailValue(item, "id") ||
                        `${itemName}-${index}`
                      }
                    >
                      <td>
                        <strong>{itemName}</strong>
                      </td>
                      <td>{variant || "-"}</td>
                      <td>
                        {(() => {
                          const quantity = detailValue(
                            item,
                            "quantity",
                          );

                          if (!quantity) return "-";

                          const numericQuantity =
                            Number(quantity);

                          return Number.isFinite(
                            numericQuantity,
                          )
                            ? numericQuantity.toString()
                            : quantity;
                        })()}
                      </td>
                      <td>
                        {instructions || "None"}
                      </td>
                      <td>
                        {detailValue(
                          item,
                          "status",
                        ) ? (
                          <Status
                            value={detailValue(
                              item,
                              "status",
                            )}
                          />
                        ) : (
                          "-"
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
function Empty({ message }: { message: string }) {
  return <div className="sell-empty">{message}</div>;
}

function Status({ value }: { value: string }) {
  return <RecordStatus value={value} />;
}

function RecordList({
  rows,
  title,
  onSelect,
}: {
  rows: SellingRow[];
  title: string;
  onSelect?: (id: string) => void;
}) {
  return (
    <section className="sell-panel">
      <div className="pp-section-heading">
        <h2>{title}</h2>
        <span className="pp-muted">{rows.length} records</span>
      </div>
      {!rows.length ? <Empty message="No records available." /> : (
        <div className="pp-table-wrap">
          <table aria-label={title}>
            <thead><tr>
              <th scope="col">Order</th><th scope="col">Channel</th><th scope="col">Type</th>
              <th scope="col">Status</th><th scope="col">Payment</th><th scope="col" className="pp-numeric">Subtotal</th>
              {onSelect && <th scope="col">Action</th>}
            </tr></thead>
            <tbody>{rows.map(row => {
              const value = field(row, "subtotal_minor");
              const currency = field(row, "currency_code");
              return (
                <tr key={field(row, "id")}>
                  <td>{field(row, "order_number") || field(row, "id").slice(0, 8)}</td>
                  <td>{field(row, "channel") || "-"}</td>
                  <td>{field(row, "order_type").replaceAll("_", " ") || "-"}</td>
                  <td><Status value={field(row, "status")} /></td>
                  <td><Status value={field(row, "payment_status")} /></td>
                  <td className="pp-numeric">{currency && /^\d{1,19}$/.test(value) ? amount(minor(value), currency) : "-"}</td>
                  {onSelect && <td><button className="sell-button" onClick={() => onSelect(field(row, "id"))}>Details</button></td>}
                </tr>
              );
            })}</tbody>
          </table>
        </div>
      )}
    </section>
  );
}

export function SellingWorkspace() {
  const navigate = useNavigate();

  const [authorized, setAuthorized] = useState(false);
  const [branches, setBranches] = useState<OrganizationItem[]>([]);
  const [branchId, setBranchId] = useState("");
  const [currency, setCurrency] = useState("PKR");

  const [tab, setTab] = useState<Tab>("incoming");
  const [data, setData] = useState<WorkspaceData>(emptyData);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [refresh, setRefresh] = useState(0);
  const [limited, setLimited] = useState(false);

  const [search, setSearch] = useState("");
  const [category, setCategory] = useState("");
  const [floor, setFloor] = useState("");
  const [station, setStation] = useState("");

  const [cart, setCart] = useState<CartLine[]>([]);
  const [detail, setDetail] = useState<Record<string, unknown>>();
  const [detailLoading, setDetailLoading] = useState(false);
  const [kdsBusy, setKdsBusy] = useState("");

  useEffect(() => {
    let cancelled = false;

    sellingService.workspace()
      .then(result => {
        if (cancelled) return;

        const active = result.branches.filter(
          branch => branch.status === "ACTIVE",
        );

        setBranches(active);
        setBranchId(active[0]?.id ?? "");
        setCurrency(result.currency);
        setAuthorized(true);
        setLoading(false);
      })
      .catch((reason: unknown) => {
        if (cancelled) return;

        if (reason instanceof ApiError && reason.status === 401) {
          navigate("/login", { replace: true });
        } else {
          setError("Unable to authorize selling workspace.");
          setLoading(false);
        }
      });

    return () => { cancelled = true; };
  }, [navigate]);

  useEffect(() => {
    if (!authorized || !branchId) return;

    let cancelled = false;

    async function load() {
      setLoading(true);
      setError("");
      setLimited(false);
      setData(emptyData);

      try {
        const next = { ...emptyData };
        let truncated = false;

        async function take(
          key: keyof WorkspaceData,
          request: ReturnType<typeof sellingService.resource>,
        ) {
          const result = await request;
          next[key] = result.items;
          truncated ||= result.hasMore;
        }

        if (tab === "pos") {
          await take("categories", sellingService.catalog("categories"));
          await take("items", sellingService.catalog("items"));
          await take("variants", sellingService.catalog("variants"));
          await take("prices", sellingService.catalog("branch-prices", branchId));
          await take("availability", sellingService.catalog("branch-availability", branchId));
        }

        if (tab === "tables") {
          await take("floors", sellingService.resource("floors", branchId));
          await take("tables", sellingService.resource("tables", branchId));
        }

        if (tab === "waiter" || tab === "billing") {
          await take("orders", sellingService.workflow("orders", branchId));
        }

        if (tab === "kds") {
          await take("stations", sellingService.resource("stations", branchId));
          await take("tickets", sellingService.workflow("tickets", branchId));
        }

        if (!cancelled) {
          setData(next);
          setLimited(truncated);
        }
      } catch (reason: unknown) {
        if (cancelled) return;

        if (reason instanceof ApiError && reason.status === 401) {
          navigate("/login", { replace: true });
        } else {
          setError(
            reason instanceof ApiError
              ? `Unable to load records (${reason.code}).`
              : "Unable to load selling records.",
          );
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void load();

    return () => { cancelled = true; };
  }, [authorized, branchId, tab, refresh, navigate]);

  function changeBranch(id: string) {
    setBranchId(id);
    setCart([]);
    setData(emptyData);
    setDetail(undefined);
    setFloor("");
    setStation("");
    setCategory("");
  }

  function changeTab(value: Tab) {
    setTab(value);
    setData(emptyData);
    setDetail(undefined);
  }

  function addLine(id: string, name: string, price: string) {
    setCart(current => {
      const existing = current.find(line => line.id === id);

      if (existing) {
        return current.map(line =>
          line.id === id
            ? { ...line, quantity: Math.min(1000, line.quantity + 1) }
            : line,
        );
      }

      if (current.length >= 100) return current;

      return [...current, { id, name, price, quantity: 1 }];
    });
  }

  function quantity(id: string, change: number) {
    setCart(current =>
      current.map(line =>
        line.id === id
          ? {
              ...line,
              quantity: Math.min(1000, line.quantity + change),
            }
          : line,
      ).filter(line => line.quantity > 0),
    );
  }

  async function openDetail(resource: "orders" | "tickets", id: string) {
    setDetailLoading(true);
    setDetail(undefined);

    try {
      setDetail(await sellingService.detail(resource, branchId, id));
    } catch (reason: unknown) {
      if (reason instanceof ApiError && reason.status === 401) {
        navigate("/login", { replace: true });
      } else {
        setError("Unable to load selected record.");
      }
    } finally {
      setDetailLoading(false);
    }
  }

  async function progressKitchenTicket(
    row: SellingRow,
    status: "PREPARING" | "READY" | "SERVED",
  ) {
    const ticketId = field(row, "id");
    const version = Number(field(row, "version"));

    if (!ticketId || !Number.isInteger(version) || version < 1) {
      setError("Kitchen ticket version is invalid.");
      return;
    }

    setKdsBusy(ticketId);
    setError("");

    try {
      await sellingService.kdsProgress(
        branchId,
        ticketId,
        version,
        status,
      );

      setDetail(undefined);
      setRefresh(value => value + 1);
    } catch (reason: unknown) {
      if (reason instanceof ApiError && reason.status === 401) {
        navigate("/login", { replace: true });
        return;
      }

      setError(
        reason instanceof ApiError
          ? `Kitchen update failed (${reason.code}).`
          : "Kitchen update failed.",
      );
    } finally {
      setKdsBusy("");
    }
  }
  const total = cart.reduce(
    (sum, line) => sum + minor(line.price) * BigInt(line.quantity),
    0n,
  );

  const visibleItems = data.items.filter(item =>
    field(item, "status") === "ACTIVE" &&
    (!category || field(item, "category_id") === category) &&
    field(item, "name").toLowerCase().includes(search.toLowerCase()),
  );

  if (!authorized) {
    return (
      <main className="sell-loading">
        <p role="status">{error || "Authorizing workspace..."}</p>
      </main>
    );
  }

  return (
    <main className="sell-shell">
      <header className="sell-header">
        <div>
          <h1>Restaurant operations</h1>
          <p>Manage POS, tables, waiter orders, kitchen and billing.</p>
        </div>

        <div className="sell-header-controls">
          <label>
            Branch
            <select
              value={branchId}
              onChange={event => changeBranch(event.target.value)}
            >
              {!branches.length && <option value="">No active branches</option>}
              {branches.map(branch => (
                <option key={branch.id} value={branch.id}>
                  {branch.name}
                </option>
              ))}
            </select>
          </label>

          <button
            className="sell-button"
            disabled={loading || detailLoading}
            onClick={() => {
              setCart([]);
              setDetail(undefined);
              setRefresh(value => value + 1);
            }}
          >
            <RefreshCw size={16} /> Refresh
          </button>
        </div>
      </header>

      <nav className="sell-tabs" aria-label="Selling modules">
        {tabs.map(entry => (
          <button
            key={entry.id}
            className={tab === entry.id ? "active" : ""}
            aria-pressed={tab === entry.id}
            disabled={detailLoading}
            onClick={() => changeTab(entry.id)}
          >
            <entry.icon size={19} />
            {entry.label}
          </button>
        ))}
      </nav>

      <div className="sell-content">


        {error && <p className="sell-error" role="alert">{error}</p>}
        {loading && <p role="status">Loading branch records...</p>}
        {limited && (
          <p className="sell-notice">
            Showing the first 50 records per resource.
            Additional records are not displayed in this version.
          </p>
        )}

        {!branchId && <Empty message="Select an active branch." />}

        {branchId && !loading && !error && tab === "incoming" && (
          <IncomingOrdersPanel
            branchId={branchId}
            onUnauthorized={() =>
              navigate("/login", { replace: true })
            }
          />
        )}

        {branchId && !loading && !error && tab === "pos" && (
          <div className="sell-pos-layout">
            <section className="sell-panel">
              <h2>Menu</h2>

              <div className="sell-search">
                <Search size={18} />
                <input
                  aria-label="Search menu"
                  placeholder="Search menu items"
                  value={search}
                  onChange={event => setSearch(event.target.value)}
                />
              </div>

              <div className="sell-filters">
                <button
                  className={!category ? "selected" : ""}
                  onClick={() => setCategory("")}
                >
                  All items
                </button>

                {data.categories.map(row => (
                  <button
                    key={field(row, "id")}
                    className={category === field(row, "id") ? "selected" : ""}
                    onClick={() => setCategory(field(row, "id"))}
                  >
                    {field(row, "name")}
                  </button>
                ))}
              </div>

              {!visibleItems.length && (
                <Empty message="No matching active menu items. Configure your menu in Administration." />
              )}

              <div className="sell-menu-grid">
                {visibleItems.map(item => {
                  const id = field(item, "id");

                  const variants = data.variants.filter(
                    row => field(row, "item_id") === id &&
                      field(row, "status") === "ACTIVE",
                  );

                  return (
                    <article className="sell-menu-card" key={id}>
                      <h3>{field(item, "name")}</h3>
                      <p>{field(item, "description")}</p>

                      {variants.map(variant => {
                        const variantId = field(variant, "id");

                        const prices = data.prices.filter(row =>
                          field(row, "variant_id") === variantId &&
                          field(row, "currency_code") === currency &&
                          Date.parse(field(row, "effective_from")) <= Date.now() &&
                          (!field(row, "effective_to") ||
                            Date.parse(field(row, "effective_to")) > Date.now()),
                        );

                        const available = data.availability.some(row =>
                          field(row, "variant_id") === variantId &&
                          row.is_available === true,
                        );

                        const price = prices.length === 1
                          ? field(prices[0]!, "amount_minor")
                          : "";

                        const selectable =
                          available && /^\d{1,19}$/.test(price);

                        return (
                          <button
                            key={variantId}
                            className="sell-variant"
                            disabled={!selectable}
                            onClick={() => addLine(
                              variantId,
                              `${field(item, "name")} - ${field(variant, "name")}`,
                              price,
                            )}
                          >
                            <span>{field(variant, "name")}</span>
                            <strong>
                              {selectable
                                ? amount(minor(price), currency)
                                : "Unavailable"}
                            </strong>
                            <Plus size={16} />
                          </button>
                        );
                      })}
                    </article>
                  );
                })}
              </div>
            </section>

            <aside className="sell-panel sell-cart">
              <h2>Current cart</h2>
              <p className="sell-muted">Local selection only</p>

              {!cart.length && <Empty message="Your cart is empty." />}

              {cart.map(line => (
                <div className="sell-cart-line" key={line.id}>
                  <strong>{line.name}</strong>
                  <div className="sell-cart-controls">
                    <button
                      aria-label={`Decrease ${line.name}`}
                      onClick={() => quantity(line.id, -1)}
                    >
                      <Minus size={15} />
                    </button>
                    <span>{line.quantity}</span>
                    <button
                      aria-label={`Increase ${line.name}`}
                      onClick={() => quantity(line.id, 1)}
                    >
                      <Plus size={15} />
                    </button>
                    <strong>
                      {amount(minor(line.price) * BigInt(line.quantity), currency)}
                    </strong>
                  </div>
                </div>
              ))}

              <div className="sell-total">
                <span>Provisional subtotal</span>
                <strong>{amount(total, currency)}</strong>
              </div>

              <p className="sell-muted">
                Taxes, modifiers and final pricing are not calculated.
              </p>

              <button
                className="sell-button"
                onClick={() => setCart([])}
                disabled={!cart.length}
              >
                Clear cart
              </button>

              <button className="sell-primary" disabled>
                Send order Ã¢â‚¬â€ unavailable
              </button>
            </aside>
          </div>
        )}

        {branchId && !loading && !error && tab === "tables" && (
          <section className="sell-panel">
            <h2>Floor &amp; table directory</h2>

            <div className="sell-filters">
              <button onClick={() => setFloor("")}>All floors</button>

              {data.floors.map(row => (
                <button
                  key={field(row, "id")}
                  className={floor === field(row, "id") ? "selected" : ""}
                  onClick={() => setFloor(field(row, "id"))}
                >
                  {field(row, "name")}
                </button>
              ))}
            </div>

            {!data.tables.length && <Empty message="No configured tables." />}

            <div className="sell-table-grid">
              {data.tables.filter(row =>
                !floor || field(row, "floor_id") === floor,
              ).map(row => (
                <article className="sell-table-card" key={field(row, "id")}>
                  <LayoutGrid size={28} />
                  <h3>{field(row, "name")}</h3>
                  <p>{field(row, "capacity")} seats</p>
                  <Status value={field(row, "status")} />
                  <p className="sell-muted">Occupancy not verified</p>
                  <button className="sell-button" disabled>Open session</button>
                </article>
              ))}
            </div>
          </section>
        )}

        {branchId && !loading && !error && tab === "waiter" && (
          <RecordList
            rows={data.orders}
            title="Active waiter and POS orders"
            onSelect={id => void openDetail("orders", id)}
          />
        )}

        {branchId && !loading && !error && tab === "kds" && (
          <section className="sell-panel">
            <h2>Kitchen display system</h2>

            <div className="sell-filters">
              <button onClick={() => setStation("")}>All stations</button>

              {data.stations.map(row => (
                <button
                  key={field(row, "id")}
                  className={station === field(row, "id") ? "selected" : ""}
                  onClick={() => setStation(field(row, "id"))}
                >
                  {field(row, "name")}
                </button>
              ))}
            </div>

            <div className="sell-kitchen-grid">
              {["QUEUED", "PREPARING", "READY", "SERVED"].map(status => (
                <section className="sell-kitchen-column" key={status}>
                  <h3>{status}</h3>

                  {data.tickets.filter(row =>
                    field(row, "status") === status &&
                    (!station || field(row, "station_id") === station),
                  ).map(row => (
                    <article className="sell-ticket" key={field(row, "id")}>
                      <strong>Ticket {field(row, "id").slice(0, 8)}</strong>
                      <p>{field(row, "created_at")}</p>
                      <button
                        className="sell-button"
                        onClick={() => void openDetail("tickets", field(row, "id"))}
                      >
                        View items
                      </button>
                      {status !== "SERVED" && (
                        <button
                          className="sell-button"
                          disabled={kdsBusy === field(row, "id")}
                          onClick={() => void progressKitchenTicket(
                            row,
                            status === "QUEUED"
                              ? "PREPARING"
                              : status === "PREPARING"
                                ? "READY"
                                : "SERVED",
                          )}
                        >
                          {kdsBusy === field(row, "id")
                            ? "Updating..."
                            : status === "QUEUED"
                              ? "Start preparing"
                              : status === "PREPARING"
                                ? "Mark ready"
                                : "Mark served"}
                        </button>
                      )}
                    </article>
                  ))}
                </section>
              ))}
            </div>

            {!data.tickets.length && <Empty message="No active kitchen tickets." />}
          </section>
        )}

        {branchId && !loading && !error && tab === "billing" && (
          <>
            <RecordList
              rows={data.orders}
              title="Orders awaiting billing review"
              onSelect={id => void openDetail("orders", id)}
            />

            <section className="sell-panel">
              <h2>Settlement controls</h2>
              <p className="sell-muted">
                Final bill generation, payment confirmation,
                refunds and cash reconciliation are not enabled.
              </p>

              <div className="sell-filters">
                <button disabled>Finalize bill</button>
                <button disabled>Cash payment</button>
                <button disabled>Card payment</button>
                <button disabled>Print receipt</button>
              </div>
            </section>
          </>
        )}

        {detailLoading && <p role="status">Loading record details...</p>}

        {detail && (
          <section className="sell-panel">
            <div className="sell-section-heading">
              <h2>Record details</h2>
              <button
                className="sell-button"
                onClick={() => setDetail(undefined)}
              >
                Close
              </button>
            </div>

            <HumanRecordDetail detail={detail} />
          </section>
        )}
      </div>
    </main>
  );
}






