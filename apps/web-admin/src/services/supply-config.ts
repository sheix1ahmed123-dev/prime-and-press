export type SupplyGroup =
  "procurement" | "suppliers" | "warehouse";

export type SupplyResource = {
  key: string;
  label: string;
  group: SupplyGroup;
  scope: "COMPANY" | "BRANCH" | "MULTI_BRANCH";
  columns: readonly string[];
};

export const supplyResources: readonly SupplyResource[] = [
    {
        "key":  "purchase-requisitions",
        "label":  "Purchase Requisitions",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "requisition_number",
                        "requested_by",
                        "required_on",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "purchase-requisition-lines",
        "label":  "Purchase Requisition Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "requisition_id",
                        "ingredient_id",
                        "unit_id",
                        "requested_quantity",
                        "base_quantity",
                        "created_at"
                    ]
    },
    {
        "key":  "rfqs",
        "label":  "Rfqs",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "rfq_number",
                        "requisition_id",
                        "currency_code",
                        "submission_deadline",
                        "status",
                        "created_by",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "rfq-lines",
        "label":  "Rfq Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "rfq_id",
                        "requisition_line_id",
                        "ingredient_id",
                        "unit_id",
                        "requested_quantity",
                        "base_quantity",
                        "created_at"
                    ]
    },
    {
        "key":  "rfq-suppliers",
        "label":  "Rfq Suppliers",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "rfq_id",
                        "supplier_id",
                        "invited_at",
                        "response_status",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-quotations",
        "label":  "Supplier Quotations",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "rfq_supplier_id",
                        "supplier_id",
                        "quotation_number",
                        "currency_code",
                        "valid_until",
                        "delivery_days",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-quotation-lines",
        "label":  "Supplier Quotation Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "quotation_id",
                        "rfq_line_id",
                        "offered_quantity",
                        "unit_price",
                        "discount_minor",
                        "tax_minor",
                        "total_minor",
                        "created_at"
                    ]
    },
    {
        "key":  "purchase-orders",
        "label":  "Purchase Orders",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "supplier_id",
                        "quotation_id",
                        "order_number",
                        "currency_code",
                        "ordered_on",
                        "expected_on",
                        "subtotal_minor",
                        "discount_minor",
                        "tax_minor",
                        "total_minor",
                        "status",
                        "created_by",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "purchase-order-lines",
        "label":  "Purchase Order Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "purchase_order_id",
                        "quotation_line_id",
                        "ingredient_id",
                        "unit_id",
                        "ordered_quantity",
                        "base_quantity",
                        "unit_price",
                        "discount_minor",
                        "tax_minor",
                        "total_minor",
                        "created_at"
                    ]
    },
    {
        "key":  "goods-receipts",
        "label":  "Goods Receipts",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "purchase_order_id",
                        "warehouse_id",
                        "receipt_number",
                        "delivery_reference",
                        "received_by",
                        "received_at",
                        "business_date",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "goods-receipt-lines",
        "label":  "Goods Receipt Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "receipt_id",
                        "purchase_order_line_id",
                        "ingredient_id",
                        "received_quantity",
                        "accepted_quantity",
                        "rejected_quantity",
                        "base_accepted_quantity",
                        "batch_id",
                        "stock_movement_id",
                        "created_at"
                    ]
    },
    {
        "key":  "purchase-returns",
        "label":  "Purchase Returns",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "goods_receipt_id",
                        "supplier_id",
                        "return_number",
                        "status",
                        "requested_by",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "purchase-return-lines",
        "label":  "Purchase Return Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "purchase_return_id",
                        "goods_receipt_line_id",
                        "ingredient_id",
                        "batch_id",
                        "returned_quantity",
                        "base_returned_quantity",
                        "stock_movement_id",
                        "created_at"
                    ]
    },
    {
        "key":  "invoice-matches",
        "label":  "Invoice Matches",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "supplier_id",
                        "purchase_order_id",
                        "supplier_invoice_number",
                        "supplier_invoice_normalized",
                        "invoice_date",
                        "currency_code",
                        "invoice_total_minor",
                        "matched_total_minor",
                        "difference_minor",
                        "status",
                        "payable_id",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-invoice-lines",
        "label":  "Supplier Invoice Lines",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "invoice_match_id",
                        "purchase_order_line_id",
                        "ingredient_id",
                        "unit_id",
                        "line_number",
                        "invoiced_quantity",
                        "base_quantity",
                        "unit_price",
                        "discount_minor",
                        "tax_minor",
                        "total_minor",
                        "created_at"
                    ]
    },
    {
        "key":  "invoice-receipt-allocations",
        "label":  "Invoice Receipt Allocations",
        "group":  "procurement",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "supplier_invoice_line_id",
                        "goods_receipt_line_id",
                        "base_quantity",
                        "allocated_minor",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-categories",
        "label":  "Supplier Categories",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "code",
                        "name",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-category-assignments",
        "label":  "Supplier Category Assignments",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "supplier_id",
                        "category_id",
                        "assigned_by",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-contracts",
        "label":  "Supplier Contracts",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "supplier_id",
                        "contract_number",
                        "currency_code",
                        "starts_on",
                        "ends_on",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-contract-lines",
        "label":  "Supplier Contract Lines",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "contract_id",
                        "ingredient_id",
                        "unit_id",
                        "unit_price",
                        "minimum_quantity",
                        "maximum_quantity",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-payment-terms",
        "label":  "Supplier Payment Terms",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "supplier_id",
                        "effective_from",
                        "effective_until",
                        "credit_days",
                        "credit_limit_minor",
                        "currency_code",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-evaluations",
        "label":  "Supplier Evaluations",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "supplier_id",
                        "period_start",
                        "period_end",
                        "evaluated_by",
                        "score",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-evaluation-metrics",
        "label":  "Supplier Evaluation Metrics",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "evaluation_id",
                        "metric_code",
                        "numerator",
                        "denominator",
                        "weight",
                        "metric_score",
                        "source_watermark",
                        "created_at"
                    ]
    },
    {
        "key":  "supplier-status-history",
        "label":  "Supplier Status History",
        "group":  "suppliers",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "supplier_id",
                        "previous_status",
                        "new_status",
                        "changed_by",
                        "changed_at",
                        "created_at"
                    ]
    },
    {
        "key":  "warehouses",
        "label":  "Warehouses",
        "group":  "warehouse",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "stock_location_id",
                        "code",
                        "name",
                        "warehouse_type",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "warehouse-zones",
        "label":  "Warehouse Zones",
        "group":  "warehouse",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "warehouse_id",
                        "code",
                        "name",
                        "storage_type",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "warehouse-bins",
        "label":  "Warehouse Bins",
        "group":  "warehouse",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "zone_id",
                        "code",
                        "name",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "stock-batches",
        "label":  "Stock Batches",
        "group":  "warehouse",
        "scope":  "COMPANY",
        "columns":  [
                        "id",
                        "ingredient_id",
                        "supplier_id",
                        "batch_number",
                        "manufactured_on",
                        "expires_on",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "stock-batch-movements",
        "label":  "Stock Batch Movements",
        "group":  "warehouse",
        "scope":  "BRANCH",
        "columns":  [
                        "id",
                        "batch_id",
                        "stock_movement_id",
                        "warehouse_bin_id",
                        "base_quantity",
                        "created_at"
                    ]
    },
    {
        "key":  "stock-transfers",
        "label":  "Stock Transfers",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "source_branch_id",
                        "destination_branch_id",
                        "source_warehouse_id",
                        "destination_warehouse_id",
                        "transfer_number",
                        "requested_by",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "stock-transfer-lines",
        "label":  "Stock Transfer Lines",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "transfer_id",
                        "ingredient_id",
                        "unit_id",
                        "batch_id",
                        "requested_quantity",
                        "base_requested_quantity",
                        "created_at"
                    ]
    },
    {
        "key":  "transfer-dispatches",
        "label":  "Transfer Dispatches",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "transfer_id",
                        "transfer_line_id",
                        "source_branch_id",
                        "dispatch_reference",
                        "base_quantity",
                        "dispatched_by",
                        "dispatched_at",
                        "stock_movement_id",
                        "created_at"
                    ]
    },
    {
        "key":  "transfer-receipts",
        "label":  "Transfer Receipts",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "transfer_id",
                        "dispatch_id",
                        "destination_branch_id",
                        "receipt_reference",
                        "base_quantity",
                        "received_by",
                        "received_at",
                        "stock_movement_id",
                        "created_at"
                    ]
    },
    {
        "key":  "transfer-discrepancies",
        "label":  "Transfer Discrepancies",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "transfer_id",
                        "dispatch_id",
                        "receipt_id",
                        "discrepancy_type",
                        "base_quantity",
                        "reported_by",
                        "status",
                        "version",
                        "created_at"
                    ]
    },
    {
        "key":  "in-transit-movements",
        "label":  "In Transit Movements",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "transfer_id",
                        "transfer_line_id",
                        "dispatch_id",
                        "receipt_id",
                        "ingredient_id",
                        "batch_id",
                        "movement_type",
                        "base_quantity",
                        "unit_cost",
                        "currency_code",
                        "occurred_at",
                        "created_at"
                    ]
    },
    {
        "key":  "in-transit-balances",
        "label":  "In Transit Balances",
        "group":  "warehouse",
        "scope":  "MULTI_BRANCH",
        "columns":  [
                        "id",
                        "transfer_id",
                        "dispatch_id",
                        "ingredient_id",
                        "batch_id",
                        "base_quantity",
                        "unit_cost",
                        "currency_code",
                        "version",
                        "created_at"
                    ]
    }
];
