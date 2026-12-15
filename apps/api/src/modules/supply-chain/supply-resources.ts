export type SupplyResourceDefinition = {
  readonly table: string;
  readonly fields: string;
  readonly columns: readonly string[];
  readonly permission: string;
  readonly scope: "COMPANY" | "BRANCH" | "MULTI_BRANCH";
};

export const supplyResources = {
    "purchase-requisitions":  {
                                  "table":  "procurement.purchase_requisitions",
                                  "fields":  "id,company_id,branch_id,requisition_number,requested_by,required_on,status,version::text AS version,created_at,updated_at",
                                  "columns":  [
                                                  "id",
                                                  "company_id",
                                                  "branch_id",
                                                  "requisition_number",
                                                  "requested_by",
                                                  "required_on",
                                                  "status",
                                                  "version",
                                                  "created_at",
                                                  "updated_at"
                                              ],
                                  "permission":  "supply.procurement.read",
                                  "scope":  "BRANCH"
                              },
    "purchase-requisition-lines":  {
                                       "table":  "procurement.purchase_requisition_lines",
                                       "fields":  "id,company_id,branch_id,requisition_id,ingredient_id,unit_id,requested_quantity::text AS requested_quantity,base_quantity::text AS base_quantity,created_at",
                                       "columns":  [
                                                       "id",
                                                       "company_id",
                                                       "branch_id",
                                                       "requisition_id",
                                                       "ingredient_id",
                                                       "unit_id",
                                                       "requested_quantity",
                                                       "base_quantity",
                                                       "created_at"
                                                   ],
                                       "permission":  "supply.procurement.read",
                                       "scope":  "BRANCH"
                                   },
    "rfqs":  {
                 "table":  "procurement.rfqs",
                 "fields":  "id,company_id,branch_id,rfq_number,requisition_id,currency_code,submission_deadline,status,created_by,version::text AS version,created_at,updated_at",
                 "columns":  [
                                 "id",
                                 "company_id",
                                 "branch_id",
                                 "rfq_number",
                                 "requisition_id",
                                 "currency_code",
                                 "submission_deadline",
                                 "status",
                                 "created_by",
                                 "version",
                                 "created_at",
                                 "updated_at"
                             ],
                 "permission":  "supply.procurement.read",
                 "scope":  "BRANCH"
             },
    "rfq-lines":  {
                      "table":  "procurement.rfq_lines",
                      "fields":  "id,company_id,branch_id,rfq_id,requisition_line_id,ingredient_id,unit_id,requested_quantity::text AS requested_quantity,base_quantity::text AS base_quantity,created_at",
                      "columns":  [
                                      "id",
                                      "company_id",
                                      "branch_id",
                                      "rfq_id",
                                      "requisition_line_id",
                                      "ingredient_id",
                                      "unit_id",
                                      "requested_quantity",
                                      "base_quantity",
                                      "created_at"
                                  ],
                      "permission":  "supply.procurement.read",
                      "scope":  "BRANCH"
                  },
    "rfq-suppliers":  {
                          "table":  "procurement.rfq_suppliers",
                          "fields":  "id,company_id,branch_id,rfq_id,supplier_id,invited_at,response_status,created_at",
                          "columns":  [
                                          "id",
                                          "company_id",
                                          "branch_id",
                                          "rfq_id",
                                          "supplier_id",
                                          "invited_at",
                                          "response_status",
                                          "created_at"
                                      ],
                          "permission":  "supply.procurement.read",
                          "scope":  "BRANCH"
                      },
    "supplier-quotations":  {
                                "table":  "procurement.supplier_quotations",
                                "fields":  "id,company_id,branch_id,rfq_supplier_id,supplier_id,quotation_number,currency_code,valid_until,delivery_days,status,version::text AS version,created_at,updated_at",
                                "columns":  [
                                                "id",
                                                "company_id",
                                                "branch_id",
                                                "rfq_supplier_id",
                                                "supplier_id",
                                                "quotation_number",
                                                "currency_code",
                                                "valid_until",
                                                "delivery_days",
                                                "status",
                                                "version",
                                                "created_at",
                                                "updated_at"
                                            ],
                                "permission":  "supply.procurement.read",
                                "scope":  "BRANCH"
                            },
    "supplier-quotation-lines":  {
                                     "table":  "procurement.supplier_quotation_lines",
                                     "fields":  "id,company_id,branch_id,quotation_id,rfq_line_id,offered_quantity::text AS offered_quantity,unit_price::text AS unit_price,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,created_at",
                                     "columns":  [
                                                     "id",
                                                     "company_id",
                                                     "branch_id",
                                                     "quotation_id",
                                                     "rfq_line_id",
                                                     "offered_quantity",
                                                     "unit_price",
                                                     "discount_minor",
                                                     "tax_minor",
                                                     "total_minor",
                                                     "created_at"
                                                 ],
                                     "permission":  "supply.procurement.read",
                                     "scope":  "BRANCH"
                                 },
    "purchase-orders":  {
                            "table":  "procurement.purchase_orders",
                            "fields":  "id,company_id,branch_id,supplier_id,quotation_id,order_number,currency_code,ordered_on,expected_on,subtotal_minor::text AS subtotal_minor,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,status,created_by,version::text AS version,created_at,updated_at",
                            "columns":  [
                                            "id",
                                            "company_id",
                                            "branch_id",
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
                                            "created_at",
                                            "updated_at"
                                        ],
                            "permission":  "supply.procurement.read",
                            "scope":  "BRANCH"
                        },
    "purchase-order-lines":  {
                                 "table":  "procurement.purchase_order_lines",
                                 "fields":  "id,company_id,branch_id,purchase_order_id,quotation_line_id,ingredient_id,unit_id,ordered_quantity::text AS ordered_quantity,base_quantity::text AS base_quantity,unit_price::text AS unit_price,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,created_at",
                                 "columns":  [
                                                 "id",
                                                 "company_id",
                                                 "branch_id",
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
                                             ],
                                 "permission":  "supply.procurement.read",
                                 "scope":  "BRANCH"
                             },
    "goods-receipts":  {
                           "table":  "procurement.goods_receipts",
                           "fields":  "id,company_id,branch_id,purchase_order_id,warehouse_id,receipt_number,delivery_reference,received_by,received_at,business_date,status,version::text AS version,created_at,updated_at",
                           "columns":  [
                                           "id",
                                           "company_id",
                                           "branch_id",
                                           "purchase_order_id",
                                           "warehouse_id",
                                           "receipt_number",
                                           "delivery_reference",
                                           "received_by",
                                           "received_at",
                                           "business_date",
                                           "status",
                                           "version",
                                           "created_at",
                                           "updated_at"
                                       ],
                           "permission":  "supply.procurement.read",
                           "scope":  "BRANCH"
                       },
    "goods-receipt-lines":  {
                                "table":  "procurement.goods_receipt_lines",
                                "fields":  "id,company_id,branch_id,receipt_id,purchase_order_line_id,ingredient_id,received_quantity::text AS received_quantity,accepted_quantity::text AS accepted_quantity,rejected_quantity::text AS rejected_quantity,base_accepted_quantity::text AS base_accepted_quantity,batch_id,stock_movement_id,created_at",
                                "columns":  [
                                                "id",
                                                "company_id",
                                                "branch_id",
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
                                            ],
                                "permission":  "supply.procurement.read",
                                "scope":  "BRANCH"
                            },
    "purchase-returns":  {
                             "table":  "procurement.purchase_returns",
                             "fields":  "id,company_id,branch_id,goods_receipt_id,supplier_id,return_number,status,requested_by,version::text AS version,created_at,updated_at",
                             "columns":  [
                                             "id",
                                             "company_id",
                                             "branch_id",
                                             "goods_receipt_id",
                                             "supplier_id",
                                             "return_number",
                                             "status",
                                             "requested_by",
                                             "version",
                                             "created_at",
                                             "updated_at"
                                         ],
                             "permission":  "supply.procurement.read",
                             "scope":  "BRANCH"
                         },
    "purchase-return-lines":  {
                                  "table":  "procurement.purchase_return_lines",
                                  "fields":  "id,company_id,branch_id,purchase_return_id,goods_receipt_line_id,ingredient_id,batch_id,returned_quantity::text AS returned_quantity,base_returned_quantity::text AS base_returned_quantity,stock_movement_id,created_at",
                                  "columns":  [
                                                  "id",
                                                  "company_id",
                                                  "branch_id",
                                                  "purchase_return_id",
                                                  "goods_receipt_line_id",
                                                  "ingredient_id",
                                                  "batch_id",
                                                  "returned_quantity",
                                                  "base_returned_quantity",
                                                  "stock_movement_id",
                                                  "created_at"
                                              ],
                                  "permission":  "supply.procurement.read",
                                  "scope":  "BRANCH"
                              },
    "invoice-matches":  {
                            "table":  "procurement.invoice_matches",
                            "fields":  "id,company_id,branch_id,supplier_id,purchase_order_id,supplier_invoice_number,supplier_invoice_normalized,invoice_date,currency_code,invoice_total_minor::text AS invoice_total_minor,matched_total_minor::text AS matched_total_minor,difference_minor::text AS difference_minor,status,payable_id,version::text AS version,created_at,updated_at",
                            "columns":  [
                                            "id",
                                            "company_id",
                                            "branch_id",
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
                                            "created_at",
                                            "updated_at"
                                        ],
                            "permission":  "supply.procurement.read",
                            "scope":  "BRANCH"
                        },
    "supplier-invoice-lines":  {
                                   "table":  "procurement.supplier_invoice_lines",
                                   "fields":  "id,company_id,branch_id,invoice_match_id,purchase_order_line_id,ingredient_id,unit_id,line_number,invoiced_quantity::text AS invoiced_quantity,base_quantity::text AS base_quantity,unit_price::text AS unit_price,discount_minor::text AS discount_minor,tax_minor::text AS tax_minor,total_minor::text AS total_minor,created_at",
                                   "columns":  [
                                                   "id",
                                                   "company_id",
                                                   "branch_id",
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
                                               ],
                                   "permission":  "supply.procurement.read",
                                   "scope":  "BRANCH"
                               },
    "invoice-receipt-allocations":  {
                                        "table":  "procurement.invoice_receipt_allocations",
                                        "fields":  "id,company_id,branch_id,supplier_invoice_line_id,goods_receipt_line_id,base_quantity::text AS base_quantity,allocated_minor::text AS allocated_minor,created_at",
                                        "columns":  [
                                                        "id",
                                                        "company_id",
                                                        "branch_id",
                                                        "supplier_invoice_line_id",
                                                        "goods_receipt_line_id",
                                                        "base_quantity",
                                                        "allocated_minor",
                                                        "created_at"
                                                    ],
                                        "permission":  "supply.procurement.read",
                                        "scope":  "BRANCH"
                                    },
    "supplier-categories":  {
                                "table":  "suppliers.supplier_categories",
                                "fields":  "id,company_id,code,name,status,version::text AS version,created_at,updated_at",
                                "columns":  [
                                                "id",
                                                "company_id",
                                                "code",
                                                "name",
                                                "status",
                                                "version",
                                                "created_at",
                                                "updated_at"
                                            ],
                                "permission":  "supply.suppliers.read",
                                "scope":  "COMPANY"
                            },
    "supplier-category-assignments":  {
                                          "table":  "suppliers.supplier_category_assignments",
                                          "fields":  "id,company_id,supplier_id,category_id,assigned_by,created_at",
                                          "columns":  [
                                                          "id",
                                                          "company_id",
                                                          "supplier_id",
                                                          "category_id",
                                                          "assigned_by",
                                                          "created_at"
                                                      ],
                                          "permission":  "supply.suppliers.read",
                                          "scope":  "COMPANY"
                                      },
    "supplier-contracts":  {
                               "table":  "suppliers.supplier_contracts",
                               "fields":  "id,company_id,supplier_id,contract_number,currency_code,starts_on,ends_on,status,version::text AS version,created_at,updated_at",
                               "columns":  [
                                               "id",
                                               "company_id",
                                               "supplier_id",
                                               "contract_number",
                                               "currency_code",
                                               "starts_on",
                                               "ends_on",
                                               "status",
                                               "version",
                                               "created_at",
                                               "updated_at"
                                           ],
                               "permission":  "supply.suppliers.read",
                               "scope":  "COMPANY"
                           },
    "supplier-contract-lines":  {
                                    "table":  "suppliers.supplier_contract_lines",
                                    "fields":  "id,company_id,contract_id,ingredient_id,unit_id,unit_price::text AS unit_price,minimum_quantity::text AS minimum_quantity,maximum_quantity::text AS maximum_quantity,created_at",
                                    "columns":  [
                                                    "id",
                                                    "company_id",
                                                    "contract_id",
                                                    "ingredient_id",
                                                    "unit_id",
                                                    "unit_price",
                                                    "minimum_quantity",
                                                    "maximum_quantity",
                                                    "created_at"
                                                ],
                                    "permission":  "supply.suppliers.read",
                                    "scope":  "COMPANY"
                                },
    "supplier-payment-terms":  {
                                   "table":  "suppliers.supplier_payment_terms",
                                   "fields":  "id,company_id,supplier_id,effective_from,effective_until,credit_days,credit_limit_minor::text AS credit_limit_minor,currency_code,status,version::text AS version,created_at,updated_at",
                                   "columns":  [
                                                   "id",
                                                   "company_id",
                                                   "supplier_id",
                                                   "effective_from",
                                                   "effective_until",
                                                   "credit_days",
                                                   "credit_limit_minor",
                                                   "currency_code",
                                                   "status",
                                                   "version",
                                                   "created_at",
                                                   "updated_at"
                                               ],
                                   "permission":  "supply.suppliers.read",
                                   "scope":  "COMPANY"
                               },
    "supplier-evaluations":  {
                                 "table":  "suppliers.supplier_evaluations",
                                 "fields":  "id,company_id,supplier_id,period_start,period_end,evaluated_by,score::text AS score,status,version::text AS version,created_at,updated_at",
                                 "columns":  [
                                                 "id",
                                                 "company_id",
                                                 "supplier_id",
                                                 "period_start",
                                                 "period_end",
                                                 "evaluated_by",
                                                 "score",
                                                 "status",
                                                 "version",
                                                 "created_at",
                                                 "updated_at"
                                             ],
                                 "permission":  "supply.suppliers.read",
                                 "scope":  "COMPANY"
                             },
    "supplier-evaluation-metrics":  {
                                        "table":  "suppliers.supplier_evaluation_metrics",
                                        "fields":  "id,company_id,evaluation_id,metric_code,numerator::text AS numerator,denominator::text AS denominator,weight::text AS weight,metric_score::text AS metric_score,source_watermark::text AS source_watermark,created_at",
                                        "columns":  [
                                                        "id",
                                                        "company_id",
                                                        "evaluation_id",
                                                        "metric_code",
                                                        "numerator",
                                                        "denominator",
                                                        "weight",
                                                        "metric_score",
                                                        "source_watermark",
                                                        "created_at"
                                                    ],
                                        "permission":  "supply.suppliers.read",
                                        "scope":  "COMPANY"
                                    },
    "supplier-status-history":  {
                                    "table":  "suppliers.supplier_status_history",
                                    "fields":  "id,company_id,supplier_id,previous_status,new_status,changed_by,changed_at,created_at",
                                    "columns":  [
                                                    "id",
                                                    "company_id",
                                                    "supplier_id",
                                                    "previous_status",
                                                    "new_status",
                                                    "changed_by",
                                                    "changed_at",
                                                    "created_at"
                                                ],
                                    "permission":  "supply.suppliers.read",
                                    "scope":  "COMPANY"
                                },
    "warehouses":  {
                       "table":  "warehouse.warehouses",
                       "fields":  "id,company_id,branch_id,stock_location_id,code,name,warehouse_type,status,version::text AS version,created_at,updated_at",
                       "columns":  [
                                       "id",
                                       "company_id",
                                       "branch_id",
                                       "stock_location_id",
                                       "code",
                                       "name",
                                       "warehouse_type",
                                       "status",
                                       "version",
                                       "created_at",
                                       "updated_at"
                                   ],
                       "permission":  "supply.warehouse.read",
                       "scope":  "BRANCH"
                   },
    "warehouse-zones":  {
                            "table":  "warehouse.warehouse_zones",
                            "fields":  "id,company_id,branch_id,warehouse_id,code,name,storage_type,status,version::text AS version,created_at,updated_at",
                            "columns":  [
                                            "id",
                                            "company_id",
                                            "branch_id",
                                            "warehouse_id",
                                            "code",
                                            "name",
                                            "storage_type",
                                            "status",
                                            "version",
                                            "created_at",
                                            "updated_at"
                                        ],
                            "permission":  "supply.warehouse.read",
                            "scope":  "BRANCH"
                        },
    "warehouse-bins":  {
                           "table":  "warehouse.warehouse_bins",
                           "fields":  "id,company_id,branch_id,zone_id,code,name,status,version::text AS version,created_at,updated_at",
                           "columns":  [
                                           "id",
                                           "company_id",
                                           "branch_id",
                                           "zone_id",
                                           "code",
                                           "name",
                                           "status",
                                           "version",
                                           "created_at",
                                           "updated_at"
                                       ],
                           "permission":  "supply.warehouse.read",
                           "scope":  "BRANCH"
                       },
    "stock-batches":  {
                          "table":  "warehouse.stock_batches",
                          "fields":  "id,company_id,ingredient_id,supplier_id,batch_number,manufactured_on,expires_on,status,version::text AS version,created_at,updated_at",
                          "columns":  [
                                          "id",
                                          "company_id",
                                          "ingredient_id",
                                          "supplier_id",
                                          "batch_number",
                                          "manufactured_on",
                                          "expires_on",
                                          "status",
                                          "version",
                                          "created_at",
                                          "updated_at"
                                      ],
                          "permission":  "supply.warehouse.read",
                          "scope":  "COMPANY"
                      },
    "stock-batch-movements":  {
                                  "table":  "warehouse.stock_batch_movements",
                                  "fields":  "id,company_id,branch_id,batch_id,stock_movement_id,warehouse_bin_id,base_quantity::text AS base_quantity,created_at",
                                  "columns":  [
                                                  "id",
                                                  "company_id",
                                                  "branch_id",
                                                  "batch_id",
                                                  "stock_movement_id",
                                                  "warehouse_bin_id",
                                                  "base_quantity",
                                                  "created_at"
                                              ],
                                  "permission":  "supply.warehouse.read",
                                  "scope":  "BRANCH"
                              },
    "stock-transfers":  {
                            "table":  "warehouse.stock_transfers",
                            "fields":  "id,company_id,source_branch_id,destination_branch_id,source_warehouse_id,destination_warehouse_id,transfer_number,requested_by,status,version::text AS version,created_at,updated_at",
                            "columns":  [
                                            "id",
                                            "company_id",
                                            "source_branch_id",
                                            "destination_branch_id",
                                            "source_warehouse_id",
                                            "destination_warehouse_id",
                                            "transfer_number",
                                            "requested_by",
                                            "status",
                                            "version",
                                            "created_at",
                                            "updated_at"
                                        ],
                            "permission":  "supply.warehouse.read",
                            "scope":  "MULTI_BRANCH"
                        },
    "stock-transfer-lines":  {
                                 "table":  "warehouse.stock_transfer_lines",
                                 "fields":  "id,company_id,transfer_id,ingredient_id,unit_id,batch_id,requested_quantity::text AS requested_quantity,base_requested_quantity::text AS base_requested_quantity,created_at",
                                 "columns":  [
                                                 "id",
                                                 "company_id",
                                                 "transfer_id",
                                                 "ingredient_id",
                                                 "unit_id",
                                                 "batch_id",
                                                 "requested_quantity",
                                                 "base_requested_quantity",
                                                 "created_at"
                                             ],
                                 "permission":  "supply.warehouse.read",
                                 "scope":  "MULTI_BRANCH"
                             },
    "transfer-dispatches":  {
                                "table":  "warehouse.transfer_dispatches",
                                "fields":  "id,company_id,transfer_id,transfer_line_id,source_branch_id,dispatch_reference,base_quantity::text AS base_quantity,dispatched_by,dispatched_at,stock_movement_id,created_at",
                                "columns":  [
                                                "id",
                                                "company_id",
                                                "transfer_id",
                                                "transfer_line_id",
                                                "source_branch_id",
                                                "dispatch_reference",
                                                "base_quantity",
                                                "dispatched_by",
                                                "dispatched_at",
                                                "stock_movement_id",
                                                "created_at"
                                            ],
                                "permission":  "supply.warehouse.read",
                                "scope":  "MULTI_BRANCH"
                            },
    "transfer-receipts":  {
                              "table":  "warehouse.transfer_receipts",
                              "fields":  "id,company_id,transfer_id,dispatch_id,destination_branch_id,receipt_reference,base_quantity::text AS base_quantity,received_by,received_at,stock_movement_id,created_at",
                              "columns":  [
                                              "id",
                                              "company_id",
                                              "transfer_id",
                                              "dispatch_id",
                                              "destination_branch_id",
                                              "receipt_reference",
                                              "base_quantity",
                                              "received_by",
                                              "received_at",
                                              "stock_movement_id",
                                              "created_at"
                                          ],
                              "permission":  "supply.warehouse.read",
                              "scope":  "MULTI_BRANCH"
                          },
    "transfer-discrepancies":  {
                                   "table":  "warehouse.transfer_discrepancies",
                                   "fields":  "id,company_id,transfer_id,dispatch_id,receipt_id,discrepancy_type,base_quantity::text AS base_quantity,reported_by,status,version::text AS version,created_at,updated_at",
                                   "columns":  [
                                                   "id",
                                                   "company_id",
                                                   "transfer_id",
                                                   "dispatch_id",
                                                   "receipt_id",
                                                   "discrepancy_type",
                                                   "base_quantity",
                                                   "reported_by",
                                                   "status",
                                                   "version",
                                                   "created_at",
                                                   "updated_at"
                                               ],
                                   "permission":  "supply.warehouse.read",
                                   "scope":  "MULTI_BRANCH"
                               },
    "in-transit-movements":  {
                                 "table":  "warehouse.in_transit_movements",
                                 "fields":  "id,company_id,transfer_id,transfer_line_id,dispatch_id,receipt_id,ingredient_id,batch_id,movement_type,base_quantity::text AS base_quantity,unit_cost::text AS unit_cost,currency_code,occurred_at,created_at",
                                 "columns":  [
                                                 "id",
                                                 "company_id",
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
                                             ],
                                 "permission":  "supply.warehouse.read",
                                 "scope":  "MULTI_BRANCH"
                             },
    "in-transit-balances":  {
                                "table":  "warehouse.in_transit_balances",
                                "fields":  "id,company_id,transfer_id,dispatch_id,ingredient_id,batch_id,base_quantity::text AS base_quantity,unit_cost::text AS unit_cost,currency_code,version::text AS version,created_at,updated_at",
                                "columns":  [
                                                "id",
                                                "company_id",
                                                "transfer_id",
                                                "dispatch_id",
                                                "ingredient_id",
                                                "batch_id",
                                                "base_quantity",
                                                "unit_cost",
                                                "currency_code",
                                                "version",
                                                "created_at",
                                                "updated_at"
                                            ],
                                "permission":  "supply.warehouse.read",
                                "scope":  "MULTI_BRANCH"
                            }
} as const satisfies
  Record<string, SupplyResourceDefinition>;

export type SupplyResource = keyof typeof supplyResources;
