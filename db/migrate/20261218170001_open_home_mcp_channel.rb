# Home's MCP server moves behind the MCP Gateway (SPECS.md §25.1, §25.6; ticket JOUR-325): the app "home" gets the MCP
# channel, and its token scopes become the gateway's own, read < read_write, so an exchanged token carries the scope of
# the person's gateway token (§25.5 gives the audience's lowest scope when it lacks the gateway token's).
#
# Unlike logs, kpi and offers-validator (AddChannelsAndExchangedTokens), NO grants are copied to MCP: MCP access to Home
# is granted on its own, deliberately, per role. Home accepts only exchanged tokens on its MCP endpoint from now on, so
# its old tpa_home_ tokens (scopes public/all) stop being useful there; they are left to expire, not revoked.
#
# Only an existing "home" app is changed (a fresh database gets it from the seeds); idempotent. Recorded as
# app.channels_changed. Plain SQL through bare models: no app code, no callbacks.
class OpenHomeMcpChannel < ActiveRecord::Migration[8.1]
  SCOPES = %w[read read_write].freeze
  OLD_SCOPES = %w[public all].freeze

  class MigrationApp < ActiveRecord::Base
    self.table_name = "apps"
  end

  class MigrationGrant < ActiveRecord::Base
    self.table_name = "grants"
  end

  class MigrationAuditEvent < ActiveRecord::Base
    self.table_name = "audit_events"
  end

  def up
    app = MigrationApp.find_by(slug: "home")
    return if app.nil? || (app.mcp_channel && Array(app.token_scopes) == SCOPES)

    before = Array(app.token_scopes)
    app.update_columns(mcp_channel: true, token_scopes: SCOPES, updated_at: Time.current)
    MigrationAuditEvent.create!(action: "app.channels_changed", subject_type: "App", subject_id: app.id, app_id: app.id,
                                channel: "system", created_at: Time.current,
                                data: { "web" => app.web_channel, "mcp" => true, "grants_copied_to_mcp" => 0,
                                        "token_scopes_before" => before, "token_scopes" => SCOPES, "via" => "migration" })
    say "home: MCP channel on, token scopes #{before.join(' ')} -> #{SCOPES.join(' ')}, no grants copied"
  end

  # Back to web only: the MCP grants made since go with the channel.
  def down
    app = MigrationApp.find_by(slug: "home")
    return if app.nil? || !app.mcp_channel

    MigrationGrant.where(app_id: app.id, channel: "mcp").delete_all
    app.update_columns(mcp_channel: false, token_scopes: OLD_SCOPES, updated_at: Time.current)
  end
end
