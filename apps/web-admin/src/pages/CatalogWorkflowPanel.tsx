import { useState } from "react";
import type { FormEvent } from "react";
import { apiRequest } from "../lib/api-client";

type Field = {
  key: string;
  label: string;
  optional?: boolean;
  numeric?: boolean;
  options?: string[];
};

type Operation = {
  key: string;
  label: string;
  route: string;
  fields: Field[];
};

const pricing = "/workflows/execute";
const recipes = "/recipes/execute";

const operations: Operation[] = [
  {
    key: "branch-price",
    label: "Set branch menu price",
    route: pricing,
    fields: [
      {key:"branch_id",label:"Branch ID"},
      {key:"variant_id",label:"Item variant ID"},
      {key:"currency_code",label:"Currency code"},
      {key:"amount_minor",label:"Amount in minor units"},
      {
        key:"expected_price_id",
        label:"Current price ID (empty for first price)",
        optional:true
      }
    ]
  },
  {
    key: "supplier-price",
    label: "Set supplier purchase price",
    route: pricing,
    fields: [
      {
        key:"supplier_ingredient_id",
        label:"Supplier ingredient ID"
      },
      {key:"currency_code",label:"Currency code"},
      {key:"unit_price",label:"Unit price"},
      {
        key:"expected_price_id",
        label:"Current price ID (empty for first price)",
        optional:true
      }
    ]
  },
  {
    key: "unit-conversion",
    label: "Create unit conversion",
    route: pricing,
    fields: [
      {key:"from_unit_id",label:"From unit ID"},
      {key:"to_unit_id",label:"To unit ID"},
      {key:"factor",label:"Conversion factor"}
    ]
  },
  {
    key: "recipe-draft",
    label: "Create recipe draft",
    route: recipes,
    fields: [
      {key:"recipe_id",label:"Recipe ID"},
      {key:"yield_quantity",label:"Yield quantity"},
      {
        key:"instructions",
        label:"Preparation instructions",
        optional:true
      }
    ]
  },
  {
    key: "recipe-ingredient",
    label: "Add recipe ingredient",
    route: recipes,
    fields: [
      {key:"recipe_version_id",label:"Draft recipe version ID"},
      {key:"ingredient_id",label:"Ingredient ID"},
      {key:"unit_id",label:"Measurement unit ID"},
      {key:"quantity",label:"Quantity"},
      {
        key:"wastage_percent",
        label:"Wastage percentage",
        optional:true
      }
    ]
  },
  {
    key: "recipe-publish",
    label: "Publish recipe version",
    route: recipes,
    fields: [
      {key:"recipe_version_id",label:"Draft recipe version ID"},
      {
        key:"expected_published_id",
        label:"Current published version ID (empty for first version)",
        optional:true
      }
    ]
  },
  {
    key: "modifier-assignment",
    label: "Assign modifier group",
    route: recipes,
    fields: [
      {key:"item_id",label:"Menu item ID"},
      {key:"group_id",label:"Modifier group ID"},
      {
        key:"sort_order",
        label:"Display order",
        numeric:true,
        optional:true
      }
    ]
  },
  {
    key: "stock-draft",
    label: "Create stock adjustment draft",
    route: "/stock-adjustments/draft",
    fields: [
      {key:"branch_id",label:"Branch ID"},
      {key:"location_id",label:"Stock location ID"},
      {
        key:"adjustment_type",
        label:"Adjustment type",
        options:["OPENING","CORRECTION","WASTAGE","STOCK_COUNT"]
      },
      {key:"reason",label:"Adjustment reason"}
    ]
  }
];

type DraftLine = {
  ingredient_id: string;
  quantity_delta: string;
};

const emptyLine = (): DraftLine => ({
  ingredient_id:"",
  quantity_delta:""
});

const inputStyle =
  "w-full rounded-lg border border-neutral-300 bg-white px-3 py-2 text-sm";

const buttonStyle =
  "rounded-lg border border-neutral-300 px-4 py-2 text-sm disabled:opacity-50";

export default function CatalogWorkflowPanel({ mode = "catalog" }: { mode?: "catalog" | "inventory" }) {
  const availableOperations = operations.filter(item =>
    mode === "inventory" ? ["stock-draft", "unit-conversion"].includes(item.key) : !["stock-draft", "unit-conversion"].includes(item.key),
  );
  const [selected,setSelected] = useState(availableOperations[0]!.key);
  const [values,setValues] = useState<Record<string,string>>({});
  const [lines,setLines] = useState<DraftLine[]>([emptyLine()]);
  const [busy,setBusy] = useState(false);
  const [message,setMessage] = useState("");
  const [failed,setFailed] = useState(false);

  const operation = operations.find(
    item => item.key === selected
  )!;

  function changeOperation(key: string) {
    setSelected(key);
    setValues({});
    setLines([emptyLine()]);
    setMessage("");
    setFailed(false);
  }

  function changeLine(
    index: number,
    key: keyof DraftLine,
    value: string
  ) {
    setLines(current => current.map(
      (line,i) => i === index
        ? {...line,[key]:value}
        : line
    ));
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    if (busy) return;

    setBusy(true);
    setMessage("");
    setFailed(false);

    try {
      const body: Record<string,unknown> = {};

      if (selected !== "stock-draft") {
        body.operation = selected;
      }

      for (const field of operation.fields) {
        const value = (values[field.key] ?? "").trim();

        if (!value && field.optional) {
          if (field.key.startsWith("expected_")) {
            body[field.key] = null;
          }
          continue;
        }

        if (!value) {
          throw new Error(`${field.label} is required.`);
        }

        body[field.key] = field.numeric
          ? Number(value)
          : value;
      }

      if (selected === "stock-draft") {
        body.lines = lines.map(line => ({
          ingredient_id:line.ingredient_id.trim(),
          quantity_delta:line.quantity_delta.trim()
        }));
      }

      const result = await apiRequest<{id:string}>(
        `/staff/catalog${operation.route}`,
        {
          method:"POST",
          credentials:"include",
          body:JSON.stringify(body)
        }
      );

      setMessage(
        `Operation saved. Record ID: ${result.id}`
      );

      setValues({});
      setLines([emptyLine()]);

    } catch (error) {
      setFailed(true);
      setMessage(
        error instanceof Error
          ? error.message
          : "Operation could not be completed."
      );
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="pp-panel pp-workflow-panel">
      <h2 className="text-lg font-semibold text-neutral-900">
        Catalog workflows
      </h2>

      <p className="mt-1 text-sm text-neutral-600">
        Manage historical pricing, recipe versions,
        unit conversions and inventory adjustment drafts.
      </p>

      <div className="pp-notice">
        Use record IDs from the catalog tables.
        Decimal quantities and prices are submitted without
        floating-point conversion. Stock drafts do not
        change inventory balances.
      </div>

      <form onSubmit={submit} className="mt-4 space-y-4">
        <fieldset disabled={busy} className="space-y-4">
          <label className="block text-sm font-medium">
            Workflow
            <select
              className={inputStyle}
              value={selected}
              onChange={event => changeOperation(event.target.value)}
            >
              {availableOperations.map(item => (
                <option key={item.key} value={item.key}>
                  {item.label}
                </option>
              ))}
            </select>
          </label>

          <div className="grid gap-4 md:grid-cols-2">
            {operation.fields.map(field => (
              <label
                key={field.key}
                className="block text-sm font-medium"
              >
                {field.label}

                {field.options ? (
                  <select
                    required={!field.optional}
                    className={inputStyle}
                    value={values[field.key] ?? ""}
                    onChange={event => setValues(current => ({
                      ...current,
                      [field.key]:event.target.value
                    }))}
                  >
                    <option value="">Select option</option>
                    {field.options.map(option => (
                      <option key={option} value={option}>
                        {option}
                      </option>
                    ))}
                  </select>
                ) : (
                  <input
                    className={inputStyle}
                    required={!field.optional}
                    type={field.numeric ? "number" : "text"}
                    step={field.numeric ? "1" : undefined}
                    value={values[field.key] ?? ""}
                    onChange={event => setValues(current => ({
                      ...current,
                      [field.key]:event.target.value
                    }))}
                  />
                )}
              </label>
            ))}
          </div>

          {selected === "stock-draft" && (
            <div className="space-y-3">
              <h3 className="font-medium">Adjustment lines</h3>

              {lines.map((line,index) => (
                <div
                  key={index}
                  className="grid gap-2 rounded-lg border border-neutral-200 p-3 md:grid-cols-3"
                >
                  <label className="text-sm">
                    Ingredient ID
                    <input
                      required
                      className={inputStyle}
                      value={line.ingredient_id}
                      onChange={event => changeLine(
                        index,"ingredient_id",event.target.value
                      )}
                    />
                  </label>

                  <label className="text-sm">
                    Quantity change in base units
                    <input
                      required
                      className={inputStyle}
                      value={line.quantity_delta}
                      onChange={event => changeLine(
                        index,"quantity_delta",event.target.value
                      )}
                    />
                  </label>

                  <button
                    type="button"
                    disabled={lines.length === 1}
                    className={buttonStyle}
                    onClick={() => setLines(current =>
                      current.filter((_,i) => i !== index)
                    )}
                  >
                    Remove line
                  </button>
                </div>
              ))}

              <button
                type="button"
                className={buttonStyle}
                disabled={lines.length >= 100}
                onClick={() => setLines(current => [
                  ...current,emptyLine()
                ])}
              >
                Add ingredient line
              </button>

              <p className="text-sm text-neutral-600">
                Draft only. Approval and stock posting are disabled.
              </p>
            </div>
          )}

          <button
            type="submit"
            disabled={busy}
            className="rounded-lg bg-neutral-800 px-5 py-2.5 text-sm font-medium text-white disabled:opacity-50"
          >
            {busy ? "Saving..." : "Save workflow"}
          </button>
        </fieldset>

        {message && (
          <p
            role={failed ? "alert" : "status"}
            className={
              failed
                ? "text-sm text-red-700"
                : "text-sm text-green-800"
            }
          >
            {message}
          </p>
        )}
      </form>
    </section>
  );
}
