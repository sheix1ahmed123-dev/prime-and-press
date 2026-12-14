export interface Field {
  key: string;
  label: string;
  type: "text" | "number" | "boolean" | "select" | "reference";
  required?: boolean;
  nullable?: boolean;
  options?: string[];
  reference?: string;
  immutable?: boolean;
}

export interface Resource {
  key: string;
  label: string;
  group: string;
  branchScoped?: boolean;
  fields?: Field[];
}

const text = (
  key: string,
  label: string,
  required = false,
  immutable = false
): Field => ({
  key, label, type: "text", required, immutable
});

const number = (
  key: string,
  label: string,
  required = false,
  immutable = false
): Field => ({
  key, label, type: "number", required, immutable
});

const reference = (
  key: string,
  label: string,
  resource: string,
  required = true,
  immutable = true
): Field => ({
  key, label, type: "reference",
  reference: resource, required, immutable
});

const bool = (
  key: string,
  label: string,
  immutable = true
): Field => ({
  key, label, type: "boolean", immutable
});

const code = () => text("code", "Code", true, true);
const name = () => text("name", "Name", true);
const description = (): Field => ({
  ...text("description", "Description"),
  nullable: true
});

export const catalogResources: Resource[] = [
  {
    key: "categories", label: "Categories", group: "Menu",
    fields: [
      code(), name(), description(),
      {
        ...reference("parent_id", "Parent category", "categories", false, false),
        nullable: true
      },
      number("sort_order", "Sort order")
    ]
  },
  {
    key: "items", label: "Menu items", group: "Menu",
    fields: [
      code(), name(),
      reference("category_id", "Category", "categories", true, false),
      description(),
      number("preparation_minutes", "Preparation minutes"),
      bool("track_inventory", "Track inventory")
    ]
  },
  {
    key: "variants", label: "Item variants", group: "Menu",
    fields: [
      reference("item_id", "Menu item", "items"),
      code(), name(), bool("is_default", "Default variant")
    ]
  },
  {
    key: "modifier-groups", label: "Modifier groups", group: "Menu",
    fields: [
      name(),
      number("min_selections", "Minimum selections", true, true),
      number("max_selections", "Maximum selections", true, true)
    ]
  },
  {
    key: "modifier-options", label: "Modifier options", group: "Menu",
    fields: [
      reference("group_id", "Modifier group", "modifier-groups"),
      name(),
      text("price_delta_minor", "Additional price in minor units", true, true),
      text("currency_code", "Currency code", true, true)
    ]
  },
  {
    key: "branch-prices", label: "Branch prices",
    group: "Menu", branchScoped: true
  },
  {
    key: "branch-availability", label: "Availability",
    group: "Menu", branchScoped: true,
    fields: [
      reference("variant_id", "Item variant", "variants"),
      {
        ...bool("is_available", "Available", false),
        required: true
      },
      {
        ...text("unavailable_reason", "Unavailable reason"),
        nullable: true
      }
    ]
  },
  {
    key: "recipes", label: "Recipes", group: "Recipes",
    fields: [
      reference("variant_id", "Item variant", "variants"),
      name()
    ]
  },
  {
    key: "recipe-versions", label: "Recipe versions", group: "Recipes"
  },
  {
    key: "recipe-ingredients", label: "Recipe ingredients", group: "Recipes"
  },
  {
    key: "units", label: "Measurement units", group: "Inventory",
    fields: [
      code(), name(),
      {
        key: "dimension", label: "Dimension",
        type: "select", required: true, immutable: true,
        options: ["MASS", "VOLUME", "COUNT", "LENGTH"]
      }
    ]
  },
  {
    key: "unit-conversions", label: "Unit conversions", group: "Inventory"
  },
  {
    key: "ingredient-categories", label: "Ingredient categories",
    group: "Inventory", fields: [name()]
  },
  {
    key: "ingredients", label: "Ingredients", group: "Inventory",
    fields: [
      code(), name(), description(),
      reference("category_id", "Category", "ingredient-categories", true),
      reference("base_unit_id", "Base unit", "units"),
      bool("is_perishable", "Perishable"),
      number("shelf_life_days", "Shelf life in days", false, true)
    ]
  },
  {
    key: "stock-locations", label: "Stock locations",
    group: "Inventory", branchScoped: true,
    fields: [
      code(), name(),
      {
        key: "location_type", label: "Location type",
        type: "select", required: true, immutable: true,
        options: ["STORE","KITCHEN","BAR","WAREHOUSE","OTHER"]
      }
    ]
  },
  {
    key: "stock-balances", label: "Stock balances",
    group: "Inventory", branchScoped: true
  },
  {
    key: "stock-movements", label: "Stock movements",
    group: "Inventory", branchScoped: true
  },
  {
    key: "stock-adjustments", label: "Stock adjustments",
    group: "Inventory", branchScoped: true
  },
  {
    key: "reorder-rules", label: "Reorder rules",
    group: "Inventory", branchScoped: true,
    fields: [
      reference("location_id", "Stock location", "stock-locations"),
      reference("ingredient_id", "Ingredient", "ingredients"),
      text("minimum_quantity", "Minimum quantity", true),
      text("reorder_quantity", "Reorder quantity", true),
      bool("is_enabled", "Enabled", false)
    ]
  },
  {
    key: "suppliers", label: "Suppliers", group: "Suppliers",
    fields: [
      code(), name(),
      { ...text("legal_name", "Legal name"), nullable: true },
      { ...text("email", "Email"), nullable: true },
      { ...text("phone", "Phone"), nullable: true },
      number("payment_terms_days", "Payment terms in days", false, true)
    ]
  },
  {
    key: "supplier-contacts", label: "Supplier contacts",
    group: "Suppliers",
    fields: [
      reference("supplier_id", "Supplier", "suppliers"),
      name(),
      { ...text("designation", "Designation"), nullable: true },
      { ...text("email", "Email"), nullable: true },
      { ...text("phone", "Phone"), nullable: true },
      bool("is_primary", "Primary contact")
    ]
  },
  {
    key: "supplier-addresses", label: "Supplier addresses",
    group: "Suppliers",
    fields: [
      reference("supplier_id", "Supplier", "suppliers"),
      {
        key: "address_type", label: "Address type",
        type: "select", required: true, immutable: true,
        options: ["REGISTERED","BILLING","WAREHOUSE","OTHER"]
      },
      text("address_line", "Address", true),
      { ...text("city", "City"), nullable: true },
      { ...text("postal_code", "Postal code"), nullable: true },
      text("country_code", "Country code", true, true)
    ]
  },
  {
    key: "supplier-ingredients", label: "Supplier ingredients",
    group: "Suppliers",
    fields: [
      reference("supplier_id", "Supplier", "suppliers"),
      reference("ingredient_id", "Ingredient", "ingredients"),
      reference("purchase_unit_id", "Purchase unit", "units"),
      { ...text("supplier_item_code", "Supplier item code"), nullable: true },
      number("lead_time_days", "Lead time in days"),
      text("minimum_order_quantity", "Minimum order quantity")
    ]
  },
  {
    key: "supplier-prices", label: "Supplier prices", group: "Suppliers"
  }
];
