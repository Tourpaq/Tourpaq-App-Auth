# The starting point (SPECS.md §1, §5.1, §5.2, §23, §24, §25): the DK Tech admins, three staff groups, the apps we know
# with their roles and channels (the MCP Gateway and the data sources behind it among them), DK Tech as admin in every app that has an "admin" role, the apps' clients, and the internal
# clients of the index and admin hosts. Home, formerly the Dashboard (at home.app, §24.1), is registered with
# multiple roles and no roles yet (its standard roles or its import create them, §23.2, §23.5).
#
# Idempotent: existing rows are found and never changed, so anything edited in the admin UI survives
# a re-run (the web container seeds on every start). No secrets are created or printed here: client
# secrets are generated in the admin UI and shown once.
Current.channel = "system"

groups = {
  "DK Tech" => "Tourpaq tech team in Denmark.",
  "RO DevOps" => "DevOps in Romania.",
  "RO Dev" => "Developers in Romania."
}.to_h do |name, description|
  # Tourpaq's own people: they see the index's content for all staff (§24.3).
  [ name, Group.find_or_create_by!(name: name) { _1.description = description; _1.staff = true } ]
end

# Pre-created and unbound: matched by email at their first Entra sign-in (§3.2).
[
  [ "Mogens", "mwi@tourpaq.com" ],
  [ "Jacob", "jjr@tourpaq.com" ],
  [ "Morten", "mso@tourpaq.com" ],
  [ "Sam", "sar@tourpaq.com" ]
].each do |name, email|
  user = User.find_by_email(email) || User.create!(email: email, name: name, admin: true).tap do |created|
    AuditEvent.record("user.precreated", subject: created, actor: nil, data: { email: email, seeded: true })
  end
  GroupMembership.find_or_create_by!(group: groups["DK Tech"], user: user)
end

# url is where the launcher tile goes; dev_port is the app's local port (its redirect URIs).
apps = [
  { slug: "irm", name: "IRM", description: "Incident response: alerts, on-call, incidents and the status page.",
    icon: "bell", url: "https://irm.app.journeybooking.eu", dev_port: 3030,
    roles: [ [ "viewer", "Sees alerts, incidents and schedules" ], [ "responder", "Acknowledges and resolves alerts, takes shifts" ],
             [ "editor", "Configures integrations, escalations and schedules" ], [ "admin", "Manages users and settings" ] ],
    extension: true, extension_ids: [ "fejfbgidhcpfhogplgbomjcacgljdjch" ] }, # fixed by the IRM manifest's "key" (§10)
  { slug: "kpi", name: "KPI", description: "Business key figures and reports.",
    icon: "chart", url: "https://kpi.app.journeybooking.eu", dev_port: 3040, mcp: true,
    roles: [ [ "viewer", "Sees the reports" ], [ "editor", "Edits reports and targets" ], [ "admin", "Manages the app" ] ] },
  { slug: "logs", name: "Logs Analyzer", description: "Search and analyse application logs.",
    icon: "logs", url: "https://logs.app.journeybooking.eu", dev_port: 3020, mcp: true,
    roles: [ [ "viewer", "Reads every page, the MCP read tools and the API" ],
             [ "admin", "Changes settings, ingestion, findings and analyses" ] ] },
  # The host is azurecost.app (no dash), where the app already runs and the index links to; the slug (and so the
  # client azure-cost-web, the claim azure_cost_role and the tpa_azure-cost_ tokens) keeps its dash.
  { slug: "azure-cost", name: "Azure Cost", description: "Azure spending per subscription and service.",
    icon: "cost", url: "https://azurecost.app.journeybooking.eu", dev_port: 3010,
    roles: [ [ "viewer", "Reads costs, inventory and the API" ],
             [ "admin", "Syncs from Azure, edits settings, budgets and migrations" ] ] },
  # The index is part of this app (SPECS.md §24.3): its host signs in as the internal client "index", so it has no
  # web client. The app stays for its browser extension (index-extension, tpx_index_ tokens), whose id is fixed by the
  # manifest "key" in clients/index-extension.
  { slug: "index", name: "Index", description: "The journeybooking index of apps and links.",
    icon: "home", url: "https://index.app.journeybooking.eu", web: false,
    roles: [ [ "viewer", "Uses the app" ], [ "admin", "Manages the app" ] ],
    extension: true, extension_ids: [ "cicimfifinjjjnagflnckioghehdpogc" ] }, # clients/index-extension/manifest.json "key"
  # Home, formerly the Dashboard (SPECS.md §23, §24.1): permission-carrying roles, several per user, at home.app. Its
  # MCP server is reached through the MCP Gateway only (MCP channel, scopes read < read_write; OpenHomeMcpChannel). No
  # roles here: the app page's standard roles (StarterRoles) or the import (auth:import_dashboard) create them, and the
  # app pushes its permission catalogue. Its client is home-web. A database that still has the app as "dashboard" is
  # renamed by the migration RenameDashboardAppToHome before these seeds run, so it is found here and not created twice.
  { slug: "home", name: "Home", description: "Customers, management figures, tasks and the team's daily tools.",
    icon: "home", url: "https://home.app.journeybooking.eu", dev_port: 4013, mcp: true,
    multiple_roles: true, role_claim: "home_roles", admin_permission: "admin:access:manage", token_scopes: %w[read read_write],
    roles: [], post_logout: [ "https://home.app.journeybooking.eu/" ] },
  # The Offers Validator (Bravo offers in Elastic / EO2); its MCP server is reached through the MCP Gateway.
  { slug: "offers-validator", name: "Offers Validator", description: "Whether every Bravo offer for sale is in Elastic and EO2.",
    icon: "logs", url: "https://offers.app.journeybooking.eu", dev_port: 3060, mcp: true,
    roles: [ [ "viewer", "Reads every page and the MCP tools" ], [ "admin", "Runs live checks, syncs and resets" ] ] },
  # The MCP Gateway (SPECS.md §25): one MCP endpoint and one personal token (tpa_mcp_…) for every MCP tool a person has.
  # MCP only; its access follows the MCP access to the apps behind it. Its client mcp-web has no redirect URI: it only
  # introspects gateway tokens and exchanges them (§25.5).
  { slug: "mcp", name: "MCP Gateway", description: "One MCP endpoint and one token for Claude: every MCP tool you have access to.",
    icon: "logs", url: "https://mcp.app.journeybooking.eu", dev_port: 3070, web_channel: false, mcp: true, gateway: true,
    show_in_launcher: false, roles: [ [ "user", "Uses the MCP tools of the apps they have MCP access to" ] ], redirect_uris: [] },
  # Data sources the gateway reaches with its own read-only credentials (MCP only, no client of their own): the read
  # replicas of the booking databases, one app per environment so access is granted per environment (§25.6).
  { slug: "replica-bravo", name: "SQL Replica Bravo", description: "Read-only SQL on the Bravo read replica, through the MCP Gateway.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "viewer", "Runs read-only queries" ], [ "admin", "Manages the source" ] ] },
  { slug: "replica-x", name: "SQL Replica X", description: "Read-only SQL on the X read replica, through the MCP Gateway.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "viewer", "Runs read-only queries" ], [ "admin", "Manages the source" ] ] },
  { slug: "replica-staging", name: "SQL Replica Staging", description: "Read-only SQL on the staging read replica, through the MCP Gateway.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "viewer", "Runs read-only queries" ], [ "admin", "Manages the source" ] ] },
  { slug: "eo2-bravo", name: "EO2 Bravo", description: "Bravo's live EO2 Offers API (searches only), through the MCP Gateway.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "viewer", "Asks EO2 for offers" ], [ "admin", "Manages the source" ] ] },
  # Coolify's application and deployment logs, read only (§25.6).
  { slug: "coolify-logs", name: "Coolify logs", description: "The apps' container and deployment logs in Coolify, read only, through the MCP Gateway.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "viewer", "Reads the logs" ], [ "admin", "Manages the source" ] ] },
  # GitBook's MCP server (the gateway's SPECS.md §6d): it does not use this app, so the gateway calls it with its own
  # GitBook account and applies the roles itself: viewer the read tools, editor and admin also the tools that change
  # content (with a read_write gateway token).
  { slug: "gitbook", name: "GitBook", description: "Our GitBook sites and spaces through the MCP Gateway, with the gateway's GitBook account.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "viewer", "Reads sites, spaces and pages" ],
             [ "editor", "Also opens and merges change requests and runs any GitBook API operation" ],
             [ "admin", "Manages the source (as editor)" ] ] },
  # This app's own configuration, read only, through the gateway (§25.7). Its config API also requires User#admin, so
  # a grant here alone never shows it to anyone else.
  { slug: "auth-config", name: "Tourpaq Auth configuration", description: "This app's access setup and environment, read only, for its admins, through the MCP Gateway.",
    icon: "logs", web: false, web_channel: false, mcp: true, show_in_launcher: false,
    roles: [ [ "admin", "Reads the configuration (Tourpaq Auth admins only)" ] ] }
]

apps.each do |spec|
  attrs = spec.slice(:slug, :name, :description, :icon, :url, :multiple_roles, :role_claim, :admin_permission, :token_scopes,
                     :web_channel, :gateway, :show_in_launcher)
  attrs[:mcp_channel] = true if spec[:mcp]
  app = App.find_by(slug: spec[:slug]) || App.new(attrs).tap do |new_app|
    spec[:roles].each_with_index { |(key, description), i| new_app.roles.build(key: key, description: description, position: i + 1) }
    new_app.save!
    AuditEvent.record("app.created", subject: new_app, actor: nil, data: { seeded: true })
  end

  # DK Tech is admin in every app (§5.2), on each of its channels (§25).
  if (admin_role = app.role("admin"))
    app.channels.each do |channel|
      next if Grant.exists?(app: app, subject: groups["DK Tech"], channel: channel)
      Grant.create!(app: app, subject: groups["DK Tech"], app_role: admin_role, channel: channel)
    end
  end

  # The web client (confidential; its secret is generated in the admin UI) and, for apps with a
  # browser extension, the public extension client. Its redirect URI is https://<extension-id>.chromiumapp.org/
  # for each extension id fixed by a manifest "key" (§10); without one it has none until an admin adds it.
  spec[:web] == false || Client.find_or_create_by!(client_id: "#{spec[:slug]}-web") do |client|
    base = URI(spec[:url]).then { "#{_1.scheme}://#{_1.host}" }
    local = "http://localhost:#{spec[:dev_port]}"
    client.app = app
    client.kind = "web"
    client.name = "#{spec[:name]} web"
    client.redirect_uris = spec[:redirect_uris] || [ "#{base}/sso/callback", "#{local}/sso/callback" ]
    client.post_logout_redirect_uris = spec[:redirect_uris] ? [] : (spec[:post_logout] || [ "#{base}/", "#{local}/" ])
  end
  next unless spec[:extension]
  Client.find_or_create_by!(client_id: "#{spec[:slug]}-extension") do |client|
    client.app = app
    client.kind = "extension"
    client.name = "#{spec[:name]} browser extension"
    client.redirect_uris = Array(spec[:extension_ids]).map { "https://#{_1}.chromiumapp.org/" }
  end
end

# The index and admin hosts' own clients (§11.2, §24.1): internal, no secret, redirect URIs from INDEX_URL / ADMIN_URL.
Client.index_client
Client.admin_client

# The index content (§24.3): Tourpaq-App-WWW's seed content (db/seeds/index), loaded only into an empty index, so
# what admins edit on the admin host is never overwritten. Production gets WWW's live content with auth:import_index.
Index::SeedContent.load_if_empty(Rails.root.join("db/seeds/index"), log: Rails.env.test? ? StringIO.new : $stdout)
