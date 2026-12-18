require "test_helper"
require Rails.root.join("db/migrate/20261218170001_open_home_mcp_channel")

# Home's MCP server moves behind the MCP Gateway (SPECS.md §25.1, JOUR-325): the migration gives "home" the MCP channel
# and the gateway's token scopes, and copies no grants, because MCP access to Home is granted on its own.
class OpenHomeMcpChannelTest < ActiveSupport::TestCase
  def migrate(direction = :up)
    ActiveRecord::Migration.suppress_messages { OpenHomeMcpChannel.new.migrate(direction) }
  end

  def create_home
    App.create!(slug: "home", name: "Home", multiple_roles: true, role_claim: "home_roles",
                admin_permission: "admin:access:manage", token_scopes: %w[public all],
                roles: [ AppRole.new(key: "Support", position: 1) ])
  end

  test "home gets the MCP channel and read < read_write; its web grants are not copied to MCP" do
    app = create_home
    GrantChange.set(app: app, subject: users(:alice), role: app.role("Support"), channel: "web")

    migrate
    app.reload
    assert app.mcp_channel?
    assert app.web_channel?
    assert_equal %w[read read_write], app.token_scopes
    assert_equal [ "web" ], app.grants.pluck(:channel)
    assert_not EffectiveRole.for(users(:alice), app, channel: "mcp").access?
    assert EffectiveRole.for(users(:alice), app).access?
    event = AuditEvent.where(action: "app.channels_changed").last
    assert_equal [ app, 0, %w[public all] ], [ event.subject, event.data["grants_copied_to_mcp"], event.data["token_scopes_before"] ]

    assert_no_difference -> { AuditEvent.count } do
      migrate
    end

    GrantChange.set(app: app, subject: users(:alice), role: app.role("Support"), channel: "mcp")
    migrate(:down)
    app.reload
    assert_not app.mcp_channel?
    assert_equal %w[public all], app.token_scopes
    assert_equal [ "web" ], app.grants.pluck(:channel)
  end

  test "nothing happens without a home app" do
    assert_no_difference -> { AuditEvent.count } do
      migrate
    end
  end
end
