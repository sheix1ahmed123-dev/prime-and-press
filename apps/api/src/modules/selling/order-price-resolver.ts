import type { PoolClient } from "pg";
import { SellingError } from "./selling.service.js";
import { calculateSubtotal } from "./order-pricing.js";

export async function resolveOrderPrices(
  client: PoolClient,
  companyId: string,
  branchId: string,
  currencyCode: string,
  lines: readonly {
    itemId: string;
    variantId: string;
    quantity: number;
  }[],
) {
  const variantIds = [...new Set(
    lines.map(line => line.variantId),
  )];

  const result = await client.query(
    `SELECT
       v.id AS variant_id,
       v.name AS variant_name,
       i.id AS menu_item_id,
       i.name AS item_name,
       i.category_id,
       i.track_inventory,
       p.id AS price_id,
       p.amount_minor::text AS amount_minor
     FROM menu.item_variants v
     JOIN menu.items i
       ON i.company_id = v.company_id
      AND i.id = v.item_id
     JOIN menu.categories c
       ON c.company_id = i.company_id
      AND c.id = i.category_id
     JOIN menu.branch_prices p
       ON p.company_id = v.company_id
      AND p.variant_id = v.id
      AND p.branch_id = $2
      AND p.currency_code = $3
     JOIN menu.branch_availability a
       ON a.company_id = v.company_id
      AND a.variant_id = v.id
      AND a.branch_id = $2
     WHERE v.company_id = $1
       AND v.id = ANY($4::uuid[])
       AND v.status = 'ACTIVE'
       AND i.status = 'ACTIVE'
       AND c.status = 'ACTIVE'
       AND a.is_available = true
       AND p.effective_from <= transaction_timestamp()
       AND (
         p.effective_to IS NULL
         OR p.effective_to > transaction_timestamp()
       )`,
    [companyId, branchId, currencyCode, variantIds],
  );

  const prices = new Map<string, Record<string, unknown>>();

  for (const row of result.rows) {
    const id = String(row.variant_id);

    if (prices.has(id)) {
      throw new SellingError(
        409, "AMBIGUOUS_PRICE",
        "Multiple effective prices found",
      );
    }

    prices.set(id, row);
  }

  const resolved = lines.map(line => {
    const price = prices.get(line.variantId);

    if (!price) {
      throw new SellingError(
        409, "VARIANT_UNAVAILABLE",
        "Available variant and branch price required",
      );
    }

    return {
      orderLineId: line.itemId,
      variantId: line.variantId,
      menuItemId: String(price.menu_item_id),
      itemName: String(price.item_name),
      variantName: String(price.variant_name),
      categoryId: String(price.category_id),
      priceId: String(price.price_id),
      trackInventory: Boolean(price.track_inventory),
      unitPriceMinor: String(price.amount_minor),
      quantity: line.quantity,
    };
  });

  const calculated = calculateSubtotal(resolved);

  return {
    currencyCode,
    subtotalMinor: calculated.subtotalMinor,
    items: resolved.map((line, index) => ({
      ...line,
      subtotalMinor: calculated.items[index]!.subtotalMinor,
    })),
    taxCalculated: false,
    settlementEnabled: false,
  };
}