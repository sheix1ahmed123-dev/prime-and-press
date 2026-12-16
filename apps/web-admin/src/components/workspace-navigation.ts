import {
  LayoutDashboard, ShoppingCart, BookOpen, Package, ChartColumn,
  Truck, Users, Contact, Building2, ShieldCheck, Plug, Settings,
} from "lucide-react";

export const workspaceLinks = [
  { path: "/dashboard", label: "Dashboard", icon: LayoutDashboard, description: "" },
  { path: "/selling", label: "Restaurant operations", icon: ShoppingCart, description: "Point of sale, tables, waiter orders, kitchen and billing." },
  { path: "/catalog", label: "Catalog", icon: BookOpen, description: "Menu items, pricing, recipes, modifiers and suppliers." },
  { path: "/inventory", label: "Inventory", icon: Package, description: "Ingredients, units, stock balances and adjustment drafts." },
  { path: "/finance", label: "Finance & analytics", icon: ChartColumn, description: "Accounting records, financial reports and operational analytics." },
  { path: "/supply-chain", label: "Supply chain", icon: Truck, description: "Procurement, supplier contracts, warehouse and transfers." },
  { path: "/workforce", label: "HR & workforce", icon: Users, description: "Employees, payroll, attendance, self-service and training." },
  { path: "/customer-channels", label: "Customers & channels", icon: Contact, description: "CRM, loyalty, ordering, delivery and reservations." },
  { path: "/enterprise-operations", label: "Enterprise operations", icon: Building2, description: "Branch networks, production and hospitality." },
  { path: "/control-modules", label: "Control modules", icon: ShieldCheck, description: "Feedback, quality assurance, safety and maintenance." },
  { path: "/integrations", label: "Integrations", icon: Plug, description: "Providers, connections, webhooks and API clients." },
  { path: "/administration", label: "Administration", icon: Building2, description: "Company, branches, staff, permissions and invitations." },
  { path: "/settings", label: "General settings", icon: Settings, description: "Contact details, website and receipt settings." },
] as const;
