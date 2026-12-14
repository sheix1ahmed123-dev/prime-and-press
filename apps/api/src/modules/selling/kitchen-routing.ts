import type { PoolClient } from "pg";
import { SellingError } from "./selling.service.js";

export async function resolveKitchenStations(
  client: PoolClient,
  companyId: string,
  branchId: string,
  items: readonly {
    orderLineId: string;
    menuItemId: string;
    categoryId: string;
  }[],
) {
  if (items.length < 1 || items.length > 100) {
    throw new Error("Invalid dispatch size");
  }

  const itemIds = [...new Set(
    items.map(item => item.menuItemId),
  )];

  const categoryIds = [...new Set(
    items.map(item => item.categoryId),
  )];

  const result = await client.query(
    `SELECT r.id,r.station_id,r.item_id,
            r.category_id,r.priority
     FROM kitchen.station_routes r
     JOIN kitchen.stations s
       ON s.company_id = r.company_id
      AND s.branch_id = r.branch_id
      AND s.id = r.station_id
     WHERE r.company_id = $1
       AND r.branch_id = $2
       AND r.is_enabled = true
       AND s.status = 'ACTIVE'
       AND (
         r.item_id = ANY($3::uuid[])
         OR r.category_id = ANY($4::uuid[])
       )
     ORDER BY r.priority ASC,r.id ASC`,
    [companyId, branchId, itemIds, categoryIds],
  );

  return items.map(item => {
    const exact = result.rows.filter(
      row => row.item_id === item.menuItemId,
    );

    const category = result.rows.filter(
      row => row.category_id === item.categoryId,
    );

    const candidates = exact.length ? exact : category;

    const selected = candidates[0];

    if (!selected) {
      throw new SellingError(
        409, "KITCHEN_ROUTE_MISSING",
        "Active kitchen routing rule required",
      );
    }

    if (candidates[1]?.priority === selected.priority) {
      throw new SellingError(
        409, "AMBIGUOUS_KITCHEN_ROUTE",
        "Kitchen routing priority is ambiguous",
      );
    }

    return {
      orderLineId: item.orderLineId,
      stationId: String(selected.station_id),
      routeId: String(selected.id),
    };
  });
}