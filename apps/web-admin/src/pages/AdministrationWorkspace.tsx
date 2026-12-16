import { ManagementPanel } from "./ManagementPanel";
import { InvitationPanel } from "./InvitationPanel";
import { SettingsPanel } from "./SettingsPanel";

export function AdministrationWorkspace() {
  return (
    <main className="pp-page pp-admin-panels">
      <header className="pp-page-heading"><div>
        <h1>Administration</h1>
        <p>Manage organization records, staff access, roles and invitations.</p>
      </div></header>
      <ManagementPanel />
      <InvitationPanel />
    </main>
  );
}

export function SettingsWorkspace() {
  return (
    <main className="pp-page pp-admin-panels">
      <header className="pp-page-heading"><div>
        <h1>General settings</h1>
        <p>Manage organization contact and receipt settings.</p>
      </div></header>
      <SettingsPanel />
    </main>
  );
}
