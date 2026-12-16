import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom";
import { AdminShell } from "./components/AdminShell";
import { ActivationPage } from "./pages/ActivationPage";
import { LoginPage } from "./pages/LoginPage";
import { DashboardPage } from "./pages/DashboardPage";
import { NotFoundPage } from "./pages/NotFoundPage";
import { ConnectionPage } from "./pages/ConnectionPage";
import { CatalogWorkspace } from "./pages/CatalogWorkspace";
import { AdministrationWorkspace, SettingsWorkspace } from "./pages/AdministrationWorkspace";
import { SellingWorkspace } from "./pages/SellingWorkspace";
import FinanceWorkspace from "./pages/FinanceWorkspace";
import SupplyChainWorkspace from "./pages/SupplyChainWorkspace";
import WorkforceWorkspace from "./pages/WorkforceWorkspace";
import CustomerChannelsWorkspace from "./pages/CustomerChannelsWorkspace";
import EnterpriseOperationsWorkspace from "./pages/EnterpriseOperationsWorkspace";
import ControlModulesWorkspace from "./pages/ControlModulesWorkspace";
import IntegrationsWorkspace from "./pages/IntegrationsWorkspace";

function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/" element={<Navigate to="/login" replace />} />
        <Route path="/login" element={<LoginPage />} />
        <Route path="/activate" element={<ActivationPage />} />
        <Route element={<AdminShell />}>
          <Route path="/dashboard" element={<DashboardPage />} />
          <Route path="/catalog" element={<CatalogWorkspace key="catalog" mode="catalog" />} />
          <Route path="/inventory" element={<CatalogWorkspace key="inventory" mode="inventory" />} />
          <Route path="/administration" element={<AdministrationWorkspace />} />
          <Route path="/settings" element={<SettingsWorkspace />} />
          <Route path="/selling" element={<SellingWorkspace />} />
          <Route path="/finance" element={<FinanceWorkspace />} />
          <Route path="/supply-chain" element={<SupplyChainWorkspace />} />
          <Route path="/workforce" element={<WorkforceWorkspace />} />
          <Route path="/customer-channels" element={<CustomerChannelsWorkspace />} />
          <Route path="/enterprise-operations" element={<EnterpriseOperationsWorkspace />} />
          <Route path="/control-modules" element={<ControlModulesWorkspace />} />
          <Route path="/integrations" element={<IntegrationsWorkspace />} />
        </Route>
        {import.meta.env.DEV && (
          <Route path="/dev/connection" element={<ConnectionPage />} />
        )}
        <Route path="*" element={<NotFoundPage />} />
      </Routes>
    </BrowserRouter>
  );
}

export default App;
