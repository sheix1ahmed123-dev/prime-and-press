import React from "react";
import ReactDOM from "react-dom/client";

import {
  getBranches,
  getMenu,
  resolveTableQr,
  submitOrder,
  type Branch,
  type MenuItem,
  type OrderType,
  type QrContext,
} from "./api";

import "./styles.css";

type CartLine = MenuItem & {
  quantity: number;
};

type Receipt = {
  submissionId: string;
  status: string;
  subtotalMinor: string;
  currencyCode: string;
  orderType: OrderType;
  branchName: string;
  tableName?: string;
  lines: CartLine[];
};

function money(
  amountMinor: string | number,
  currency = "PKR",
) {
  const amount =
    Number(amountMinor) / 100;

  return new Intl.NumberFormat(
    "en-PK",
    {
      style: "currency",
      currency,
      maximumFractionDigits: 2,
    },
  ).format(amount);
}

function shortOrderNumber(id: string) {
  return id
    .replace(/-/g, "")
    .slice(0, 8)
    .toUpperCase();
}

function App() {
  const [branches, setBranches] =
    React.useState<Branch[]>([]);

  const [branchId, setBranchId] =
    React.useState("");

  const [menu, setMenu] =
    React.useState<MenuItem[]>([]);

  const [currency, setCurrency] =
    React.useState("PKR");

  const [cart, setCart] =
    React.useState<CartLine[]>([]);

  const [name, setName] =
    React.useState("");

  const [phone, setPhone] =
    React.useState("");

  const [notes, setNotes] =
    React.useState("");

  const [loading, setLoading] =
    React.useState(true);

  const [submitting, setSubmitting] =
    React.useState(false);

  const [error, setError] =
    React.useState("");

  const [orderType, setOrderType] =
    React.useState<OrderType>(
      "TAKEAWAY",
    );

  const [qrToken, setQrToken] =
    React.useState("");

  const [qrContext, setQrContext] =
    React.useState<QrContext | null>(
      null,
    );

  const [qrLoading, setQrLoading] =
    React.useState(false);

  const [receipt, setReceipt] =
    React.useState<Receipt | null>(
      null,
    );

  React.useEffect(() => {
    const params =
      new URLSearchParams(
        window.location.search,
      );

    const token =
      params.get("qr")?.trim() ?? "";

    if (token) {
      setQrToken(token);
      setOrderType("DINE_IN");
    }
  }, []);

  React.useEffect(() => {
    void (async () => {
      try {
        setError("");

        const data =
          await getBranches();

        setBranches(data);

        if (data.length) {
          setBranchId(data[0].id);
        }
      } catch (cause) {
        setError(
          cause instanceof Error
            ? cause.message
            : "Unable to load branches",
        );
      } finally {
        setLoading(false);
      }
    })();
  }, []);

  React.useEffect(() => {
    if (
      orderType !== "DINE_IN" ||
      !qrToken
    ) {
      if (orderType === "TAKEAWAY") {
        setQrContext(null);
      }

      return;
    }

    void (async () => {
      try {
        setQrLoading(true);
        setError("");

        const context =
          await resolveTableQr(qrToken);

        setQrContext(context);
        setBranchId(context.branchId);
        setCurrency(
          context.currencyCode,
        );
      } catch (cause) {
        setQrContext(null);

        setError(
          cause instanceof Error
            ? cause.message
            : "Unable to verify table QR",
        );
      } finally {
        setQrLoading(false);
      }
    })();
  }, [orderType, qrToken]);

  React.useEffect(() => {
    if (!branchId) {
      setMenu([]);
      return;
    }

    void (async () => {
      try {
        setLoading(true);
        setError("");
        setCart([]);
        setReceipt(null);

        const data =
          await getMenu(branchId);

        setMenu(data.items);

        setCurrency(
          data.branch.currencyCode,
        );
      } catch (cause) {
        setError(
          cause instanceof Error
            ? cause.message
            : "Unable to load menu",
        );
      } finally {
        setLoading(false);
      }
    })();
  }, [branchId]);

  function chooseTakeaway() {
    setOrderType("TAKEAWAY");
    setQrContext(null);
    setQrToken("");
    setReceipt(null);
    setError("");

    const url =
      new URL(window.location.href);

    url.searchParams.delete("qr");

    window.history.replaceState(
      {},
      "",
      url,
    );

    if (
      branches.length &&
      !branches.some(
        branch =>
          branch.id === branchId,
      )
    ) {
      setBranchId(
        branches[0].id,
      );
    }
  }

  function chooseDineIn() {
    setOrderType("DINE_IN");
    setReceipt(null);

    if (!qrToken) {
      setError(
        "Scan your table QR code to start a dine-in order.",
      );
    }
  }

  function add(item: MenuItem) {
    setReceipt(null);

    setCart(current => {
      const existing =
        current.find(
          line =>
            line.variantId ===
            item.variantId,
        );

      if (existing) {
        return current.map(line =>
          line.variantId ===
          item.variantId
            ? {
                ...line,
                quantity:
                  Math.min(
                    100,
                    line.quantity + 1,
                  ),
              }
            : line,
        );
      }

      return [
        ...current,
        {
          ...item,
          quantity: 1,
        },
      ];
    });
  }

  function quantity(
    variantId: string,
    delta: number,
  ) {
    setCart(current =>
      current
        .map(line =>
          line.variantId ===
          variantId
            ? {
                ...line,
                quantity:
                  Math.max(
                    0,
                    Math.min(
                      100,
                      line.quantity +
                        delta,
                    ),
                  ),
              }
            : line,
        )
        .filter(
          line =>
            line.quantity > 0,
        ),
    );
  }

  const totalMinor =
    cart.reduce(
      (sum, line) =>
        sum +
        Number(
          line.amountMinor,
        ) *
          line.quantity,
      0,
    );

  const currentBranch =
    branches.find(
      branch =>
        branch.id === branchId,
    );

  async function checkout() {
    if (
      !branchId ||
      !cart.length
    ) {
      return;
    }

    if (
      orderType === "TAKEAWAY" &&
      (!name.trim() || !phone.trim())
    ) {
      setError(
        "Name and phone number are required for takeaway.",
      );

      return;
    }

    if (
      orderType === "DINE_IN" &&
      (!qrToken || !qrContext)
    ) {
      setError(
        "Scan a valid table QR code before submitting a dine-in order.",
      );

      return;
    }

    try {
      setSubmitting(true);
      setError("");

      const submittedLines =
        cart.map(line => ({
          ...line,
        }));

      const result =
        await submitOrder({
          branchId,

          orderType,

          qrToken:
            orderType === "DINE_IN"
              ? qrToken
              : undefined,

          customer: {
            name:
              name.trim() ||
              "Dine-in Guest",
            phone:
              orderType === "TAKEAWAY"
                ? phone.trim()
                : "DINE-IN",
          },

          notes:
            notes.trim() ||
            undefined,

          items:
            cart.map(line => ({
              variantId:
                line.variantId,

              quantity:
                line.quantity,
            })),
        });

      setReceipt({
        submissionId:
          result.submissionId,

        status:
          result.status,

        subtotalMinor:
          result.subtotalMinor,

        currencyCode:
          result.currencyCode,

        orderType:
          result.orderType,

        branchName:
          currentBranch?.name ??
          qrContext?.branchName ??
          "Prime & Press",

        tableName:
          result.table?.name ??
          qrContext?.tableName,

        lines:
          submittedLines,
      });

      setCart([]);
      setNotes("");
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : "Unable to submit order",
      );
    } finally {
      setSubmitting(false);
    }
  }

  function startAnotherOrder() {
    setReceipt(null);
    setCart([]);
    setNotes("");

    window.scrollTo({
      top: 0,
      behavior: "smooth",
    });
  }

  return (
    <div className="site">
      <header className="topbar">
        <div className="brand">
          <div className="brandMark">
            P&P
          </div>

          <div>
            <strong>
              Prime & Press
            </strong>

            <span>
              Fresh food. Simple ordering.
            </span>
          </div>
        </div>

        <button
          className="cartButton"
          onClick={() =>
            document
              .getElementById("cart")
              ?.scrollIntoView({
                behavior: "smooth",
              })
          }
        >
          {receipt
            ? "View receipt"
            : `Cart (${cart.reduce(
                (count, line) =>
                  count +
                  line.quantity,
                0,
              )})`}
        </button>
      </header>

      <main>
        <section className="hero">
          <div>
            <span className="eyebrow">
              ORDER WITH PRIME & PRESS
            </span>

            <h1>
              Your favourites,
              your way.
            </h1>

            <p>
              Order takeaway or scan
              your restaurant table QR
              for dine-in service.
            </p>
          </div>
        </section>

        <section className="orderMode">
          <button
            className={
              orderType ===
              "TAKEAWAY"
                ? "active"
                : ""
            }
            onClick={
              chooseTakeaway
            }
          >
            Takeaway
          </button>

          <button
            className={
              orderType ===
              "DINE_IN"
                ? "active"
                : ""
            }
            onClick={
              chooseDineIn
            }
          >
            Dine In
          </button>
        </section>

        <section className="branchPicker">
          {orderType ===
          "TAKEAWAY" ? (
            <label>
              Restaurant branch

              <select
                value={branchId}
                onChange={event =>
                  setBranchId(
                    event.target.value,
                  )
                }
                disabled={
                  !branches.length
                }
              >
                {branches.map(
                  branch => (
                    <option
                      value={
                        branch.id
                      }
                      key={
                        branch.id
                      }
                    >
                      {branch.name}
                    </option>
                  ),
                )}
              </select>
            </label>
          ) : (
            <div className="tableContext">
              {qrLoading ? (
                <>
                  <strong>
                    Checking table QR...
                  </strong>

                  <span>
                    Please wait.
                  </span>
                </>
              ) : qrContext ? (
                <>
                  <span className="tableBadge">
                    DINE IN
                  </span>

                  <strong>
                    {
                      qrContext.branchName
                    }
                    {" Â· "}
                    {
                      qrContext.tableName
                    }
                  </strong>

                  <span>
                    Table verified from
                    secure QR code.
                  </span>
                </>
              ) : (
                <>
                  <strong>
                    Scan table QR
                  </strong>

                  <span>
                    Dine-in ordering
                    starts from the QR
                    code placed on your
                    restaurant table.
                  </span>
                </>
              )}
            </div>
          )}
        </section>

        {error && (
          <div className="customerNotice errorNotice">
            {error}
          </div>
        )}

        <div className="layout">
          <section>
            <div className="sectionHeading">
              <div>
                <span className="eyebrow">
                  OUR MENU
                </span>

                <h2>
                  Order something good
                </h2>
              </div>
            </div>

            {loading ? (
              <div className="emptyCart">
                Loading live menu...
              </div>
            ) : menu.length ===
              0 ? (
              <div className="emptyCart">
                No currently available
                menu items.
              </div>
            ) : (
              <div className="menuGrid">
                {menu.map(item => (
                  <article
                    className="menuCard"
                    key={
                      item.variantId
                    }
                  >
                    <div className="menuImage">
                      <span>
                        {item.category}
                      </span>
                    </div>

                    <div className="menuBody">
                      <div>
                        <small>
                          {item.category}
                        </small>

                        <h3>
                          {item.name}
                        </h3>

                        <p>
                          {item.description ??
                            item.variant}
                        </p>
                      </div>

                      <div className="menuFooter">
                        <strong>
                          {money(
                            item.amountMinor,
                            currency,
                          )}
                        </strong>

                        <button
                          disabled={
                            orderType ===
                              "DINE_IN" &&
                            !qrContext
                          }
                          onClick={() =>
                            add(item)
                          }
                        >
                          Add
                        </button>
                      </div>
                    </div>
                  </article>
                ))}
              </div>
            )}
          </section>

          <aside
            className="cart"
            id="cart"
          >
            {receipt ? (
              <div className="receipt">
                <div className="receiptCheck">
                  âœ“
                </div>

                <span className="eyebrow">
                  ORDER RECEIVED
                </span>

                <h2>
                  Prime & Press
                </h2>

                <div className="receiptMeta">
                  <strong>
                    {
                      receipt.branchName
                    }
                  </strong>

                  <span>
                    {receipt.orderType ===
                    "DINE_IN"
                      ? `Dine In Â· ${
                          receipt.tableName ??
                          "Table"
                        }`
                      : "Takeaway"}
                  </span>

                  <span>
                    Order #
                    {shortOrderNumber(
                      receipt.submissionId,
                    )}
                  </span>
                </div>

                <div className="receiptLines">
                  {receipt.lines.map(
                    line => (
                      <div
                        className="receiptLine"
                        key={
                          line.variantId
                        }
                      >
                        <span>
                          {line.name}
                          {" Ã— "}
                          {
                            line.quantity
                          }
                        </span>

                        <strong>
                          {money(
                            Number(
                              line.amountMinor,
                            ) *
                              line.quantity,
                            receipt.currencyCode,
                          )}
                        </strong>
                      </div>
                    ),
                  )}
                </div>

                <div className="receiptTotal">
                  <span>Total</span>

                  <strong>
                    {money(
                      receipt.subtotalMinor,
                      receipt.currencyCode,
                    )}
                  </strong>
                </div>

                <div className="receiptStatus">
                  <span>Status</span>

                  <strong>
                    {receipt.status}
                  </strong>
                </div>

                <p className="receiptMessage">
                  Your order has been
                  sent to the restaurant.
                </p>

                <button
                  className="checkout"
                  onClick={
                    startAnotherOrder
                  }
                >
                  Start another order
                </button>
              </div>
            ) : (
              <>
                <div className="cartHeader">
                  <div>
                    <span className="eyebrow">
                      YOUR ORDER
                    </span>

                    <h2>
                      {orderType ===
                      "DINE_IN"
                        ? qrContext
                          ? `Dine In Â· ${qrContext.tableName}`
                          : "Dine In"
                        : "Takeaway"}
                    </h2>
                  </div>
                </div>

                {cart.length === 0 ? (
                  <div className="emptyCart">
                    <div className="emptyIcon">
                      P&P
                    </div>

                    <strong>
                      {orderType ===
                        "DINE_IN" &&
                      !qrContext
                        ? "Scan your table QR"
                        : "Your cart is empty"}
                    </strong>

                    <p>
                      {orderType ===
                        "DINE_IN" &&
                      !qrContext
                        ? "Use the QR code on your table to begin dine-in ordering."
                        : "Add an item from the menu to get started."}
                    </p>
                  </div>
                ) : (
                  <>
                    <div className="cartLines">
                      {cart.map(
                        line => (
                          <div
                            className="cartLine"
                            key={
                              line.variantId
                            }
                          >
                            <div>
                              <strong>
                                {
                                  line.name
                                }
                              </strong>

                              <small>
                                {
                                  line.variant
                                }
                              </small>

                              <span>
                                {money(
                                  Number(
                                    line.amountMinor,
                                  ) *
                                    line.quantity,
                                  currency,
                                )}
                              </span>
                            </div>

                            <div className="quantity">
                              <button
                                onClick={() =>
                                  quantity(
                                    line.variantId,
                                    -1,
                                  )
                                }
                              >
                                âˆ’
                              </button>

                              <span>
                                {
                                  line.quantity
                                }
                              </span>

                              <button
                                onClick={() =>
                                  quantity(
                                    line.variantId,
                                    1,
                                  )
                                }
                              >
                                +
                              </button>
                            </div>
                          </div>
                        ),
                      )}
                    </div>

                    <div className="checkoutFields">
                      <label>
                        Name

                        <input
                          value={name}
                          maxLength={
                            120
                          }
                          onChange={
                            event =>
                              setName(
                                event
                                  .target
                                  .value,
                              )
                          }
                        />
                      </label>

                      {orderType === "TAKEAWAY" && (
                        <label>
                          Phone

                          <input
                            value={phone}
                            maxLength={40}
                            inputMode="tel"
                            onChange={event =>
                              setPhone(
                                event.target.value,
                              )
                            }
                          />
                        </label>
                      )}

                      <label>
                        Order notes

                        <textarea
                          value={notes}
                          maxLength={
                            500
                          }
                          onChange={
                            event =>
                              setNotes(
                                event
                                  .target
                                  .value,
                              )
                          }
                        />
                      </label>
                    </div>

                    <div className="summary">
                      <div>
                        <span>
                          Subtotal
                        </span>

                        <strong>
                          {money(
                            totalMinor,
                            currency,
                          )}
                        </strong>
                      </div>

                      <div>
                        <span>
                          Order type
                        </span>

                        <strong>
                          {orderType ===
                          "DINE_IN"
                            ? `Dine In Â· ${
                                qrContext?.tableName ??
                                "Table"
                              }`
                            : "Takeaway"}
                        </strong>
                      </div>

                      <div className="grandTotal">
                        <span>
                          Total
                        </span>

                        <strong>
                          {money(
                            totalMinor,
                            currency,
                          )}
                        </strong>
                      </div>
                    </div>

                    <button
                      className="checkout"
                      disabled={
                        submitting ||
                        (orderType ===
                          "DINE_IN" &&
                          !qrContext)
                      }
                      onClick={() =>
                        void checkout()
                      }
                    >
                      {submitting
                        ? "Submitting..."
                        : orderType ===
                            "DINE_IN"
                          ? "Send dine-in order"
                          : "Submit takeaway order"}
                    </button>
                  </>
                )}

                <p className="secureNote">
                  Price and availability
                  are revalidated by the
                  server when your order
                  is submitted.
                </p>
              </>
            )}
          </aside>
        </div>
      </main>

      <footer>
        <strong>
          Prime & Press
        </strong>

        <span>
          Takeaway & table ordering
        </span>
      </footer>
    </div>
  );
}

ReactDOM.createRoot(
  document.getElementById("root")!,
).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>,
);
