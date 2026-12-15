import IntegrationsWorkspace from "./pages/IntegrationsWorkspace";
import ControlModulesWorkspace from "./pages/ControlModulesWorkspace";
import CustomerChannelsWorkspace from "./pages/CustomerChannelsWorkspace";
import EnterpriseOperationsWorkspace from "./pages/EnterpriseOperationsWorkspace";
import WorkforceWorkspace from "./pages/WorkforceWorkspace";
import SupplyChainWorkspace from "./pages/SupplyChainWorkspace";
import FinanceWorkspace from "./pages/FinanceWorkspace";
import { SellingWorkspace } from "./pages/SellingWorkspace";
import { ActivationPage } from "./pages/ActivationPage";
import {
  BrowserRouter,
  Navigate,
  Route,
  Routes,
} from "react-router-dom";

import { LoginPage } from "./pages/LoginPage";
import { DashboardPage } from "./pages/DashboardPage";
import { NotFoundPage } from "./pages/NotFoundPage";
import { ConnectionPage } from "./pages/ConnectionPage";

function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/supply-chain" element={<SupplyChainWorkspace />} />
        <Route path="/workforce" element={<WorkforceWorkspace />} />
        <Route path="/finance" element={<FinanceWorkspace />} />
        <Route path="/selling" element={<SellingWorkspace />} />
        <Route path="/activate" element={<ActivationPage />} />

        <Route
          path="/"
          element={<Navigate to="/login" replace />}
        />

        <Route
          path="/login"
          element={<LoginPage />}
        />

        <Route
          path="/dashboard"
          element={<DashboardPage />}
        />

        {import.meta.env.DEV && (
          <Route
            path="/dev/connection"
            element={<ConnectionPage />}
          />
        )}

        <Route
          path="*"
          element={<NotFoundPage />}
        />

      <Route path="/customer-channels" element={<CustomerChannelsWorkspace />} />
        <Route path="/enterprise-operations" element={<EnterpriseOperationsWorkspace />} />
        <Route path="/control-modules" element={<ControlModulesWorkspace />} />
      <Route path="/integrations" element={<IntegrationsWorkspace />} />
      </Routes>
    </BrowserRouter>
  );
}

export default App;
